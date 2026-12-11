import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/probe/models.dart';
import '../../../shared/probe/probe.dart';
import '../../../shared/theme/palette.dart';
import '../../../shared/theme/theme.dart';
import '../../../shared/utils/format.dart';
import '../../../shared/widgets/dismiss.dart';
import '../guest_query.dart';

class _Col {
  const _Col(
    this.label,
    this.sort,
    this.width,
    this.text, {
    this.right = true,
    this.hint,
  });
  final String label;
  final GuestSort sort;
  final double width;

  /// What the cell says; null when unknown.
  final String? Function(Guest g, DateTime now) text;
  final bool right;
  final String? hint;
}

String? _count(int? n) => n?.toString();
String? _bytes(int? n) => n == null ? null : formatBytes(n);
String? _rate(double? v) => v == null ? null : formatRate(v);

final _cpu = _Col('CPU %', GuestSort.cpu, 64, (g, _) => formatPercent(g.cpu));
final _memory = _Col(
  'メモリ',
  GuestSort.memory,
  84,
  (g, _) => g.memory > 0 ? formatBytes(g.memory) : null,
);
final _threads = _Col(
  'スレッド',
  GuestSort.threads,
  72,
  (g, _) => g.threads > 0 ? '${g.threads}' : null,
);
final _since = _Col(
  '経過時間',
  GuestSort.since,
  72,
  (g, now) => formatSince(g.started, now),
);
final _gpu = _Col(
  'GPU %',
  GuestSort.gpu,
  64,
  (g, _) => g.gpu == null ? null : formatPercent(g.gpu!),
);
final _wakeups = _Col(
  'アイドル復帰',
  GuestSort.wakeups,
  92,
  (g, _) => g.wakeups?.round().toString(),
  hint: '休んでいる CPU を起こした回数（毎秒）',
);
final _pid = _Col('PID', GuestSort.pid, 64, (g, _) => '${g.pid}');
final _user = _Col('ユーザー', GuestSort.user, 104, (g, _) => g.user, right: false);

/// One set of columns, like the tabs of Apple's Activity Monitor.
class _View {
  const _View(this.label, this.sort, this.cols);
  final String label;

  /// What the list is sorted by when the view is opened.
  final GuestSort sort;
  final List<_Col> cols;
}

final _views = [
  _View('すべて', GuestSort.cpu, [
    _cpu,
    _memory,
    _Col('ディスク', GuestSort.disk, 88, (g, _) => _rate(g.disk)),
    _Col('通信', GuestSort.net, 88, (g, _) => _rate(g.net)),
    _threads,
    _since,
    _pid,
    _user,
  ]),
  _View('CPU', GuestSort.cpu, [
    _cpu,
    _Col(
      'CPU 時間',
      GuestSort.cpuTime,
      84,
      (g, _) => g.cpuTime == null ? null : formatCpuTime(g.cpuTime!),
    ),
    _threads,
    _wakeups,
    _gpu,
    _Col(
      'GPU 時間',
      GuestSort.gpuTime,
      84,
      (g, _) => g.gpuTime == null ? null : formatCpuTime(g.gpuTime!),
    ),
    _Col(
      '種類',
      GuestSort.kind,
      64,
      (g, _) => g.translated ? 'Intel' : 'Apple',
      right: false,
    ),
    _pid,
    _user,
  ]),
  _View('メモリ', GuestSort.memory, [
    _memory,
    _Col('圧縮', GuestSort.compressed, 84, (g, _) => _bytes(g.compressed)),
    _threads,
    _Col(
      'Mach ポート',
      GuestSort.machPorts,
      96,
      (g, _) => _count(g.machPorts),
      hint: 'プロセス間の通信口の数。ネットワークのポートとは別のもの',
    ),
    _since,
    _pid,
    _user,
  ]),
  _View('電力', GuestSort.power, [
    _Col(
      'エネルギー影響',
      GuestSort.power,
      116,
      (g, _) => g.power?.toStringAsFixed(1),
      hint: '電力をどれだけ使っているかの目安',
    ),
    _cpu,
    _gpu,
    _wakeups,
    _Col(
      'スリープを防止',
      GuestSort.awake,
      116,
      (g, _) => g.keepsAwake ? 'はい' : 'いいえ',
      right: false,
    ),
    _pid,
    _user,
  ]),
  _View('ディスク', GuestSort.disk, [
    _Col('読み込み', GuestSort.read, 92, (g, _) => _rate(g.read)),
    _Col('書き込み', GuestSort.write, 92, (g, _) => _rate(g.write)),
    _Col('読み込み累計', GuestSort.readTotal, 100, (g, _) => _bytes(g.readTotal)),
    _Col('書き込み累計', GuestSort.writeTotal, 100, (g, _) => _bytes(g.writeTotal)),
    _pid,
    _user,
  ]),
  _View('ネットワーク', GuestSort.net, [
    _Col('受信', GuestSort.rx, 88, (g, _) => _rate(g.rx)),
    _Col('送信', GuestSort.tx, 88, (g, _) => _rate(g.tx)),
    _Col('受信累計', GuestSort.rxTotal, 84, (g, _) => _bytes(g.rxTotal)),
    _Col('送信累計', GuestSort.txTotal, 84, (g, _) => _bytes(g.txTotal)),
    _Col('受信パケット', GuestSort.rxPackets, 96, (g, _) => _count(g.rxPackets)),
    _Col('送信パケット', GuestSort.txPackets, 96, (g, _) => _count(g.txPackets)),
    _pid,
    _user,
  ]),
];

