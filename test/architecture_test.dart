import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Where a file under lib/ belongs: `app`, `shared`, or `features/<name>`.
String _area(String path) {
  final parts = path.split('/').skip(1).toList();
  return parts.first == 'features' ? 'features/${parts[1]}' : parts.first;
}

void main() {
  test('imports go one way: app -> features -> shared', () {
    const package = 'package:sumidemae/';
    final import = RegExp(
      r'''^(?:import|export)\s+['"]([^'"]+)['"]''',
      multiLine: true,
    );
    final violations = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final from = _area(file.path);
      if (from != 'shared' && !from.startsWith('features/')) continue;
      for (final match in import.allMatches(file.readAsStringSync())) {
        final uri = match.group(1)!;
        final String target;
        if (uri.startsWith(package)) {
          target = 'lib/${uri.substring(package.length)}';
        } else if (uri.contains(':')) {
          continue;
        } else {
          target = Uri.parse(file.path).resolve(uri).path;
        }
        final to = _area(target);
        if (to != from && to != 'shared') {
          violations.add('${file.path} -> $target');
        }
      }
    }
    expect(violations, isEmpty);
  });
}
