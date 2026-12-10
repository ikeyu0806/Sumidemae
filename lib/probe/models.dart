/// What the Swift probe reports, parsed from the MethodChannel maps.
library;

/// One process: a guest (客) sitting in the room.
class Guest {
  const Guest({
    required this.pid,
    required this.ppid,
    required this.uid,
    required this.user,
    required this.name,
    required this.path,
    required this.cpu,
    required this.memory,
    required this.threads,
    required this.started,
    this.read,
    this.write,
    this.readTotal,
    this.writeTotal,
    this.rx,
    this.tx,
    this.rxTotal,
    this.txTotal,
    this.rxPackets,
    this.txPackets,
    this.cpuTime,
    this.gpu,
    this.gpuTime,
    this.power,
    this.machPorts,
    this.wakeups,
    this.compressed,
    this.keepsAwake = false,
    this.translated = false,
  });

  final int pid;
  final int ppid;
  final int uid;
  final String user;
  final String name;
  final String path;

  /// Percent of one core since the previous sample (can exceed 100).
  final double cpu;

  /// Physical footprint in bytes (0 when it cannot be read).
  final int memory;
  final int threads;
  final DateTime? started;

  // Everything below is null when it cannot be read.

  /// Disk: bytes per second, and since the process started.
  final double? read;
  final double? write;
  final int? readTotal;
  final int? writeTotal;

  /// Network: bytes per second, and over the connections open now.
  final double? rx;
  final double? tx;
  final int? rxTotal;
  final int? txTotal;
  final int? rxPackets;
  final int? txPackets;

  /// Seconds of CPU and GPU used so far, and the GPU's percent right now.
  final double? cpuTime;
  final double? gpu;
  final double? gpuTime;

  /// Energy impact, as `top` counts it.
  final double? power;
  final int? machPorts;

  /// Times per second it woke an idle CPU.
  final double? wakeups;
  final int? compressed;

  /// Keeps the Mac or its display from sleeping.
  final bool keepsAwake;

  /// An Intel program run by Rosetta.
  final bool translated;

  double? get disk => _sum(read, write);
  double? get net => _sum(rx, tx);

  factory Guest.fromMap(Map<Object?, Object?> m) {
    final startedSec = _int(m['started']);
    return Guest(
      pid: _int(m['pid']),
      ppid: _int(m['ppid']),
      uid: _int(m['uid']),
      user: m['user'] as String? ?? '',
      name: m['name'] as String? ?? '',
      path: m['path'] as String? ?? '',
      cpu: _double(m['cpu']),
      memory: _int(m['memory']),
      threads: _int(m['threads']),
      started: startedSec > 0
          ? DateTime.fromMillisecondsSinceEpoch(startedSec * 1000)
          : null,
      read: _doubleOrNull(m['read']),
      write: _doubleOrNull(m['write']),
      rx: _doubleOrNull(m['rx']),
      tx: _doubleOrNull(m['tx']),
      cpuTime: _doubleOrNull(m['cpuTime']),
      gpu: _doubleOrNull(m['gpu']),
      gpuTime: _doubleOrNull(m['gpuTime']),
      power: _doubleOrNull(m['power']),
      wakeups: _doubleOrNull(m['wakeups']),
      readTotal: _intOrNull(m['readTotal']),
      writeTotal: _intOrNull(m['writeTotal']),
      rxTotal: _intOrNull(m['rxTotal']),
      txTotal: _intOrNull(m['txTotal']),
      rxPackets: _intOrNull(m['rxPackets']),
      txPackets: _intOrNull(m['txPackets']),
      machPorts: _intOrNull(m['machPorts']),
      compressed: _intOrNull(m['compressed']),
      keepsAwake: m['awake'] == true,
      translated: m['translated'] == true,
    );
  }
}

/// Memory pressure, as `kern.memorystatus_vm_pressure_level` reports it.
enum Pressure { normal, warn, critical }

class MemoryInfo {
  const MemoryInfo({
    required this.total,
    required this.app,
    required this.wired,
    required this.compressed,
    required this.cached,
    required this.swapUsed,
    required this.pressure,
    this.swapInRate = 0,
    this.swapOutRate = 0,
  });

  final int total;
  final int app;
  final int wired;
  final int compressed;
  final int cached;
  final int swapUsed;
  final Pressure pressure;

  /// Bytes per second moved from and to the swap file.
  final double swapInRate;
  final double swapOutRate;

  /// Like Activity Monitor's "Memory Used".
  int get used => app + wired + compressed;

  double get usedFraction => total <= 0 ? 0 : (used / total).clamp(0.0, 1.0);

  static const empty = MemoryInfo(
    total: 0,
    app: 0,
    wired: 0,
    compressed: 0,
    cached: 0,
    swapUsed: 0,
    pressure: Pressure.normal,
  );

