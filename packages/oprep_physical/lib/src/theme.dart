// OPrep गेम-रूप (दौर 2, 19 दिसं 2026): गहरा नीला #07090F, सुनहरा मुख्य रंग, तिरछे बटन, कटे कोनों वाले कार्ड —
// साझा package oprep_style से। फ़ॉन्ट host ऐप देता है (Mukta + SpaceGrotesk)।

import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

class PC {
  static const bg = G.bg;
  static const page = G.page;
  static const card = G.s1;
  static const card2 = Duo(0xFF0D1122, 0xFFFBF5E6, 0xFFF3F6FA);
  static const line = G.line;

  /// पुराना नाम "lime" — अब मुख्य सुनहरा (गेम-रूप: सुनहरा = मुख्य/अंक)
  static const lime = G.gold1;
  static const limeDark = Duo(0xFF2A1F05, 0xFFFFF2C9, 0xFFE6EEFA);
  static const text = G.text;
  static const muted = G.muted;
  static const faint = G.faint;
  static const green = Duo(0xFF4ADE80, 0xFF14753B, 0xFF157A3C);
  static const greenText = Duo(0xFF7EE2A0, 0xFF14753B, 0xFF0F7036);
  static const greenBg = Duo(0xFF0F1F15, 0xFFE1F3E5, 0xFFE6F4EB);
  static const yellow = Duo(0xFFFACC15, 0xFF8A5E00, 0xFF1457B8);
  static const yellowText = Duo(0xFFF5D06B, 0xFF7A5200, 0xFF123F86);
  static const yellowBg = Duo(0xFF211B0A, 0xFFFFF2C9, 0xFFE6EEFA);
  static const red = Duo(0xFFF87171, 0xFFC62828);
  static const redText = Duo(0xFFFF9A9A, 0xFFB3261E, 0xFFC02020);
  static const redBg = Duo(0xFF220E10, 0xFFFDE6E3, 0xFFFDEBEA);
  static const orange = Duo(0xFFFFB36B, 0xFFA84B00, 0xFF1457B8);
  static const orangeBg = Duo(0xFF2A1A0C, 0xFFFFE8D1, 0xFFE6EEFA);
}

ThemeData physicalTheme() => ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      fontFamily: 'Mukta',
      scaffoldBackgroundColor: PC.page,
      colorScheme: const ColorScheme.dark(
        primary: G.gold2,
        onPrimary: G.onGold,
        secondary: G.gold2,
        onSecondary: G.onGold,
        surface: PC.card,
        onSurface: PC.text,
        error: PC.red,
      ),
      // host ऐप के गेम-रूप जैसा शीर्ष (19 दिसं 2026): गहरा नीला, सुनहरा शीर्षक/←, नीचे सुनहरी बारीक रेखा
      appBarTheme: AppBarTheme(
        backgroundColor: Duo(0xFF0B0F1E, 0xFFFFFDF6, 0xFF1457B8),
        foregroundColor: Duo(0xFFFFE27A, 0xFF725A03, 0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 4,
        toolbarHeight: 54,
        iconTheme: IconThemeData(color: Duo(0xFFFFE27A, 0xFF725A03, 0xFFFFFFFF)),
        actionsIconTheme: IconThemeData(color: Duo(0xFFFFE27A, 0xFF725A03, 0xFFFFFFFF)),
        shape: Border(bottom: BorderSide(color: const Duo(0x99FFB300, 0x997C5803, 0xFF157A3C), width: Plain.on ? 3 : 1.2)),
        titleTextStyle: TextStyle(fontFamily: 'Mukta', fontSize: 19, fontWeight: FontWeight.w800, color: Duo(0xFFFFE27A, 0xFF725A03, 0xFFFFFFFF), letterSpacing: .2),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: PC.card,
        behavior: SnackBarBehavior.floating,
        shape: ChamferShape(cut: 8, side: BorderSide(color: G.gold2, width: 1.2)),
        contentTextStyle: TextStyle(fontFamily: 'Mukta', fontSize: 15, color: PC.text),
      ),
      dialogTheme: const DialogThemeData(backgroundColor: PC.card, shape: ChamferShape(cut: 14, side: BorderSide(color: G.gold2, width: 1.2))),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: G.gold1, minimumSize: const Size(64, 44))),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              backgroundColor: G.goldB, foregroundColor: G.onGold, minimumSize: const Size(64, 44), shape: const SlantBorder(slant: 8))),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? G.onGold : PC.muted),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? G.gold2 : PC.line),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: PC.card2,
        hintStyle: const TextStyle(color: PC.faint),
        labelStyle: const TextStyle(color: PC.muted),
        // दौर 2 (जाँच-रिपोर्ट #19, BMI फ़ॉर्म): गोल-कोने खाने नहीं — कटे कोने (oprep_style ChamferInputBorder)
        border: const ChamferInputBorder(borderSide: BorderSide(color: PC.line)),
        enabledBorder: const ChamferInputBorder(borderSide: BorderSide(color: PC.line)),
        focusedBorder: const ChamferInputBorder(borderSide: BorderSide(color: G.gold2, width: 1.5)),
      ),
    );

