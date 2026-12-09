/// `1536` → `1.5 KB`. Decimal steps of 1024, like Activity Monitor.
String formatBytes(int bytes) {
  if (bytes <= 0) return '—';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var v = bytes.toDouble();
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  final digits = i == 0 || v >= 100 ? 0 : 1;
  return '${v.toStringAsFixed(digits)} ${units[i]}';
}

/// How long a guest has been sitting: `42秒`, `12分`, `5時間`, `3日`.
String formatSince(DateTime? started, DateTime now) {
  if (started == null) return '—';
  final d = now.difference(started);
  if (d.isNegative) return '—';
  if (d.inMinutes < 1) return '${d.inSeconds}秒';
  if (d.inHours < 1) return '${d.inMinutes}分';
  if (d.inDays < 1) return '${d.inHours}時間';
  return '${d.inDays}日';
}

String formatPercent(double v) =>
    v < 10 ? v.toStringAsFixed(1) : v.round().toString();
