import 'package:flutter_test/flutter_test.dart';
import 'package:sumidemae/shared/utils/format.dart';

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
}
