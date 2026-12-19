import 'package:material_ui/material_ui.dart';

/// OPrep colours (same values as the app's `C`): dark #0B0E14 + lime #C9F24D.
class AC {
  AC._();
  static const bg = Color(0xFF0B0E14);
  static const card = Color(0xFF151A23);
  static const card2 = Color(0xFF0F131A);
  static const line = Color(0xFF2A3140);
  static const lime = Color(0xFFC9F24D);
  static const limeDark = Color(0xFF1C2410);
  static const text = Color(0xFFF2F4F7);
  static const muted = Color(0xFFA7AFBC);
  static const faint = Color(0xFF7F8796);
  static const green = Color(0xFF4ADE80);
  static const greenBg = Color(0xFF0F1F15);
  static const yellow = Color(0xFFFACC15);
  static const yellowBg = Color(0xFF211B0A);
  static const red = Color(0xFFF87171);
  static const redText = Color(0xFFFF9A9A);
  static const redBg = Color(0xFF220E10);
  static const orange = Color(0xFFFFB36B);
  static const orangeBg = Color(0xFF2A1A0C);
  static const blue = Color(0xFF7AB8FF);
  static const blueBg = Color(0xFF0E1A2A);
  static const purple = Color(0xFFB394FF);
  static const purpleBg = Color(0xFF1B1430);
  static const pink = Color(0xFFFF8FC7);
  static const teal = Color(0xFF5EEAD4);
  static const gold = Color(0xFFF5C451);
}

TextStyle numStyle(double size, {Color color = AC.text, FontWeight weight = FontWeight.w700}) => TextStyle(
  fontFamily: 'SpaceGrotesk',
  fontFamilyFallback: const ['Mukta', 'NotoColorEmoji', 'NotoEmojiTest', 'NotoSymbolsTest'],
  fontSize: size,
  fontWeight: weight,
  fontVariations: [FontVariation('wght', weight.value.toDouble())],
  color: color,
  height: 1.1,
);

const kFont = 'Mukta';
const h1 = TextStyle(fontFamily: kFont, fontFamilyFallback: ['SpaceGrotesk', 'NotoColorEmoji', 'NotoEmojiTest', 'NotoSymbolsTest'], fontSize: 24, fontWeight: FontWeight.w800, color: AC.text, height: 1.2);
const h2 = TextStyle(fontFamily: kFont, fontFamilyFallback: ['SpaceGrotesk', 'NotoColorEmoji', 'NotoEmojiTest', 'NotoSymbolsTest'], fontSize: 18, fontWeight: FontWeight.w800, color: AC.text, height: 1.25);
const h3 = TextStyle(fontFamily: kFont, fontFamilyFallback: ['SpaceGrotesk', 'NotoColorEmoji', 'NotoEmojiTest', 'NotoSymbolsTest'], fontSize: 16, fontWeight: FontWeight.w800, color: AC.text, height: 1.3);
const body = TextStyle(fontFamily: kFont, fontFamilyFallback: ['SpaceGrotesk', 'NotoColorEmoji', 'NotoEmojiTest', 'NotoSymbolsTest'], fontSize: 15, fontWeight: FontWeight.w600, color: AC.text, height: 1.35);
const small = TextStyle(fontFamily: kFont, fontFamilyFallback: ['SpaceGrotesk', 'NotoColorEmoji', 'NotoEmojiTest', 'NotoSymbolsTest'], fontSize: 13, fontWeight: FontWeight.w400, color: AC.muted, height: 1.35);
const tiny = TextStyle(fontFamily: kFont, fontFamilyFallback: ['SpaceGrotesk', 'NotoColorEmoji', 'NotoEmojiTest', 'NotoSymbolsTest'], fontSize: 12, fontWeight: FontWeight.w400, color: AC.faint, height: 1.3);

/// Theme used when the arcade is shown outside the host theme (tests, previews).
ThemeData arcadeTheme() => ThemeData(
  brightness: Brightness.dark,
  useMaterial3: true,
  fontFamily: kFont,
  fontFamilyFallback: const ['SpaceGrotesk', 'NotoColorEmoji', 'NotoEmojiTest', 'NotoSymbolsTest'],
  scaffoldBackgroundColor: AC.bg,
  colorScheme: const ColorScheme.dark(
    primary: AC.lime,
    onPrimary: AC.bg,
    secondary: AC.lime,
    onSecondary: AC.bg,
    surface: AC.card,
    onSurface: AC.text,
    error: AC.red,
  ),
);
