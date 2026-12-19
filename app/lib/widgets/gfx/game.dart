// OPrep "गेम-रूप" साझा डिज़ाइन-सिस्टम (19 दिसं 2026, निदेशक का फ़ीडबैक; रिपोर्ट
// /mnt/project-files/oprep_redesign/रिपोर्ट_01_योजना.md §3)।
//
// नियम: कम शब्द · पतले कार्ड/बटन (40–44dp, छूने का क्षेत्र 48dp) · रंग = अर्थ
// (सुनहरा = सिक्के/रैंक/मुख्य बटन, लाल = ग़लती/ख़तरा, बैंगनी-गुलाबी = स्पेशल) ·
// तिरछे/कटे कोने · गति-बजट: हर स्क्रीन पर लगातार लूप केवल 1–2 चीज़ (सिक्के की चमक +
// सबसे ज़रूरी बटन); बाकी प्रभाव घटना पर। lite/कम-एनिमेशन में सब स्थिर (GfxScope.still)।
//
// हर स्क्रीन यही टुकड़े इस्तेमाल करे — अपना अलग रूप न बनाए।
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue;

import 'fx.dart';

/// गेम-रूप के रंग (C के ऊपर)। हर पट्टी-रंग का एक काम।
class G {
  static const bg = Color(0xFF07090F);
  static const s1 = Color(0xFF11162A);
  static const s2 = Color(0xFF1A2140);
  static const line = Color(0xFF2F3A66);
  static const muted = Color(0xFF9AA4C7);

  static const gold1 = Color(0xFFFFE27A);
  static const gold2 = Color(0xFFFFB300);
  static const gold3 = Color(0xFFE07B00);
  static const goldLip = Color(0xFFA85A00);
  static const onGold = Color(0xFF2A1700);
  static const goldGrad = [gold1, gold2, gold3];

  // 7 पट्टी-रंग (मिशन/सूची) — क्रम से
  static const red = Color(0xFFFF4D4D);
  static const orange = Color(0xFFFF9F1A);
  static const green = Color(0xFF2ECC71);
  static const cyan = Color(0xFF22C1E8);
  static const blue = Color(0xFF4D7CFF);
  static const violet = Color(0xFFB86BFF);
  static const amber = Color(0xFFFFC933);
  static const strips = [red, orange, green, cyan, blue, violet, amber];
  static Color strip(int i) => strips[i % strips.length];

  // सामग्री-प्रकार का एक रंग
  static const notes = Color(0xFF1F9D55);
  static const oneLiner = Color(0xFFD97706);
  static const mcq = Color(0xFF2563EB);
  static const pyq = Color(0xFF9333EA);
  static const ca = Color(0xFF0EA5E9);

  // ख़तरा/ग़लती
  static const danger1 = Color(0xFFFF6B6B);
  static const danger2 = Color(0xFFD91F2C);
  static const dangerLip = Color(0xFF7D0C15);

  // स्पेशल
  static const special1 = Color(0xFF9B35FF);
  static const special2 = Color(0xFFFF3DAE);

  /// रंग का गहरा रूप (पट्टी की पृष्ठभूमि में मिलाने को)
  static Color deep(Color c, [double k = .35]) => Color.lerp(c, const Color(0xFF0B0F1E), 1 - k)!;
}

/// तिरछा/कटे-कोने वाला आकार — बटन, पट्टी, chip सब इसी से।
/// [slant] = दाएँ नीचे (और बाएँ ऊपर, [both] हो तो) कितना कटे।
class SlantBorder extends OutlinedBorder {
  const SlantBorder({this.slant = 9, this.both = true, super.side});
  final double slant;
  final bool both;

  Path _path(Rect r) {
    final s = math.min(slant, r.height / 2);
    return Path()
      ..moveTo(r.left + (both ? s : 0), r.top)
      ..lineTo(r.right, r.top)
      ..lineTo(r.right - s, r.bottom)
      ..lineTo(r.left, r.bottom)
      ..close();
  }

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
  ShapeBorder scale(double t) => SlantBorder(slant: slant * t, both: both, side: side.scale(t));
  @override
  SlantBorder copyWith({BorderSide? side}) => SlantBorder(slant: slant, both: both, side: side ?? this.side);
}

/// कटे कोनों वाला कार्ड-आकार (बाएँ-ऊपर और दाएँ-नीचे)
class ChamferShape extends OutlinedBorder {
  const ChamferShape({this.cut = 10, super.side});
  final double cut;
  Path _p(Rect r) => Path()
    ..moveTo(r.left + cut, r.top)
    ..lineTo(r.right, r.top)
    ..lineTo(r.right, r.bottom - cut)
    ..lineTo(r.right - cut, r.bottom)
    ..lineTo(r.left, r.bottom)
    ..lineTo(r.left, r.top + cut)
    ..close();
  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _p(rect.deflate(side.width));
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _p(rect);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.width == 0) return;
    canvas.drawPath(_p(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) => ChamferShape(cut: cut * t, side: side.scale(t));
  @override
  ChamferShape copyWith({BorderSide? side}) => ChamferShape(cut: cut, side: side ?? this.side);
}

