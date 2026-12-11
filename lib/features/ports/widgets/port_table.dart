import 'package:material_ui/material_ui.dart';

import '../../../shared/probe/models.dart';
import '../../../shared/probe/probe.dart';
import '../../../shared/theme/palette.dart';
import '../../../shared/theme/theme.dart';
import '../../../shared/widgets/dismiss.dart';

/// TCP ports in LISTEN, and the guest keeping each one.
class PortTable extends StatelessWidget {
  const PortTable({super.key, required this.sampler});

  final Sampler sampler;

  @override
  Widget build(BuildContext context) {
    final p = SumiPalette.of(context);
    return ListenableBuilder(
      listenable: sampler,
      builder: (context, _) {
        final ports = sampler.ports;
        final guests = {for (final g in sampler.snapshot.guests) g.pid: g};
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: Text(
                '開いているポート ${ports.length} 件　· 柿色は他のマシンからも接続できます',
                style: TextStyle(fontSize: 12, color: p.textMuted),
              ),
            ),
            _header(p),
            Divider(height: 1, color: p.border),
            Expanded(
              child: ports.isEmpty
                  ? Center(
                      child: Text(
                        '開いているポートはありません',
                        style: minchoStyle(p.textMuted, fontSize: 14),
                      ),
                    )
                  : ListView.builder(
                      itemExtent: 34,
                      itemCount: ports.length,
                      itemBuilder: (context, i) =>
                          _row(context, p, ports[i], guests[ports[i].pid], i),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _header(SumiPalette p) {
    TextStyle s() => TextStyle(
      fontSize: 11.5,
      color: p.textMuted,
      fontWeight: FontWeight.w500,
    );
    return SizedBox(
      height: 26,
      child: Row(
        children: [
          const SizedBox(width: 14),
          SizedBox(width: 80, child: Text('ポート', style: s())),
          SizedBox(width: 150, child: Text('アドレス', style: s())),
          Expanded(child: Text('プロセス', style: s())),
          SizedBox(
            width: 72,
            child: Text('PID', style: s(), textAlign: TextAlign.right),
          ),
          const SizedBox(width: 16),
          SizedBox(width: 100, child: Text('ユーザー', style: s())),
          const SizedBox(width: 110),
          const SizedBox(width: 14),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    SumiPalette p,
    ListeningPort port,
    Guest? g,
    int i,
  ) {
    final open = port.isOpenToNetwork;
    return Container(
      color: i.isOdd ? p.surface.withValues(alpha: 0.45) : null,
      child: Row(
        children: [
          const SizedBox(width: 14),
          SizedBox(
            width: 80,
            child: Text(
              ':${port.port}',
              style: monoStyle(p.text, fontSize: 13, weight: FontWeight.w500),
            ),
          ),
          SizedBox(
            width: 150,
            child: Text(
              port.address,
              overflow: TextOverflow.ellipsis,
              style: monoStyle(
                open ? p.warning : p.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Tooltip(
              message: g?.path ?? port.command,
              waitDuration: const Duration(milliseconds: 600),
              child: Text(
                g?.name ?? port.command,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: p.text),
              ),
            ),
          ),
          SizedBox(
            width: 72,
            child: Text(
              '${port.pid}',
              textAlign: TextAlign.right,
              style: monoStyle(p.textSecondary, fontSize: 12),
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: 100,
            child: Text(
              port.user,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: p.textMuted),
            ),
          ),
          SizedBox(
            width: 110,
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: p.failure,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => askGuestToLeave(
                  context,
                  sampler: sampler,
                  pid: port.pid,
                  name: g?.name ?? port.command,
                  detail: '${port.address}:${port.port} を開いています',
                ),
                child: const Text('終了'),
              ),
            ),
          ),
          const SizedBox(width: 14),
        ],
      ),
    );
  }
}
