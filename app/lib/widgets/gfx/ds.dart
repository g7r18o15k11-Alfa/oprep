// OPrep v0.3.1 — controls (ux_audit/proto/ui.dart से, पक्का किया हुआ)। नाप REPORT §12.2:
//   मुख्य बटन 48 · दूसरा (tonal) 40 · chip 32 · dropdown 44 (+18 लेबल) · टैब 44 · सूची-पंक्ति 48 ·
//   MCQ विकल्प 46 · टिकी टॉपिक-पट्टी 36 · मेनू-पंक्ति 48 · switch 26×46 · radio-पंक्ति 56।
//   छूने की जगह हर जगह कम-से-कम 48।
// हालतें (§12.3): चुना = भरा रंग + चमकती किनार + ✓ (सिर्फ़ रंग नहीं) · बंद = 40% धुँधला + कारण लिखा।
import 'package:oprep_style/plain.dart';
import 'package:oprep_style/oprep_style.dart' show DropArrow;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import 'boxes.dart' show StripRow;
import 'fx.dart';
import 'game.dart' show ChamferShape, G, PlainBtnFace, PlainTap, PlainTone, SlantBorder, plainTone;

const _f = 'Mukta';
TextStyle ts(double size, {FontWeight w = FontWeight.w600, Color c = C.text, double h = 1.3}) =>
    TextStyle(fontFamily: _f, fontSize: size, fontWeight: w, color: c, height: h);

/// सुनहरी, धीमी चमक वाली सेक्शन-हेडिंग (⟦ निशान के साथ)। चमक 3.2 सेकंड में एक बार; lite/कम-एनिमेशन में स्थिर।
class GoldHeading extends StatefulWidget {
  const GoldHeading(this.text, {super.key, this.icon, this.size = 20, this.trailing, this.bracket = true, this.padding, this.offset = 0, this.top});
  final String text;
  final IconData? icon;
  final double size;
  final Widget? trailing;
  final bool bracket;

  /// null = ऊपर [top] (20), नीचे 8
  final EdgeInsets? padding;
  final double? top;

  /// चमक का समय (सेकंड) — एक स्क्रीन की हेडिंग अलग-अलग समय पर चमकें
  final double offset;
  @override
  State<GoldHeading> createState() => _GoldHeadingState();
}

class _GoldHeadingState extends State<GoldHeading> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  bool _run = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run = !widget.bracket && !GfxScope.still(context);
    if (_run) {
      _c.repeat();
      _c.value = (widget.offset / 3.2) % 1;
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static Shader shader(Rect r, double p) {
    final x = (p / .4).clamp(0.0, 1.0) * 2.2 - 0.6;
    return OpLinear(
      colors: const [Duo(0xFFD99A1E, 0xFF9A5C00, 0xFF1457B8), Duo(0xFFF5C451, 0xFF7F5200, 0xFF1457B8), Duo(0xFFFFE6A3, 0xFF5E3C00, 0xFF1457B8), Duo(0xFFF5C451, 0xFF7F5200, 0xFF1457B8), Duo(0xFFD99A1E, 0xFF9A5C00, 0xFF1457B8)],
      stops: [0, (x - .18).clamp(0.0, 1.0), x.clamp(0.0, 1.0), (x + .18).clamp(0.0, 1.0), 1],
    ).createShader(r);
  }

  @override
  Widget build(BuildContext context) {
    // v0.3.6 (निदेशक): हर खंड-शीर्षक सुनहरी पट्टी पर (boxes.dart GoldStrip)। bracket:false = सिर्फ़ सुनहरे
    // अक्षर (नाम जैसी जगहें, जैसे मेनू का हेडर) — वहाँ पट्टी नहीं।
    if (widget.bracket) {
      return Padding(
        padding: widget.padding ?? EdgeInsets.only(top: widget.top ?? 16, bottom: 8),
        child: StripRow(widget.text, icon: widget.icon, trailing: widget.trailing, size: widget.size.clamp(15.0, 17.5), offset: widget.offset / 3.6),
      );
    }
    final text = Text(widget.text, style: ts(widget.size, w: FontWeight.w800, c: C.hi, h: 1.2));
    return Padding(
      padding: widget.padding ?? EdgeInsets.only(top: widget.top ?? 20, bottom: 8),
      child: Semantics(
        header: true,
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          if (widget.bracket) ...[HudBracket(height: widget.size), const SizedBox(width: 6)],
          if (widget.icon != null) ...[Icon(widget.icon, color: C.gold, size: widget.size + 2), const SizedBox(width: 8)],
          Expanded(
            child: RepaintBoundary(
              child: _run
                  ? AnimatedBuilder(
                      animation: _c,
                      builder: (context, child) => ShaderMask(blendMode: BlendMode.srcIn, shaderCallback: (r) => shader(r, _c.value), child: child),
                      child: text,
                    )
                  : ShaderMask(blendMode: BlendMode.srcIn, shaderCallback: (r) => shader(r, .55), child: text),
            ),
          ),
          ?widget.trailing,
        ]),
      ),
    );
  }
}