TextStyle numStyle(double size, {Color color = PC.text}) => TextStyle(
      fontFamily: 'SpaceGrotesk',
      fontFamilyFallback: const ['Mukta'],
      fontSize: size,
      fontWeight: FontWeight.w700,
      fontVariations: const [FontVariation('wght', 700)],
      color: color,
      height: 1.1,
    );

const pH1 = TextStyle(fontFamily: 'Mukta', fontSize: 26, fontWeight: FontWeight.w800, color: PC.text, height: 1.2);
const pH2 = TextStyle(fontFamily: 'Mukta', fontSize: 18, fontWeight: FontWeight.w800, color: PC.text, height: 1.25);
const pBody = TextStyle(fontFamily: 'Mukta', fontSize: 16, fontWeight: FontWeight.w600, color: PC.text, height: 1.35);
const pSmall = TextStyle(fontFamily: 'Mukta', fontSize: 13, color: PC.muted, height: 1.35);

/// कटे-कोनों वाला गहरा कार्ड (पतली किनार; [onTap] हो तो लहर)। [radius] पुराने API के लिए — अब कटे कोने का नाप।
class PBox extends StatelessWidget {
  const PBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.color = PC.card,
    this.border = PC.line,
    this.radius = 18,
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final Color? border;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => OpCard(
        pad: padding,
        edge: border,
        // सादा कार्ड-रंग = गेम-रूप का gradient; कोई और रंग (लाल चेतावनी आदि) दिया हो तो वही
        color: color == PC.card ? null : color,
        cut: radius >= 99 ? 7 : 10,
        onTap: onTap,
        child: child,
      );
}

/// मुख्य (सुनहरा तिरछा) / outline (गहरा तिरछा) बटन — 42dp दिखे, 48dp छूने का क्षेत्र।
class PButton extends StatelessWidget {
  const PButton({super.key, required this.label, required this.onPressed, this.outline = false, this.icon, this.danger = false});
  final String label;
  final VoidCallback? onPressed;
  final bool outline;
  final bool danger;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => OpBtn(
        label: label,
        icon: icon,
        onTap: onPressed,
        maxLines: 2,
        fontSize: 16,
        kind: outline ? OpBtnKind.dark : OpBtnKind.gold,
        color: outline && danger ? G.danger1 : null,
      );
}

/// चुनने वाला तिरछा chip (छूने का क्षेत्र 44dp)।
class PChoice extends StatelessWidget {
  const PChoice({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => OpChip(label: label, selected: selected, onTap: onTap);
}

/// छोटा तिरछा रंगीन टैग।
class PTag extends StatelessWidget {
  const PTag(this.text, {super.key, this.fg = PC.muted, this.bg = PC.line});
  final String text;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: ShapeDecoration(color: bg != PC.line || !Duo.light ? bg : (Plain.on ? Plain.grey : PC.card2), shape: SlantBorder(slant: 6, side: BorderSide(color: Plain.on ? Plain.line : fg.withValues(alpha: .35)))),
        child: Text(text, style: TextStyle(fontFamily: 'Mukta', fontSize: 12.5, fontWeight: FontWeight.w800, color: fg)),
      );
}

/// सूचना / चेतावनी पट्टी (कटे कोने, बाएँ रंगीन धार)।
class PNote extends StatelessWidget {
  const PNote(this.text, {super.key, this.icon = Icons.info_outline, this.fg = PC.muted, this.bg = PC.card2});
  final String text;
  final IconData icon;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) => OpCard(
        color: bg,
        edge: PC.line,
        cut: 8,
        pad: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: fg == PC.muted ? G.gold2 : fg),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(fontFamily: 'Mukta', fontSize: 13.5, color: fg, height: 1.35))),
        ]),
      );
}

void pToast(BuildContext context, String msg) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

/// Wraps a pushed screen in the OPrep physical theme.
Widget themed(Widget child) => Theme(data: physicalTheme(), child: child);
