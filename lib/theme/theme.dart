import 'package:material_ui/material_ui.dart';

import 'palette.dart';

/// Bundled fonts (assets/fonts, SIL OFL).
const String kMonoFontFamily = 'JetBrainsMonoNL';
const List<String> kMonoFontFallback = ['ZenKakuGothicNew', 'Hiragino Sans'];
const String kUiFontFamily = 'ZenKakuGothicNew';
const List<String> kUiFontFallback = ['Hiragino Sans'];

/// 明朝 for names and the brand. Hiragino Mincho ships with macOS.
const String kMinchoFamily = 'Hiragino Mincho ProN';
const List<String> kMinchoFallback = ['YuMincho', 'ZenKakuGothicNew'];

TextStyle monoStyle(Color color, {double fontSize = 12, FontWeight? weight}) =>
    TextStyle(
      fontFamily: kMonoFontFamily,
      fontFamilyFallback: kMonoFontFallback,
      fontSize: fontSize,
      fontWeight: weight,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

TextStyle minchoStyle(
  Color color, {
  double fontSize = 14,
  FontWeight? weight,
  double? letterSpacing,
}) => TextStyle(
  fontFamily: kMinchoFamily,
  fontFamilyFallback: kMinchoFallback,
  fontSize: fontSize,
  fontWeight: weight,
  letterSpacing: letterSpacing,
  color: color,
);

ThemeData buildTheme(SumiPalette p) {
  final scheme = p.isDark ? ColorScheme.dark : ColorScheme.light;
  final base = ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    fontFamily: kUiFontFamily,
    fontFamilyFallback: kUiFontFallback,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    fontFamily: kUiFontFamily,
    fontFamilyFallback: kUiFontFallback,
    scaffoldBackgroundColor: p.paper,
    colorScheme: scheme(
      primary: p.accentText,
      onPrimary: p.surface,
      secondary: p.accent,
      surface: p.surface,
      onSurface: p.text,
      outline: p.border,
    ),
    dividerColor: p.border,
    textTheme: base.textTheme.apply(bodyColor: p.text, displayColor: p.text),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.accentText,
      selectionColor: p.selection,
    ),
    tooltipTheme: TooltipThemeData(
      textStyle: TextStyle(fontSize: 12, color: p.surface),
      decoration: BoxDecoration(
        color: p.textSecondary,
        borderRadius: BorderRadius.circular(6),
      ),
    ),
  );
}