/// सुनहरे ढाल वाले अक्षर (नाम, शीर्षक) — बिना चमक
class GoldText extends StatelessWidget {
  const GoldText(this.text, {super.key, this.size = 22, this.maxLines = 1, this.align});
  final String text;
  final double size;
  final int maxLines;
  final TextAlign? align;
  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.srcIn,
        // लीडरबोर्ड का शीर्षक: लाइट थीम में भी पन्ना गहरा है, इसलिए वहाँ डार्क वाला सुनहरा
        shaderCallback: (r) => const OpLinear(colors: [Duo(0xFFF5C451, 0xFFF5C451, 0xFF157A3C), Duo(0xFFFFE6A3, 0xFFFFE6A3, 0xFF157A3C), Duo(0xFFD99A1E, 0xFFD99A1E, 0xFF157A3C)]).createShader(r),
        child: Text(text, maxLines: maxLines, textAlign: align, overflow: TextOverflow.ellipsis, style: ts(size, w: FontWeight.w800, c: C.hi.pg, h: 1.2)),
      );
}

/// परीक्षा का बिल्ला (परीक्षा बदलने का बटन) — गहरा नीला, सुनहरी किनार, ढाल।
class ExamBadge extends StatelessWidget {
  const ExamBadge(this.name, {super.key, this.onTap, this.compact = false, this.label, this.hint});
  final String name;
  final VoidCallback? onTap;
  final bool compact;

  /// v0.3.2: चिप के अंदर हल्का "बदलें" — बिल्ला दबाने लायक़ दिखे
  final String? hint;

  /// स्क्रीन-रीडर / ऊपर का छोटा लेबल ("मेरी परीक्षा")
  final String? label;
  @override
  Widget build(BuildContext context) {
    final h = compact ? 34.0 : 44.0;
    // v0.3.3: लंबा नाम (जैसे "Bihar Police Constable") 320 dp पर "Bihar Pol…" न कटे — थोड़े छोटे अक्षर, ज़रूरत हो तो 2 पंक्ति
    final long = name.length > 16;
    final badge = Container(
      constraints: BoxConstraints(minHeight: h),
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14, vertical: long ? 3 : 0),
      decoration: const ShapeDecoration(
        gradient: OpLinear(colors: [Duo(0xFF13213D, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF1D2F55, 0xFFCDBF95, 0xFFD5DCE6)]),
        shape: SlantBorder(slant: 9, side: BorderSide(color: C.goldDeep, width: 1.3)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.shield_rounded, color: C.gold, size: compact ? 16 : 20),
        const SizedBox(width: 6),
        Flexible(
            child: Text(name,
                maxLines: long ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style: ts(long ? (compact ? 13 : 14.5) : (compact ? 14 : 16), w: FontWeight.w800, c: C.goldLight, h: long ? 1.05 : 1.1))),
        // छोटा बिल्ला + लंबा नाम: "बदलें" शब्द की जगह सिर्फ़ ▾ (नाम पूरा पढ़ा जाए)
        if (onTap != null && hint != null && !(compact && long)) ...[
          const SizedBox(width: 6),
          Container(width: 1, height: compact ? 14 : 18, color: C.goldDeep.withValues(alpha: .6)),
          const SizedBox(width: 6),
          Text(hint!, maxLines: 1, style: ts(compact ? 11.5 : 12.5, w: FontWeight.w700, c: C.gold.withValues(alpha: .85), h: 1.1)),
        ],
        if (onTap != null) ...[const SizedBox(width: 2), DropArrow(icon: Icons.expand_more_rounded, color: C.gold, size: compact ? 18 : 20)],
      ]),
    );
    if (onTap == null) return badge;
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        customBorder: const SlantBorder(slant: 9),
        onTap: onTap,
        child: ConstrainedBox(constraints: BoxConstraints(minHeight: Plain.h(48)), child: Align(widthFactor: 1, alignment: Alignment.centerLeft, child: badge)),
      ),
    );
  }
}

/// दर्जा 1 — स्क्रीन का एक मुख्य बटन। 48 dp, पूरा गोल, ढाल + ऊपर अंदर चमक, दबाने पर 98%।
/// बंद हो तो स्लेटी + [disabledReason] बटन पर ही लिखा।
class PrimaryBtn extends StatefulWidget {
  const PrimaryBtn(this.label, {super.key, this.icon, this.onPressed, this.disabledReason, this.color = C.lime, this.expand = true});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final String? disabledReason;

  /// आम तौर पर नींबू-हरा। popup में उस चीज़ का रंग (जैसे वन-लाइनर फ़िरोज़ी)।
  final Color color;
  final bool expand;
  @override
  State<PrimaryBtn> createState() => _PrimaryBtnState();
}

