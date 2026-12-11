import 'package:flutter_test/flutter_test.dart';
import 'package:sumidemae/features/gauges/widgets/hearth.dart';

void main() {
  test('Hearth grid holds every core and leans wide', () {
    for (final n in [1, 4, 8, 10, 12, 16, 24]) {
      final (cols, rows) = HearthPainter.grid(n, 2.0);
      expect(cols * rows, greaterThanOrEqualTo(n), reason: '$n cores');
      expect(cols, greaterThanOrEqualTo(rows), reason: '$n cores');
    }
  });
}
