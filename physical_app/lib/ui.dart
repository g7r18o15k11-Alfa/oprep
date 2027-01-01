// पन्नों के साझा टुकड़े, सब oprep_style के रंग और आकार से: दिखने में ≤38, छूने में 44; कोई अक्षर कटता या "…" नहीं होता
// (जगह कम हो तो अक्षर थोड़े छोटे)।
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart' show PC, physicalTheme;
import 'package:oprep_style/oprep_style.dart';

const tTitle = TextStyle(fontFamily: 'Mukta', fontSize: 18, fontWeight: FontWeight.w800, color: PC.text, height: 1.25);
const tBody = TextStyle(fontFamily: 'Mukta', fontSize: 16, fontWeight: FontWeight.w600, color: PC.text, height: 1.35);
const tSmall = TextStyle(fontFamily: 'Mukta', fontSize: 15, color: PC.muted, height: 1.35);

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

/// एक पंक्ति, जो जगह कम हो तो छोटी हो जाती है
class Fit extends StatelessWidget {
  const Fit(this.text, {super.key, required this.style, this.align = Alignment.centerLeft});
  final String text;
  final TextStyle style;
  final Alignment align;
  @override
  Widget build(BuildContext context) => FittedBox(fit: BoxFit.scaleDown, alignment: align, child: Text(text, maxLines: 1, softWrap: false, style: style));
}

VoidCallback? _tick(VoidCallback? f) => f == null
    ? null
    : () {
        HapticFeedback.selectionClick();
        f();
      };

/// तिरछी चुनने वाली पट्टी (package की PSlab जैसी): चुनी = सुनहरी
class Slab extends StatelessWidget {
  const Slab({super.key, required this.label, required this.selected, required this.onTap, this.icon, this.height = 38, this.pad = 10, this.fontSize = 15, this.expand = true});
  final String label;
  final bool selected, expand;
  final VoidCallback onTap;
  final IconData? icon;
  final double height, pad, fontSize;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? G.onGold : G.text;
    final h = Plain.on ? math.min(height, 30.0) : height;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: _tick(onTap),
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: _tick(onTap),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: Plain.on ? 3 : math.max(0, (44 - h) / 2)),
          child: Container(
            height: h,
            padding: EdgeInsets.symmetric(horizontal: pad),
            decoration: ShapeDecoration(
              shape: SlantBorder(slant: 7, side: selected ? BorderSide.none : const BorderSide(color: Duo(0xFF2F3A66, 0xFFCDBF95, 0xFFB9C4D3), width: 1.2)),
              gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: selected ? const [G.goldA, G.goldB] : const [G.s2, G.s1]),
            ),
            child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              if (icon != null) ...[Icon(icon, size: 17, color: selected ? fg : G.muted), const SizedBox(width: 5)],
              Flexible(
                child: Fit(label,
                    align: Alignment.center,
                    style: TextStyle(fontFamily: 'Mukta', fontSize: fontSize, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: fg, height: 1.2)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// बराबर चौड़ाई की पट्टियाँ, एक चुनी हुई
class SlabRow<T> extends StatelessWidget {
  const SlabRow({super.key, required this.items, required this.value, required this.onPick, this.height = 34, this.fontSize = 14});
  final List<(T, String)> items;
  final T? value;
  final ValueChanged<T> onPick;
  final double height, fontSize;
  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, (v, label)) in items.indexed) ...[
          if (i > 0) const SizedBox(width: 3),
          Expanded(child: Slab(key: ValueKey('slab_$v'), label: label, selected: v == value, onTap: () => onPick(v), height: height, pad: 6, fontSize: fontSize)),
        ],
      ]);
}

/// शीर्ष पट्टी का छोटा चौकोर बटन: 34 दिखे, 44 छूने में
class BoxIcon extends StatelessWidget {
  const BoxIcon({super.key, required this.icon, required this.label, required this.onTap, this.tone});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? tone;
  @override
  Widget build(BuildContext context) {
    final box = Plain.on ? 30.0 : 34.0;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: _tick(onTap),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tick(onTap),
        child: SizedBox(
          width: 40,
          height: 44,
          child: Center(
            child: Container(
              width: box,
              height: box,
              decoration: ShapeDecoration(
                shape: ChamferShape(cut: 7, side: BorderSide(color: tone ?? const Duo(0xFF2F3A66, 0xFFCDBF95, 0xFFB9C4D3), width: 1.2)),
                gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [G.s2, G.s1]),
              ),
              child: Icon(icon, size: 20, color: tone ?? G.gold1),
            ),
          ),
        ),
      ),
    );
  }
}

