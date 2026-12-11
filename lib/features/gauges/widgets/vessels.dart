import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../shared/probe/models.dart';
import '../../../shared/theme/palette.dart';

/// 水指: a lidded water jar. The water level is the memory in use, and the
/// water turns murky as memory pressure rises.
class MizusashiPainter extends CustomPainter {
  MizusashiPainter({
    required this.level,
    required this.pressure,
    required this.palette,
  });

  final double level;
  final Pressure pressure;
  final SumiPalette palette;

  Color get waterColor => switch (pressure) {
    Pressure.normal => palette.water,
    Pressure.warn => Color.lerp(palette.water, const Color(0xFF9A7E45), 0.7)!,
    Pressure.critical => Color.lerp(palette.water, palette.failure, 0.85)!,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final p = palette;
    // Fit a 100×110 jar into the box.
    final s = math.min(size.width / 100, size.height / 110);
    canvas.translate((size.width - 100 * s) / 2, (size.height - 110 * s) / 2);
    canvas.scale(s);

    // The body: straight sides that swell a little toward the base.
    final body = Path()
      ..moveTo(18, 22)
      ..lineTo(82, 22)
      ..cubicTo(86, 50, 90, 80, 84, 100)
      ..quadraticBezierTo(82, 106, 74, 106)
      ..lineTo(26, 106)
      ..quadraticBezierTo(18, 106, 16, 100)
      ..cubicTo(10, 80, 14, 50, 18, 22)
      ..close();
    final glaze = p.isDark ? const Color(0xFF3B3833) : const Color(0xFFE9E1D2);
    canvas.drawPath(body, Paint()..color = glaze);

    // The water, seen through the jar as if it were glass.
    canvas.save();
    canvas.clipPath(body);
    final top = 106 - (106 - 24) * level.clamp(0.0, 1.0);
    final water = Rect.fromLTRB(0, top, 100, 110);
    canvas.drawRect(
      water,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            waterColor.withValues(alpha: 0.75),
            waterColor.withValues(alpha: 0.95),
          ],
        ).createShader(water),
    );
    // A light line on the surface.
    canvas.drawLine(
      Offset(0, top + 0.8),
      Offset(100, top + 0.8),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..strokeWidth = 1.2,
    );
    // Sediment drifting in murky water.
    if (pressure != Pressure.normal) {
      final rnd = math.Random(3);
      final mote = Paint()
        ..color = const Color(0xFF5C4A2A).withValues(alpha: 0.35);
      for (var i = 0; i < 26; i++) {
        final y = top + rnd.nextDouble() * (106 - top);
        canvas.drawCircle(
          Offset(14 + rnd.nextDouble() * 72, y),
          0.6 + rnd.nextDouble(),
          mote,
        );
      }
    }
    canvas.restore();

    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = p.robuchi,
    );

    // 塗蓋: the lacquered lid and its knob.
    final lid = RRect.fromRectAndRadius(
      const Rect.fromLTRB(12, 14, 88, 23),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      lid,
      Paint()..color = p.isDark ? const Color(0xFF0E0D0C) : p.ink,
    );
    canvas.drawOval(
      const Rect.fromLTRB(44, 8, 56, 15),
      Paint()..color = p.isDark ? const Color(0xFF0E0D0C) : p.ink,
    );
  }

  @override
  bool shouldRepaint(MizusashiPainter old) =>
      old.level != level || old.pressure != pressure || old.palette != palette;
}

/// 釜: the kettle. More steam rises as the machine gets hotter.
class KamaPainter extends CustomPainter {
  KamaPainter({required this.heat, required this.palette});

  final Heat heat;
  final SumiPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final p = palette;
    final s = math.min(size.width / 100, size.height / 110);
    canvas.translate((size.width - 100 * s) / 2, (size.height - 110 * s) / 2);
    canvas.scale(s);

    // Steam: one wisp when calm, up to four when it is hot.
    final steamColor = switch (heat) {
      Heat.nominal || Heat.fair => p.accent,
      Heat.serious => p.warning,
      Heat.critical => p.failure,
    };
    final wisps = heat.index + 1;
    final steam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6
      ..color = steamColor;
    for (var i = 0; i < wisps; i++) {
      final x = 50 + (i - (wisps - 1) / 2) * 9;
      final lean = i.isEven ? 1.0 : -1.0;
      final path = Path()
        ..moveTo(x, 40)
        ..cubicTo(
          x - 7 * lean,
          32,
          x + 8 * lean,
          26,
          x + 2 * lean,
          12 - i % 2 * 3,
        );
      canvas.drawPath(path, steam);
    }

    // The iron body, flange, lugs, lid and knob, like Temae's icon.
    const bodyRect = Rect.fromLTRB(14, 50, 86, 100);
    canvas.drawOval(bodyRect, Paint()..color = p.iron);
    canvas.save();
    canvas.clipPath(Path()..addOval(bodyRect));
    final dot = Paint()..color = p.ironLight.withValues(alpha: 0.8);
    for (var row = 0; row < 3; row++) {
      final y = 59.0 + row * 6.5;
      for (var x = 22.0 + (row.isOdd ? 3.2 : 0); x < 80; x += 6.5) {
        canvas.drawCircle(Offset(x, y), 1.3, dot);
      }
    }
    canvas.restore();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(10, 79, 90, 84),
        const Radius.circular(2.5),
      ),
      Paint()..color = p.ironLight,
    );
    for (final x in [17.0, 83.0]) {
      canvas.drawCircle(Offset(x, 63), 3.2, Paint()..color = p.ironLight);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(33, 46, 67, 52),
        const Radius.circular(3),
      ),
      Paint()..color = p.ironLight,
    );
    canvas.drawOval(
      const Rect.fromLTRB(46, 41.5, 54, 47.5),
      Paint()..color = p.ironLight,
    );
  }

  @override
  bool shouldRepaint(KamaPainter old) =>
      old.heat != heat || old.palette != palette;
}
