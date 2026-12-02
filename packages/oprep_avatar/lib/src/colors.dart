import 'package:material_ui/material_ui.dart';

/// OPrep theme colours (same values as the host app's `C` class in `lib/ui.dart`).
class AvatarColors {
  AvatarColors._();
  static const bg = Color(0xFF0B0E14);
  static const card = Color(0xFF151A23);
  static const card2 = Color(0xFF0F131A);
  static const line = Color(0xFF2A3140);
  static const lime = Color(0xFFC9F24D);
  static const limeDark = Color(0xFF1C2410);
  static const text = Color(0xFFF2F4F7);
  static const muted = Color(0xFFA7AFBC);
  static const faint = Color(0xFF7F8796);
  static const gold = Color(0xFFF5C542);
  static const goldDeep = Color(0xFFB8860B);
  static const yellowText = Color(0xFFF5D06B);
  static const red = Color(0xFFF87171);
  static const orange = Color(0xFFFFB36B);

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