/// मेनू की पट्टी: चिह्न, नाम, दाईं ओर [trailing]; [danger] = लाल
class Strip extends StatelessWidget {
  const Strip({super.key, required this.icon, required this.label, required this.onTap, this.trailing, this.danger = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? trailing;
  final bool danger;
  @override
  Widget build(BuildContext context) {
    final c = danger ? G.danger1 : G.text;
    return Semantics(
      button: true,
      label: trailing == null ? label : '$label, $trailing',
      excludeSemantics: true,
      onTap: _tick(onTap),
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: _tick(onTap),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Container(
            height: Plain.on ? 34 : 38,
            padding: const EdgeInsets.fromLTRB(11, 0, 9, 0),
            decoration: ShapeDecoration(
              shape: ChamferShape(cut: 8, side: BorderSide(color: danger ? G.danger1 : G.line, width: 1.2)),
              gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: danger ? const [PC.redBg, PC.redBg] : const [G.s2, G.s1]),
            ),
            child: Row(children: [
              Icon(icon, size: 19, color: danger ? G.danger1 : G.gold1),
              const SizedBox(width: 9),
              Expanded(child: Fit(label, style: tBody.copyWith(color: c, fontWeight: FontWeight.w700, height: 1.2))),
              const SizedBox(width: 6),
              if (trailing != null) Text(trailing!, style: tSmall.copyWith(fontWeight: FontWeight.w700)),
              if (!danger) const Icon(Icons.chevron_right_rounded, size: 20, color: G.muted),
            ]),
          ),
        ),
      ),
    );
  }
}

/// मेनू की एक पंक्ति: बाईं ओर नाम, दाईं ओर चुनने की पट्टियाँ
class ChoiceLine extends StatelessWidget {
  const ChoiceLine({super.key, required this.icon, required this.label, required this.child});
  final IconData icon;
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => Row(children: [
        const SizedBox(width: 11),
        Icon(icon, size: 19, color: G.gold1.pg),
        const SizedBox(width: 9),
        SizedBox(width: 60, child: Fit(label, style: tBody.copyWith(fontWeight: FontWeight.w700, color: G.text.pg))),
        const SizedBox(width: 6),
        Expanded(child: child),
      ]);
}

/// नीचे से खुलने वाली शीट (package की showPSheet जैसी)
Future<T?> showAppSheet<T>(BuildContext context, {required String title, required WidgetBuilder builder}) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PC.card,
      elevation: 0,
      shape: const ChamferShape(cut: 14, side: BorderSide(color: G.gold2, width: 1.2)),
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: tTitle.copyWith(color: Plain.title(PC.text))),
            const SizedBox(height: 6),
            builder(c),
          ]),
        ),
      ),
    );

/// पक्का करना: [danger] = लाल शीर्षक और लाल बटन
Future<bool> confirm(BuildContext context, {required String title, required String body, required String yes, required String no, bool danger = false}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: tTitle.copyWith(color: danger ? PC.redText : Plain.title(PC.text))),
            const SizedBox(height: 4),
            Text(body, style: tBody.copyWith(color: PC.muted, fontWeight: FontWeight.w400)),
            const SizedBox(height: 8),
            OpBtn(key: const ValueKey('confirm_yes'), label: yes, maxLines: 2, kind: danger ? OpBtnKind.danger : OpBtnKind.gold, onTap: () => Navigator.of(c).pop(true)),
            const SizedBox(height: 4),
            OpBtn(key: const ValueKey('confirm_no'), label: no, maxLines: 2, kind: OpBtnKind.dark, onTap: () => Navigator.of(c).pop(false)),
          ]),
        ),
      ),
    ) ??
    false;

/// भीतर के पन्ने (मेरी जानकारी, ऐप के बारे में): package के पन्नों जैसी शीर्ष पट्टी
class AppPage extends StatelessWidget {
  const AppPage({super.key, required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: G.page,
        appBar: AppBar(toolbarHeight: 46, title: Text(title)),
        body: SafeArea(top: false, child: child),
      );
}

/// पूरे ऐप की थीम: वही जो package के पन्नों की, status bar पारदर्शी
ThemeData appTheme() => physicalTheme().copyWith(
      splashFactory: InkRipple.splashFactory,
      drawerTheme: const DrawerThemeData(backgroundColor: G.page, elevation: 0, shape: Border(right: BorderSide(color: Duo(0x66FFB300, 0x66FFB300, 0xFFD5DCE6), width: 1.2))),
    );
