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

/// Bytes per second: `0 B/s`, `1.5 MB/s`, and `—` when unknown.
String formatRate(double? bytesPerSecond) {
  if (bytesPerSecond == null) return '—';
  final b = bytesPerSecond.round();
  return b <= 0 ? '0 B/s' : '${formatBytes(b)}/s';
}

/// CPU time like `0:07.31` or `12:05:40`.
String formatCpuTime(double seconds) {
  final s = seconds.floor();
  String two(int n) => n.toString().padLeft(2, '0');
  if (s >= 3600) return '${s ~/ 3600}:${two(s ~/ 60 % 60)}:${two(s % 60)}';
  return '${s ~/ 60}:${two(s % 60)}.${two(((seconds - s) * 100).floor())}';
}

/// `48分`, `2時間5分`.
String formatMinutes(int minutes) {
  if (minutes < 60) return '$minutes分';
  final rest = minutes % 60;
  return '${minutes ~/ 60}時間${rest == 0 ? '' : '$rest分'}';
}
