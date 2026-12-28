// OPrep "futuristic gaming" परत — सिर्फ़ Flutter painting, कोई image/asset नहीं।
// रंग ux_audit/proto (DS) के साथ मेल खाते हैं: My Progress का रंग = बैंगनी (violet) + गुलाबी + नीला, शीर्षक सुनहरे।
//
// नियम (निदेशक + सस्ते फ़ोन):
//  • reduced-motion (फ़ोन की सेटिंग) = कोई हलचल नहीं, सब अंतिम रूप में।
//  • "हल्के इफ़ेक्ट" (lite) = कोई blur नहीं, कम कण, 30 fps से कम, aurora स्थिर।
//  • हलचल धीमी और छोटी: 200–900 ms, कोई चमक-झपक (flashing) नहीं।
import 'package:oprep_style/plain.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../gfx/ds.dart' as ds;
import '../gfx/fx.dart' show GfxScope, Glass;

export '../gfx/fx.dart' show Aurora, AuroraPainter, ChamferBorder, Glass, HudBracket, Hues, neonEdge;

/// रंग — एक ही palette: theme.dart की C (v0.3.1 design system); यहाँ सिर्फ़ नाम
class PX {
  static const violet = C.mcq;
  static const violetDeep = Duo(0xFF6D4AE0, 0xFF6D4AE0, 0xFF1457B8);
  static const pink = C.games;
  static const blue = C.notes;
  static const teal = C.ol;
  static const orange = C.physical;
  static const rose = C.mock;
  static const easy = C.easy;
  static const medium = C.medium;
  static const hard = C.hard;
  static const gold = C.gold;
  static const goldLight = C.goldLight;
  static const goldDeep = C.goldDeep;
  static const glass1 = Duo(0xFF1A2130, 0xFFF4EBD3, 0xFFF3F6FA);
  static const glass2 = Duo(0xFF111620, 0xFFFFFDF6, 0xFFFFFFFF);

  /// इस टैब की aurora (बैंगनी, गुलाबी, नीला)
  static const progressHues = [violet, pink, blue];

  /// पृष्ठभूमि पर c का हल्का रंग (कार्ड/चिप भरने के लिए)
  static Color tint(Color c, [double a = .16]) => Color.alphaBlend(c.withValues(alpha: a), C.bg);
}

/// हलचल/इफ़ेक्ट की गुणवत्ता — My Progress टैब इसे एक बार लपेटता है।
class FxScope extends InheritedWidget {
  const FxScope({super.key, required this.liteMode, required this.reduceMotion, required this.clock, required super.child});

  /// कम blur/कण, 30 fps सीमा
  final bool liteMode;

  /// कोई हलचल नहीं (फ़ोन की "animations हटाएँ" सेटिंग)
  final bool reduceMotion;

  /// साझा घड़ी (aurora, सुनहरी चमक, बिल्लों की चमक) — एक ही ticker
  final FxClock clock;

  static FxScope? maybeOf(BuildContext c) => c.dependOnInheritedWidgetOfExactType<FxScope>();
  /// एक ही स्रोत: FxScope (मेरी प्रगति टैब, GfxScope से भरा) न हो तो ऐप-भर का GfxScope (सेटिंग / low-RAM)
  static bool lite(BuildContext c) => Plain.on || (maybeOf(c)?.liteMode ?? GfxScope.lite(c));
  static bool reduce(BuildContext c) => maybeOf(c)?.reduceMotion ?? (MediaQuery.maybeDisableAnimationsOf(c) ?? false);

  /// सस्ता फ़ोन? (≤720 px चौड़ी स्क्रीन और ≤2x घनत्व — अक्सर कम RAM वाले फ़ोन)
  static bool autoLite(ui.FlutterView v) => v.physicalSize.shortestSide <= 720 && v.devicePixelRatio <= 2.0;

  @override
  bool updateShouldNotify(FxScope old) => old.liteMode != liteMode || old.reduceMotion != reduceMotion || old.clock != clock;
}

/// एक ticker जो सिर्फ़ टैब दिखने पर चलता है और [fps] से ज़्यादा बार सूचना नहीं देता।
/// [t] = चलने के सेकंड (टैब छिपने पर रुकता है)।
class FxClock extends ChangeNotifier {
  FxClock(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }
  late final Ticker _ticker;
  double fps = 30;
  double t = 0;
  double _base = 0, _last = -1;

  bool get running => _ticker.isActive;

  void start() {
    if (_ticker.isActive) return;
    _base = t;
    _ticker.start();
  }

  void stop() {
    if (_ticker.isActive) _ticker.stop();
  }

