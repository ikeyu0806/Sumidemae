import Darwin
import Foundation
import FlutterMacOS

/// Reads the machine's 火加減 (CPU per core, memory, heat, processes and
/// listening ports) and hands it to Dart over `dev.ikeyu.sumidemae/probe`.
///
/// CPU percentages are computed here from the difference with the previous
/// `snapshot` call, so Dart only has to poll.
final class SystemProbe {
  private let channel: FlutterMethodChannel
  private let queue = DispatchQueue(label: "dev.ikeyu.sumidemae.probe", qos: .utility)

  // Previous samples (touched only on `queue`).
  private var lastCoreTicks: [[UInt32]] = []
  private var lastProcTimes: [pid_t: UInt64] = [:]
  private var lastSampleAt: UInt64 = 0
  private var userNames: [uid_t: String] = [:]

  /// Apple Silicon reports task times in mach ticks; this converts to ns.
  private let timebase: (numer: UInt64, denom: UInt64) = {
    var info = mach_timebase_info_data_t()
    mach_timebase_info(&info)
    return (UInt64(info.numer), UInt64(info.denom))
  }()

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "dev.ikeyu.sumidemae/probe", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return result(nil) }
      switch call.method {
      case "snapshot":
        self.queue.async {
          let snap = self.snapshot()
          DispatchQueue.main.async { result(snap) }
        }
      case "listeningPorts":
        self.queue.async {
          let ports = self.listeningPorts()
          DispatchQueue.main.async { result(ports) }
        }
      case "signal":
        let args = call.arguments as? [String: Any] ?? [:]
        guard let pid = args["pid"] as? Int, let sig = args["signal"] as? Int, pid > 1 else {
          return result(FlutterError(code: "args", message: "pid と signal が必要です", details: nil))
        }
        if kill(pid_t(pid), Int32(sig)) == 0 {
          result(nil)
        } else {
          let code = errno
          result(FlutterError(code: "errno\(code)", message: String(cString: strerror(code)), details: nil))
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  // MARK: - Snapshot

  private func snapshot() -> [String: Any] {
    let now = mach_absolute_time()
    let wallNs = lastSampleAt == 0 ? 0 : ticksToNs(now - lastSampleAt)
    lastSampleAt = now
    return [
      "cores": coreLoads(),
      "memory": memory(),
      "thermal": ProcessInfo.processInfo.thermalState.rawValue,
      "processes": processes(wallNs: wallNs),
      "myUid": Int(getuid()),
    ]
  }

  private func ticksToNs(_ ticks: UInt64) -> UInt64 {
    ticks.multipliedReportingOverflow(by: timebase.numer).overflow
      ? ticks / timebase.denom * timebase.numer
      : ticks * timebase.numer / timebase.denom
  }

  /// Load of each core, 0.0–1.0, since the previous call.
  private func coreLoads() -> [Double] {
    var cpuCount: natural_t = 0
    var info: processor_info_array_t?
    var infoCount: mach_msg_type_number_t = 0
    guard host_processor_info(
      mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &cpuCount, &info, &infoCount) == KERN_SUCCESS,
      let info = info
    else { return [] }
    defer {
      vm_deallocate(
        mach_task_self_, vm_address_t(bitPattern: info),
        vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride))
    }
    var ticks: [[UInt32]] = []
    for cpu in 0..<Int(cpuCount) {
      let base = cpu * Int(CPU_STATE_MAX)
      ticks.append((0..<Int(CPU_STATE_MAX)).map { UInt32(bitPattern: info[base + $0]) })
    }
    defer { lastCoreTicks = ticks }
    guard lastCoreTicks.count == ticks.count else { return ticks.map { _ in 0 } }
    return zip(ticks, lastCoreTicks).map { now, prev in
      let d = (0..<Int(CPU_STATE_MAX)).map { Double(now[$0] &- prev[$0]) }
      let total = d.reduce(0, +)
      guard total > 0 else { return 0 }
      return (total - d[Int(CPU_STATE_IDLE)]) / total
    }
  }

  private func memory() -> [String: Any] {
    var stats = vm_statistics64()
    var count = mach_msg_type_number_t(
      MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
    let ok = withUnsafeMutablePointer(to: &stats) {
      $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
      }
    }
    let page = UInt64(vm_kernel_page_size)
    var result: [String: Any] = ["total": Int(ProcessInfo.processInfo.physicalMemory)]
    if ok == KERN_SUCCESS {
      // Same idea as Activity Monitor's "Memory Used": app + wired + compressed.
      let app = UInt64(stats.internal_page_count) - UInt64(stats.purgeable_count)
      result["app"] = Int(app * page)
      result["wired"] = Int(UInt64(stats.wire_count) * page)
      result["compressed"] = Int(UInt64(stats.compressor_page_count) * page)
      result["cached"] = Int(
        (UInt64(stats.external_page_count) + UInt64(stats.purgeable_count)) * page)
    }
    var level: Int32 = 0
    var size = MemoryLayout<Int32>.size
    if sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 {
      result["pressure"] = Int(level)  // 1 normal, 2 warn, 4 critical
    }
    var swap = xsw_usage()
    size = MemoryLayout<xsw_usage>.size
    if sysctlbyname("vm.swapusage", &swap, &size, nil, 0) == 0 {
      result["swapUsed"] = Int(swap.xsu_used)
    }
    return result
  }

  // MARK: - Processes (客)

  private func processes(wallNs: UInt64) -> [[String: Any]] {
    let capacity = Int(proc_listallpids(nil, 0)) + 64
    var pids = [pid_t](repeating: 0, count: capacity)
    let n = Int(proc_listallpids(&pids, Int32(capacity * MemoryLayout<pid_t>.size)))
    guard n > 0 else { return [] }

    var times: [pid_t: UInt64] = [:]
    var list: [[String: Any]] = []
    list.reserveCapacity(n)
    let pathBuf = UnsafeMutablePointer<CChar>.allocate(capacity: Int(MAXPATHLEN) * 4)
    defer { pathBuf.deallocate() }

    for pid in pids.prefix(n) where pid > 0 {
      var bsd = proc_bsdinfo()
      let bsdSize = Int32(MemoryLayout<proc_bsdinfo>.size)
      guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &bsd, bsdSize) == bsdSize else { continue }

      var entry: [String: Any] = [
        "pid": Int(pid),
        "ppid": Int(bsd.pbi_ppid),
        "uid": Int(bsd.pbi_uid),
        "user": userName(bsd.pbi_uid),
        "started": Int(bsd.pbi_start_tvsec),
      ]

      var path = ""
      if proc_pidpath(pid, pathBuf, UInt32(MAXPATHLEN) * 4) > 0 {
        path = String(cString: pathBuf)
      }
      entry["path"] = path
      var name = withUnsafeBytes(of: bsd.pbi_name) { String(cString: $0.bindMemory(to: CChar.self).baseAddress!) }
      if name.isEmpty {
        name = withUnsafeBytes(of: bsd.pbi_comm) { String(cString: $0.bindMemory(to: CChar.self).baseAddress!) }
      }
      if !path.isEmpty {
        // pbi_name is cut at 32 bytes; the path has the full name.
        let last = (path as NSString).lastPathComponent
        if last.hasPrefix(name) || name.count >= 15 { name = last }
      }
      entry["name"] = name

      var task = proc_taskinfo()
      let taskSize = Int32(MemoryLayout<proc_taskinfo>.size)
      if proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &task, taskSize) == taskSize {
        let cpuNs = ticksToNs(task.pti_total_user + task.pti_total_system)
        times[pid] = cpuNs
        if wallNs > 0, let prev = lastProcTimes[pid], cpuNs >= prev {
          entry["cpu"] = Double(cpuNs - prev) / Double(wallNs) * 100
        } else {
          entry["cpu"] = 0.0
        }
        entry["threads"] = Int(task.pti_threadnum)
        entry["memory"] = Int(task.pti_resident_size)
      }
      // Activity Monitor's "Memory" column is the physical footprint.
      var usage = rusage_info_v4()
      let rc = withUnsafeMutablePointer(to: &usage) {
        $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
          proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
        }
      }
      if rc == 0 { entry["memory"] = Int(usage.ri_phys_footprint) }
      list.append(entry)
    }
    lastProcTimes = times
    return list
  }

  private func userName(_ uid: uid_t) -> String {
    if let name = userNames[uid] { return name }
    var name = String(uid)
    if let pw = getpwuid(uid) { name = String(cString: pw.pointee.pw_name) }
    userNames[uid] = name
    return name
  }

  // MARK: - Listening ports (戸口)

  private func listeningPorts() -> [[String: Any]] {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
    task.arguments = ["-iTCP", "-sTCP:LISTEN", "-nP", "-FpcLn"]
    let pipe = Pipe()
    task.standardOutput = pipe
    task.standardError = FileHandle.nullDevice
    do { try task.run() } catch { return [] }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    task.waitUntilExit()
    return SystemProbe.parseLsof(String(decoding: data, as: UTF8.self))
  }

  /// Parses `lsof -F pcLn` output: `p` starts a process, `c` / `L` describe
  /// it, and every `n` is one listening address such as `*:3000`.
  static func parseLsof(_ text: String) -> [[String: Any]] {
    var out: [[String: Any]] = []
    var seen = Set<String>()
    var pid = 0, command = "", user = ""
    for line in text.split(separator: "\n") {
      guard let tag = line.first else { continue }
      let value = String(line.dropFirst())
      switch tag {
      case "p": pid = Int(value) ?? 0; command = ""; user = ""
      case "c": command = value
      case "L": user = value
      case "n":
        guard let colon = value.lastIndex(of: ":"),
          let port = Int(value[value.index(after: colon)...])
        else { continue }
        let address = String(value[..<colon])
        let key = "\(pid)|\(address)|\(port)"
        if seen.insert(key).inserted {
          out.append([
            "pid": pid, "command": command, "user": user,
            "address": address, "port": port,
          ])
        }
      default: break
      }
    }
    return out
  }
}
