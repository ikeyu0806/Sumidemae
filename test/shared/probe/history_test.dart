import 'package:flutter_test/flutter_test.dart';
import 'package:sumidemae/shared/probe/history.dart';
import 'package:sumidemae/shared/probe/models.dart';

void main() {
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
}