class _PrimaryBtnState extends State<PrimaryBtn> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final on = widget.onPressed != null;
    final lite = GfxScope.lite(context);
    final c = widget.color;
    final label = on ? widget.label : (widget.disabledReason ?? widget.label);
    if (Plain.on) {
      return Semantics(
        button: true,
        enabled: on,
        label: label,
        excludeSemantics: true,
        child: PlainTap(
          onTap: on
              ? () {
                  HapticFeedback.selectionClick();
                  widget.onPressed!();
                }
              : null,
          child: on
              ? PlainBtnFace(label: label, icon: widget.icon, expand: widget.expand, fontSize: 14.5, tone: plainTone(c))
              : Container(
                  width: widget.expand ? double.infinity : null,
                  constraints: const BoxConstraints(minHeight: Plain.btnWide),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  decoration: const ShapeDecoration(color: Plain.grey, shape: SlantBorder(side: BorderSide(color: Plain.line))),
                  // heightFactor: नहीं तो यह पूरी स्क्रीन जितना ऊँचा हो जाता है
                  child: Center(widthFactor: 1, heightFactor: 1, child: Text(label, maxLines: 2, textAlign: TextAlign.center, style: ts(14, w: FontWeight.w600, c: Plain.muted, h: 1.15))),
                ),
        ),
      );
    }
    // गेम-रूप (19 दिसं): मुख्य बटन = सुनहरा तिरछा बटन, नीचे गहरा "होंठ" (GameBtn जैसा)।
    // नींबू-हरा (पुराना default) अब सुनहरा; कोई और रंग दिया हो (जैसे रिकॉर्ड-लाल) तो वही रंग, वही आकार।
    final gold = c == C.lime;
    final grad = gold ? G.goldGrad : [opShade(c, Colors.white, .18), c, opShade(c, Colors.black, .22)];
    final lip = gold ? const Duo(0xFFA85A00, 0xFFA85A00, 0xFF1457B8) : opShade(c, Colors.black, .55);
    final onC = gold ? const Duo(0xFF2A1700, 0xFF2A1700, 0xFFFFFFFF) : (c.computeLuminance() > .45 ? const Duo(0xFF14100A, 0xFF14100A, 0xFFFFFFFF) : Colors.white);
    final fg = on ? onC : C.muted;
    const shape = _SlantShape();
    final body = AnimatedScale(
      scale: _down ? .98 : 1,
      duration: const Duration(milliseconds: 120),
      child: Container(
        // 25 दिसं: दिखने में 41 + नीचे 3 का "होंठ" = 44 dp छूने की जगह
        height: Plain.h(41),
        margin: const EdgeInsets.only(bottom: 3),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: ShapeDecoration(
          shape: on ? shape : const _SlantShape(side: BorderSide(color: C.line)),
          color: on ? null : const Duo(0xFF1E2532, 0xFFF4EBD3, 0xFFF3F6FA),
          gradient: on ? OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: grad) : null,
          shadows: on ? [OpGlow(color: lip, offset: Offset(0, _down ? 1 : 3)), if (!lite) OpGlow(color: grad[1].withValues(alpha: .28), blurRadius: 14, spreadRadius: -4, offset: const Offset(0, 5))] : null,
        ),
        child: Center(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (widget.icon != null && on) ...[Icon(widget.icon, color: fg, size: 20), const SizedBox(width: 8)],
            Flexible(
              // लंबा नाम या बड़ा अक्षर: "…" से कटने की जगह छोटा हो
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, maxLines: 1, style: ts(on ? 16 : 15, w: on ? FontWeight.w800 : FontWeight.w700, c: fg, h: 1.15)),
              ),
            ),
          ]),
        ),
      ),
    );
    return Semantics(
      button: true,
      enabled: on,
      label: label,
      excludeSemantics: true,
      child: OpGesture(
        onTapDown: on ? (_) => setState(() => _down = true) : null,
        onTapCancel: on ? () => setState(() => _down = false) : null,
        onTapUp: on ? (_) => setState(() => _down = false) : null,
        onTap: on
            ? () {
                HapticFeedback.selectionClick();
                widget.onPressed!();
              }
            : null,
        child: widget.expand ? SizedBox(width: double.infinity, child: body) : body,
      ),
    );
  }
}

/// PrimaryBtn का तिरछा आकार (game.dart के SlantBorder जैसा — यहाँ से game.dart import नहीं होता)
class _SlantShape extends OutlinedBorder {
  const _SlantShape({super.side});
  static const _s = 10.0;
  Path _path(Rect r) => SlantBorder(slant: _s).getOuterPath(r);
  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _path(rect.deflate(side.width));
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width == 0) return;
    canvas.drawPath(_path(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) => _SlantShape(side: side.scale(t));
  @override
  _SlantShape copyWith({BorderSide? side}) => _SlantShape(side: side ?? this.side);
}

