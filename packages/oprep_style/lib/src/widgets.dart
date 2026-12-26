import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'duo.dart';
import 'shapes.dart';

enum OpBtnKind { gold, dark, danger, accent }

/// पतला गेम-बटन (बिना लूप/चमक): तिरछा, gradient, नीचे गहरा "होंठ"।
/// दिखने में [height] (42) ऊँचा, छूने का क्षेत्र कम से कम 48dp।
/// ऐप का `GameBtn` इसी रूप का चमक/धड़कन वाला बड़ा भाई है।
class OpBtn extends StatefulWidget {
  const OpBtn({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.kind = OpBtnKind.gold,
    this.color,
    this.height = 42,
    this.fontSize = 15,
    this.expand = true,
    this.maxLines = 1,
    this.trailing,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final OpBtnKind kind;

  /// accent का रंग, या dark की किनार का रंग
  final Color? color;
  final double height, fontSize;
  final bool expand;
  final int maxLines;
  final Widget? trailing;

  @override
  State<OpBtn> createState() => _OpBtnState();
}

class _OpBtnState extends State<OpBtn> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final enabled = w.onTap != null;
    late final List<Color> grad;
    late final Color fg, lip;
    Color? edge;
    switch (w.kind) {
      case OpBtnKind.gold:
        grad = G.goldGrad;
        fg = G.onGold;
        lip = G.goldLip;
      case OpBtnKind.danger:
        grad = const [G.danger1, G.danger2];
        fg = const Color(0xFFFFFFFF);
        lip = G.dangerLip;
      case OpBtnKind.accent:
        final c = w.color ?? G.blue;
        grad = [Color.lerp(c, Colors.white, .12)!, c, Color.lerp(c, Colors.black, .25)!];
        fg = const Color(0xFFFFFFFF);
        lip = Color.lerp(c, Colors.black, .55)!;
      case OpBtnKind.dark:
        grad = const [Duo(0xFF222A4D, 0xFFF4EBD3), G.s2];
        fg = const Duo(0xFFDFE5FF, 0xFF3A425E);
        lip = const Duo(0xFF0B0F22, 0xFFFFFDF6);
        edge = w.color ?? const Duo(0xFF3A4677, 0xFFCDBF95);
    }
    final shape = SlantBorder(slant: 9, side: edge == null ? BorderSide.none : BorderSide(color: edge, width: 1.2));
    final body = Container(
      // ऐप के GameBtn जैसा ही: दिखने में ≤38, छूने में 44
      constraints: BoxConstraints(minHeight: w.height > 38 ? 38 : w.height),
      decoration: ShapeDecoration(
        shape: shape,
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: grad),
        shadows: [BoxShadow(color: lip, offset: Offset(0, _down ? 1 : 3))],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        mainAxisSize: w.expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (w.icon != null) ...[Icon(w.icon, size: w.fontSize + 3, color: fg), const SizedBox(width: 6)],
          Flexible(
            child: Text(
              w.label,
              maxLines: w.maxLines,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: w.fontSize, color: fg, height: 1.15),
            ),
          ),
          if (w.trailing != null) ...[const SizedBox(width: 6), w.trailing!],
        ],
      ),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: w.label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : .45,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: () => setState(() => _down = false),
          onTapUp: enabled ? (_) => setState(() => _down = false) : null,
          onTap: enabled
              ? () {
                  HapticFeedback.selectionClick();
                  w.onTap!();
                }
              : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(heightFactor: 1, child: body),
          ),
        ),
      ),
    );
  }
}

/// गहरा कटे-कोनों वाला कार्ड, पतली रंगीन किनार ([edge])। [onTap] हो तो छूने पर लहर।
class OpCard extends StatelessWidget {
  const OpCard({
    super.key,
    required this.child,
    this.pad = const EdgeInsets.fromLTRB(12, 10, 12, 10),
    this.edge = G.line,
    this.edgeWidth = 1.2,
    this.fill,
    this.color,
    this.cut = 10,
    this.onTap,
    this.glow = false,
  });
  final Widget child;
  final EdgeInsets pad;
  final Color? edge;
  final double edgeWidth;

  /// भराव: [fill] gradient, या एक रंग [color], नहीं तो गहरा नीला gradient
  final Gradient? fill;
  final Color? color;
  final double cut;
  final VoidCallback? onTap;

  /// किनार-रंग की हल्की चमक
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final shape = ChamferShape(cut: cut, side: edge == null ? BorderSide.none : BorderSide(color: edge!, width: edgeWidth));
    final deco = ShapeDecoration(
      shape: shape,
      color: fill == null ? color : null,
      gradient: fill ?? (color == null ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.cardGrad) : null),
      shadows: glow && edge != null ? [BoxShadow(color: edge!.withValues(alpha: .22), blurRadius: 12)] : null,
    );
    if (onTap == null) return DecoratedBox(decoration: deco, child: Padding(padding: pad, child: child));
    return DecoratedBox(
      decoration: deco,
      child: Material(
        type: MaterialType.transparency,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, customBorder: shape, child: Padding(padding: pad, child: child)),
      ),
    );
  }
}

/// तिरछा चुनने-वाला chip (filter, विषय, लिंग…)। चुना = सुनहरा भराव, बाकी गहरा + पतली किनार।
/// छूने का क्षेत्र कम से कम 44dp।
class OpChip extends StatelessWidget {
  const OpChip({super.key, required this.label, required this.selected, this.onTap, this.icon, this.color, this.fontSize = 14, this.expand = false});
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  /// चुने का रंग (null = सुनहरा)
  final Color? color;
  final double fontSize;

  /// पूरी चौड़ाई भरे (टैब की तरह), अक्षर बीच में
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = color;
    final fg = selected ? (c == null ? G.onGold : G.hi) : G.text;
    final chip = Container(
      width: expand ? double.infinity : null,
      constraints: BoxConstraints(minHeight: expand ? 40 : 34),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      decoration: ShapeDecoration(
        shape: SlantBorder(slant: 7, side: selected ? BorderSide.none : const BorderSide(color: G.line, width: 1.2)),
        gradient: selected
            ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c == null ? const [G.goldA, G.goldB] : [Color.lerp(c, Colors.white, .1)!, c])
            : const LinearGradient(colors: [Duo(0xFF1B2242, 0xFFF4EBD3), G.s1]),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        if (icon != null) ...[Icon(icon, size: fontSize + 2, color: fg), const SizedBox(width: 5)],
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Mukta', fontSize: fontSize, fontWeight: selected ? FontWeight.w800 : FontWeight.w700, color: fg, height: 1.2)),
        ),
      ]),
    );
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 44), child: Center(widthFactor: expand ? null : 1, heightFactor: 1, child: chip)),
      ),
    );
  }
}

/// छोटा तिरछा रंगीन टैग (लेबल, "मुफ़्त", "नया")। [fg] अक्षर/किनार, [bg] भराव।
class OpTag extends StatelessWidget {
  const OpTag(this.text, {super.key, this.fg = G.muted, this.bg, this.icon, this.size = 12});
  final String text;
  final Color fg;
  final Color? bg;
  final IconData? icon;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: ShapeDecoration(
          shape: SlantBorder(slant: 5, side: BorderSide(color: fg.withValues(alpha: .45), width: 1)),
          color: bg ?? fg.withValues(alpha: .12),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: size + 1, color: fg), const SizedBox(width: 3)],
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'Mukta', fontFamilyFallback: const ['SpaceGrotesk'], fontSize: size, fontWeight: FontWeight.w800, color: fg, height: 1.25)),
          ),
        ]),
      );
}
