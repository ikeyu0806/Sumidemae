import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../probe/guest_query.dart';
import '../probe/models.dart';
import '../probe/probe.dart';
import '../theme/palette.dart';
import '../theme/theme.dart';
import 'dismiss.dart';

class _Col {
  const _Col(this.label, this.sort, this.width, {this.right = true});
  final String label;
  final GuestSort sort;
  final double? width; // null = takes the rest
  final bool right;
}

const _cols = [
  _Col('名前', GuestSort.name, null, right: false),
  _Col('CPU %', GuestSort.cpu, 72),
  _Col('メモリ', GuestSort.memory, 88),
  _Col('スレッド', GuestSort.threads, 64),
  _Col('滞在', GuestSort.since, 64),
  _Col('PID', GuestSort.pid, 72),
  _Col('持ち主', GuestSort.user, 112, right: false),
];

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
            label: const Text('自分の客だけ'),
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
            shown == total ? '$total 人' : '$shown / $total 人',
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
          for (final c in _cols) _cell(c, _headerCell(p, c)),
          const SizedBox(width: 14),
        ],
      ),
    );
  }

  Widget _headerCell(SumiPalette p, _Col c) {
    final active = _query.sort == c.sort;
    return InkWell(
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
    return c.width == null
        ? Expanded(child: padded)
        : SizedBox(width: c.width, child: padded);
  }

  Widget _row(SumiPalette p, Guest g, int i, DateTime now) {
    final isSelected = g.pid == _selected;
    final hot = g.cpu >= 80;
    final num = monoStyle(p.textSecondary, fontSize: 12);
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
            _cell(
              _cols[0],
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
            _cell(
              _cols[1],
              Text(
                formatPercent(g.cpu),
                style: monoStyle(
                  hot ? p.failure : (g.cpu >= 25 ? p.warning : p.text),
                  fontSize: 12,
                  weight: g.cpu >= 25 ? FontWeight.w500 : null,
                ),
              ),
            ),
            _cell(_cols[2], Text(formatBytes(g.memory), style: num)),
            _cell(
              _cols[3],
              Text(g.threads > 0 ? '${g.threads}' : '—', style: num),
            ),
            _cell(_cols[4], Text(formatSince(g.started, now), style: num)),
            _cell(_cols[5], Text('${g.pid}', style: num)),
            _cell(
              _cols[6],
              Text(
                g.user,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: p.textMuted),
              ),
            ),
            const SizedBox(width: 14),
          ],
        ),
      ),
    );
  }

  Widget _footer(SumiPalette p, Guest? g) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Expanded(
            child: g == null
                ? Text(
                    '客を選ぶと、お引き取り願えます（⌫ でも。⌥ を押しながらだと SIGKILL）',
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
            child: const Text('お引き取り願う'),
          ),
        ],
      ),
    );
  }
}