/// सुनहरी किनार वाला गेम-कार्ड (कटे कोने)। पतला: अंदर की जगह [pad]।
class GameCard extends StatelessWidget {
  const GameCard({super.key, required this.child, this.pad = const EdgeInsets.fromLTRB(10, 8, 10, 8), this.border = G.gold2, this.fill, this.cut = 10});
  final Widget child;
  final EdgeInsets pad;
  final Color border;
  final Gradient? fill;
  final double cut;
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: ChamferShape(cut: cut, side: BorderSide(color: border, width: 1.5)),
        gradient: fill ?? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF151A33), Color(0xFF0D1122)]),
        shadows: [BoxShadow(color: border.withValues(alpha: .18), blurRadius: 12)],
      ),
      child: Padding(padding: pad, child: child),
    );
  }
}

enum GameBtnKind { gold, danger, dark, accent }

/// गेम-बटन: तिरछा, gradient, नीचे गहरा "होंठ" (3D), दबाने पर 2dp नीचे।
/// [loop] = लगातार चमक (स्क्रीन का सबसे ज़रूरी बटन ही) · [pulse] = हल्की धड़कन।
class GameBtn extends StatefulWidget {
  const GameBtn({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.kind = GameBtnKind.gold,
    this.color,
    this.height = 42,
    this.loop = false,
    this.pulse = false,
    this.fontSize = 14.5,
    this.trailing,
    this.expand = true,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final GameBtnKind kind;

  /// kind = accent का रंग (या dark की किनार)
  final Color? color;
  final double height, fontSize;
  final bool loop, pulse, expand;
  final Widget? trailing;
  @override
  State<GameBtn> createState() => _GameBtnState();
}

class _GameBtnState extends State<GameBtn> with SingleTickerProviderStateMixin {
  bool _down = false;
  AnimationController? _p;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = GfxScope.still(context);
    if (widget.pulse && !still) {
      _p ??= AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
    } else {
      _p?.stop();
    }
  }

  @override
  void dispose() {
    _p?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final enabled = w.onTap != null;
    late final List<Color> grad;
    late final Color fg, lip;
    Color? edge;
    switch (w.kind) {
      case GameBtnKind.gold:
        grad = G.goldGrad;
        fg = G.onGold;
        lip = G.goldLip;
      case GameBtnKind.danger:
        grad = const [G.danger1, G.danger2];
        fg = Colors.white;
        lip = G.dangerLip;
      case GameBtnKind.accent:
        final c = w.color ?? G.blue;
        grad = [Color.lerp(c, Colors.white, .12)!, c, Color.lerp(c, Colors.black, .25)!];
        fg = Colors.white;
        lip = Color.lerp(c, Colors.black, .55)!;
      case GameBtnKind.dark:
        grad = const [Color(0xFF222A4D), G.s2];
        fg = const Color(0xFFDFE5FF);
        lip = const Color(0xFF0B0F22);
        edge = w.color ?? const Color(0xFF3A4677);
    }
    final shape = SlantBorder(slant: 9, side: edge == null ? BorderSide.none : BorderSide(color: edge, width: 1.2));
    final lipH = _down ? 1.0 : 3.5;
    Widget body = Container(
      height: w.height,
      decoration: ShapeDecoration(
        shape: shape,
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: grad),
        shadows: [BoxShadow(color: lip, offset: Offset(0, lipH), blurRadius: 0)],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        mainAxisSize: w.expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (w.icon != null) ...[Icon(w.icon, size: w.fontSize + 3, color: fg), const SizedBox(width: 6)],
          Flexible(
            child: Text(w.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: w.fontSize, color: fg, height: 1.1,
                    shadows: w.kind == GameBtnKind.gold ? null : const [Shadow(color: Color(0x66000000), offset: Offset(0, 1), blurRadius: 2)])),
          ),
          if (w.trailing != null) ...[const SizedBox(width: 6), w.trailing!],
        ],
      ),
    );
    if (w.loop) body = ShimmerSweep(period: const Duration(milliseconds: 2600), strength: .45, shape: shape, child: body);
    if (_p != null && w.pulse) {
      body = AnimatedBuilder(
        animation: _p!,
        builder: (_, c) => DecoratedBox(
          decoration: ShapeDecoration(shape: shape, shadows: [BoxShadow(color: grad[1].withValues(alpha: .25 + .45 * _p!.value), blurRadius: 6 + 12 * _p!.value)]),
          child: c,
        ),
        child: body,
      );
    }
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
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(
              heightFactor: 1,
              child: AnimatedSlide(offset: Offset(0, _down ? .05 : 0), duration: const Duration(milliseconds: 80), child: body),
            ),
          ),
        ),
      ),
    );
  }
}