  void _tick(Duration d) {
    final now = _base + d.inMicroseconds / 1e6;
    if (_last >= 0 && now - _last < 1 / fps - 1e-4) return;
    _last = now;
    t = now;
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// घड़ी से चलने वाला builder — [select] का नतीजा बदलने पर ही दोबारा बनता है (बाक़ी समय मुफ़्त)।
class ClockBuilder<T> extends StatefulWidget {
  const ClockBuilder({super.key, required this.select, required this.builder, this.still});

  /// घड़ी का समय → दिखने वाली अवस्था (जैसे चमक की जगह)। एक जैसी अवस्था = कोई काम नहीं।
  final T Function(double t) select;

  /// reduce/lite या घड़ी न होने पर यह अवस्था
  final T? still;
  final Widget Function(BuildContext context, T value) builder;
  @override
  State<ClockBuilder<T>> createState() => _ClockBuilderState<T>();
}

class _ClockBuilderState<T> extends State<ClockBuilder<T>> {
  FxClock? _clock;
  late T _v;
  bool _static = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final fx = FxScope.maybeOf(context);
    final clock = (fx == null || fx.reduceMotion || fx.liteMode) ? null : fx.clock;
    if (clock != _clock) {
      _clock?.removeListener(_on);
      _clock = clock?..addListener(_on);
    }
    _static = clock == null;
    _v = _static && widget.still != null ? widget.still as T : widget.select(clock?.t ?? 0);
  }

  void _on() {
    final v = widget.select(_clock!.t);
    if (v != _v) setState(() => _v = v);
  }

  @override
  void dispose() {
    _clock?.removeListener(_on);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _v);
}

/// हल्की कंपन-टिक (मील का पत्थर दिखने पर)
void fxHaptic({bool strong = false}) {
  if (strong) {
    HapticFeedback.mediumImpact();
  } else {
    HapticFeedback.selectionClick();
  }
}

// ------------------------------------------------------------------ एक ही implementation
// Aurora, ChamferBorder, neonEdge, HudBracket और काँच-कार्ड अब सिर्फ़ lib/widgets/gfx/fx.dart में (ऊपर export)।
// मेरी प्रगति का GlassCard उसी Glass को अपने नाप (गोलाई 18, padding 16, कटा कोना 16, किनार 1.4) के साथ बुलाता है।

/// काँच-जैसा कार्ड (मेरी प्रगति के नाप) — gfx [Glass] को सौंपता है।
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.accent,
    this.chamfer = false,
    this.radius = 18,
    this.padding = const EdgeInsets.all(16),
    this.glow = false,
    this.fill,
    this.onTap,
    this.solid = false,
    this.highlight,
  });
  final Widget child;
  final Color? accent;
  final bool chamfer, glow, solid;
  final Color? highlight;
  final double radius;
  final EdgeInsets padding;
  final Color? fill;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final f = fill ?? PX.glass1;
    return Glass(
      accent: accent,
      chamfer: chamfer,
      cut: 16,
      edgeWidth: 1.4,
      radius: radius,
      // Glass (Ink) किनार की मोटाई जितना अंदर ख़ुद छोड़ता है — नाप पहले जैसा रहे
      padding: (padding - EdgeInsets.all(chamfer ? 1.4 : 1.2)).clamp(EdgeInsets.zero, padding) as EdgeInsets,
      glow: glow,
      fill: f,
      fillEnd: Color.lerp(f, PX.glass2, .7),
      onTap: onTap,
      solid: solid,
      highlight: highlight,
      child: child,
    );
  }
}

/// सुनहरा खंड-शीर्षक — v0.3.1 में ऐप-भर की एक ही हेडिंग (gfx/ds.dart GoldHeading); यहाँ सिर्फ़ मेरी प्रगति वाले
/// नाप (19, ऊपर 22) के साथ उसी को बुलाया जाता है।
class GoldHeading extends StatelessWidget {
  const GoldHeading(this.text, {super.key, this.icon, this.size = 19, this.trailing, this.offset = 0, this.top = 22});
  final String text;
  final IconData? icon;
  final double size;
  final Widget? trailing;

  /// अलग-अलग शीर्षक अलग समय पर चमकें
  final double offset;
  final double top;

  @override
  Widget build(BuildContext context) =>
      ds.GoldHeading(text, icon: icon, size: size, trailing: trailing, offset: offset, padding: EdgeInsets.only(top: top, bottom: 10, left: 2, right: 2));
}

// ------------------------------------------------------------------ कण (particles)
/// एक बार फूटने वाला कण-गुच्छा (मील का पत्थर)। [play] बदलते ही फिर चलता है। reduce में कुछ नहीं।
class ParticleBurst extends StatefulWidget {
  const ParticleBurst({super.key, required this.play, this.color = PX.gold, this.size = 160, this.seed = 7, this.duration = const Duration(milliseconds: 800)});

  /// 0 = कभी नहीं; हर नए मान पर एक बार
  final int play;
  final Color color;
  final double size;
  final int seed;
  final Duration duration;
  @override
  State<ParticleBurst> createState() => _ParticleBurstState();
}

