import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../shared/theme/palette.dart';
import '../../../shared/theme/theme.dart';

/// One line of a [TrendChart].
class TrendSeries {
  const TrendSeries(this.label, this.color, this.values);

  final String label;
  final Color color;
  final List<double> values;
}

/// Lines over the last few minutes, newest at the right edge. All series
/// share one scale. Hovering reads out a moment.
class TrendChart extends StatefulWidget {
  const TrendChart({
    super.key,
    required this.series,
    required this.times,
    required this.capacity,
    required this.format,
    required this.palette,
    this.max,
    this.floor = 0,
  });

  final List<TrendSeries> series;
  final List<DateTime> times;

  /// How many samples fill the whole width.
  final int capacity;
  final String Function(double) format;
  final SumiPalette palette;

  /// The top of the scale; follows the data when null, but never below
  /// [floor], so that idle noise does not look like a storm.
  final double? max;
  final double floor;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  double? _hoverX;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final n = widget.times.length;
    var top = widget.max ?? widget.floor;
    if (widget.max == null) {
      for (final s in widget.series) {
        for (final v in s.values) {
          top = math.max(top, v);
        }
      }
    }
    return LayoutBuilder(
      builder: (context, box) {
        final step = box.maxWidth / (widget.capacity - 1);
        int? hover;
        if (_hoverX != null && n > 0) {
          final back = ((box.maxWidth - _hoverX!) / step).round();
          hover = (n - 1 - back).clamp(0, n - 1);
        }
        final x = hover == null ? 0.0 : box.maxWidth - (n - 1 - hover) * step;
        return MouseRegion(
          onHover: (e) => setState(() => _hoverX = e.localPosition.dx),
          onExit: (_) => setState(() => _hoverX = null),
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _TrendPainter(
                    series: widget.series,
                    top: top,
                    step: step,
                    hover: hover,
                    palette: p,
                  ),
                ),
              ),
              if (hover == null)
                Positioned(
                  left: 0,
                  top: 0,
                  child: Text(
                    widget.format(top),
                    style: monoStyle(p.textMuted, fontSize: 10),
                  ),
                )
              else
                Positioned(
                  top: 0,
                  left: x < box.maxWidth / 2 ? x + 8 : null,
                  right: x < box.maxWidth / 2 ? null : box.maxWidth - x + 8,
                  child: IgnorePointer(child: _readout(p, hover)),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _readout(SumiPalette p, int i) {
    final ago = widget.times.last.difference(widget.times[i]).inSeconds;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: p.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ago == 0
                ? '現在'
                : ago < 60
                ? '$ago秒前'
                : '${ago ~/ 60}分${ago % 60}秒前',
            style: TextStyle(fontSize: 10, color: p.textMuted),
          ),
          for (final s in widget.series)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SeriesKey(color: s.color),
                Text(
                  '${s.label} ',
                  style: TextStyle(fontSize: 11, color: p.textSecondary),
                ),
                Text(
                  widget.format(s.values[i]),
                  style: monoStyle(p.text, fontSize: 11),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The short line that ties a label to its series.
class SeriesKey extends StatelessWidget {
  const SeriesKey({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 3,
    margin: const EdgeInsets.only(right: 5),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(2),
    ),
  );
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.series,
    required this.top,
    required this.step,
    required this.hover,
    required this.palette,
  });

  final List<TrendSeries> series;
  final double top;
  final double step;
  final int? hover;
  final SumiPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    const head = 14.0; // room for the scale's label
    final height = size.height - head - 2;
    final grid = Paint()
      ..color = palette.border
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      grid,
    );
    canvas.drawLine(
      const Offset(0, head),
      Offset(size.width, head),
      Paint()..color = palette.border.withValues(alpha: 0.5),
    );

    Offset at(List<double> v, int i) => Offset(
      size.width - (v.length - 1 - i) * step,
      head + height * (1 - (top <= 0 ? 0 : (v[i] / top).clamp(0.0, 1.0))) + 1,
    );

    for (final s in series) {
      if (s.values.isEmpty) continue;
      final line = Path();
      for (var i = 0; i < s.values.length; i++) {
        final o = at(s.values, i);
        i == 0 ? line.moveTo(o.dx, o.dy) : line.lineTo(o.dx, o.dy);
      }
      final area = Path.from(line)
        ..lineTo(size.width, size.height)
        ..lineTo(at(s.values, 0).dx, size.height)
        ..close();
      canvas.drawPath(area, Paint()..color = s.color.withValues(alpha: 0.1));
      canvas.drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..color = s.color,
      );
    }

    final i = hover;
    if (i == null || series.isEmpty || i >= series.first.values.length) return;
    final x = at(series.first.values, i).dx;
    canvas.drawLine(
      Offset(x, head),
      Offset(x, size.height),
      Paint()..color = palette.textMuted,
    );
    for (final s in series) {
      final o = at(s.values, i);
      canvas.drawCircle(o, 6, Paint()..color = palette.surface);
      canvas.drawCircle(o, 4, Paint()..color = s.color);
    }
  }

  // The series are rebuilt with every sample.
  @override
  bool shouldRepaint(_TrendPainter old) => true;
}
