import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../probe/probe.dart';
import '../theme/palette.dart';
import '../theme/theme.dart';

/// 「お引き取り願う」: asks before sending SIGTERM (or SIGKILL with ⌥) to a
/// guest, then reports how it went. Returns true when the signal was sent.
Future<bool> askGuestToLeave(
  BuildContext context, {
  required Sampler sampler,
  required int pid,
  required String name,
  String? detail,
}) async {
  final p = SumiPalette.of(context);
  final force = HardwareKeyboard.instance.isAltPressed;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: p.border),
      ),
      title: Text(
        force ? 'すぐに帰ってもらいますか？' : 'お引き取り願いますか？',
        style: minchoStyle(p.text, fontSize: 17, weight: FontWeight.w600),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$name（PID $pid）',
            style: monoStyle(p.text, fontSize: 13, weight: FontWeight.w500),
          ),
          if (detail != null) ...[
            const SizedBox(height: 4),
            Text(detail, style: TextStyle(fontSize: 12, color: p.textMuted)),
          ],
          const SizedBox(height: 12),
          Text(
            force ? 'SIGKILL を送ります。片付けをする間もなく終わるので、保存していないものは失われます。' : 'SIGTERM を送ります。ふつうは片付けをしてから終わります。\n⌥ を押しながら選ぶと SIGKILL になります。',
            style: TextStyle(
              fontSize: 12.5,
              color: p.textSecondary,
              height: 1.6,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('やめる', style: TextStyle(color: p.textSecondary)),
        ),
        FilledButton(
          autofocus: true,
          style: FilledButton.styleFrom(
            backgroundColor: force ? p.failure : p.accentText,
            foregroundColor: p.surface,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(force ? 'すぐに帰す' : 'お引き取り願う'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await sampler.probe.signal(pid, force ? sigkill : sigterm);
    messenger.showSnackBar(_snack(p, '$name にお引き取り願いました'));
    await sampler.refresh();
    return true;
  } on PlatformException catch (e) {
    final why = e.code == 'errno1'
        ? '権限がありません（root や他のユーザーの客です）'
        : e.code == 'errno3'
        ? 'もう帰っていました'
        : e.message ?? e.code;
    messenger.showSnackBar(_snack(p, '$name に帰ってもらえませんでした：$why', failed: true));
    await sampler.refresh();
    return false;
  }
}

SnackBar _snack(SumiPalette p, String text, {bool failed = false}) => SnackBar(
  behavior: SnackBarBehavior.floating,
  width: 460,
  backgroundColor: failed ? p.failureBg : p.surface,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(8),
    side: BorderSide(color: failed ? p.failure : p.border),
  ),
  content: Text(
    text,
    style: TextStyle(color: failed ? p.failure : p.text, fontSize: 13),
  ),
);
