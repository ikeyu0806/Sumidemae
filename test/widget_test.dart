import 'package:flutter_test/flutter_test.dart';
import 'package:sumidemae/format.dart';
import 'package:sumidemae/probe/guest_query.dart';
import 'package:sumidemae/probe/models.dart';
import 'package:sumidemae/widgets/hearth.dart';

Guest g(
  int pid,
  String name, {
  double cpu = 0,
  int mem = 0,
  int uid = 501,
  int started = 0,
}) => Guest.fromMap({
  'pid': pid,
  'ppid': 1,
  'uid': uid,
  'user': uid == 0 ? 'root' : 'me',
  'name': name,
  'path': '/bin/$name',
  'cpu': cpu,
  'memory': mem,
  'threads': 1,
  'started': started,
});

void main() {
  test('formatBytes', () {
    expect(formatBytes(0), '—');
    expect(formatBytes(512), '512 B');
    expect(formatBytes(1536), '1.5 KB');
    expect(formatBytes(300 * 1024 * 1024), '300 MB');
    expect(formatBytes(17179869184), '16.0 GB');
  });

  test('formatSince', () {
    final now = DateTime(2026, 1, 2, 12);
    expect(formatSince(null, now), '—');
    expect(formatSince(now.subtract(const Duration(seconds: 5)), now), '5秒');
    expect(formatSince(now.subtract(const Duration(minutes: 12)), now), '12分');
    expect(formatSince(now.subtract(const Duration(hours: 5)), now), '5時間');
    expect(formatSince(now.subtract(const Duration(days: 3)), now), '3日');
  });

  test('Snapshot.fromMap tolerates missing fields and maps pressure/heat', () {
    final s = Snapshot.fromMap({
      'cores': [0.5, 1.5, -1],
      'memory': {
        'total': 100,
        'app': 30,
        'wired': 10,
        'compressed': 10,
        'pressure': 2,
      },
      'thermal': 2,
      'processes': [
        {'pid': 1, 'name': 'launchd'},
      ],
      'myUid': 501,
    });
    expect(s.cores, [0.5, 1.0, 0.0]);
    expect(s.averageLoad, closeTo(0.5, 1e-9));
    expect(s.memory.used, 50);
    expect(s.memory.usedFraction, 0.5);
    expect(s.memory.pressure, Pressure.warn);
    expect(s.heat, Heat.serious);
    expect(s.guests.single.name, 'launchd');
    expect(Snapshot.fromMap({}).myUid, -1);
  });

  test('GuestQuery sorts, filters and toggles', () {
    final guests = [
      g(10, 'node', cpu: 50, mem: 300),
      g(11, 'Finder', cpu: 2, mem: 900),
      g(12, 'kernel_task', cpu: 80, uid: 0),
    ];
    var q = const GuestQuery();
    expect(q.apply(guests, myUid: 501).map((e) => e.pid), [12, 10, 11]);

    q = q.toggle(GuestSort.memory);
    expect(q.descending, isTrue);
    expect(q.apply(guests, myUid: 501).first.pid, 11);

    q = q.toggle(GuestSort.name);
    expect(q.descending, isFalse);
    expect(q.apply(guests, myUid: 501).map((e) => e.name), [
      'Finder',
      'kernel_task',
      'node',
    ]);

    expect(q.copyWith(onlyMine: true).apply(guests, myUid: 501).length, 2);
    expect(q.copyWith(text: 'NO').apply(guests, myUid: 501).single.pid, 10);
    expect(q.copyWith(text: '12').apply(guests, myUid: 501).single.pid, 12);
  });

  test('ListeningPort knows when it is open to the network', () {
    ListeningPort port(String a) => ListeningPort.fromMap({
      'port': 3000,
      'address': a,
      'pid': 1,
      'command': 'node',
    });
    expect(port('*').isOpenToNetwork, isTrue);
    expect(port('127.0.0.1').isOpenToNetwork, isFalse);
    expect(port('[::1]').isOpenToNetwork, isFalse);
  });

  test('Hearth grid holds every core and leans wide', () {
    for (final n in [1, 4, 8, 10, 12, 16, 24]) {
      final (cols, rows) = HearthPainter.grid(n, 2.0);
      expect(cols * rows, greaterThanOrEqualTo(n), reason: '$n cores');
      expect(cols, greaterThanOrEqualTo(rows), reason: '$n cores');
    }
  });
}