/// दर्जा 2 — tonal (उस चीज़ के रंग में)। 40 dp दिखता, 48 छूने की जगह।
class TonalBtn extends StatelessWidget {
  const TonalBtn(this.label, {super.key, required this.color, this.icon, this.onPressed, this.expand = true});
  final String label;
  final Color color;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool expand;
  @override
  Widget build(BuildContext context) {
    final on = onPressed != null;
    if (Plain.on) {
      final red = plainTone(color) == PlainTone.red;
      return Opacity(
        opacity: on ? 1 : .45,
        child: PlainTap(
          onTap: onPressed,
          child: Container(
            constraints: const BoxConstraints(minHeight: Plain.btnWide),
            padding: EdgeInsets.symmetric(horizontal: label.isEmpty ? 4 : 12, vertical: 2),
            decoration: ShapeDecoration(color: Plain.white, shape: SlantBorder(side: BorderSide(color: red ? Plain.red : Plain.edge))),
            child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              if (icon != null) ...[Icon(icon, size: 17, color: red ? Plain.red : Plain.blue), if (label.isNotEmpty) const SizedBox(width: 5)],
              if (label.isNotEmpty) Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: ts(14, w: FontWeight.w700, c: red ? Plain.redInk : Plain.ink, h: 1.15)))),
            ]),
          ),
        ),
      );
    }
    final box = Container(
      height: Plain.h(36),
      padding: EdgeInsets.symmetric(horizontal: label.isEmpty ? 4 : 14),
      decoration: ShapeDecoration(
        gradient: OpLinear(colors: [C.tint(color, .22), C.tint(color, .08)]),
        shape: SlantBorder(slant: 7, side: BorderSide(color: color.withValues(alpha: .65))),
      ),
      alignment: Alignment.center,
      child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        if (icon != null) Icon(icon, color: G.readable(color), size: label.isEmpty ? 24 : 18),
        if (icon != null && label.isNotEmpty) const SizedBox(width: 6),
        if (label.isNotEmpty) Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, w: FontWeight.w700, c: G.readable(color), h: 1.15))),
      ]),
    );
    return Opacity(
      opacity: on ? 1 : .4,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const SlantBorder(slant: 7),
          onTap: onPressed,
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: box),
        ),
      ),
    );
  }
}

/// लिंक-बटन — सिर्फ़ अक्षर, सुनहरा या उस चीज़ का रंग; 44×48 छूने की जगह
class LinkBtn extends StatelessWidget {
  const LinkBtn(this.label, {super.key, this.color = C.gold, this.onPressed, this.icon, this.chevron = true});
  final String label;
  final Color color;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool chevron;
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: opRadius(10),
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: Plain.h(44), minWidth: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 16, color: color), const SizedBox(width: 4)],
              Flexible(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(14.5, w: FontWeight.w800, c: color, h: 1.2))),
              if (chevron) Icon(Icons.chevron_right_rounded, size: 18, color: color),
            ]),
          ),
        ),
      );
}

/// दर्जा 3 — chip। 32 dp दिखता; छूने की जगह 44 (ऊपर-नीचे 6 hit-slop)। चुना = भरा + किनार + ✓।
class ChipX extends StatelessWidget {
  const ChipX(this.label, {super.key, this.selected = false, this.color = C.gold, this.dot = false, this.icon, this.onTap, this.enabled = true, this.trailing});
  final String label;
  final bool selected, dot, enabled;
  final Color color;
  final IconData? icon;
  final VoidCallback? onTap;
  final String? trailing;
  @override
  Widget build(BuildContext context) {
    final lite = GfxScope.lite(context);
    final chip = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: Plain.on ? Plain.btn : 32,
      padding: EdgeInsets.symmetric(horizontal: Plain.on ? 9 : 12),
      // गेम-रूप: तिरछा chip (गोल pill नहीं)
      decoration: ShapeDecoration(
        color: Plain.on ? (selected ? Plain.blue : Plain.white) : (selected ? C.tint(color, .26) : const Duo(0xE6151A23, 0xFFFFFDF6, 0xE6FFFFFF)),
        shape: SlantBorder(slant: 7, side: BorderSide(color: Plain.on ? (selected ? Plain.blue : Plain.edge) : (selected ? color : C.line), width: selected && !Plain.on ? 1.6 : 1)),
        shadows: selected && !lite ? [OpGlow(color: color.withValues(alpha: .28), blurRadius: 10, spreadRadius: -2)] : null,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (selected && !Plain.on) ...[Icon(Icons.check_rounded, size: 16, color: color), const SizedBox(width: 4)],
        if (dot && !selected) ...[
          Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle /* oval-ok: सूचक-बिंदु */)),
          const SizedBox(width: 6),
        ],
        if (icon != null && !selected) ...[Icon(icon, size: 15, color: C.muted), const SizedBox(width: 5)],
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(14, w: selected ? FontWeight.w800 : FontWeight.w600, c: selected ? (Plain.on ? Plain.white : color) : C.text, h: 1.1)),
        ),
        if (trailing != null) ...[const SizedBox(width: 5), Text(trailing!, style: numStyle(13, color: selected ? (Plain.on ? Plain.white : color) : C.muted))],
      ]),
    );
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      child: Opacity(
        opacity: enabled ? 1 : .4,
        child: InkWell(
          customBorder: const SlantBorder(slant: 7),
          onTap: enabled ? onTap : null,
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: chip),
        ),
      ),
    );
  }
}

