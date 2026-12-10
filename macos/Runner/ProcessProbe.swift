import Darwin
import Foundation
import IOKit
import IOKit.pwr_mgt

/// Per-process readings that the `proc_*` calls in `SystemProbe` do not give:
/// other users' processes, GPU time, sleep assertions and energy impact.
final class ProcessProbe {
  /// CPU time (ns) and resident memory (bytes) by PID. `ps` is setuid root, so
  /// this covers the system's own processes too. Takes about 15 ms.
  static func basics() -> [pid_t: (cpu: UInt64, memory: Int)] {
    parsePs(run("/bin/ps", ["-axo", "pid=,time=,rss="], timeout: 1))
  }

  /// Parses lines such as `  544 753:04.24  55552`.
  static func parsePs(_ text: String) -> [pid_t: (cpu: UInt64, memory: Int)] {
    var out: [pid_t: (cpu: UInt64, memory: Int)] = [:]
    for line in text.split(separator: "\n") {
      let f = line.split(separator: " ")
      guard f.count == 3, let pid = pid_t(f[0]), let kilobytes = Int(f[2]) else { continue }
      var seconds = 0.0
      for part in f[1].split(separator: ":") { seconds = seconds * 60 + (Double(part) ?? 0) }
      out[pid] = (UInt64(seconds * 1e9), kilobytes * 1024)
    }
    return out
  }

  // MARK: - GPU

