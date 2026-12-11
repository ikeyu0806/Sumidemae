import 'package:material_ui/material_ui.dart';

import '../../../shared/probe/models.dart';
import '../../../shared/theme/palette.dart';
import '../../../shared/theme/theme.dart';
import '../../../shared/utils/format.dart';
import '../../../shared/widgets/paper_sheet.dart';
import 'hearth.dart';
import 'vessels.dart';

/// The CPU, memory and heat of the machine, side by side.
class GaugeBand extends StatelessWidget {
  const GaugeBand({super.key, required this.snapshot});

  final Snapshot snapshot;

  @override
  Widget build(BuildContext context) =>
      _fireBand(SumiPalette.of(context), snapshot);

  Widget _fireBand(SumiPalette p, Snapshot s) {
    final load = s.averageLoad;
    final mem = s.memory;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 5,
          child: PaperSheet(
            padding: const EdgeInsets.all(12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _caption(
                  p,
                  'CPU',
                  '${(load * 100).round()}%',
                  s.cores.isEmpty ? '' : '${s.cores.length} コア',
                  color: load >= 0.85
                      ? p.failure
                      : (load >= 0.5 ? p.warning : null),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Hearth(loads: s.cores, palette: p),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: PaperSheet(
            padding: const EdgeInsets.all(12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _caption(
                  p,
                  'メモリ',
                  mem.total == 0
                      ? '—'
                      : '${formatBytes(mem.used)} / ${formatBytes(mem.total)}',
                  switch (mem.pressure) {
                    Pressure.normal => '余裕あり',
                    Pressure.warn => 'やや逼迫',
                    Pressure.critical => '逼迫',
                  },
                  color: switch (mem.pressure) {
                    Pressure.normal => null,
                    Pressure.warn => p.warning,
                    Pressure.critical => p.failure,
                  },
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: CustomPaint(
                          painter: MizusashiPainter(
                            level: mem.usedFraction,
                            pressure: mem.pressure,
                            palette: p,
                          ),
                          size: Size.infinite,
                        ),
                      ),
                      const SizedBox(width: 10),
                      _memoryLegend(p, mem),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: PaperSheet(
            padding: const EdgeInsets.all(12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _caption(
                  p,
                  '温度',
                  switch (s.heat) {
                    Heat.nominal => '通常',
                    Heat.fair => 'やや高い',
                    Heat.serious => '高い',
                    Heat.critical => '非常に高い',
                  },
                  '',
                  color: switch (s.heat) {
                    Heat.nominal || Heat.fair => null,
                    Heat.serious => p.warning,
                    Heat.critical => p.failure,
                  },
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: CustomPaint(
                    painter: KamaPainter(heat: s.heat, palette: p),
                    size: Size.infinite,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _caption(
    SumiPalette p,
    String tool,
    String value,
    String note, {
    Color? color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          tool,
          style: minchoStyle(
            p.ink,
            fontSize: 15,
            weight: FontWeight.w600,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          value,
          style: monoStyle(
            color ?? p.text,
            fontSize: 13,
            weight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            note,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: color ?? p.textMuted),
          ),
        ),
      ],
    );
  }

  Widget _memoryLegend(SumiPalette p, MemoryInfo m) {
    Widget line(String label, int bytes) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 60,
            child: Text(
              label,
              style: TextStyle(fontSize: 11, color: p.textMuted),
            ),
          ),
          SizedBox(
            width: 64,
            child: Text(
              formatBytes(bytes),
              textAlign: TextAlign.right,
              style: monoStyle(p.textSecondary, fontSize: 11),
            ),
          ),
        ],
      ),
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        line('アプリ', m.app),
        line('固定', m.wired),
        line('圧縮', m.compressed),
        line('キャッシュ', m.cached),
        line('スワップ', m.swapUsed),
      ],
    );
  }
}
