import 'plain.dart';
import 'package:flutter/rendering.dart' show BoxHitTestResult, RenderProxyBox;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'duo.dart';
import 'shapes.dart';

/// सादे रूप (लाइट) के बटन का रंग: नीला = मुख्य, हरा = सही/पूरा, लाल = हटाना/ग़लत, line = सफ़ेद + किनारी
enum PlainTone { blue, green, red, line }

PlainTone plainTone(Color c) {
  final s = Plain.snap(c.withValues(alpha: 1));
  return s == Plain.green ? PlainTone.green : (s == Plain.red ? PlainTone.red : PlainTone.blue);
}

/// सादे बटन का चेहरा: 28 (छोटा) या 32 (पूरी चौड़ाई) ऊँचा, 6 के कोने
class PlainBtnFace extends StatelessWidget {
  const PlainBtnFace({super.key, required this.label, this.tone = PlainTone.blue, this.icon, this.trailing, this.expand = true, this.fontSize = 14, this.maxLines = 1});
  final String label;
  final PlainTone tone;
  final IconData? icon;
  final Widget? trailing;
  final bool expand;
  final double fontSize;
  final int maxLines;
  @override
  Widget build(BuildContext context) {
    // एकरंगा न लगे (निदेशक, 27 दिसं 2026): ▶ वाला बटन = चालू करना = हरा
    final tone = this.tone == PlainTone.blue && icon == Icons.play_arrow_rounded ? PlainTone.green : this.tone;
    final fill = switch (tone) { PlainTone.blue => Plain.blue, PlainTone.green => Plain.green, PlainTone.red => Plain.red, PlainTone.line => Plain.white };
    final fg = tone == PlainTone.line ? Plain.ink : Plain.white;
    final f = fontSize.clamp(12.0, 14.5);
    return Container(
      constraints: BoxConstraints(minHeight: expand ? Plain.btnWide : Plain.btn),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      decoration: ShapeDecoration(color: fill, shape: SlantBorder(side: tone == PlainTone.line ? const BorderSide(color: Plain.edge) : BorderSide.none)),
      child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        if (icon != null) ...[Icon(icon, size: f + 3, color: tone == PlainTone.line ? Plain.blue : fg), if (label.isNotEmpty) const SizedBox(width: 5)],
        if (label.isNotEmpty)
          Flexible(
            child: maxLines > 1
                ? Text(label, maxLines: maxLines, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: f, color: fg, height: 1.15))
                : FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w700, fontSize: f, color: fg, height: 1.15))),
          ),
        if (trailing != null) ...[const SizedBox(width: 6), trailing!],
      ]),
    );
  }
}

/// लाइट में पतली चीज़ के ऊपर-नीचे अदृश्य छूने की जगह: कुल [min] तक। पास की चीज़ का दिखने वाला हिस्सा नहीं छीनता,
/// क्योंकि बीच की जगह ही इस्तेमाल होती है (पट्टी 30–34, अगली पट्टी 34–38 पर)।
class TouchSlop extends SingleChildRenderObjectWidget {
  const TouchSlop({super.key, super.child, this.min = 44});
  final double min;
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTouchSlop(min);
  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderTouchSlop).min = min;
}

class _RenderTouchSlop extends RenderProxyBox {
  _RenderTouchSlop(this.min);
  double min;
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (Plain.on && !size.contains(position) && size.height > 0 && position.dx >= 0 && position.dx < size.width) {
      final extra = (min - size.height) / 2;
      if (extra > 0 && position.dy >= -extra && position.dy < size.height + extra) {
        return super.hitTest(result, position: Offset(position.dx, position.dy < 0 ? 0 : size.height - .01));
      }
    }
    return super.hitTest(result, position: position);
  }
}

/// `GestureDetector`, जिसकी छूने की जगह लाइट की पतली पट्टी में भी 44 रहती है
class OpGesture extends StatelessWidget {
  const OpGesture({super.key, this.behavior, this.onTap, this.onLongPress, this.onTapDown, this.onTapUp, this.onTapCancel, this.child});
  final HitTestBehavior? behavior;
  final VoidCallback? onTap, onLongPress, onTapCancel;
  final GestureTapDownCallback? onTapDown;
  final GestureTapUpCallback? onTapUp;
  final Widget? child;
  @override
  Widget build(BuildContext context) => TouchSlop(
    child: GestureDetector(behavior: behavior, onTap: onTap, onLongPress: onLongPress, onTapDown: onTapDown, onTapUp: onTapUp, onTapCancel: onTapCancel, child: child),
  );
}