/// Dropdown का खाना — ऊपर 18 का लेबल ("1. विषय"), 40 का खाना, सुनहरा ⌄। छूने पर शीट।
class DropField extends StatelessWidget {
  const DropField({super.key, required this.label, required this.value, this.accent = C.gold, this.icon, this.onTap, this.placeholder = false, this.onCard = false});
  final String label, value;
  final Color accent;

  /// डिब्बे के भीतर (सीधे पन्ने पर नहीं): लाइट में डिब्बा क्रीम है, पन्ना गहरा
  final bool onCard;
  final IconData? icon;
  final VoidCallback? onTap;

  /// अभी चुना नहीं ("टॉपिक चुनें") — धुँधले अक्षर
  final bool placeholder;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '$label: $value',
        excludeSemantics: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          // पूरा वाक्य ("2. उस विषय का भाग चुनें") — 320 dp / English में 2 पंक्ति तक
          ConstrainedBox(constraints: const BoxConstraints(minHeight: 18), child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12.5, c: onCard ? C.muted : C.muted.pg, w: FontWeight.w700, h: 1.2))),
          const SizedBox(height: 2),
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: opRadius(12),
              child: Ink(
                height: Plain.h(40),
                padding: const EdgeInsets.only(left: 12, right: 6),
                decoration: BoxDecoration(
                  gradient: const OpLinear(colors: [Duo(0xE61C2330, 0xFFF4EBD3, 0xE6F3F6FA), Duo(0xD9151A23, 0xFFFFFDF6, 0xD9FFFFFF)]),
                  borderRadius: opRadius(12),
                  border: Border.all(color: accent.withValues(alpha: .45)),
                ),
                child: Row(children: [
                  if (icon != null) ...[Icon(icon, size: 18, color: accent), const SizedBox(width: 8)],
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(value, maxLines: 1, style: ts(16, w: placeholder ? FontWeight.w600 : FontWeight.w800, c: placeholder ? C.muted : C.text, h: 1.15)),
                    ),
                  ),
                  DropArrow(icon: Icons.expand_more_rounded, color: accent, size: 24),
                ]),
              ),
            ),
          ),
        ]),
      );
}

/// टिकी टॉपिक-पट्टी: 📍 विषय › भाग › टॉपिक  बदलें ⌄  — 36 dp, छूने पर वही चुनाव
class TopicBar extends StatelessWidget {
  const TopicBar(this.path, {super.key, required this.changeLabel, this.onTap});
  final String path, changeLabel;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: onTap != null,
        label: '$path · $changeLabel',
        excludeSemantics: true,
        child: Material(
          color: C.surface2.withValues(alpha: .96),
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: Plain.h(36),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
              child: Row(children: [
                const Icon(Icons.place_rounded, size: 17, color: C.gold),
                const SizedBox(width: 6),
                Expanded(child: Text(path, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, w: FontWeight.w700, h: 1.1))),
                if (onTap != null) ...[
                  const SizedBox(width: 6),
                  Text(changeLabel, style: ts(13, w: FontWeight.w800, c: C.gold, h: 1.1)),
                  DropArrow(icon: Icons.expand_more_rounded, size: 18, color: C.gold),
                ],
              ]),
            ),
          ),
        ),
      );
}

/// एक टॉपिक के 3 टैब (नोट्स | वन-लाइनर | MCQ) — हर टैब का अपना रंग; बंद टैब धुँधला (कारण नीचे अलग लाइन में)।
class TopicTabs extends StatelessWidget {
  const TopicTabs({super.key, required this.index, required this.labels, this.disabled = const {}, this.counts = const ['', '', ''], this.onTap, this.subs});
  final int index;
  final List<String> labels;
  final Set<int> disabled;
  final List<String> counts;
  final ValueChanged<int>? onTap;

  /// v0.3.2 (निदेशक): असली बटन जैसे खाने — हर खाने का अपना रंग, आइकन, नाम, गिनती और एक छोटी पंक्ति
  /// ("पूरा टॉपिक पढ़ें"); चुना हुआ भरा हुआ + ✓ + उभरा। null = पुराने पतले टैब (पाठक के ऊपर)।
  final List<String>? subs;
  static const icons = [Icons.menu_book_rounded, Icons.bolt_rounded, Icons.task_alt_rounded];
  static const colors = [C.notes, C.ol, C.mcq];
  @override
  Widget build(BuildContext context) => subs != null ? _tiles(context) : _strip(context);

