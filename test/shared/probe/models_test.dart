import 'package:flutter_test/flutter_test.dart';
import 'package:sumidemae/shared/probe/models.dart';

void main() {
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
}