  factory MemoryInfo.fromMap(Map<Object?, Object?> m) => MemoryInfo(
    total: _int(m['total']),
    app: _int(m['app']),
    wired: _int(m['wired']),
    compressed: _int(m['compressed']),
    cached: _int(m['cached']),
    swapUsed: _int(m['swapUsed']),
    pressure: switch (_int(m['pressure'])) {
      4 => Pressure.critical,
      2 => Pressure.warn,
      _ => Pressure.normal,
    },
    swapInRate: _double(m['swapInRate']),
    swapOutRate: _double(m['swapOutRate']),
  );
}

/// `ProcessInfo.thermalState`.
enum Heat { nominal, fair, serious, critical }

class Snapshot {
  const Snapshot({
    required this.cores,
    required this.memory,
    required this.heat,
    required this.guests,
    required this.myUid,
    this.cpuUser = 0,
    this.cpuSystem = 0,
    this.machine = Machine.empty,
  });

  /// Load of each core, 0–1.
  final List<double> cores;
  final MemoryInfo memory;
  final Heat heat;
  final List<Guest> guests;
  final int myUid;

  /// Share of all cores spent in apps and in the kernel, 0–1.
  final double cpuUser;
  final double cpuSystem;
  final Machine machine;

  int get threads => guests.fold(0, (sum, g) => sum + g.threads);

  double get averageLoad =>
      cores.isEmpty ? 0 : cores.reduce((a, b) => a + b) / cores.length;

  static const empty = Snapshot(
    cores: [],
    memory: MemoryInfo.empty,
    heat: Heat.nominal,
    guests: [],
    myUid: -1,
  );

  factory Snapshot.fromMap(Map<Object?, Object?> m) {
    final heat = _int(m['thermal']).clamp(0, Heat.values.length - 1);
    return Snapshot(
      cores: [
        for (final c in (m['cores'] as List<Object?>? ?? const []))
          _double(c).clamp(0.0, 1.0),
      ],
      memory: MemoryInfo.fromMap(
        m['memory'] as Map<Object?, Object?>? ?? const {},
      ),
      heat: Heat.values[heat],
      guests: [
        for (final g in (m['processes'] as List<Object?>? ?? const []))
          Guest.fromMap(g as Map<Object?, Object?>),
      ],
      myUid: _int(m['myUid'], fallback: -1),
      cpuUser: _double(m['cpuUser']).clamp(0.0, 1.0),
      cpuSystem: _double(m['cpuSystem']).clamp(0.0, 1.0),
      machine: Machine.fromMap(_map(m['machine'])),
    );
  }
}

/// Everything about the machine beyond CPU, memory and heat. Rates are bytes
/// (or operations) per second, and null until two samples have been taken.
class Machine {
  const Machine({
    this.rx,
    this.tx,
    this.rxPackets,
    this.txPackets,
    this.rxTotal = 0,
    this.txTotal = 0,
    this.link,
    this.read,
    this.write,
    this.readOps,
    this.writeOps,
    this.readTotal = 0,
    this.writeTotal = 0,
    this.volumes = const [],
    this.gpuLoad,
    this.gpuMemory = 0,
    this.battery,
    this.loadAverage = const [],
    this.booted,
    this.chip = '',
    this.os = '',
  });

  /// Network, over the real interfaces.
  final double? rx;
  final double? tx;
  final double? rxPackets;
  final double? txPackets;
  final int rxTotal;
  final int txTotal;

  /// null when offline.
  final NetworkLink? link;

  /// Disk.
  final double? read;
  final double? write;
  final double? readOps;
  final double? writeOps;
  final int readTotal;
  final int writeTotal;
  final List<Volume> volumes;

  /// 0–1.
  final double? gpuLoad;
  final int gpuMemory;

  /// null on a Mac without one.
  final Battery? battery;

  /// Over 1, 5 and 15 minutes.
  final List<double> loadAverage;
  final DateTime? booted;
  final String chip;
  final String os;

  static const empty = Machine();

