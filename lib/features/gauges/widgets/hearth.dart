import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../../shared/theme/palette.dart';

/// 炉: the hearth seen from above. Each core is one stick of charcoal that
/// glows red as it works. Changes ease in over a moment instead of
/// flickering, so the room stays calm (and nothing repaints while idle).
class Hearth extends StatefulWidget {
  const Hearth({super.key, required this.loads, required this.palette});

  final List<double> loads;
  final SumiPalette palette;

  @override
  State<Hearth> createState() => _HearthState();
}

class _HearthState extends State<Hearth> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  List<double> _from = const [];
  List<double> _to = const [];

  @override
  void initState() {
    super.initState();
    _to = widget.loads;
    _from = widget.loads;
  }

  @override
  void didUpdateWidget(Hearth old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.loads, widget.loads)) {
      _from = _current();
      _to = widget.loads;
      _c.forward(from: 0);
    }
  }

  List<double> _current() {
    final t = Curves.easeOut.transform(_c.value);
    return [
      for (var i = 0; i < _to.length; i++)
        (i < _from.length ? _from[i] : 0) * (1 - t) + _to[i] * t,
    ];
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => CustomPaint(
        painter: HearthPainter(loads: _current(), palette: widget.palette),
        size: Size.infinite,
      ),
    );
  }
}

class HearthPainter extends CustomPainter {
  HearthPainter({required this.loads, required this.palette});

  final List<double> loads;
  final SumiPalette palette;

  /// Columns × rows for [n] sticks, leaning wide like a real 炉 bed.
  static (int, int) grid(int n, double aspect) {
    if (n <= 0) return (1, 1);
    var best = (n, 1);
    var bestScore = double.infinity;
    for (var rows = 1; rows <= n; rows++) {
      final cols = (n / rows).ceil();
      // A stick is about 2.4 times as wide as tall.
      final shape = (cols * 2.4) / (rows * 1.6);
      final score = (math.log(shape / aspect)).abs() + (cols * rows - n) * 0.15;
      if (score < bestScore) {
        bestScore = score;
        best = (cols, rows);
      }
    }
    return best;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final p = palette;
    final side = size.shortestSide;
    final frame = math.max(6.0, side * 0.06);
    final outer = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(outer, const Radius.circular(6));

    // 炉縁: the wooden frame, with a little grain.
    canvas.drawRRect(rr, Paint()..color = p.robuchi);
    final grain = Paint()
      ..color = Colors.black.withValues(alpha: 0.08)
      ..strokeWidth = 0.7;
    for (var y = 3.0; y < size.height; y += 5.5) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 1.5), grain);
    }

    // 灰: the ash bed.
    final bed = outer.deflate(frame);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bed, const Radius.circular(3)),
      Paint()..color = p.ash,
    );
    // The inner shadow under the frame.
    canvas.drawRRect(
      RRect.fromRectAndRadius(bed, const Radius.circular(3)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.black.withValues(alpha: 0.12),
    );
    // 灰形: faint raked lines in the ash.
    final rake = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = p.fiber.withValues(alpha: p.isDark ? 0.12 : 0.18);
    for (var i = 1; i < 4; i++) {
      final inset = bed.deflate(bed.shortestSide * 0.09 * i);
      if (inset.isEmpty) break;
      canvas.drawRRect(
        RRect.fromRectAndRadius(inset, Radius.circular(inset.shortestSide / 2)),
        rake,
      );
    }

    if (loads.isEmpty) return;
    final area = bed.deflate(bed.shortestSide * 0.1);
    final (cols, rows) = grid(loads.length, area.width / area.height);
    final cellW = area.width / cols, cellH = area.height / rows;
    for (var i = 0; i < loads.length; i++) {
      final row = i ~/ cols, col = i % cols;
      // Stagger alternate rows a little, as if laid by hand.
      final shift = row.isOdd ? cellW * 0.12 : -cellW * 0.04;
      final cx = area.left + cellW * (col + 0.5) + shift;
      final cy = area.top + cellH * (row + 0.5);
      final w = math.min(cellW * 0.82, cellH * 0.85 * 2.4);
      final h = w / 2.4;
      _stick(
        canvas,
        Rect.fromCenter(center: Offset(cx, cy), width: w, height: h),
        loads[i],
      );
    }
  }

  void _stick(Canvas canvas, Rect r, double load) {
    final p = palette;
    final radius = Radius.circular(r.height / 2);
    final body = RRect.fromRectAndRadius(r, radius);
    final hot = p.emberFor(load);

    // The glow on the ash around a burning stick.
    if (load > 0.08) {
      canvas.drawRRect(
        body.inflate(r.height * 0.35),
        Paint()
          ..color = p.ember.withValues(alpha: 0.35 * load)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r.height * 0.45),
      );
    }

    // The charcoal itself, embers showing through the cracks.
    canvas.drawRRect(body, Paint()..color = p.charcoal);
    canvas.drawRRect(
      body,
      Paint()
        ..shader = RadialGradient(
          colors: [
            hot.withValues(alpha: math.min(1, 0.25 + load)),
            hot.withValues(alpha: load * 0.6),
            p.charcoal.withValues(alpha: 0),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(r.inflate(r.width * 0.1)),
    );
    // Bark lines along the stick.
    final bark = Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..strokeWidth = math.max(0.6, r.height * 0.05);
    for (final f in [0.33, 0.66]) {
      final y = r.top + r.height * f;
      canvas.drawLine(
        Offset(r.left + r.height * 0.7, y),
        Offset(r.right - r.height * 0.4, y),
        bark,
      );
    }

    // 菊炭: the cut end, with its chrysanthemum cracks.
    final end = Offset(r.left + r.height / 2, r.center.dy);
    final er = r.height * 0.42;
    canvas.drawCircle(
      end,
      er,
      Paint()..color = Color.lerp(p.charcoal, hot, 0.25 + load * 0.75)!,
    );
    final crack = Paint()
      ..color = p.charcoal.withValues(alpha: 0.9)
      ..strokeWidth = math.max(0.5, er * 0.1);
    for (var k = 0; k < 8; k++) {
      final a = k * math.pi / 4;
      canvas.drawLine(
        end + Offset(math.cos(a), math.sin(a)) * er * 0.2,
        end + Offset(math.cos(a), math.sin(a)) * er * 0.9,
        crack,
      );
    }
  }

  @override
  bool shouldRepaint(HearthPainter old) =>
      old.palette != palette || !listEquals(old.loads, loads);
}
