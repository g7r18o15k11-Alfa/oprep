import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

/// OPrep गेम-रूप के रंग (दौर 2, 19 दिसं 2026; साझा package oprep_style का G)।
/// पुराना नाम `lime` = अब मुख्य सुनहरा।
class AvatarColors {
  AvatarColors._();
  static const bg = G.bg;
  static const page = G.page;
  static const card = G.s1;
  static const card2 = Duo(0xFF0D1122, 0xFFFBF5E6, 0xFFFFFFFF);
  static const line = G.line;
  static const lime = G.gold1;
  static const limeDark = Duo(0xFF2A1F05, 0xFFFFF2C9, 0xFFE6EEFA);
  static const text = G.text;
  static const muted = G.muted;
  static const faint = G.faint;
  static const gold = Duo(0xFFF5C542, 0xFF875800, 0xFF1457B8);
  static const goldDeep = Duo(0xFFB8860B, 0xFF875800, 0xFF1457B8);
  static const yellowText = Duo(0xFFF5D06B, 0xFF7A5200, 0xFF1457B8);
  static const red = Duo(0xFFF87171, 0xFFC62828);
  static const orange = Duo(0xFFFFB36B, 0xFFA84B00, 0xFF1457B8);

  /// Font families supplied by the host app (Mukta for text, SpaceGrotesk for numbers).
  static const textFont = 'Mukta';
  static const numFont = 'SpaceGrotesk';
}

/// Text styles used inside the package (fonts come from the host app).
class AvatarText {
  AvatarText._();
  static TextStyle t(double size, {FontWeight weight = FontWeight.w600, Color color = AvatarColors.text, double height = 1.3}) =>
      TextStyle(fontFamily: AvatarColors.textFont, fontSize: size, fontWeight: weight, color: color, height: height);

  static TextStyle num(double size, {Color color = AvatarColors.text}) => TextStyle(
        fontFamily: AvatarColors.numFont,
        fontFamilyFallback: const [AvatarColors.textFont],
        fontSize: size,
        fontWeight: FontWeight.w700,
        fontVariations: const [FontVariation('wght', 700)],
        color: color,
        height: 1.1,
      );
}