  Widget _tiles(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
        // IntrinsicHeight: तीनों खाने बराबर ऊँचे, किसी भी (बिना-सीमा ऊँचाई वाले) Column में
        child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Semantics(
                button: true,
                selected: i == index,
                enabled: !disabled.contains(i),
                label: '${labels[i]} ${counts[i]} ${subs![i]}',
                excludeSemantics: true,
                child: Opacity(
                  opacity: disabled.contains(i) ? .42 : 1,
                  child: OpGesture(
                    key: ValueKey('topic_tab_$i'),
                    onTap: onTap == null ? null : () => onTap!(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      constraints: const BoxConstraints(minHeight: 64),
                      margin: EdgeInsets.only(top: i == index ? 0 : 3),
                      padding: const EdgeInsets.fromLTRB(6, 7, 6, 7),
                      decoration: BoxDecoration(
                        color: i == index ? colors[i] : C.tint(colors[i], .16),
                        borderRadius: opRadius(14),
                        border: Border.all(color: i == index ? colors[i] : colors[i].withValues(alpha: .55), width: i == index ? 2 : 1.2),
                        boxShadow: i == index
                            ? [OpGlow(color: opShade(colors[i], Colors.black, .55), offset: const Offset(0, 3)), OpGlow(color: colors[i].withValues(alpha: .35), blurRadius: 12)]
                            : null,
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        // आइकन + गिनती ऊपर, नाम अपनी पंक्ति में (320 dp / English में भी पूरा — ज़रूरत हो तो थोड़ा छोटा)
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(i == index ? Icons.check_circle_rounded : icons[i], size: 17, color: i == index ? C.onAccent : colors[i]),
                          if (counts[i].isNotEmpty) ...[const SizedBox(width: 4), Text(counts[i], style: numStyle(12.5, color: i == index ? C.onAccent : C.muted))],
                        ]),
                        const SizedBox(height: 1),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(labels[i], maxLines: 1, style: ts(14.5, w: FontWeight.w800, c: i == index ? C.onAccent : C.text, h: 1.1)),
                        ),
                        const SizedBox(height: 2),
                        Text(subs![i], maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: ts(11.5, w: FontWeight.w700, c: i == index ? C.onAccent : C.muted, h: 1.15)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ])),
      );

  Widget _strip(BuildContext context) => Container(
        height: Plain.h(44),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
        child: Row(children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == index,
                enabled: !disabled.contains(i),
                child: Opacity(
                  opacity: disabled.contains(i) ? .38 : 1,
                  child: InkWell(
                    key: ValueKey('topic_tab_$i'),
                    onTap: onTap == null ? null : () => onTap!(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      decoration: BoxDecoration(
                        color: i == index ? C.tint(colors[i], .18) : null,
                        border: Border(bottom: BorderSide(color: i == index ? colors[i] : Colors.transparent, width: 3)),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(icons[i], size: 18, color: colors[i]),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(labels[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ts(15, w: FontWeight.w800, c: i == index ? colors[i] : C.text, h: 1.1)),
                        ),
                        if (counts[i].isNotEmpty) Text(' ${counts[i]}', style: numStyle(12, color: C.muted)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );
}

/// पढ़ो → याद करो → परखो (हर टॉपिक के 3 निशान)
class PathTicks extends StatelessWidget {
  const PathTicks({super.key, required this.done, required this.labels, this.size = 13.5});
  final List<bool> done;
  final List<String> labels;
  final double size;
  static const colors = [C.notes, C.ol, C.mcq];
  @override
  Widget build(BuildContext context) => Wrap(crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 2, children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.arrow_forward_rounded, size: 14, color: C.faint)),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(done[i] ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: size + 3.5, color: done[i] ? colors[i] : C.faint),
            const SizedBox(width: 3),
            Text(labels[i], style: ts(size, w: FontWeight.w800, c: done[i] ? colors[i] : C.muted, h: 1.1)),
          ]),
        ],
      ]);
}

/// मिशन की पंक्ति: रंगीन hex-आइकन · नाम/उप-पाठ · "शुरू" chip; अगला काम उभरा हुआ
class MissionLine extends StatelessWidget {
  const MissionLine(
      {super.key, required this.icon, required this.color, required this.title, required this.sub, required this.action, this.done = false, this.next = false, this.onTap, this.enabled = true});
  final IconData icon;
  final Color color;
  final String title, sub, action;
  final bool done, next, enabled;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: enabled ? 1 : .45,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: enabled ? onTap : null,
              borderRadius: opRadius(14),
              child: Ink(
                padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
                decoration: BoxDecoration(
                  color: next ? C.tint(color, .14) : Colors.transparent,
                  borderRadius: opRadius(14),
                  border: Border.all(color: next ? color.withValues(alpha: .7) : Colors.transparent, width: 1.3),
                ),
                child: Row(children: [
                  HexIcon(icon, color: done ? C.easy : color, size: 36, done: done),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title,
                          maxLines: 2,
                          style: ts(16, w: FontWeight.w800, c: done ? C.faint : C.text, h: 1.25)
                              .copyWith(decoration: done ? TextDecoration.lineThrough : null, decorationColor: C.faint)),
                      Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(13, c: C.muted, h: 1.25)),
                    ]),
                  ),
                  if (!done) ...[
                    const SizedBox(width: 8),
                    Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      decoration: ShapeDecoration(color: next ? color : C.tint(color, .2), shape: const SlantBorder(slant: 7)),
                      child: Text(action, style: ts(13.5, w: FontWeight.w800, c: next ? C.onAccent : color, h: 1.1)),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
      );
}

