import 'package:material_ui/material_ui.dart';

import '../../../shared/probe/history.dart';
import '../../../shared/probe/models.dart';
import '../../../shared/probe/probe.dart';
import '../../../shared/theme/palette.dart';
import '../../../shared/theme/theme.dart';
import '../../../shared/utils/format.dart';
import 'trend_chart.dart';

/// The state of the machine at a glance: network, disk, CPU and GPU over
/// time, then storage, power and the system.
class Overview extends StatelessWidget {
  const Overview({super.key, required this.sampler});

  final Sampler sampler;

  static const double _gap = 12;
  static const double _height = 262;

  @override
  Widget build(BuildContext context) {
    final p = SumiPalette.of(context);
    return ListenableBuilder(
      listenable: sampler,
      builder: (context, _) {
        final s = sampler.snapshot;
        final points = sampler.history.points;
        final cards = [
          _network(p, s, points),
          _disk(p, s, points),
          _processors(p, s, points),
          _memory(p, s, points),
          _storage(p, s.machine.volumes),
          _power(p, s),
          _system(p, s),
        ];
        return LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth >= 840 ? 3 : 2;
            return GridView.builder(
              padding: const EdgeInsets.all(_gap),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: _gap,
                crossAxisSpacing: _gap,
                mainAxisExtent: _height,
              ),
              itemCount: cards.length,
              itemBuilder: (context, i) => cards[i],
            );
          },
        );
      },
    );
  }

  // MARK: - Cards

  Widget _network(SumiPalette p, Snapshot s, List<HistoryPoint> points) {
    final m = s.machine;
    final link = m.link;
    final signal = link?.rssi;
    String ops(double? v) => v == null ? '—' : '${v.round()}';
    return _card(
      p,
      'ネットワーク',
      link == null ? 'オフライン' : link.name,
      noteColor: link == null && points.isNotEmpty ? p.warning : null,
      [
        _legend(p, [
          ('受信', p.seriesA, formatRate(m.rx)),
          ('送信', p.seriesB, formatRate(m.tx)),
        ]),
        Expanded(
          child: _chart(
            p,
            points,
            [
              TrendSeries('受信', p.seriesA, [for (final x in points) x.rx]),
              TrendSeries('送信', p.seriesB, [for (final x in points) x.tx]),
            ],
            formatRate,
            floor: 10 * 1024,
          ),
        ),
        const SizedBox(height: 8),
        if (link != null)
          _line(p, 'IP アドレス', link.address.isEmpty ? '—' : link.address),
        if (signal != null)
          _line(
            p,
            '電波',
            '${_signal(signal)}（$signal dBm'
                '${link?.mbps == null ? '' : '、${link!.mbps!.round()} Mbps'}）',
          ),
        _line(p, 'パケット（毎秒）', '受信 ${ops(m.rxPackets)}、送信 ${ops(m.txPackets)}'),
        ..._top(p, s.guests, (g) => g.net),
      ],
    );
  }

  Widget _disk(SumiPalette p, Snapshot s, List<HistoryPoint> points) {
    final m = s.machine;
    String ops(double? v) => v == null ? '—' : '${v.round()}';
    return _card(p, 'ディスク', '読み書き', [
      _legend(p, [
        ('読み込み', p.seriesA, formatRate(m.read)),
        ('書き込み', p.seriesB, formatRate(m.write)),
      ]),
      Expanded(
        child: _chart(
          p,
          points,
          [
            TrendSeries('読み込み', p.seriesA, [for (final x in points) x.read]),
            TrendSeries('書き込み', p.seriesB, [for (final x in points) x.write]),
          ],
          formatRate,
          floor: 1024 * 1024,
        ),
      ),
      const SizedBox(height: 8),
      _line(p, '回数（毎秒）', '読み込み ${ops(m.readOps)}、書き込み ${ops(m.writeOps)}'),
      ..._top(p, s.guests, (g) => g.disk),
    ]);
  }

  Widget _processors(SumiPalette p, Snapshot s, List<HistoryPoint> points) {
    final gpu = s.machine.gpuLoad;
    return _card(p, 'CPU と GPU', '使用率', [
      _legend(p, [
        ('CPU', p.seriesA, _percent(s.averageLoad)),
        ('GPU', p.seriesB, gpu == null ? '—' : _percent(gpu)),
      ]),
      Expanded(
        child: _chart(
          p,
          points,
          [
            TrendSeries('CPU', p.seriesA, [for (final x in points) x.cpu]),
            TrendSeries('GPU', p.seriesB, [for (final x in points) x.gpu]),
          ],
          _percent,
          max: 1,
        ),
      ),
      const SizedBox(height: 8),
      _line(
        p,
        'CPU の内訳',
        'ユーザー ${_percent(s.cpuUser)}、システム ${_percent(s.cpuSystem)}',
      ),
      _line(p, 'アイドル', _percent((1 - s.cpuUser - s.cpuSystem).clamp(0, 1))),
      _line(
        p,
        '平均負荷',
        s.machine.loadAverage.map((v) => v.toStringAsFixed(1)).join(' / '),
        hint: '実行を待つものも含めた処理の数。1 分、5 分、15 分の平均',
      ),
      _line(p, 'GPU のメモリ', formatBytes(s.machine.gpuMemory)),
    ]);
  }

  Widget _memory(SumiPalette p, Snapshot s, List<HistoryPoint> points) {
    final m = s.memory;
    final (word, color) = switch (m.pressure) {
      Pressure.normal => ('余裕あり', null),
      Pressure.warn => ('やや逼迫', p.warning),
      Pressure.critical => ('逼迫', p.failure),
    };
    return _card(p, 'メモリ', word, noteColor: color, [
      _legend(p, [
        ('使用済み', p.seriesA, formatBytes(m.used)),
        ('圧縮', p.seriesB, formatBytes(m.compressed)),
      ]),
      Expanded(
        child: _chart(
          p,
          points,
          [
            TrendSeries('使用済み', p.seriesA, [for (final x in points) x.memory]),
            TrendSeries('圧縮', p.seriesB, [
              for (final x in points) x.compressed,
            ]),
          ],
          (v) => formatBytes(v.round()),
          max: m.total > 0 ? m.total.toDouble() : null,
        ),
      ),
      const SizedBox(height: 8),
      _line(p, '物理メモリ', formatBytes(m.total)),
      _line(p, 'アプリ', formatBytes(m.app)),
      _line(p, '固定', formatBytes(m.wired), hint: 'システムが使い、圧縮もスワップもできない量'),
      _line(p, 'キャッシュ', formatBytes(m.cached), hint: '必要になればすぐ空けられる量'),
      _line(p, 'スワップ使用', formatBytes(m.swapUsed)),
    ]);
  }

  Widget _storage(SumiPalette p, List<Volume> volumes) {
    return _card(p, 'ストレージ', '', [
      const SizedBox(height: 2),
      Expanded(
        child: volumes.isEmpty
            ? const SizedBox.shrink()
            : ListView(children: [for (final v in volumes) _volume(p, v)]),
      ),
    ]);
  }

  Widget _volume(SumiPalette p, Volume v) {
    final color = v.isFull
        ? p.failure
        : v.isNearlyFull
        ? p.warning
        : null;
    final word = v.isFull
        ? '　残りわずか'
        : v.isNearlyFull
        ? '　少なめ'
        : '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Tooltip(
        message: v.path,
        waitDuration: const Duration(milliseconds: 600),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              v.name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: p.text),
            ),
            const SizedBox(height: 2),
            Text(
              '空き ${formatBytes(v.free)}$word',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: color ?? p.text,
              ),
            ),
            const SizedBox(height: 6),
            _bar(p, v.usedFraction, color),
            const SizedBox(height: 4),
            Text(
              '${formatBytes(v.total)} のうち ${formatBytes(v.used)} 使用'
              '（${_percent(v.usedFraction)}）',
              style: TextStyle(fontSize: 11, color: p.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _power(SumiPalette p, Snapshot s) {
    final b = s.machine.battery;
    final awake = [
      for (final g in s.guests)
        if (g.keepsAwake) g.name,
    ];
    final sleep = _line(
      p,
      'スリープを防止',
      awake.isEmpty ? 'なし' : awake.join('、'),
      hint: awake.isEmpty ? null : awake.join('、'),
    );
    if (b == null) {
      return _card(p, '電源', '', [_line(p, 'バッテリー', 'なし'), sleep]);
    }
    final low = !b.plugged && b.charge <= 0.2;
    final status = b.charging
        ? '充電中'
        : b.plugged
        ? '電源に接続'
        : 'バッテリーで動作';
    return _card(p, '電源', status, [
      const SizedBox(height: 4),
      Text(
        'バッテリー ${_percent(b.charge)}${low ? '　残りわずか' : ''}',
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: low ? p.warning : p.text,
        ),
      ),
      const SizedBox(height: 6),
      _bar(p, b.charge, low ? p.warning : null),
      const SizedBox(height: 12),
      if (b.minutes != null && (b.charging || !b.plugged))
        _line(p, b.charging ? '満充電まで' : '残り時間', formatMinutes(b.minutes!)),
      if (b.watts != null)
        _line(
          p,
          '消費電力',
          '${b.watts!.toStringAsFixed(1)} W',
          hint: 'Mac 全体が使っている電力',
        ),
      if (b.celsius != null)
        _line(p, 'バッテリーの温度', '${b.celsius!.toStringAsFixed(1)} ℃'),
      if (b.health != null)
        _line(p, '最大容量', _percent(b.health!), hint: '新品のときの容量に対する、今の容量の割合'),
      if (b.cycles != null) _line(p, '充放電回数', '${b.cycles} 回'),
      sleep,
    ]);
  }

  Widget _system(SumiPalette p, Snapshot s) {
    final m = s.machine;
    final mem = s.memory;
    final now = sampler.updatedAt ?? DateTime.now();
    return _card(p, 'システム', '', [
      const SizedBox(height: 4),
      _line(p, 'チップ', m.chip.isEmpty ? '—' : m.chip),
      _line(p, 'OS', m.os.isEmpty ? '—' : m.os),
      _line(p, '起動してから', formatSince(m.booted, now)),
      _line(p, 'プロセス', '${s.guests.length} 件'),
      _line(p, 'スレッド', '${s.threads}'),
      _line(
        p,
        'スワップ',
        '読み込み ${formatRate(mem.swapInRate)}、書き込み ${formatRate(mem.swapOutRate)}',
        hint: 'メモリが足りず、ディスクとやり取りしている量',
      ),
      _line(
        p,
        '起動後の通信量',
        '受信 ${formatBytes(m.rxTotal)}、送信 ${formatBytes(m.txTotal)}',
      ),
      _line(
        p,
        'ディスクの累計',
        '読み込み ${formatBytes(m.readTotal)}、書き込み ${formatBytes(m.writeTotal)}',
      ),
    ]);
  }

  // MARK: - Pieces

  static String _percent(double v) => '${(v * 100).round()}%';

  static String _signal(int dbm) => dbm >= -60
      ? '強い'
      : dbm >= -70
      ? 'ふつう'
      : '弱い';

  Widget _card(
    SumiPalette p,
    String title,
    String note,
    List<Widget> children, {
    Color? noteColor,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                title,
                style: minchoStyle(
                  p.ink,
                  fontSize: 14,
                  weight: FontWeight.w600,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  note,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: noteColor ?? p.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ...children,
        ],
      ),
    );
  }

  Widget _legend(SumiPalette p, List<(String, Color, String)> items) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          for (final (label, color, value) in items)
            Expanded(
              child: Row(
                children: [
                  SeriesKey(color: color),
                  Text(
                    '$label ',
                    style: TextStyle(fontSize: 11, color: p.textMuted),
                  ),
                  Flexible(
                    child: Text(
                      value,
                      overflow: TextOverflow.ellipsis,
                      style: monoStyle(
                        p.text,
                        fontSize: 12.5,
                        weight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _chart(
    SumiPalette p,
    List<HistoryPoint> points,
    List<TrendSeries> series,
    String Function(double) format, {
    double? max,
    double floor = 0,
  }) => TrendChart(
    series: series,
    times: [for (final x in points) x.at],
    capacity: sampler.history.capacity,
    format: format,
    palette: p,
    max: max,
    floor: floor,
  );

  /// The three processes with the highest [rate], when any is doing much.
  List<Widget> _top(
    SumiPalette p,
    List<Guest> guests,
    double? Function(Guest) rate,
  ) {
    final busy = [
      for (final g in guests)
        if ((rate(g) ?? 0) >= 1) g,
    ]..sort((a, b) => rate(b)!.compareTo(rate(a)!));
    return [
      for (var i = 0; i < 3; i++)
        if (i < busy.length)
          _line(p, busy[i].name, formatRate(rate(busy[i])))
        else
          // Keeps the chart above from jumping in height.
          _line(p, '', ''),
    ];
  }

  Widget _line(SumiPalette p, String label, String value, {String? hint}) {
    final row = SizedBox(
      height: 20,
      child: Row(
        children: [
          Flexible(
            flex: 2,
            fit: FlexFit.tight,
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: p.textMuted),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 3,
            fit: FlexFit.tight,
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: monoStyle(p.textSecondary, fontSize: 11),
            ),
          ),
        ],
      ),
    );
    return hint == null
        ? row
        : Tooltip(
            message: hint,
            waitDuration: const Duration(milliseconds: 600),
            child: row,
          );
  }

  Widget _bar(SumiPalette p, double fraction, Color? color) => ClipRRect(
    borderRadius: BorderRadius.circular(4),
    child: LinearProgressIndicator(
      value: fraction,
      minHeight: 8,
      backgroundColor: p.border,
      color: color ?? p.seriesA,
    ),
  );
}
