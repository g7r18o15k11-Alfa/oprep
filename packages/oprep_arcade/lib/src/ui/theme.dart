import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

/// OPrep गेम-रूप के रंग (दौर 2, 19 दिसं 2026; साझा package oprep_style का G):
/// गहरा नीला #07090F, मुख्य रंग सुनहरा। पुराना नाम `lime` = अब मुख्य सुनहरा।
class AC {
  AC._();
  static const bg = G.bg;
  static const page = G.page;
  static const card = G.s1;
  static const card2 = Duo(0xFF0D1122, 0xFFFBF5E6, 0xFFF3F6FA);
  static const line = G.line;
  static const lime = G.gold1;
  static const limeDark = Duo(0xFF2A1F05, 0xFFFFF2C9, 0xFFE6EEFA);
  static const text = G.text;
  static const muted = G.muted;
  static const faint = G.faint;
  static const green = Duo(0xFF4ADE80, 0xFF14753B, 0xFF157A3C);
  static const greenBg = Duo(0xFF0F1F15, 0xFFE1F3E5, 0xFFE6F4EB);
  static const yellow = Duo(0xFFFACC15, 0xFF8A5E00, 0xFF1457B8);
  static const yellowBg = Duo(0xFF211B0A, 0xFFFFF2C9, 0xFFE6EEFA);
  static const red = Duo(0xFFF87171, 0xFFC62828);
  static const redText = Duo(0xFFFF9A9A, 0xFFB3261E, 0xFFC02020);
  static const redBg = Duo(0xFF220E10, 0xFFFDE6E3, 0xFFFDEBEA);
  static const orange = Duo(0xFFFFB36B, 0xFFA84B00, 0xFF1457B8);
  static const orangeBg = Duo(0xFF2A1A0C, 0xFFFFE8D1, 0xFFE6EEFA);
  static const blue = Duo(0xFF7AB8FF, 0xFF1D5FB8, 0xFF1457B8);
  static const blueBg = Duo(0xFF0E1A2A, 0xFFE2EDFB, 0xFFE6EEFA);
  static const purple = Duo(0xFFB394FF, 0xFF6B46C9, 0xFF1457B8);
  static const purpleBg = Duo(0xFF1B1430, 0xFFECE6FB, 0xFFE6EEFA);
  static const pink = Duo(0xFFFF8FC7, 0xFFB91C6B, 0xFF1457B8);
  static const teal = Duo(0xFF5EEAD4, 0xFF0B746A, 0xFF1457B8);
  static const gold = Duo(0xFFF5C451, 0xFF875800, 0xFF1457B8);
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
  scaffoldBackgroundColor: AC.page,
  colorScheme: const ColorScheme.dark(
    primary: G.gold2,
    onPrimary: G.onGold,
    secondary: G.gold2,
    onSecondary: G.onGold,
    surface: AC.card,
    onSurface: AC.text,
    error: AC.red,
  ),
);