/// Switch-पंक्ति (48 dp, पूरी पंक्ति छूने योग्य) — चालू = रंगीन + ✓
class SwitchRow extends StatelessWidget {
  const SwitchRow({super.key, required this.title, required this.value, required this.onChanged, this.sub, this.icon, this.color = C.gold});
  final String title;
  final String? sub;
  final IconData? icon;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color color;
  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: InkWell(
          borderRadius: opRadius(12),
          onTap: onChanged == null ? null : () => onChanged!(!value),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: Plain.h(48)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(children: [
                if (icon != null) ...[Icon(icon, color: value ? color : C.muted, size: 22), const SizedBox(width: 12)],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(title, style: ts(15.5, w: FontWeight.w700)),
                    if (sub != null) Text(sub!, style: ts(12.5, c: C.muted, h: 1.3)),
                  ]),
                ),
                Switch(
                  value: value,
                  onChanged: onChanged,
                  activeThumbColor: C.bg,
                  // "चालू" का एक ही रंग पूरे ऐप में (समीक्षा 06: संगीत बैंगनी, बाकी हरे-नीले) — चिह्न अपने रंग में
                  activeTrackColor: G.green,
                  thumbIcon: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? const Icon(Icons.check_rounded, size: 14, color: G.green) : null),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// Radio-पंक्ति (56 dp, दो लाइन) — नोट्स के स्रोत, मेरा स्तर
class RadioRow extends StatelessWidget {
  const RadioRow({super.key, required this.title, this.sub, required this.selected, this.onTap, this.enabled = true, this.color = C.notes, this.trailing});
  final String title;
  final String? sub;
  final bool selected, enabled;
  final VoidCallback? onTap;
  final Color color;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        enabled: enabled,
        button: true,
        child: Opacity(
          opacity: enabled ? 1 : .45,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              customBorder: const ChamferShape(cut: 9),
              onTap: enabled ? onTap : null,
              child: Ink(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                // गेम-रूप: कटे कोनों वाली पंक्ति; चुनी हुई = रंगीन किनार + हल्का भराव
                decoration: ShapeDecoration(
                  gradient: selected
                      ? OpLinear(colors: [C.tint(color, .22), C.tint(color, .08)])
                      : const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF151A33, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF0D1122, 0xFFFFFDF6, 0xFFFFFFFF)]),
                  shape: ChamferShape(cut: 9, side: BorderSide(color: selected ? color : C.line, width: selected ? 1.6 : 1)),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: Plain.h(40)),
                  child: Row(children: [
                    // गोल radio की जगह तिरछा निशान (चुना = भरा)
                    Container(
                      width: 20,
                      height: 16,
                      decoration: ShapeDecoration(
                        color: selected ? color : Colors.transparent,
                        shape: SlantBorder(slant: 5, side: BorderSide(color: selected ? color : C.faint, width: 1.6)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(title, style: ts(15.5, w: FontWeight.w800, c: selected ? C.text : C.text, h: 1.2)),
                        if (sub != null) Text(sub!, style: ts(12.5, c: C.muted, h: 1.3)),
                      ]),
                    ),
                    ?trailing,
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

/// ☰ मेनू बटन — कटे कोने, 48 छूने की जगह (हर टैब के हेडर में ऊपर-बाएँ)
class MenuButton extends StatelessWidget {
  const MenuButton({super.key, required this.onTap, required this.tooltip});
  final VoidCallback onTap;
  final String tooltip;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          label: tooltip,
          excludeSemantics: true,
          child: InkWell(
            key: const ValueKey('menu_button'),
            onTap: onTap,
            customBorder: const ChamferBorder(cut: 9),
            child: SizedBox(
              width: 48,
              height: Plain.h(48),
              child: Center(
                child: Container(
                  width: 42,
                  height: Plain.h(42),
                  decoration: ShapeDecoration(
                    shape: ChamferBorder(cut: 9, gradient: neonEdge(C.gold), width: 1.2),
                    gradient: const OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Duo(0xFF1A2130, 0xFFF4EBD3, 0xFFF3F6FA), Duo(0xFF10141C, 0xFFFFFDF6, 0xFFFFFFFF)]),
                  ),
                  child: const Icon(Icons.menu_rounded, color: C.gold, size: 24),
                ),
              ),
            ),
          ),
        ),
      );
}