/// दिखने में पतला, छूने में 44
class PlainTap extends StatelessWidget {
  const PlainTap({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => OpGesture(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 34), child: Center(heightFactor: 1, child: child)),
      );
}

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
    if (Plain.on) {
      return Semantics(
        button: true,
        enabled: enabled,
        label: w.label,
        excludeSemantics: true,
        child: Opacity(
          opacity: enabled ? 1 : .45,
          child: PlainTap(
            onTap: enabled
                ? () {
                    HapticFeedback.selectionClick();
                    w.onTap!();
                  }
                : null,
            child: PlainBtnFace(
              label: w.label,
              icon: w.icon,
              trailing: w.trailing,
              expand: w.expand,
              fontSize: w.fontSize,
              maxLines: w.maxLines,
              tone: switch (w.kind) {
                OpBtnKind.gold => PlainTone.blue,
                OpBtnKind.danger => PlainTone.red,
                OpBtnKind.accent => plainTone(w.color ?? G.blue),
                OpBtnKind.dark => PlainTone.line,
              },
            ),
          ),
        ),
      );
    }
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
        grad = [opShade(c, Colors.white, .12), c, opShade(c, Colors.black, .25)];
        fg = const Color(0xFFFFFFFF);
        lip = opShade(c, Colors.black, .55);
      case OpBtnKind.dark:
        grad = const [Duo(0xFF222A4D, 0xFFF4EBD3, 0xFFF3F6FA), G.s2];
        fg = const Duo(0xFFDFE5FF, 0xFF3A425E, 0xFF56657A);
        lip = const Duo(0xFF0B0F22, 0xFFFFFDF6, 0xFFFFFFFF);
        edge = w.color ?? const Duo(0xFF3A4677, 0xFFCDBF95, 0xFFD5DCE6);
    }
    final shape = SlantBorder(slant: 9, side: edge == null ? BorderSide.none : BorderSide(color: edge, width: 1.2));
    final body = Container(
      // ऐप के GameBtn जैसा ही: दिखने में ≤38, छूने में 44
      constraints: BoxConstraints(minHeight: w.height > 38 ? 38 : w.height),
      decoration: ShapeDecoration(
        shape: shape,
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: grad),
        shadows: [OpGlow(color: lip, offset: Offset(0, _down ? 1 : 3))],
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
    final shape = ChamferShape(cut: cut, side: edge == null ? BorderSide.none : (Plain.on ? const BorderSide(color: Plain.line) : BorderSide(color: edge!, width: edgeWidth)));
    final deco = ShapeDecoration(
      shape: shape,
      color: Plain.on ? (color == null ? Plain.white : (Plain.snap(color!) == Plain.white ? Plain.white : color)) : (fill == null ? color : null),
      gradient: Plain.on ? null : fill ?? (color == null ? const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.cardGrad) : null),
      shadows: glow && edge != null ? [OpGlow(color: edge!.withValues(alpha: .22), blurRadius: 12)] : null,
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
    final fg = selected ? (c == null || Plain.on ? G.onGold : G.hi) : G.text;
    final chip = Container(
      width: expand ? double.infinity : null,
      constraints: BoxConstraints(minHeight: Plain.on ? (expand ? Plain.strip : Plain.btn) : (expand ? 40 : 34)),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      decoration: ShapeDecoration(
        shape: SlantBorder(slant: 7, side: selected ? BorderSide.none : const BorderSide(color: Duo(0xFF2F3A66, 0xFFCDBF95, 0xFFB9C4D3), width: 1.2)),
        color: Plain.on ? (selected ? Plain.blue : Plain.white) : null,
        gradient: Plain.on ? null : selected
            ? OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c == null ? const [G.goldA, G.goldB] : [opShade(c, Colors.white, .1), c])
            : const OpLinear(colors: [Duo(0xFF1B2242, 0xFFF4EBD3, 0xFFF3F6FA), G.s1]),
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
          shape: SlantBorder(slant: 5, side: Plain.on ? BorderSide.none : BorderSide(color: fg.withValues(alpha: .45), width: 1)),
          color: Plain.on ? (bg == null && (fg == G.muted || fg == G.text) ? Plain.grey : fg.withValues(alpha: .10)) : (Duo.golden && bg != null && bg!.a < 1 ? Color.alphaBlend(bg!, const Duo(0xFFFFFDF6, 0xFFFFFDF6, 0xFFFFFFFF)) : bg) ?? G.soft(fg, .12),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: size + 1, color: fg), const SizedBox(width: 3)],
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'Mukta', fontFamilyFallback: const ['SpaceGrotesk'], fontSize: size, fontWeight: Plain.on ? FontWeight.w700 : FontWeight.w800, color: fg, height: 1.25)),
          ),
        ]),
      );
}
