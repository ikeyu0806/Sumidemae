import 'package:material_ui/material_ui.dart';

/// Sumidemae's colors. The room (生成り・木肌・抹茶) follows Temae and
/// Chanoma; the hearth adds charcoal, ember, ash and the wooden frame.
class SumiPalette {
  const SumiPalette({
    required this.brightness,
    required this.paper,
    required this.fiber,
    required this.ink,
    required this.seat,
    required this.surface,
    required this.border,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentSoft,
    required this.accentText,
    required this.failure,
    required this.failureBg,
    required this.warning,
    required this.warningBg,
    required this.selection,
    required this.charcoal,
    required this.ember,
    required this.emberHot,
    required this.ash,
    required this.robuchi,
    required this.water,
    required this.iron,
    required this.ironLight,
    required this.seriesA,
    required this.seriesB,
  });

  final Brightness brightness;

  /// 和紙: the window behind everything.
  final Color paper;
  final Color fiber;

  /// 墨: the brand and the selected tab's rule.
  final Color ink;

  /// The selected row.
  final Color seat;
  final Color surface;
  final Color border;
  final Color text;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentSoft;
  final Color accentText;

  /// 弁柄: something failed, or the room is in trouble.
  final Color failure;
  final Color failureBg;

  /// 柿: needs your eyes.
  final Color warning;
  final Color warningBg;
  final Color selection;

  /// 炭: an idle core.
  final Color charcoal;

  /// おこった炭: a busy core, then a core at its limit.
  final Color ember;
  final Color emberHot;

  /// 灰: the bed of the hearth.
  final Color ash;

  /// 炉縁: the wooden frame of the hearth.
  final Color robuchi;

  /// 水指の水.
  final Color water;

  /// 釜の鉄.
  final Color iron;
  final Color ironLight;

  /// 藍 and 朽葉: the two lines of a chart. Picked to stay apart for color-blind
  /// readers on [surface]; not for states, which are [warning] and [failure].
  final Color seriesA;
  final Color seriesB;

  static SumiPalette of(BuildContext context) =>
      MediaQuery.platformBrightnessOf(context) == Brightness.dark ? night : day;

  bool get isDark => brightness == Brightness.dark;

  /// The color of a core burning at [load] (0–1).
  Color emberFor(double load) {
    final t = load.clamp(0.0, 1.0);
    if (t < 0.7) return Color.lerp(charcoal, ember, t / 0.7)!;
    return Color.lerp(ember, emberHot, (t - 0.7) / 0.3)!;
  }

  static const SumiPalette day = SumiPalette(
    brightness: Brightness.light,
    paper: Color(0xFFEBE5D8),
    fiber: Color(0xFF8C7B60),
    ink: Color(0xFF2E2B26),
    seat: Color(0xFFF1EBDD),
    surface: Color(0xFFFAF7F0),
    border: Color(0xFFD9D0C0),
    text: Color(0xFF232A22),
    textSecondary: Color(0xFF524F49),
    textMuted: Color(0xFF85827B),
    accent: Color(0xFF9AAA8C),
    accentSoft: Color(0xFFDDE4D5),
    accentText: Color(0xFF33462C),
    failure: Color(0xFF9C4A35),
    failureBg: Color(0xFFF4E6E0),
    warning: Color(0xFFA0642B),
    warningBg: Color(0xFFF6EADB),
    selection: Color(0xFFEFE3CC),
    charcoal: Color(0xFF3A3632),
    ember: Color(0xFFC0583A),
    emberHot: Color(0xFFE8893F),
    ash: Color(0xFFD8D1C4),
    robuchi: Color(0xFF8A6A48),
    water: Color(0xFF6F928B),
    iron: Color(0xFF3A3B38),
    ironLight: Color(0xFF55564F),
    seriesA: Color(0xFF2B6CA3),
    seriesB: Color(0xFFB5652A),
  );

  static const SumiPalette night = SumiPalette(
    brightness: Brightness.dark,
    paper: Color(0xFF191C18),
    fiber: Color(0xFFB8AE97),
    ink: Color(0xFFE6E1D3),
    seat: Color(0xFF2F352D),
    surface: Color(0xFF262B25),
    border: Color(0xFF3A4138),
    text: Color(0xFFE3E6DC),
    textSecondary: Color(0xFFB4B8AC),
    textMuted: Color(0xFF8B9083),
    accent: Color(0xFF8FA27E),
    accentSoft: Color(0xFF34402F),
    accentText: Color(0xFFC9DDB6),
    failure: Color(0xFFE09378),
    failureBg: Color(0xFF3D2620),
    warning: Color(0xFFE0A35C),
    warningBg: Color(0xFF3D2E1E),
    selection: Color(0xFF4A4333),
    charcoal: Color(0xFF151513),
    ember: Color(0xFFC85A3A),
    emberHot: Color(0xFFF09A4C),
    ash: Color(0xFF45423C),
    robuchi: Color(0xFF6B5238),
    water: Color(0xFF6E9A92),
    iron: Color(0xFF111210),
    ironLight: Color(0xFF3C3D38),
    seriesA: Color(0xFF5796CF),
    seriesB: Color(0xFFC77F3A),
  );
}
