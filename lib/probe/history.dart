import 'models.dart';

/// One sample kept for the charts.
class HistoryPoint {
  const HistoryPoint({
    required this.at,
    required this.cpu,
    required this.gpu,
    required this.memory,
    required this.compressed,
    required this.rx,
    required this.tx,
    required this.read,
    required this.write,
  });

  final DateTime at;

  /// 0–1.
  final double cpu;
  final double gpu;

  /// Bytes.
  final double memory;
  final double compressed;

  /// Bytes per second.
  final double rx;
  final double tx;
  final double read;
  final double write;
}

/// The last few minutes of readings. At one sample every 2 seconds, the
/// default [capacity] holds 5 minutes.
class History {
  History({this.capacity = 150});

  final int capacity;
  final List<HistoryPoint> points = [];

  void add(Snapshot s, DateTime at) {
    final m = s.machine;
    // The first sample has nothing to compare with, so it has no rates.
    if (m.rx == null && m.read == null) return;
    points.add(
      HistoryPoint(
        at: at,
        cpu: s.averageLoad,
        gpu: m.gpuLoad ?? 0,
        memory: s.memory.used.toDouble(),
        compressed: s.memory.compressed.toDouble(),
        rx: m.rx ?? 0,
        tx: m.tx ?? 0,
        read: m.read ?? 0,
        write: m.write ?? 0,
      ),
    );
    if (points.length > capacity) points.removeAt(0);
  }
}