/// तिरछी 3D रंगीन पट्टी (मिशन, सूची, मेनू)। बाएँ मोटी रंगीन किनार, नीचे भरती प्रगति-बार।
class GameStrip extends StatelessWidget {
  const GameStrip({
    super.key,
    required this.color,
    required this.title,
    this.sub,
    this.lead,
    this.trailing,
    this.progress,
    this.done = false,
    this.onTap,
    this.height = 46,
    this.tilt = true,
  });
  final Color color;
  final String title;
  final String? sub;

  /// बाएँ (क्रम-संख्या/आइकन)
  final Widget? lead;
  final Widget? trailing;

  /// 0–1, null = बार नहीं
  final double? progress;
  final bool done, tilt;
  final VoidCallback? onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final k = color;
    final content = Row(children: [
      if (lead != null) ...[lead!, const SizedBox(width: 8)],
      Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 14, color: Colors.white, height: 1.1)),
          if (sub != null)
            Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w600, fontSize: 11.5, color: Color.lerp(k, Colors.white, .25), height: 1.15)),
        ]),
      ),
      if (trailing != null) ...[const SizedBox(width: 6), trailing!],
    ]);
    Widget strip = Container(
      height: height,
      decoration: ShapeDecoration(
        shape: const SlantBorder(slant: 10, both: false),
        gradient: LinearGradient(colors: [G.deep(k, .55), const Color(0xFF121730)], stops: const [0, .55]),
      ),
      child: Stack(children: [
        Positioned(left: 0, top: 0, bottom: 0, child: Container(width: 5, color: k)),
        Padding(padding: const EdgeInsets.fromLTRB(13, 0, 14, 4), child: content),
        if (progress != null)
          Positioned(
            left: 5,
            right: 14,
            bottom: 3,
            child: ClipRect(
              child: Container(
                height: 3,
                color: Colors.white.withValues(alpha: .10),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: progress!.clamp(0, 1).toDouble(),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: ProgressHue.gradient(progress!)),
                      boxShadow: [BoxShadow(color: ProgressHue.at(progress!), blurRadius: 5)],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
    if (done) strip = Opacity(opacity: .6, child: strip);
    if (tilt) {
      // हल्का 3D झुकाव: दायाँ हिस्सा थोड़ा पीछे
      strip = Transform(alignment: Alignment.centerLeft, transform: Matrix4.identity()..setEntry(3, 2, .0012)..rotateY(-.10), child: strip);
    }
    if (onTap == null) return strip;
    return Semantics(
      button: true,
      label: sub == null ? title : '$title, $sub',
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: strip),
    );
  }
}

/// पट्टी के दाएँ "चलो ▶" / "✓" छोटा बटन
class StripGo extends StatelessWidget {
  const StripGo({super.key, required this.color, this.label, this.done = false});
  final Color color;
  final String? label;
  final bool done;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: ShapeDecoration(shape: const SlantBorder(slant: 5), color: color),
        child: done
            ? const Icon(Icons.check_rounded, size: 15, color: Color(0xFF06101F))
            : Text(label ?? '▶', style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 11.5, color: Color(0xFF06101F), height: 1.2)),
      );
}

/// गोल सुनहरा सिक्का (चमकदार)
class GoldCoin extends StatelessWidget {
  const GoldCoin({super.key, this.size = 20});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const RadialGradient(center: Alignment(-.3, -.4), colors: [Color(0xFFFFF6C2), G.gold2, Color(0xFFA35A00)], stops: [0, .45, 1]),
          boxShadow: [BoxShadow(color: G.gold2.withValues(alpha: .8), blurRadius: size * .4)],
        ),
        alignment: Alignment.center,
        child: Text('₹', style: TextStyle(fontSize: size * .52, fontWeight: FontWeight.w900, color: const Color(0xFF6B3A00), height: 1)),
      );
}

/// सिक्कों की सुनहरी पट्टी — हमेशा लगातार चमक-लूप (गति-बजट की पहली चीज़)।
class CoinShine extends StatelessWidget {
  const CoinShine({super.key, required this.text, this.onTap, this.big = false, this.border = G.gold2});
  final String text;
  final VoidCallback? onTap;
  final bool big;
  final Color border;
  @override
  Widget build(BuildContext context) {
    final h = big ? 32.0 : 28.0;
    final shape = SlantBorder(slant: 7, side: BorderSide(color: border, width: 1.5));
    Widget chip = Container(
      height: h,
      padding: const EdgeInsets.fromLTRB(5, 0, 11, 0),
      decoration: ShapeDecoration(shape: shape, gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3A2A00), Color(0xFF1D1500)])),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        GoldCoin(size: h - 9),
        const SizedBox(width: 5),
        Text(text, style: TextStyle(fontFamily: 'SpaceGrotesk', fontWeight: FontWeight.w700, fontSize: big ? 16 : 14, color: G.gold1, height: 1)),
      ]),
    );
    chip = ShimmerSweep(period: const Duration(milliseconds: 2400), strength: .55, shape: shape, child: chip);
    if (onTap == null) return chip;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 44), child: Center(widthFactor: 1, child: chip)),
      ),
    );
  }
}

