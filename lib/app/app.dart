import 'package:material_ui/material_ui.dart';

import '../features/gauges/widgets/gauge_band.dart';
import '../features/overview/widgets/overview.dart';
import '../features/ports/widgets/port_table.dart';
import '../features/processes/widgets/guest_table.dart';
import '../shared/probe/probe.dart';
import '../shared/theme/palette.dart';
import '../shared/theme/theme.dart';
import '../shared/widgets/paper_sheet.dart';
import '../shared/widgets/washi.dart';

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
                      GaugeBand(snapshot: widget.sampler.snapshot),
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
                child: PaperSheet(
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