  factory Machine.fromMap(Map<Object?, Object?> m) {
    final net = _map(m['network']);
    final disk = _map(m['disk']);
    final gpu = _map(m['gpu']);
    final host = _map(m['host']);
    final link = _map(m['link']);
    final battery = _map(m['battery']);
    final booted = _int(host['booted']);
    return Machine(
      rx: _doubleOrNull(net['rx']),
      tx: _doubleOrNull(net['tx']),
      rxPackets: _doubleOrNull(net['rxPackets']),
      txPackets: _doubleOrNull(net['txPackets']),
      rxTotal: _int(net['rxTotal']),
      txTotal: _int(net['txTotal']),
      link: link.isEmpty ? null : NetworkLink.fromMap(link),
      read: _doubleOrNull(disk['read']),
      write: _doubleOrNull(disk['write']),
      readOps: _doubleOrNull(disk['readOps']),
      writeOps: _doubleOrNull(disk['writeOps']),
      readTotal: _int(disk['readTotal']),
      writeTotal: _int(disk['writeTotal']),
      volumes: [
        for (final v in (m['volumes'] as List<Object?>? ?? const []))
          Volume.fromMap(_map(v)),
      ],
      gpuLoad: _doubleOrNull(gpu['load'])?.clamp(0.0, 1.0),
      gpuMemory: _int(gpu['memory']),
      battery: battery.isEmpty ? null : Battery.fromMap(battery),
      loadAverage: [
        for (final v in (host['loadAverage'] as List<Object?>? ?? const []))
          _double(v),
      ],
      booted: booted > 0
          ? DateTime.fromMillisecondsSinceEpoch(booted * 1000)
          : null,
      chip: host['model'] as String? ?? '',
      os: host['os'] as String? ?? '',
    );
  }
}

/// The interface that carries the default route.
class NetworkLink {
  const NetworkLink({
    required this.name,
    required this.interface,
    required this.address,
    required this.rssi,
    required this.mbps,
  });

  final String name;
  final String interface;
  final String address;

  /// Wi-Fi only: signal strength in dBm, and link speed.
  final int? rssi;
  final double? mbps;

  factory NetworkLink.fromMap(Map<Object?, Object?> m) => NetworkLink(
    name: m['name'] as String? ?? '',
    interface: m['interface'] as String? ?? '',
    address: m['address'] as String? ?? '',
    rssi: m['rssi'] as int?,
    mbps: _doubleOrNull(m['mbps']),
  );
}

class Volume {
  const Volume({
    required this.name,
    required this.path,
    required this.total,
    required this.free,
  });

  final String name;
  final String path;
  final int total;
  final int free;

  int get used => (total - free).clamp(0, total);
  double get usedFraction => total <= 0 ? 0 : used / total;

  /// macOS itself slows down and updates fail well before 0.
  bool get isNearlyFull => total > 0 && free / total < 0.10;
  bool get isFull => total > 0 && free / total < 0.05;

  factory Volume.fromMap(Map<Object?, Object?> m) => Volume(
    name: m['name'] as String? ?? '',
    path: m['path'] as String? ?? '',
    total: _int(m['total']),
    free: _int(m['free']),
  );
}

class Battery {
  const Battery({
    required this.charge,
    required this.charging,
    required this.plugged,
    required this.minutes,
    required this.cycles,
    required this.health,
    required this.celsius,
    required this.watts,
  });

  /// 0–1.
  final double charge;
  final bool charging;
  final bool plugged;

  /// Until full while charging, otherwise until empty.
  final int? minutes;
  final int? cycles;

  /// Today's capacity against the design, 0–1.
  final double? health;
  final double? celsius;

  /// What the whole Mac is drawing.
  final double? watts;

  factory Battery.fromMap(Map<Object?, Object?> m) => Battery(
    charge: _double(m['charge']).clamp(0.0, 1.0),
    charging: m['charging'] == true,
    plugged: m['plugged'] == true,
    minutes: m['minutes'] as int?,
    cycles: m['cycles'] as int?,
    health: _doubleOrNull(m['health']),
    celsius: _doubleOrNull(m['celsius']),
    watts: _doubleOrNull(m['watts']),
  );
}

/// One TCP port in LISTEN: a doorway (戸口) and the guest keeping it.
class ListeningPort {
  const ListeningPort({
    required this.port,
    required this.address,
    required this.pid,
    required this.command,
    required this.user,
  });

  final int port;
  final String address;
  final int pid;
  final String command;
  final String user;

  /// `*` and `0.0.0.0` / `[::]` are reachable from other machines.
  bool get isOpenToNetwork =>
      address == '*' || address == '0.0.0.0' || address == '[::]';

  factory ListeningPort.fromMap(Map<Object?, Object?> m) => ListeningPort(
    port: _int(m['port']),
    address: m['address'] as String? ?? '',
    pid: _int(m['pid']),
    command: m['command'] as String? ?? '',
    user: m['user'] as String? ?? '',
  );
}

int _int(Object? v, {int fallback = 0}) => switch (v) {
  int i => i,
  double d => d.round(),
  _ => fallback,
};

double _double(Object? v) => switch (v) {
  double d => d.isFinite ? d : 0,
  int i => i.toDouble(),
  _ => 0,
};

double? _sum(double? a, double? b) =>
    a == null && b == null ? null : (a ?? 0) + (b ?? 0);

int? _intOrNull(Object? v) => v == null ? null : _int(v);

double? _doubleOrNull(Object? v) => v is num ? _double(v) : null;

Map<Object?, Object?> _map(Object? v) =>
    v is Map<Object?, Object?> ? v : const {};
