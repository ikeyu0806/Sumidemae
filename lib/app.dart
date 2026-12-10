import 'package:material_ui/material_ui.dart';

import 'format.dart';
import 'probe/models.dart';
import 'probe/probe.dart';
import 'theme/palette.dart';
import 'theme/theme.dart';
import 'widgets/guest_table.dart';
import 'widgets/hearth.dart';
import 'widgets/overview.dart';
import 'widgets/port_table.dart';
import 'widgets/vessels.dart';
import 'widgets/washi.dart';

class SumidemaeApp extends StatelessWidget {
  const SumidemaeApp({super.key, required this.sampler});

  final Sampler sampler;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sumidemae',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(SumiPalette.day),
      darkTheme: buildTheme(SumiPalette.night),
      home: Room(sampler: sampler),
    );
  }
}

/// The whole window: the title strip, the CPU / memory / heat band, and below it the
/// overview, the processes or the listening ports.
class Room extends StatefulWidget {
  const Room({super.key, required this.sampler});

  final Sampler sampler;

  @override
  State<Room> createState() => _RoomState();
}

class _RoomState extends State<Room> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final p = SumiPalette.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Washi(
        color: p.paper,
        fiber: p.fiber,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _titleStrip(p),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: SizedBox(
                height: 196,
                child: ListenableBuilder(
                  listenable: widget.sampler,
                  builder: (context, _) =>
                      _fireBand(p, widget.sampler.snapshot),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _tabButton(p, 0, '概要'),
                  const SizedBox(width: 20),
                  _tabButton(p, 1, 'プロセス'),
                  const SizedBox(width: 20),
                  _tabButton(p, 2, 'ポート'),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _paper(
                  p,
                  IndexedStack(
                    index: _tab,
                    children: [
                      Overview(sampler: widget.sampler),
                      GuestTable(sampler: widget.sampler),
                      PortTable(sampler: widget.sampler),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A sheet of paper laid on the washi, like Temae's terminal.
  Widget _paper(SumiPalette p, Widget child, {EdgeInsets? padding}) {
    return Container(
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: p.isDark ? 0.25 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _titleStrip(SumiPalette p) {
    return WindowDragArea(
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            const SizedBox(width: 84), // the traffic lights
            Text(
              'Sumidemae',
              style: minchoStyle(
                p.ink,
                fontSize: 16,
                weight: FontWeight.w600,
                letterSpacing: 1,
              ),
            ),
            const Spacer(),
            ListenableBuilder(
              listenable: widget.sampler,
              builder: (context, _) {
                final s = widget.sampler;
                if (s.error != null) {
                  return Text(
                    '取得できませんでした：${s.error}',
                    style: TextStyle(fontSize: 11.5, color: p.failure),
                  );
                }
                final t = s.updatedAt;
                return Text(
                  t == null
                      ? '読み込み中…'
                      : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')} 更新',
                  style: monoStyle(p.textMuted, fontSize: 11),
                );
              },
            ),
            const SizedBox(width: 18),
          ],
        ),
      ),
    );
  }

  Widget _fireBand(SumiPalette p, Snapshot s) {
    final load = s.averageLoad;
    final mem = s.memory;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 5,
          child: _paper(
            p,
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
          child: _paper(
            p,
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
          child: _paper(
            p,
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

  Widget _tabButton(SumiPalette p, int index, String label) {
    final active = _tab == index;
    return InkWell(
      onTap: () {
        setState(() => _tab = index);
        widget.sampler.detail = index == 1;
        if (index == 1) widget.sampler.refresh();
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(2, 6, 2, 6),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? p.ink : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              label,
              style: minchoStyle(
                active ? p.ink : p.textMuted,
                fontSize: 15,
                weight: FontWeight.w600,
                letterSpacing: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
