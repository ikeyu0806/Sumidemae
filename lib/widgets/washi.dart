import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// 和紙: a paper background with faint, scattered fibers. The fibers come
/// from a fixed seed, so the paper looks the same every time.
class Washi extends StatelessWidget {
  const Washi({
    super.key,
    required this.color,
    required this.fiber,
    this.density = 1,
    this.child,
  });

  final Color color;
  final Color fiber;
  final double density;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: WashiPainter(color: color, fiber: fiber, density: density),
        child: child,
      ),
    );
  }
}

class WashiPainter extends CustomPainter {
  WashiPainter({required this.color, required this.fiber, this.density = 1});

  final Color color;
  final Color fiber;
  final double density;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    final rnd = math.Random(17);
    final count = (size.width * size.height / 700 * density).round();
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < count; i++) {
      final x = rnd.nextDouble() * size.width;
      final y = rnd.nextDouble() * size.height;
      final len = 4 + rnd.nextDouble() * 18;
      final angle = rnd.nextDouble() * math.pi;
      final bend = (rnd.nextDouble() - 0.5) * len * 0.6;
      final dx = math.cos(angle) * len, dy = math.sin(angle) * len;
      final path = Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(
          x + dx / 2 - dy / len * bend,
          y + dy / 2 + dx / len * bend,
          x + dx,
          y + dy,
        );
      stroke
        ..strokeWidth = 0.4 + rnd.nextDouble() * 0.6
        ..color = fiber.withValues(alpha: 0.025 + rnd.nextDouble() * 0.05);
      canvas.drawPath(path, stroke);
    }
    // A few soft flecks (楮の塵) like real handmade paper.
    final fleck = Paint();
    for (var i = 0; i < count ~/ 40; i++) {
      fleck.color = fiber.withValues(alpha: 0.06 + rnd.nextDouble() * 0.06);
      canvas.drawCircle(
        Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
        0.5 + rnd.nextDouble() * 0.9,
        fleck,
      );
    }
  }

  @override
  bool shouldRepaint(WashiPainter old) =>
      old.color != color || old.fiber != fiber || old.density != density;
}

/// Lets you move the window by dragging this area, since Sumidemae draws its
/// own title area. Double-click zooms, like a native title bar.
class WindowDragArea extends StatelessWidget {
  const WindowDragArea({super.key, required this.child});

  static const _channel = MethodChannel('dev.ikeyu.sumidemae/window');

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => _call('startDrag'),
      onDoubleTap: () => _call('zoom'),
      child: child,
    );
  }

  static Future<void> _call(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } on MissingPluginException {
      // Not on macOS.
    }
  }
}
