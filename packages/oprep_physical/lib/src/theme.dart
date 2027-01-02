// OPrep गेम-रूप (दौर 2, 19 दिसं 2026): गहरा नीला #07090F, सुनहरा मुख्य रंग, तिरछे बटन, कटे कोनों वाले कार्ड —
// साझा package oprep_style से। फ़ॉन्ट host ऐप देता है (Mukta + SpaceGrotesk)।

import 'package:flutter/services.dart';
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

/// पूरे package की नाप एक जगह: पट्टियाँ, बीच की जगह, पन्ने का किनारा। छूने की जगह 44 [TouchReach] देता है (देखें [themed])।
abstract final class PS {
  /// खुलने वाली पट्टी और चुनने वाली पट्टी-बटन की दिखने वाली ऊँचाई
  static double get strip => Plain.on ? 32 : 36;
  static double get slab => Plain.on ? 30 : 36;

  /// एक के नीचे एक पट्टियाँ / कार्ड / अलग हिस्से
  static const tight = 4.0;
  static double get gap => Plain.on ? 6 : 8;
  static const edge = 12.0;

  /// हर पन्ने की सूची का किनारा
  static const page = EdgeInsets.fromLTRB(edge, 10, edge, 24);

  /// नीचे टिके बटन का किनारा
  static const foot = EdgeInsets.fromLTRB(edge, 4, edge, 10);
  static const card = EdgeInsets.fromLTRB(12, 9, 12, 9);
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
        backgroundColor: Duo(0xFF0B0F1E, 0xFFF5C451, 0xFF157A3C),
        foregroundColor: Duo(0xFFFFE27A, 0xFF1A1205, 0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: PS.edge,
        toolbarHeight: 48,
        iconTheme: IconThemeData(color: Duo(0xFFFFE27A, 0xFF1A1205, 0xFFFFFFFF)),
        actionsIconTheme: IconThemeData(color: Duo(0xFFFFE27A, 0xFF1A1205, 0xFFFFFFFF)),
        shape: Border(bottom: BorderSide(color: const Duo(0x99FFB300, 0x997C5803, 0xFF0F7036), width: 1.2)),
        titleTextStyle: TextStyle(fontFamily: 'Mukta', fontSize: 18, fontWeight: FontWeight.w800, color: Duo(0xFFFFE27A, 0xFF1A1205, 0xFFFFFFFF), letterSpacing: .2),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: PC.card,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: ChamferShape(cut: 8, side: BorderSide(color: PC.line, width: 1.2)),
        contentTextStyle: TextStyle(fontFamily: 'Mukta', fontSize: 15, fontWeight: FontWeight.w600, color: PC.text, height: 1.3),
      ),
      dialogTheme: const DialogThemeData(backgroundColor: PC.card, shape: ChamferShape(cut: 14, side: BorderSide(color: G.gold2, width: 1.2))),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        fillColor: PC.card2,
        hintStyle: const TextStyle(color: PC.muted),
        labelStyle: const TextStyle(color: PC.muted),
        // दौर 2 (जाँच-रिपोर्ट #19, BMI फ़ॉर्म): गोल-कोने खाने नहीं — कटे कोने (oprep_style ChamferInputBorder)
        border: const ChamferInputBorder(borderSide: BorderSide(color: PC.line)),
        enabledBorder: const ChamferInputBorder(borderSide: BorderSide(color: PC.line)),
        disabledBorder: const ChamferInputBorder(borderSide: BorderSide(color: PC.line)),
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

// अक्षरों की सीढ़ी, सबसे बड़े से छोटे: इसी के बाहर नया नाप नहीं।
const pH1 = TextStyle(fontFamily: 'Mukta', fontSize: 24, fontWeight: FontWeight.w800, color: PC.text, height: 1.2);
const pH2 = TextStyle(fontFamily: 'Mukta', fontSize: 17, fontWeight: FontWeight.w800, color: PC.text, height: 1.25);

/// कार्ड के भीतर का छोटा शीर्षक
const pH3 = TextStyle(fontFamily: 'Mukta', fontSize: 15, fontWeight: FontWeight.w800, color: PC.text, height: 1.3);
const pBody = TextStyle(fontFamily: 'Mukta', fontSize: 15, fontWeight: FontWeight.w600, color: PC.text, height: 1.35);

/// लंबा पढ़ने वाला पाठ
const pRead = TextStyle(fontFamily: 'Mukta', fontSize: 15, fontWeight: FontWeight.w400, color: PC.text, height: 1.4);
const pSmall = TextStyle(fontFamily: 'Mukta', fontSize: 13, color: PC.muted, height: 1.35);

/// सूची की पंक्ति का नतीजा / कार्ड का मुख्य अंक
const nRow = 16.0, nLead = 20.0;

/// कटे-कोनों वाला गहरा कार्ड (पतली किनार; [onTap] हो तो लहर)। [radius] पुराने API के लिए — अब कटे कोने का नाप।
class PBox extends StatelessWidget {
  const PBox({
    super.key,
    required this.child,
    this.padding = PS.card,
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

/// मुख्य (सुनहरा तिरछा) / outline (गहरा तिरछा) / danger (लाल भरा: हटाना, रोकना) बटन: 38 दिखे, 44 छूने में।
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
        kind: outline ? OpBtnKind.dark : (danger ? OpBtnKind.accent : OpBtnKind.gold),
        color: danger ? (outline ? G.danger1 : G.danger2) : null, // भरा लाल गहरा: सफ़ेद अक्षर साफ़ दिखें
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
  const PTag(this.text, {super.key, this.fg = PC.text, this.bg = PC.line});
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
          Icon(icon, size: 17, color: fg == PC.muted ? G.gold2 : fg),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(fontFamily: 'Mukta', fontSize: 13, color: fg == PC.muted ? PC.text : fg, height: 1.35))),
        ]),
      );
}

