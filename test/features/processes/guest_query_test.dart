import 'package:flutter_test/flutter_test.dart';
import 'package:sumidemae/features/processes/guest_query.dart';
import 'package:sumidemae/shared/probe/models.dart';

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
}
