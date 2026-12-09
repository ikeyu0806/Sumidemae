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
  });

  final int total;
  final int app;
  final int wired;
  final int compressed;
  final int cached;
  final int swapUsed;
  final Pressure pressure;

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
  });

  /// Load of each core, 0–1.
  final List<double> cores;
  final MemoryInfo memory;
  final Heat heat;
  final List<Guest> guests;
  final int myUid;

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
    );
  }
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