/// पन्ने का शीर्ष। पीछे वाला तीर हो तो शीर्षक उसके पास, न हो तो सूची की सीध में ([PS.edge])।
AppBar pAppBar(BuildContext context, String title, {List<Widget>? actions, bool back = true}) => AppBar(
      title: FittedBox(fit: BoxFit.scaleDown, child: Text(title)),
      titleSpacing: back && (ModalRoute.of(context)?.impliesAppBarDismissal ?? false) ? 0 : PS.edge,
      automaticallyImplyLeading: back,
      actions: actions,
    );

/// नीचे की छोटी सूचना: हरा ✓ = हो गया, लाल = ठीक करना है ([ok] false)। [lift] = नीचे के बटन जितना ऊपर, ताकि वे ढकें नहीं।
void pToast(BuildContext context, String msg, {bool ok = true, double lift = 0}) {
  if (!ok) HapticFeedback.mediumImpact();
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
      margin: EdgeInsets.fromLTRB(PS.edge, 0, PS.edge, 10 + lift),
      behavior: SnackBarBehavior.floating,
      backgroundColor: ok ? PC.greenBg : PC.redBg,
      shape: ChamferShape(cut: 8, side: BorderSide(color: ok ? PC.green : PC.red, width: 1.2)),
      content: Row(children: [
        Icon(ok ? Icons.check_circle_rounded : Icons.error_rounded, size: 20, color: ok ? PC.greenText : PC.redText),
        const SizedBox(width: 8),
        Expanded(child: Text(msg, style: pBody)),
      ]),
    ));
}

/// "हाँ या नहीं" वाली खिड़की: ऊपर सवाल, नीचे सुरक्षित बटन पहले और लाल बटन बाद में। true = [yes]।
Future<bool> pConfirm(BuildContext context, {required Key key, required String title, String? body, required String no, required String yes, IconData? icon}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => themed(Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(key: key, mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: pH2.copyWith(color: PC.redText)),
            if (body != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(body, style: pBody.copyWith(color: PC.muted))),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: PButton(label: no, outline: true, onPressed: () => Navigator.of(c).pop(false))),
              const SizedBox(width: 10),
              Expanded(child: PButton(label: yes, icon: icon, danger: true, onPressed: () => Navigator.of(c).pop(true))),
            ]),
          ]),
        ),
      )),
    ) ==
    true;

/// A friendly question over the page: one golden button, and a quiet way past it.
Future<bool> pAsk(BuildContext context, {required Key key, required IconData icon, required String title, required String body, required String no, required String yes}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => themed(Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Column(key: key, mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Icon(icon, size: 54, color: G.gold2),
            const SizedBox(height: 8),
            Text(title, textAlign: TextAlign.center, style: pH2.copyWith(color: Plain.title(PC.text))),
            const SizedBox(height: 6),
            Text(body, textAlign: TextAlign.center, style: pBody),
            const SizedBox(height: 14),
            PButton(key: const ValueKey('ask_yes'), label: yes, onPressed: () => Navigator.of(c).pop(true)),
            const SizedBox(height: 4),
            PButton(key: const ValueKey('ask_no'), label: no, outline: true, onPressed: () => Navigator.of(c).pop(false)),
          ]),
        ),
      )),
    ) ??
    false;

/// चालू/बंद: अंडाकार नहीं, तिरछी पटरी पर तिरछा खाँचा (सफ़ेद थीम में सीधा)। चालू = सुनहरा, सफ़ेद थीम में हरा।
class PSwitch extends StatelessWidget {
  const PSwitch({super.key, required this.label, required this.value, required this.onChanged});

  /// पर्दा पढ़ने वाले के लिए
  final String label;
  final bool value;

  /// null = बंद (धुँधला)
  final ValueChanged<bool>? onChanged;

  static const _w = 48.0, _h = 24.0;

  @override
  Widget build(BuildContext context) {
    final f = onChanged;
    void flip() {
      HapticFeedback.selectionClick();
      f!(!value);
    }

    final time = MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160);
    return Semantics(
      toggled: value,
      enabled: f != null,
      label: label,
      excludeSemantics: true,
      onTap: f == null ? null : flip,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: f == null ? null : flip,
        child: Opacity(
          opacity: f == null ? .45 : 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: AnimatedContainer(
              duration: time,
              curve: Curves.easeOut,
              width: _w,
              height: _h,
              padding: const EdgeInsets.all(3),
              decoration: ShapeDecoration(
                color: value ? const Duo(0xFFFFB300, 0xFFFFB300, 0xFF157A3C) : PC.card2,
                shape: SlantBorder(slant: 7, side: BorderSide(color: value ? const Duo(0xFFFFE27A, 0xFFA26A00, 0xFF157A3C) : (Plain.on ? Plain.edge : PC.line), width: 1.2)),
              ),
              child: AnimatedAlign(
                duration: time,
                curve: Curves.easeOut,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: SizedBox(
                  width: 20,
                  height: _h - 6,
                  child: DecoratedBox(decoration: ShapeDecoration(color: value ? G.onGold : PC.muted, shape: const SlantBorder(slant: 5))),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Wraps a pushed screen in the OPrep physical theme, with a 44 dp touch area for the thin strips.
/// The host app already has one [TouchReach] around everything; alone (own app, tests) the screen brings its own.
Widget themed(Widget child) => Theme(
      data: physicalTheme(),
      child: Builder(builder: (c) => c.findAncestorWidgetOfExactType<TouchReach>() == null ? TouchReach(child: child) : child),
    );