/// The first column, which takes the rest of the width.
final _name = _Col('名前', GuestSort.name, 0, (g, _) => g.name, right: false);

const double _rowHeight = 26;

/// 客: every process, with a search box, sortable columns and the button to
/// ask one to leave.
class GuestTable extends StatefulWidget {
  const GuestTable({super.key, required this.sampler});

  final Sampler sampler;

  @override
  State<GuestTable> createState() => _GuestTableState();
}

class _GuestTableState extends State<GuestTable> {
  GuestQuery _query = const GuestQuery();
  _View _view = _views.first;
  int? _selected;
  final _search = TextEditingController();
  final _focus = FocusNode(debugLabel: 'guests');
  final _scroll = ScrollController();

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(List<Guest> rows, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final i = rows.indexWhere((g) => g.pid == _selected);
    void select(int j) {
      if (rows.isEmpty) return;
      final k = j.clamp(0, rows.length - 1);
      setState(() => _selected = rows[k].pid);
      final top = k * _rowHeight;
      if (top < _scroll.offset) {
        _scroll.jumpTo(top);
      } else if (top + _rowHeight >
          _scroll.offset + _scroll.position.viewportDimension) {
        _scroll.jumpTo(top + _rowHeight - _scroll.position.viewportDimension);
      }
    }

    switch (e.logicalKey) {
      case LogicalKeyboardKey.arrowDown:
        select(i + 1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
        select(i < 0 ? 0 : i - 1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.delete:
      case LogicalKeyboardKey.backspace:
        if (i >= 0) _dismiss(rows[i]);
        return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _dismiss(Guest g) => askGuestToLeave(
    context,
    sampler: widget.sampler,
    pid: g.pid,
    name: g.name,
    detail: g.path.isEmpty ? null : g.path,
  );

  @override
  Widget build(BuildContext context) {
    final p = SumiPalette.of(context);
    return ListenableBuilder(
      listenable: widget.sampler,
      builder: (context, _) {
        final snap = widget.sampler.snapshot;
        final rows = _query.apply(snap.guests, myUid: snap.myUid);
        final selected = rows.where((g) => g.pid == _selected).firstOrNull;
        final now = DateTime.now();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _toolbar(p, rows.length, snap.guests.length),
            _viewBar(p),
            _header(p),
            Divider(height: 1, color: p.border),
            Expanded(
              child: Focus(
                focusNode: _focus,
                onKeyEvent: (_, e) => _onKey(rows, e),
                child: ListView.builder(
                  controller: _scroll,
                  itemExtent: _rowHeight,
                  itemCount: rows.length,
                  itemBuilder: (context, i) => _row(p, rows[i], i, now),
                ),
              ),
            ),
            Divider(height: 1, color: p.border),
            _footer(p, selected),
          ],
        );
      },
    );
  }

  Widget _toolbar(SumiPalette p, int shown, int total) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      child: Row(
        children: [
          SizedBox(
            width: 260,
            height: 30,
            child: TextField(
              controller: _search,
              onChanged: (v) =>
                  setState(() => _query = _query.copyWith(text: v)),
              style: TextStyle(fontSize: 13, color: p.text),
              decoration: InputDecoration(
                isDense: true,
                hintText: '名前・パス・PID で探す',
                hintStyle: TextStyle(fontSize: 13, color: p.textMuted),
                prefixIcon: Icon(Icons.search, size: 16, color: p.textMuted),
                prefixIconConstraints: const BoxConstraints(minWidth: 30),
                filled: true,
                fillColor: p.surface,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide(color: p.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide(color: p.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide(color: p.accent),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          FilterChip(
            label: const Text('自分のプロセスだけ'),
            labelStyle: TextStyle(fontSize: 12, color: p.textSecondary),
            selected: _query.onlyMine,
            showCheckmark: true,
            checkmarkColor: p.accentText,
            selectedColor: p.accentSoft,
            backgroundColor: p.surface,
            side: BorderSide(color: p.border),
            visualDensity: VisualDensity.compact,
            onSelected: (v) =>
                setState(() => _query = _query.copyWith(onlyMine: v)),
          ),
          const Spacer(),
          Text(
            shown == total ? '$total 件' : '$shown / $total 件',
            style: TextStyle(fontSize: 12, color: p.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _header(SumiPalette p) {
    return SizedBox(
      height: 26,
      child: Row(
        children: [
          const SizedBox(width: 14),
          Expanded(child: _cell(_name, _headerCell(p, _name))),
          for (final c in _view.cols)
            SizedBox(width: c.width, child: _cell(c, _headerCell(p, c))),
          const SizedBox(width: 14),
        ],
      ),
    );
  }

  Widget _headerCell(SumiPalette p, _Col c) {
    final active = _query.sort == c.sort;
    final cell = InkWell(
      onTap: () => setState(() => _query = _query.toggle(c.sort)),
      child: Row(
        mainAxisAlignment: c.right
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          Text(
            c.label,
            style: TextStyle(
              fontSize: 11.5,
              color: active ? p.text : p.textMuted,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          if (active)
            Icon(
              _query.descending ? Icons.arrow_drop_down : Icons.arrow_drop_up,
              size: 16,
              color: p.textSecondary,
            ),
        ],
      ),
    );
    return c.hint == null ? cell : Tooltip(message: c.hint, child: cell);
  }

  Widget _cell(_Col c, Widget child) {
    final aligned = Align(
      alignment: c.right ? Alignment.centerRight : Alignment.centerLeft,
      child: child,
    );
    final padded = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: aligned,
    );
    return padded;
  }

  Widget _row(SumiPalette p, Guest g, int i, DateTime now) {
    final isSelected = g.pid == _selected;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        _focus.requestFocus();
        setState(() => _selected = g.pid);
      },
      onDoubleTap: () => _dismiss(g),
      child: Container(
        color: isSelected
            ? p.selection
            : i.isOdd
            ? p.surface.withValues(alpha: 0.45)
            : null,
        child: Row(
          children: [
            const SizedBox(width: 14),
            Expanded(
              child: _cell(
                _name,
                Tooltip(
                  message: g.path.isEmpty ? g.name : g.path,
                  waitDuration: const Duration(milliseconds: 600),
                  child: Text(
                    g.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: p.text),
                  ),
                ),
              ),
            ),
            for (final c in _view.cols)
              SizedBox(
                width: c.width,
                child: _cell(
                  c,
                  Text(
                    c.text(g, now) ?? '—',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _style(p, g, c, now),
                  ),
                ),
              ),
            const SizedBox(width: 14),
          ],
        ),
      ),
    );
  }

  TextStyle _style(SumiPalette p, Guest g, _Col c, DateTime now) {
    if (c.sort == GuestSort.cpu) {
      return monoStyle(
        g.cpu >= 80 ? p.failure : (g.cpu >= 25 ? p.warning : p.text),
        fontSize: 12,
        weight: g.cpu >= 25 ? FontWeight.w500 : null,
      );
    }
    final text = c.text(g, now);
    final quiet = text == null || text == '0 B/s' || c.sort == GuestSort.user;
    return monoStyle(quiet ? p.textMuted : p.textSecondary, fontSize: 12);
  }

  Widget _viewBar(SumiPalette p) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
    child: Row(
      children: [
        for (final v in _views)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: Text(v.label),
              labelStyle: TextStyle(
                fontSize: 12,
                color: v == _view ? p.accentText : p.textSecondary,
              ),
              selected: v == _view,
              showCheckmark: false,
              selectedColor: p.accentSoft,
              backgroundColor: p.surface,
              side: BorderSide(color: p.border),
              visualDensity: VisualDensity.compact,
              onSelected: (_) => setState(() {
                _view = v;
                _query = _query.copyWith(sort: v.sort, descending: true);
              }),
            ),
          ),
      ],
    ),
  );

  Widget _footer(SumiPalette p, Guest? g) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Expanded(
            child: g == null
                ? Text(
                    'プロセスを選んで終了できます（⌫、⌥ を押しながらで強制終了）',
                    style: TextStyle(fontSize: 12, color: p.textMuted),
                  )
                : Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: g.name,
                          style: minchoStyle(
                            p.text,
                            fontSize: 13.5,
                            weight: FontWeight.w600,
                          ),
                        ),
                        TextSpan(
                          text: '   PID ${g.pid} · 親 ${g.ppid}   ${g.path}',
                          style: monoStyle(p.textMuted, fontSize: 11.5),
                        ),
                      ],
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: g == null ? null : () => _dismiss(g),
            style: OutlinedButton.styleFrom(
              foregroundColor: p.failure,
              side: BorderSide(
                color: g == null ? p.border : p.failure.withValues(alpha: 0.6),
              ),
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('終了'),
          ),
        ],
      ),
    );
  }
}
