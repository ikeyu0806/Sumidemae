import CoreWLAN
import Darwin
import Foundation
import IOKit
import SystemConfiguration

/// Turns a counter that only grows into a per-second rate.
struct RateMeter {
  private var last: UInt64?

  /// nil until there are two readings. A counter that went backwards (an
  /// interface or a disk was removed) reads as 0.
  mutating func rate(_ now: UInt64, seconds: Double) -> Double? {
    defer { last = now }
    guard let last = last, seconds > 0 else { return nil }
    return now >= last ? Double(now - last) / seconds : 0
  }
}

/// Readings about the machine as a whole: network, disks, volumes, GPU,
/// battery, load. Not thread-safe; `SystemProbe` calls it on its own queue.
final class MachineProbe {
  private var rx = RateMeter(), tx = RateMeter()
  private var rxPackets = RateMeter(), txPackets = RateMeter()
  private var readBytes = RateMeter(), writeBytes = RateMeter()
  private var readOps = RateMeter(), writeOps = RateMeter()

  // Readings that change slowly or are dearer to take, kept for a while.
  private var slow: [String: Any] = [:]
  private var slowAt = Date.distantPast
  private let slowInterval: TimeInterval = 10

  func sample(seconds: Double) -> [String: Any] {
    if Date().timeIntervalSince(slowAt) >= slowInterval {
      slow = ["volumes": volumes(), "link": link(), "battery": battery()]
      slowAt = Date()
    }
    var out = slow
    out["network"] = network(seconds: seconds)
    out["disk"] = disk(seconds: seconds)
    out["gpu"] = gpu()
    out["host"] = host()
    return out
  }

  // MARK: - Network

  private func network(seconds: Double) -> [String: Any] {
    var received: UInt64 = 0, sent: UInt64 = 0
    var packetsIn: UInt64 = 0, packetsOut: UInt64 = 0
    guard let list = if_nameindex() else { return [:] }
    defer { if_freenameindex(list) }
    var item = list
    while let cName = item.pointee.if_name {
      let index = item.pointee.if_index
      item += 1
      // Real interfaces only: VPN tunnels and bridges would count the same
      // bytes twice, and lo0 never leaves this Mac.
      let name = String(cString: cName)
      guard name.hasPrefix("en") || name.hasPrefix("pdp_ip") else { continue }
      // Not getifaddrs or NET_RT_IFLIST2: those are cut to 32 bits and
      // rounded for ordinary apps.
      var mib: [Int32] = [
        CTL_NET, PF_LINK, NETLINK_GENERIC, IFMIB_IFDATA, Int32(index), IFDATA_GENERAL,
      ]
      var data = ifmibdata()
      var size = MemoryLayout<ifmibdata>.size
      guard sysctl(&mib, 6, &data, &size, nil, 0) == 0 else { continue }
      received &+= data.ifmd_data.ifi_ibytes
      sent &+= data.ifmd_data.ifi_obytes
      packetsIn &+= data.ifmd_data.ifi_ipackets
      packetsOut &+= data.ifmd_data.ifi_opackets
    }
    var out: [String: Any] = ["rxTotal": Int(clamping: received), "txTotal": Int(clamping: sent)]
    if let r = rx.rate(received, seconds: seconds) { out["rx"] = r }
    if let r = tx.rate(sent, seconds: seconds) { out["tx"] = r }
    if let r = rxPackets.rate(packetsIn, seconds: seconds) { out["rxPackets"] = r }
    if let r = txPackets.rate(packetsOut, seconds: seconds) { out["txPackets"] = r }
    return out
  }

  /// The interface that carries the default route; empty when offline.
  private func link() -> [String: Any] {
    guard
      let global = SCDynamicStoreCopyValue(nil, "State:/Network/Global/IPv4" as CFString)
        as? [String: Any],
      let bsd = global["PrimaryInterface"] as? String
    else { return [:] }
    var out: [String: Any] = ["interface": bsd, "name": bsd.hasPrefix("utun") ? "VPN" : bsd]
    for case let item as SCNetworkInterface in SCNetworkInterfaceCopyAll() as NSArray
    where SCNetworkInterfaceGetBSDName(item) as String? == bsd {
      if let name = SCNetworkInterfaceGetLocalizedDisplayName(item) as String? {
        out["name"] = name
      }
    }
    if let ipv4 = SCDynamicStoreCopyValue(nil, "State:/Network/Interface/\(bsd)/IPv4" as CFString)
      as? [String: Any], let address = (ipv4["Addresses"] as? [String])?.first
    {
      out["address"] = address
    }
    if let wifi = CWWiFiClient.shared().interface(), wifi.interfaceName == bsd {
      let rssi = wifi.rssiValue()
      if rssi < 0 { out["rssi"] = rssi }
      let mbps = wifi.transmitRate()
      if mbps > 0 { out["mbps"] = mbps }
    }
    return out
  }