/// असली चित्र (assets/illustrations/*.webp) — decode छोटे नाप में (cacheWidth), गोल कोने, हल्की सुनहरी किनार।
/// चित्र कभी पाठ के पीछे नहीं; हमेशा अपने खाने में।
class Illo extends StatelessWidget {
  const Illo(this.name, {super.key, this.size = 72, this.radius = 14, this.border = true});
  final String name;
  final double size, radius;
  final bool border;
  /// सादा रूप: गहरे चित्र की जगह हल्के नीले खाने में एक आइकन
  static const _icons = {
    'arcade': Icons.sports_esports_rounded,
    'boss': Icons.shield_rounded,
    'coins': Icons.toll_rounded,
    'current_affairs': Icons.newspaper_rounded,
    'empty': Icons.inbox_rounded,
    'ess_kit': Icons.style_rounded,
    'friends': Icons.group_rounded,
    'jobs': Icons.work_rounded,
    'locked': Icons.lock_rounded,
    'mcq': Icons.task_alt_rounded,
    'mock': Icons.description_rounded,
    'notes': Icons.menu_book_rounded,
    'oneliner': Icons.bolt_rounded,
    'pet': Icons.directions_run_rounded,
    'physical': Icons.directions_run_rounded,
    'reward': Icons.card_giftcard_rounded,
    'study_room': Icons.timer_rounded,
    'surprise': Icons.redeem_rounded,
  };

  @override
  Widget build(BuildContext context) {
    if (Plain.on) {
      final d = size * .7;
      return Container(
        width: d,
        height: d,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: Plain.tint, borderRadius: opRadius(radius)),
        child: Icon(_icons[name] ?? Icons.inbox_rounded, size: d * .55, color: Plain.blue),
      );
    }
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round().clamp(64, 384);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: opRadius(radius),
        border: border ? Border.all(color: C.gold.withValues(alpha: .35)) : null,
        color: const Duo(0xFF0B1426, 0xFFFFFDF6, 0xFFFFFFFF),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset('assets/illustrations/$name.webp',
          width: size, height: size, fit: BoxFit.cover, cacheWidth: px, gaplessPlayback: true, excludeFromSemantics: true,
          errorBuilder: (_, _, _) => const SizedBox()),
    );
  }
}

/// फ़ीचर-कार्ड: क्या? क्यों? कब? (REPORT §10) — चित्र बाएँ, अपना रंग, कटे कोने; नीचे दूसरा बटन/लिंक
class FeatureCard extends StatelessWidget {
  const FeatureCard({
    super.key,
    required this.title,
    required this.what,
    required this.color,
    this.illo,
    this.badge,
    this.why,
    this.action,
    this.onTap,
    this.footer,
    this.illoSize = 84,
  });
  final String title, what;
  final String? illo, badge, why, action;
  final Color color;
  final VoidCallback? onTap;
  final Widget? footer;
  final double illoSize;
  @override
  Widget build(BuildContext context) => Glass(
        chamfer: true,
        accent: color,
        glow: true,
        fill: Color.lerp(const Duo(0xFF1A2130, 0xFFF4EBD3, 0xFFF3F6FA), color, .10),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (illo != null) ...[Illo(illo!, size: illoSize), const SizedBox(width: 12)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: ts(18, w: FontWeight.w800, c: color, h: 1.2)),
                if (badge != null) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: ShapeDecoration(color: C.tint(color, .22), shape: SlantBorder(slant: 5, side: BorderSide(color: color.withValues(alpha: .5)))),
                    child: Text(badge!, style: ts(12, w: FontWeight.w800, c: color, h: 1.3)),
                  ),
                ],
                const SizedBox(height: 6),
                Text(what, style: ts(14, c: C.text, h: 1.4)),
              ]),
            ),
          ]),
          if (why != null || action != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(child: why == null ? const SizedBox() : Text(why!, style: ts(13, c: C.muted, h: 1.35))),
                if (action != null) ...[
                  const SizedBox(width: 8),
                  TonalBtn(action!, color: color, icon: Icons.arrow_forward_rounded, expand: false, onPressed: onTap),
                ],
              ]),
            ),
          ?footer,
        ]),
      );
}

/// गोल गिनती-खाना (सार-popup, सिक्के): बड़ी संख्या + छोटा नाम
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.value, required this.label, this.color = C.text});
  final String value, label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(color: C.tint(color, .12), borderRadius: opRadius(12), border: Border.all(color: color.withValues(alpha: .35))),
        child: Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: numStyle(24, color: color))),
          const SizedBox(height: 2),
          Text(label, textAlign: TextAlign.center, maxLines: 2, style: ts(12.5, c: C.muted, h: 1.2)),
        ]),
      );
}

/// गोल प्रगति-घेरा (popup) — रंग-ढाल, 300 ms में भरता
class GlowRing extends StatelessWidget {
  const GlowRing({super.key, required this.from, required this.to, this.size = 72, this.color = C.notes, required this.child});
  final double from, to, size;
  final Color color;
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: from, end: to),
        duration: GfxScope.still(context) ? Duration.zero : const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => SizedBox(
          width: size,
          height: size,
          child: Stack(fit: StackFit.expand, children: [
            CircularProgressIndicator(value: v.clamp(0, 1), strokeWidth: 7, strokeCap: StrokeCap.round, backgroundColor: C.hi.withValues(alpha: .08), color: color),
            Center(child: child),
          ]),
        ),
      );
}
