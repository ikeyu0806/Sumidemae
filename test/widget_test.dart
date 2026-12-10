import 'package:flutter_test/flutter_test.dart';
import 'package:sumidemae/format.dart';
import 'package:sumidemae/probe/guest_query.dart';
import 'package:sumidemae/probe/history.dart';
import 'package:sumidemae/probe/models.dart';
import 'package:sumidemae/widgets/hearth.dart';

Guest g(
  int pid,
  String name, {
  double cpu = 0,
  int mem = 0,
  int uid = 501,
  int started = 0,
  double? disk,
  double? net,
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
  'read': disk,
  'rx': net,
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

  test('GuestQuery puts unreadable disk and network rates last', () {
    final guests = [
      g(1, 'root-owned'),
      g(2, 'idle', disk: 0, net: 0),
      g(3, 'busy', disk: 5000, net: 10),
    ];
    for (final sort in [GuestSort.disk, GuestSort.net]) {
      final q = const GuestQuery().toggle(sort);
      expect(q.apply(guests, myUid: 501).map((e) => e.pid), [3, 2, 1]);
    }
  });

  test('GuestQuery sorts by energy impact and by what keeps the Mac awake', () {
    final guests = [
      g(1, 'a'),
      Guest.fromMap({'pid': 2, 'name': 'b', 'power': 3.5, 'awake': true}),
      Guest.fromMap({'pid': 3, 'name': 'c', 'power': 9}),
    ];
    List<int> by(GuestSort s) => [
      for (final e in const GuestQuery().toggle(s).apply(guests, myUid: 501))
        e.pid,
    ];
    expect(by(GuestSort.power), [3, 2, 1]);
    expect(by(GuestSort.awake).first, 2);
    expect(guests[2].disk, isNull);
  });

  test('formatCpuTime', () {
    expect(formatCpuTime(7.315), '0:07.31');
    expect(formatCpuTime(43540), '12:05:40');
  });

  test('formatRate and formatMinutes', () {
    expect(formatRate(null), '—');
    expect(formatRate(0.2), '0 B/s');
    expect(formatRate(1536), '1.5 KB/s');
    expect(formatMinutes(48), '48分');
    expect(formatMinutes(120), '2時間');
    expect(formatMinutes(125), '2時間5分');
  });

  test('Machine.fromMap reads what is there and leaves the rest unknown', () {
    final m = Machine.fromMap({
      'network': {'rx': 1000.0, 'tx': 20, 'rxTotal': 5},
      'disk': <Object?, Object?>{},
      'link': {'name': 'Wi-Fi', 'interface': 'en0', 'rssi': -52},
      'gpu': {'load': 1.4},
      'battery': <Object?, Object?>{},
      'volumes': [
        {'name': 'Macintosh HD', 'path': '/', 'total': 100, 'free': 8},
        {'name': 'USB', 'path': '/Volumes/USB', 'total': 100, 'free': 50},
      ],
      'host': {
        'loadAverage': [1.5, 2.0, 3.0],
        'booted': 1000,
      },
    });
    expect(m.rx, 1000);
    expect(m.tx, 20);
    expect(m.read, isNull);
    expect(m.link!.rssi, -52);
    expect(m.gpuLoad, 1);
    expect(m.battery, isNull);
    expect(m.volumes.first.isNearlyFull, isTrue);
    expect(m.volumes.first.isFull, isFalse);
    expect(m.volumes.last.isNearlyFull, isFalse);
    expect(m.loadAverage, [1.5, 2.0, 3.0]);
    expect(Machine.fromMap({}).link, isNull);
  });

  test('History skips samples without rates and forgets old ones', () {
    final h = History(capacity: 3);
    h.add(Snapshot.fromMap({}), DateTime(2026));
    expect(h.points, isEmpty);
    for (var i = 0; i < 5; i++) {
      h.add(
        Snapshot.fromMap({
          'machine': {
            'network': {'rx': i.toDouble()},
          },
        }),
        DateTime(2026),
      );
    }
    expect(h.points.map((p) => p.rx), [2, 3, 4]);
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