/// छोटा तिरछा सुनहरा टैग (ID, लेवल, "इस हफ़्ते")
class GoldTag extends StatelessWidget {
  const GoldTag(this.text, {super.key, this.size = 11, this.colors = const [G.gold1, G.gold2]});
  final String text;
  final double size;
  final List<Color> colors;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
        decoration: ShapeDecoration(shape: const SlantBorder(slant: 5), gradient: LinearGradient(colors: colors)),
        child: Text(text, maxLines: 1, style: TextStyle(fontFamily: 'SpaceGrotesk', fontFamilyFallback: const ['Mukta'], fontWeight: FontWeight.w700, fontSize: size, color: G.onGold, height: 1.25)),
      );
}

/// चमकती सुनहरी विभाजक-रेखा
class GoldDivider extends StatelessWidget {
  const GoldDivider({super.key, this.margin = const EdgeInsets.symmetric(vertical: 8, horizontal: 4)});
  final EdgeInsets margin;
  @override
  Widget build(BuildContext context) => Padding(
        padding: margin,
        child: Container(
          height: 2,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [G.gold2.withValues(alpha: 0), G.gold2, G.gold1, G.gold2, G.gold2.withValues(alpha: 0)]),
            boxShadow: [BoxShadow(color: G.gold2.withValues(alpha: .6), blurRadius: 6)],
          ),
        ),
      );
}

/// चमकता "☰ मेनू" बटन (हर स्क्रीन पर एक जैसा) — सादा तीन-लाइन नहीं।
class MenuGlowButton extends StatelessWidget {
  const MenuGlowButton({super.key, required this.onTap, this.label, this.badge = false});
  final VoidCallback onTap;

  /// null = केवल आइकन (तंग जगह)
  final String? label;
  final bool badge;
  @override
  Widget build(BuildContext context) {
    const shape = SlantBorder(slant: 6);
    Widget b = Container(
      height: 32,
      padding: EdgeInsets.symmetric(horizontal: label == null ? 8 : 9),
      decoration: ShapeDecoration(shape: shape, gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.goldGrad), shadows: [
        BoxShadow(color: G.gold2.withValues(alpha: .55), blurRadius: 10),
        const BoxShadow(color: G.goldLip, offset: Offset(0, 2.5)),
      ]),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.menu_rounded, size: 19, color: G.onGold),
        if (label != null) ...[
          const SizedBox(width: 3),
          Text(label!, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 12.5, color: G.onGold, height: 1)),
        ],
      ]),
    );
    b = ShimmerSweep(period: const Duration(milliseconds: 5000), strength: .5, shape: shape, child: b);
    return Semantics(
      button: true,
      label: label ?? 'menu',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(
          height: 48,
          child: Center(
            widthFactor: 1,
            child: Stack(clipBehavior: Clip.none, children: [
              b,
              if (badge)
                Positioned(right: -2, top: -3, child: Container(width: 9, height: 9, decoration: BoxDecoration(color: G.red, shape: BoxShape.circle, border: Border.all(color: G.bg, width: 1.5)))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// गेम-शीर्षक (मोटा, सफ़ेद→सुनहरा), पूरा बाएँ
class GameTitle extends StatelessWidget {
  const GameTitle(this.text, {super.key, this.size = 21, this.icon});
  final String text;
  final double size;
  final String? icon;
  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) => const LinearGradient(colors: [Colors.white, G.gold1]).createShader(r),
        child: Text(icon == null ? text : '$icon $text',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: size, color: Colors.white, height: 1.15, letterSpacing: .3)),
      );
}

/// STEP 1 / STEP 2 छोटा तिरछा बिल्ला + शीर्षक (+ हल्की उप-पंक्ति)
class StepHead extends StatelessWidget {
  const StepHead({super.key, required this.step, required this.title, this.hint});
  final String step, title;
  final String? hint;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 5),
        child: Row(children: [
          GoldTag(step, size: 10.5),
          const SizedBox(width: 7),
          Flexible(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: Colors.white, height: 1.1))),
          if (hint != null) ...[
            const SizedBox(width: 6),
            Flexible(child: Text(hint!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontSize: 11.5, color: G.muted, height: 1.1))),
          ],
        ]),
      );
}
