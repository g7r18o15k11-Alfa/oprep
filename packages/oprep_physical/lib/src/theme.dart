// Look copied from OPrep v0.1 (app/lib/ui.dart): dark #0B0E14, lime #C9F24D, Mukta + SpaceGrotesk.
// The host app bundles the fonts; this package only refers to the family names.

import 'package:material_ui/material_ui.dart';

class PC {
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
  static const greenText = Color(0xFF7EE2A0);
  static const greenBg = Color(0xFF0F1F15);
  static const yellow = Color(0xFFFACC15);
  static const yellowText = Color(0xFFF5D06B);
  static const yellowBg = Color(0xFF211B0A);
  static const red = Color(0xFFF87171);
  static const redText = Color(0xFFFF9A9A);
  static const redBg = Color(0xFF220E10);
  static const orange = Color(0xFFFFB36B);
  static const orangeBg = Color(0xFF2A1A0C);
}

ThemeData physicalTheme() => ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      fontFamily: 'Mukta',
      scaffoldBackgroundColor: PC.bg,
      colorScheme: const ColorScheme.dark(
        primary: PC.lime,
        onPrimary: PC.bg,
        secondary: PC.lime,
        onSecondary: PC.bg,
        surface: PC.card,
        onSurface: PC.text,
        error: PC.red,
      ),
      // host ऐप के गेम-रूप जैसा शीर्ष (19 दिसं 2026): गहरा नीला, सुनहरा शीर्षक/←, नीचे सुनहरी बारीक रेखा
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF0B0F1E),
        foregroundColor: Color(0xFFFFE27A),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 4,
        toolbarHeight: 54,
        iconTheme: IconThemeData(color: Color(0xFFFFE27A)),
        actionsIconTheme: IconThemeData(color: Color(0xFFFFE27A)),
        shape: Border(bottom: BorderSide(color: Color(0x99FFB300), width: 1.2)),
        titleTextStyle: TextStyle(fontFamily: 'Mukta', fontSize: 19, fontWeight: FontWeight.w800, color: Color(0xFFFFE27A), letterSpacing: .2),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: PC.card,
        behavior: SnackBarBehavior.floating,
        contentTextStyle: TextStyle(fontFamily: 'Mukta', fontSize: 15, color: PC.text),
      ),
      dialogTheme: const DialogThemeData(backgroundColor: PC.card),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? PC.bg : PC.muted),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? PC.lime : PC.line),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: PC.card2,
        hintStyle: const TextStyle(color: PC.faint),
        labelStyle: const TextStyle(color: PC.muted),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: PC.line)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: PC.line)),
        focusedBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: PC.lime, width: 1.5)),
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

/// Card with ripple and rounded corners (same as v0.1 `Box`).
class PBox extends StatelessWidget {
  const PBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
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
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return Material(
      color: color,
      borderRadius: r,
      child: InkWell(
        onTap: onTap,
        borderRadius: r,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(borderRadius: r, border: border == null ? null : Border.all(color: border!)),
          child: child,
        ),
      ),
    );
  }
}

/// Primary / outline button, at least 56 px tall.
class PButton extends StatelessWidget {
  const PButton({super.key, required this.label, required this.onPressed, this.outline = false, this.icon, this.danger = false});
  final String label;
  final VoidCallback? onPressed;
  final bool outline;
  final bool danger;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    const ts = TextStyle(fontFamily: 'Mukta', fontSize: 18, fontWeight: FontWeight.w800);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    final style = outline
        ? OutlinedButton.styleFrom(
            foregroundColor: danger ? PC.redText : PC.text,
            side: BorderSide(color: danger ? PC.red : const Color(0xFF4A5366), width: 1.5),
            minimumSize: const Size.fromHeight(56),
            shape: shape,
            textStyle: ts,
          )
        : FilledButton.styleFrom(
            backgroundColor: PC.lime,
            foregroundColor: PC.bg,
            disabledBackgroundColor: PC.line,
            disabledForegroundColor: PC.faint,
            minimumSize: const Size.fromHeight(56),
            shape: shape,
            textStyle: ts,
          );
    final child = icon == null
        ? Text(label, textAlign: TextAlign.center)
        : Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 20),
            const SizedBox(width: 8),
            Flexible(child: Text(label, textAlign: TextAlign.center)),
          ]);
    return outline
        ? OutlinedButton(onPressed: onPressed, style: style, child: child)
        : FilledButton(onPressed: onPressed, style: style, child: child);
  }
}

/// Selectable chip (min 44 px tall).
class PChoice extends StatelessWidget {
  const PChoice({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: PBox(
        onTap: onTap,
        radius: 999,
        color: selected ? PC.lime : PC.card,
        border: selected ? null : PC.line,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Text(label,
            style: TextStyle(
                fontFamily: 'Mukta',
                fontSize: 14,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? PC.bg : PC.text)),
      ),
    );
  }
}

/// Small coloured label.
class PTag extends StatelessWidget {
  const PTag(this.text, {super.key, this.fg = PC.muted, this.bg = PC.line});
  final String text;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(fontFamily: 'Mukta', fontSize: 12.5, fontWeight: FontWeight.w800, color: fg)),
      );
}

/// Warning / note strip.
class PNote extends StatelessWidget {
  const PNote(this.text, {super.key, this.icon = Icons.info_outline, this.fg = PC.muted, this.bg = PC.card2});
  final String text;
  final IconData icon;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: PC.line)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(fontFamily: 'Mukta', fontSize: 13.5, color: fg, height: 1.4))),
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