class _ParticleBurstState extends State<ParticleBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);

  @override
  void initState() {
    super.initState();
    if (widget.play > 0) WidgetsBinding.instance.addPostFrameCallback((_) => _go());
  }

  @override
  void didUpdateWidget(ParticleBurst old) {
    super.didUpdateWidget(old);
    if (widget.play != old.play && widget.play > 0) _go();
  }

  void _go() {
    if (!mounted || FxScope.reduce(context)) return;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lite = FxScope.lite(context);
    return IgnorePointer(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => _c.value == 0 || _c.value == 1
              ? const SizedBox.shrink()
              : CustomPaint(painter: SparkPainter(_c.value, widget.color, lite ? 8 : 22, widget.seed, lite)),
        ),
      ),
    );
  }
}

/// कण: बीच से बाहर उड़ते, धीरे-धीरे मिटते (4-कोने वाले तारे + बिंदु)
class SparkPainter extends CustomPainter {
  SparkPainter(this.t, this.c, this.n, this.seed, this.lite);
  final double t;
  final Color c;
  final int n, seed;
  final bool lite;
  @override
  void paint(Canvas canvas, Size s) {
    final rnd = math.Random(seed);
    final o = s.center(Offset.zero);
    final e = Curves.easeOutCubic.transform(t);
    final fade = (1 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);
    for (var i = 0; i < n; i++) {
      final a = rnd.nextDouble() * 2 * math.pi;
      final d = (.30 + rnd.nextDouble() * .70) * s.width / 2 * e;
      final p = o + Offset(math.cos(a) * d, math.sin(a) * d + 10 * t * t);
      final r = 1.2 + rnd.nextDouble() * 2.4;
      final col = i % 3 == 0 ? Colors.white : opShade(c, Colors.white, rnd.nextDouble() * .5);
      if (!lite) {
        canvas.drawCircle(p, r * 2.4, Paint()..color = c.withValues(alpha: .22 * fade)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
      }
      if (i.isEven) {
        drawStar(canvas, p, r * 2.2, col.withValues(alpha: fade));
      } else {
        canvas.drawCircle(p, r * .8, Paint()..color = col.withValues(alpha: fade));
      }
    }
  }

  @override
  bool shouldRepaint(SparkPainter o) => o.t != t;
}

/// 4-कोने वाला चमकता तारा
void drawStar(Canvas canvas, Offset c, double r, Color col) {
  final w = r * .28;
  final p = Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx + w * .4, c.dy - w * .4, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx + w * .4, c.dy + w * .4, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx - w * .4, c.dy + w * .4, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx - w * .4, c.dy - w * .4, c.dx, c.dy - r)
    ..close();
  canvas.drawPath(p, Paint()..color = col);
}

// ------------------------------------------------------------------ HUD XP पट्टी
/// गेम-जैसी XP पट्टी: खाँचे (segments), चमकती भराई। [value] 0..1
class HudBarPainter extends CustomPainter {
  HudBarPainter(this.v, this.n, this.c1, this.c2, this.lite, {this.edgeGlow = 0});
  final double v;
  final int n;
  final Color c1, c2;
  final bool lite;

  /// 0..1 — भरते समय आगे वाले किनारे की चमक
  final double edgeGlow;
  @override
  void paint(Canvas canvas, Size s) {
    if (Plain.on) {
      final r = Radius.circular(s.height / 2);
      canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, r), Paint()..color = Plain.line);
      if (v > 0) canvas.drawRRect(RRect.fromLTRBR(0, 0, math.max(s.width * v, s.height), s.height, r), Paint()..color = c2);
      return;
    }
    const gap = 2.5;
    final w = (s.width - gap * (n - 1)) / n;
    final filled = v * n;
    for (var i = 0; i < n; i++) {
      final x = i * (w + gap);
      final path = Path()
        ..moveTo(x + 3, 0)
        ..lineTo(x + w, 0)
        ..lineTo(x + w - 3, s.height)
        ..lineTo(x, s.height)
        ..close();
      canvas.drawPath(path, Paint()..color = C.hi.withValues(alpha: .08));
      final f = (filled - i).clamp(0.0, 1.0);
      if (f > 0) {
        final col = Color.lerp(c1, c2, i / math.max(1, n - 1))!;
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(x - 1, -2, w * f + 1, s.height + 4));
        if (!lite) canvas.drawPath(path, Paint()..color = col.withValues(alpha: .55)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
        canvas.drawPath(path, Paint()..shader = ui.Gradient.linear(Offset(x, 0), Offset(x, s.height), [opShade(col, Colors.white, .38), col]));
        canvas.restore();
      }
    }
    if (edgeGlow > 0 && v > 0 && !Plain.on) {
      final ex = v * s.width;
      final c = Offset(ex, s.height / 2);
      canvas.drawCircle(
          c,
          s.height * 1.6,
          Paint()
            ..shader = ui.Gradient.radial(c, s.height * 1.6,
                [C.hi.withValues(alpha: .85 * edgeGlow), c2.withValues(alpha: .45 * edgeGlow), c2.withValues(alpha: 0)], [0, .35, 1]));
    }
  }

  @override
  bool shouldRepaint(HudBarPainter o) => o.v != v || o.edgeGlow != edgeGlow || o.c1 != c1 || o.c2 != c2;
}