  /// GPU time (ns) used so far, by PID, from the driver's list of clients.
  static func gpuTimes() -> [pid_t: UInt64] {
    var out: [pid_t: UInt64] = [:]
    var accelerators: io_iterator_t = 0
    guard
      IOServiceGetMatchingServices(
        kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &accelerators) == KERN_SUCCESS
    else { return out }
    defer { IOObjectRelease(accelerators) }
    while case let gpu = IOIteratorNext(accelerators), gpu != 0 {
      defer { IOObjectRelease(gpu) }
      var clients: io_iterator_t = 0
      guard IORegistryEntryGetChildIterator(gpu, kIOServicePlane, &clients) == KERN_SUCCESS
      else { continue }
      defer { IOObjectRelease(clients) }
      while case let client = IOIteratorNext(clients), client != 0 {
        defer { IOObjectRelease(client) }
        func property(_ key: String) -> Any? {
          IORegistryEntryCreateCFProperty(client, key as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue()
        }
        // "pid 544, WindowServer"
        guard let creator = property("IOUserClientCreator") as? String,
          let word = creator.dropFirst(4).split(separator: ",").first, let pid = pid_t(word),
          let usage = property("AppUsage") as? [[String: Any]]
        else { continue }
        for u in usage {
          out[pid, default: 0] &+= (u["accumulatedGPUTime"] as? NSNumber)?.uint64Value ?? 0
        }
      }
    }
    return out
  }

  // MARK: - Sleep

  /// Processes that keep the Mac or its display awake.
  static func keepingAwake() -> Set<pid_t> {
    var raw: Unmanaged<CFDictionary>?
    guard IOPMCopyAssertionsByProcess(&raw) == kIOReturnSuccess,
      let all = raw?.takeRetainedValue() as? [NSNumber: [[String: Any]]]
    else { return [] }
    let kinds: Set<String> = [
      "PreventUserIdleSystemSleep", "PreventUserIdleDisplaySleep", "PreventSystemSleep",
      "NoIdleSleepAssertion", "NoDisplaySleepAssertion",
    ]
    var out = Set<pid_t>()
    for (pid, list) in all {
      for a in list where kinds.contains(a["AssertType"] as? String ?? "") {
        // Daemons hold some on behalf of the app that asked.
        let behalf = (a["AssertionOnBehalfOfPID"] as? NSNumber)?.int32Value
        out.insert(behalf ?? pid.int32Value)
      }
    }
    return out
  }

  // MARK: - Kind

  /// Whether Rosetta is running the process.
  static func isTranslated(_ pid: pid_t) -> Bool {
    var info = kinfo_proc()
    var size = MemoryLayout<kinfo_proc>.stride
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
    guard sysctl(&mib, 4, &info, &size, nil, 0) == 0, size > 0 else { return false }
    return info.kp_proc.p_flag & 0x20000 != 0  // P_TRANSLATED
  }

  // MARK: - top

  struct Detail {
    var power = 0.0  // energy impact
    var ports = 0  // Mach ports
    var wakeups = 0.0  // idle wake-ups per second
    var compressed = 0
    var memory = 0
    var threads = 0
  }

  private let queue = DispatchQueue(label: "dev.ikeyu.sumidemae.top", qos: .utility)
  private let lock = NSLock()
  private var latest: [pid_t: Detail] = [:]
  private var running = false
  private var takenAt = Date.distantPast

  /// The newest details. `top` takes over a second and half a second of CPU,
  /// so it runs in the background, at most every 10 seconds, and only while
  /// [wanted].
  func details(wanted: Bool) -> [pid_t: Detail] {
    lock.lock()
    defer { lock.unlock() }
    if wanted && !running && Date().timeIntervalSince(takenAt) >= 10 {
      running = true
      queue.async {
        let text = Self.run(
          "/usr/bin/top",
          ["-l", "2", "-s", "1", "-stats", "pid,power,ports,idlew,cmprs,mem,th"], timeout: 8)
        let parsed = Self.parseTop(text)
        self.lock.lock()
        if !parsed.isEmpty { self.latest = parsed }
        self.takenAt = Date()
        self.running = false
        self.lock.unlock()
      }
    }
    return latest
  }

  /// Parses two tables taken one second apart. Idle wake-ups are counted
  /// between them; the rest comes from the second (power is 0 in the first).
  static func parseTop(_ text: String) -> [pid_t: Detail] {
    var out: [pid_t: Detail] = [:]
    var before: [pid_t: Double] = [:]
    var table = 0
    for line in text.split(separator: "\n") {
      let f = line.split(separator: " ", omittingEmptySubsequences: true)
      if f.first == "PID" { table += 1; continue }
      guard table > 0, f.count == 7, let pid = pid_t(f[0]) else { continue }
      let wakeups = number(f[3])
      if table == 1 { before[pid] = wakeups; continue }
      out[pid] = Detail(
        power: number(f[1]), ports: Int(number(f[2])),
        wakeups: max(0, wakeups - (before[pid] ?? wakeups)),
        compressed: Int(number(f[4])), memory: Int(number(f[5])),
        // "14/2": all threads, then the running ones.
        threads: Int(number(f[6].split(separator: "/").first ?? "0")))
    }
    return out
  }

  /// `12`, `119087738+`, `6648M-`, `0B`.
  private static func number(_ text: Substring) -> Double {
    var t = text
    while let last = t.last, last == "+" || last == "-" { t.removeLast() }
    let units: [Character: Double] = ["B": 1, "K": 1024, "M": 1_048_576, "G": 1_073_741_824]
    if let last = t.last, let unit = units[last] { return (Double(t.dropLast()) ?? 0) * unit }
    return Double(t) ?? 0
  }

  // MARK: - Commands

  /// Runs a command and returns what it printed, stopping it after [timeout].
  static func run(_ path: String, _ arguments: [String], timeout: TimeInterval) -> String {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: path)
    task.arguments = arguments
    let pipe = Pipe()
    task.standardOutput = pipe
    task.standardError = FileHandle.nullDevice
    task.standardInput = FileHandle.nullDevice
    var environment = ProcessInfo.processInfo.environment
    environment["LC_ALL"] = "C"
    task.environment = environment
    do { try task.run() } catch { return "" }
    let guardian = DispatchWorkItem { task.terminate() }
    DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: guardian)
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    task.waitUntilExit()
    guardian.cancel()
    return String(decoding: data, as: UTF8.self)
  }
}