  // MARK: - Disks

  /// Calls [body] with every matching IOKit service.
  private func eachService(_ className: String, _ body: (io_registry_entry_t) -> Void) {
    var iterator: io_iterator_t = 0
    guard
      IOServiceGetMatchingServices(
        kIOMainPortDefault, IOServiceMatching(className), &iterator) == KERN_SUCCESS
    else { return }
    defer { IOObjectRelease(iterator) }
    while case let service = IOIteratorNext(iterator), service != 0 {
      body(service)
      IOObjectRelease(service)
    }
  }

  private func property(_ entry: io_registry_entry_t, _ key: String) -> Any? {
    IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?
      .takeRetainedValue()
  }

  private func disk(seconds: Double) -> [String: Any] {
    var bytesIn: UInt64 = 0, bytesOut: UInt64 = 0, opsIn: UInt64 = 0, opsOut: UInt64 = 0
    eachService("IOBlockStorageDriver") { entry in
      // Disk images sit on a real disk, so they would be counted twice.
      let parents = IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents)
      let wiring =
        IORegistryEntrySearchCFProperty(
          entry, kIOServicePlane, "Protocol Characteristics" as CFString, kCFAllocatorDefault,
          parents) as? [String: Any]
      if wiring?["Physical Interconnect"] as? String == "Virtual Interface" { return }
      guard let stats = property(entry, "Statistics") as? [String: Any] else { return }
      func read(_ key: String) -> UInt64 { (stats[key] as? NSNumber)?.uint64Value ?? 0 }
      bytesIn &+= read("Bytes (Read)")
      bytesOut &+= read("Bytes (Write)")
      opsIn &+= read("Operations (Read)")
      opsOut &+= read("Operations (Write)")
    }
    var out: [String: Any] = [
      "readTotal": Int(clamping: bytesIn), "writeTotal": Int(clamping: bytesOut),
    ]
    if let r = readBytes.rate(bytesIn, seconds: seconds) { out["read"] = r }
    if let r = writeBytes.rate(bytesOut, seconds: seconds) { out["write"] = r }
    if let r = readOps.rate(opsIn, seconds: seconds) { out["readOps"] = r }
    if let r = writeOps.rate(opsOut, seconds: seconds) { out["writeOps"] = r }
    return out
  }

  private func volumes() -> [[String: Any]] {
    let keys: Set<URLResourceKey> = [
      .volumeLocalizedNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityKey,
      .volumeAvailableCapacityForImportantUsageKey, .volumeIsReadOnlyKey, .volumeIsLocalKey,
    ]
    // Network volumes are left out: a dead server would block the probe.
    let urls =
      FileManager.default.mountedVolumeURLs(
        includingResourceValuesForKeys: [.volumeIsLocalKey], options: [.skipHiddenVolumes]) ?? []
    return urls.compactMap { url in
      let local = (try? url.resourceValues(forKeys: [.volumeIsLocalKey]))?.volumeIsLocal
      guard local == true, let v = try? url.resourceValues(forKeys: keys),
        let total = v.volumeTotalCapacity, total > 0
      else { return nil }
      // "/" is a sealed, read-only snapshot; other read-only ones are images.
      if url.path != "/" && v.volumeIsReadOnly == true { return nil }
      // Like Finder: space that macOS can purge counts as free.
      let important = Int(clamping: v.volumeAvailableCapacityForImportantUsage ?? 0)
      let free = max(important, v.volumeAvailableCapacity ?? 0)
      return [
        "name": v.volumeLocalizedName ?? url.lastPathComponent, "path": url.path,
        "total": total, "free": free,
      ]
    }
  }

  // MARK: - GPU, battery, host

  private func gpu() -> [String: Any] {
    var out: [String: Any] = [:]
    eachService("IOAccelerator") { entry in
      guard let stats = property(entry, "PerformanceStatistics") as? [String: Any],
        let load = stats["Device Utilization %"] as? NSNumber
      else { return }
      // With more than one GPU, the busiest.
      if load.doubleValue / 100 >= out["load"] as? Double ?? 0 {
        out["load"] = load.doubleValue / 100
        out["memory"] = (stats["In use system memory"] as? NSNumber)?.intValue ?? 0
      }
    }
    return out
  }

  /// Empty on a Mac without a battery.
  private func battery() -> [String: Any] {
    var out: [String: Any] = [:]
    eachService("AppleSmartBattery") { entry in
      func int(_ key: String) -> Int? { (property(entry, key) as? NSNumber)?.intValue }
      guard let now = int("CurrentCapacity"), let full = int("MaxCapacity"), full > 0 else { return }
      out["charge"] = Double(now) / Double(full)
      out["charging"] = int("IsCharging") == 1
      out["plugged"] = int("ExternalConnected") == 1
      // 65535 means "still working it out".
      if let minutes = int("TimeRemaining"), minutes > 0, minutes < 65535 {
        out["minutes"] = minutes
      }
      if let cycles = int("CycleCount") { out["cycles"] = cycles }
      if let design = int("DesignCapacity"), design > 0,
        let capacity = int("NominalChargeCapacity") ?? int("AppleRawMaxCapacity")
      {
        out["health"] = min(1, Double(capacity) / Double(design))
      }
      if let t = int("Temperature"), t > 0 { out["celsius"] = Double(t) / 100 }
      if let power = property(entry, "PowerTelemetryData") as? [String: Any],
        let load = power["SystemLoad"] as? NSNumber, load.intValue > 0
      {
        out["watts"] = load.doubleValue / 1000
      }
    }
    return out
  }

  private func host() -> [String: Any] {
    var out: [String: Any] = ["model": Self.chip]
    let v = ProcessInfo.processInfo.operatingSystemVersion
    out["os"] = "macOS \(v.majorVersion).\(v.minorVersion)" + (v.patchVersion > 0 ? ".\(v.patchVersion)" : "")
    var loads = [Double](repeating: 0, count: 3)
    if getloadavg(&loads, 3) == 3 { out["loadAverage"] = loads }
    var boot = timeval()
    var size = MemoryLayout<timeval>.size
    if sysctlbyname("kern.boottime", &boot, &size, nil, 0) == 0 { out["booted"] = Int(boot.tv_sec) }
    return out
  }

  private static let chip: String = {
    var size = 0
    let key = "machdep.cpu.brand_string"
    guard sysctlbyname(key, nil, &size, nil, 0) == 0, size > 0 else { return "" }
    var text = [CChar](repeating: 0, count: size)
    guard sysctlbyname(key, &text, &size, nil, 0) == 0 else { return "" }
    return String(cString: text)
  }()

  // MARK: - Network per process

  struct Traffic {
    var rx: UInt64 = 0, tx: UInt64 = 0, rxPackets: UInt64 = 0, txPackets: UInt64 = 0
  }

  /// What each process's open connections have moved, from `nettop`; there is
  /// no public API for it. Includes traffic inside this Mac (localhost).
  /// It normally takes about 10 ms.
  static func processTraffic() -> [pid_t: Traffic] {
    parseNettop(
      ProcessProbe.run(
        "/usr/bin/nettop",
        ["-P", "-L", "1", "-n", "-x", "-J", "bytes_in,bytes_out,packets_in,packets_out"],
        timeout: 1))
  }

  /// Parses lines such as `Code Helper.1024,12,1740,9,2498,`: packets and
  /// bytes received, then sent.
  static func parseNettop(_ text: String) -> [pid_t: Traffic] {
    var out: [pid_t: Traffic] = [:]
    for line in text.split(separator: "\n") {
      // From the right, since a process name may hold commas.
      var fields = line.split(separator: ",", omittingEmptySubsequences: false)
      if fields.last?.isEmpty == true { fields.removeLast() }
      guard fields.count >= 5 else { continue }
      let n = fields.suffix(4).compactMap { UInt64($0) }
      guard n.count == 4,
        let pid = fields[fields.count - 5].split(separator: ".").last.flatMap({ pid_t($0) })
      else { continue }
      var t = out[pid] ?? Traffic()
      t.rxPackets += n[0]
      t.rx += n[1]
      t.txPackets += n[2]
      t.tx += n[3]
      out[pid] = t
    }
    return out
  }
}
