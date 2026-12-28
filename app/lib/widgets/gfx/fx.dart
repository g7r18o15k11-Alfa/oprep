// OPrep v0.3.1 — "भविष्य के गेम" वाली परत (ux_audit/proto/fx.dart से, पक्का किया हुआ)।
// सब कुछ Flutter painting से; कोई image नहीं (चित्र अलग: illo.dart)।
//
// नियम (REPORT §11.2, §6.6):
//  • "कम एनिमेशन" (फ़ोन की सेटिंग) = कोई हलचल नहीं, सब स्थिर।
//  • "हल्के इफ़ेक्ट" (lite) = कोई blur नहीं, कोई glow-blur नहीं, aurora/चमक स्थिर। low-RAM फ़ोन पर अपने-आप,
//    और सेटिंग में switch।
//  • हलचल धीमी (200–350 ms, चमक 3–4 सेकंड में एक बार), कभी flashing नहीं।
//  • छिपे टैब में animation रुका (TickerMode — shell हर छिपे टैब को TickerMode(false) में रखता है)।
//  • blur (BackdropFilter) एक स्क्रीन पर ज़्यादा-से-ज़्यादा 2 जगह: मेनू और टिकी पट्टी।
import 'package:oprep_style/plain.dart';
import 'dart:math' as math;
import 'dart:typed_data' show Uint8List;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show G, SlantBorder;

import '../../core/theme.dart';

/// इफ़ेक्ट की गुणवत्ता — MaterialApp.builder में एक बार।
class GfxScope extends InheritedWidget {
  const GfxScope({super.key, required this.liteMode, this.plain = false, required super.child});

  /// लाइट का सादा रूप चालू (बदलते ही चलते एनिमेशन रुकें/चलें, इसलिए यहाँ भी)
  final bool plain;

  /// छात्र की सेटिंग या low-RAM फ़ोन
  final bool liteMode;

  /// हल्का रूप (blur, glow-blur, कण नहीं): छात्र की सेटिंग या low-RAM फ़ोन
  /// लाइट (सादा रूप) में हमेशा: चमक, कण, लूप वहाँ नहीं
  static bool lite(BuildContext c) => c.dependOnInheritedWidgetOfExactType<GfxScope>()?.liteMode == true || Plain.on;

  /// कोई हलचल नहीं: lite या फ़ोन का "कम एनिमेशन" (तब रूप वही, बस सब स्थिर)
  static bool still(BuildContext c) => lite(c) || (MediaQuery.maybeDisableAnimationsOf(c) ?? false);

  /// केवल छात्र की अपनी पसंद (हल्के इफ़ेक्ट / कम एनिमेशन)। जो हलचल पढ़ाई का हिस्सा है (टीचर का लिखना, पन्ना पलटना)
  /// वह इसी से रुकती है, सादे रूप से नहीं।
  static bool calm(BuildContext c) => c.dependOnInheritedWidgetOfExactType<GfxScope>()?.liteMode == true || (MediaQuery.maybeDisableAnimationsOf(c) ?? false);

  @override
  bool updateShouldNotify(GfxScope old) => old.liteMode != liteMode || old.plain != plain;
}

/// हर टैब का रंग-परिवार (aurora के 3 बादल) — REPORT §11.1
class Hues {
  static const today = [C.gold, C.physical, C.mcq];
  static const study = [C.notes, C.mcq, C.ol];
  static const room = [C.ol, C.notes, C.gold];
  static const friends = [C.mock, C.games, C.gold];
  static const progress = [C.mcq, C.games, C.notes];
  static const tabs = [today, study, room, friends, progress];

  /// टैब का मुख्य रंग (चुना आइकन, नीचे की पट्टी की किनार)
  static const accents = [C.gold, C.notes, C.ol, C.mock, C.mcq];
}

/// धीमी चलती रोशनी (3 रंगीन बादल) + बहुत हल्की HUD-जाली। ~15 fps, सिर्फ़ repaint (rebuild नहीं),
/// RepaintBoundary में, TickerMode से छिपे टैब में रुका, lite में स्थिर। [phase] = स्थिर फ़्रेम (screenshots)।
/// उँगली या झटके से स्क्रोल चल रहा है? तब पूरी स्क्रीन के पीछे वाले दृश्य रुकते हैं, ताकि हर फ़्रेम स्क्रोल को मिले।
/// main.dart का builder [listen] से जोड़ता है।
class ScrollQuiet {
  ScrollQuiet._();
  static final _w = Stopwatch()..start();
  static int _at = -1000;

  /// समय से, "ख़त्म" की सूचना से नहीं: पन्ना स्क्रोल के बीच बंद हो तो वह सूचना आती ही नहीं
  static bool get on => _w.elapsedMilliseconds - _at < 180;

  static Widget listen(Widget child) => NotificationListener<ScrollUpdateNotification>(
        onNotification: (_) {
          _at = _w.elapsedMilliseconds;
          return false;
        },
        child: child,
      );
}

class Aurora extends StatefulWidget {
  const Aurora({super.key, required this.colors, this.phase, this.child, this.particles = false});
  final List<Color> colors;
  final double? phase;
  final Widget? child;

  /// धीमे तैरते रोशनी-कण (रैंक, आज, पढ़ाई, प्रगति)
  final bool particles;
  @override
  State<Aurora> createState() => _AuroraState();
}

class _AuroraState extends State<Aurora> with SingleTickerProviderStateMixin {
  static const _period = Duration(seconds: 40);
  final _p = ValueNotifier<double>(.15);
  Ticker? _ticker;
  Duration _last = Duration.zero;
  double _from = .15;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(Aurora old) {
    super.didUpdateWidget(old);
    if (old.phase != widget.phase) _sync();
  }

  /// चलना/रुकना: एक ही ticker, रुककर वहीं से आगे (SingleTickerProvider दूसरा ticker नहीं बनाने देता)
  void _sync() {
    final run = widget.phase == null && !GfxScope.still(context);
    if (run) {
      final t = _ticker ??= createTicker((e) {
        // 15 fps काफ़ी — 40 सेकंड का चक्र
        if (ScrollQuiet.on || e - _last < const Duration(milliseconds: 66)) return;
        _last = e;
        _p.value = (_from + e.inMilliseconds / _period.inMilliseconds) % 1;
      });
      if (!t.isActive) {
        _from = _p.value;
        _last = Duration.zero;
        t.start();
      }
    } else {
      _ticker?.stop();
    }
    if (widget.phase != null) _p.value = widget.phase!;
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _p.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.passthrough, children: [
        if (!Plain.on)
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: AuroraPainter([for (final c in widget.colors) c.pg], _p, particles: widget.particles)),
          ),
        ),
        ?widget.child,
      ]);
}

class AuroraPainter extends CustomPainter {
  AuroraPainter(this.colors, this.phase, {this.particles = false}) : super(repaint: Listenable.merge([phase, _ready]));
  final List<Color> colors;
  final ValueListenable<double> phase;
  final bool particles;

  /// पीछे का रंगीन दृश्य एक बार छोटी तस्वीर बनकर रहता है। पहले स्क्रीन जितने बड़े तीन radial gradient और रेखाएँ स्क्रोल के हर
  /// फ़्रेम में दोबारा भरती थीं (25 दिसं 2026, निदेशक: "स्क्रोल अटकता है")। चलने का एहसास कणों से।
  /// पिक्सेल ख़ुद बनाए हैं (toImageSync नहीं): GPU वाली तस्वीर ऐप पीछे जाने पर खो सकती है।
  static const _k = 4.0;
  static const _a = .15 * 2 * math.pi;
  static final _made = <(int, int, int), ui.Image?>{};
  static final _ready = ValueNotifier<int>(0);

  static List<(Offset, double, Color, double)> _blobs(List<Color> colors, Size s) {
    final h = math.min(s.height, s.width * 2.4);
    return [
      (Offset(s.width * (.85 + .08 * math.sin(_a)), h * (.04 + .03 * math.cos(_a))), s.width * .95, colors[0], .30),
      (Offset(s.width * (.05 + .10 * math.cos(_a * .7)), h * (.36 + .05 * math.sin(_a))), s.width * .80, colors[1], .13),
      (Offset(s.width * (.70 + .10 * math.sin(_a * .5)), h * (.90 + .03 * math.cos(_a))), s.width * .90, colors[2 % colors.length], .11),
    ];
  }

  /// बनी तस्वीर; पहली बार null (तब सीधे gradient), बनते ही दोबारा पेंट
  static ui.Image? _back(List<Color> colors, Size s) {
    final key = (Object.hashAll(colors), s.width.round(), s.height.round());
    if (_made.containsKey(key)) return _made[key];
    if (_made.length >= 10) _made.remove(_made.keys.first)?.dispose();
    _made[key] = null;
    final w = math.max(1, (s.width / _k).ceil()), h = math.max(1, (s.height / _k).ceil());
    final px = Uint8List(w * h * 4);
    final blobs = _blobs(colors, s);
    for (var y = 0, o = 0; y < h; y++) {
      for (var x = 0; x < w; x++, o += 4) {
        var r = C.page.r, g = C.page.g, b = C.page.b;
        for (final (c, rad, col, al) in blobs) {
          final d = (Offset((x + .5) * _k, (y + .5) * _k) - c).distance / rad;
          if (d >= 1) continue;
          final t = al * (d < .45 ? 1 - .65 * d / .45 : .35 * (1 - d) / .55);
          r += (col.r - r) * t;
          g += (col.g - g) * t;
          b += (col.b - b) * t;
        }
        // हल्का बिखराव: 8-bit में रंग की पट्टियाँ न दिखें
        final n = ((x * 7 + y * 13) % 16) / 16;
        px[o] = (r * 255 + n).floor().clamp(0, 255);
        px[o + 1] = (g * 255 + n).floor().clamp(0, 255);
        px[o + 2] = (b * 255 + n).floor().clamp(0, 255);
        px[o + 3] = 255;
      }
    }
    ui.decodeImageFromPixels(px, w, h, ui.PixelFormat.rgba8888, (im) {
      if (!_made.containsKey(key)) return im.dispose();
      _made[key] = im;
      _ready.value++;
    });
    return null;
  }

  @override
  void paint(Canvas canvas, Size s) {
    final im = _back(colors, s);
    if (im != null) {
      canvas.drawImageRect(im, Offset.zero & Size(im.width * 1.0, im.height * 1.0), Offset.zero & s, Paint()..filterQuality = FilterQuality.low);
    } else {
      canvas.drawRect(Offset.zero & s, Paint()..color = C.page);
      for (final (c, r, col, alpha) in _blobs(colors, s)) {
        canvas.drawCircle(
            c,
            r,
            Paint()
              ..shader = ui.Gradient.radial(
                  c, r, [col.withValues(alpha: alpha), col.withValues(alpha: alpha * .35), col.withValues(alpha: 0)], const [0, .45, 1]));
      }
    }
    if (particles) {
      // धीमे ऊपर तैरते कण: हर कण की अपनी गति, चक्र में लौटते हुए
      final rnd = math.Random(11);
      for (var i = 0; i < 26; i++) {
        final x = rnd.nextDouble() * s.width;
        final speed = .4 + rnd.nextDouble() * .8;
        final y = (rnd.nextDouble() - phase.value * speed * 3) % 1 * s.height;
        final r = .8 + rnd.nextDouble() * 1.8;
        final col = colors[i % colors.length];
        canvas.drawCircle(Offset(x, y), r * 2.6, Paint()..color = col.withValues(alpha: .08));
        canvas.drawCircle(Offset(x, y), r, Paint()..color = Color.lerp(col, Colors.white, .5)!.withValues(alpha: .45));
      }
    }
  }

  @override
  bool shouldRepaint(AuroraPainter o) => !listEquals(o.colors, colors) || o.particles != particles;
}

// ------------------------------------------------------------------ shapes
/// HUD पैनल — कटे कोने। गोल कोनों की जगह (hero-कार्ड, टैब, बिल्ले)।
class ChamferBorder extends OutlinedBorder {
  const ChamferBorder({this.cut = 12, this.gradient, this.width = 1.2, this.corners = const [true, false, true, false], super.side});
  final double cut, width;
  final Gradient? gradient;
  final List<bool> corners; // TL, TR, BR, BL
  Path _path(Rect r) {
    if (Plain.on) return Plain.box(r);
    final c = [for (final x in corners) x ? math.min(cut, r.shortestSide / 2) : 0.0];
    return Path()
      ..moveTo(r.left + c[0], r.top)
      ..lineTo(r.right - c[1], r.top)
      ..lineTo(r.right, r.top + c[1])
      ..lineTo(r.right, r.bottom - c[2])
      ..lineTo(r.right - c[2], r.bottom)
      ..lineTo(r.left + c[3], r.bottom)
      ..lineTo(r.left, r.bottom - c[3])
      ..lineTo(r.left, r.top + c[0])
      ..close();
  }

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(width);
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _path(rect.deflate(width));
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (gradient == null && side == BorderSide.none) return;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = gradient != null ? width : side.width;
    if (gradient != null) {
      p.shader = gradient!.createShader(rect);
    } else {
      p.color = side.color;
    }
    canvas.drawPath(_path(rect.deflate(p.strokeWidth / 2)), p);
  }

  @override
  ShapeBorder scale(double t) => ChamferBorder(cut: cut * t, gradient: gradient, width: width * t, corners: corners, side: side.scale(t));
  @override
  ChamferBorder copyWith({BorderSide? side}) => ChamferBorder(cut: cut, gradient: gradient, width: width, corners: corners, side: side ?? this.side);
}

LinearGradient neonEdge(Color c) => OpLinear(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      // v0.3.6: किनारा पूरा दिखे (बीच में फीका न हो) — हर अर्थ-रंग पर पन्ने से ≥4:1
      colors: [c.withValues(alpha: .95), opShade(c, Colors.white, .2).withValues(alpha: .72), c.withValues(alpha: .80)],
      stops: const [0, .5, 1],
    );

/// काँच का पैनल। असली blur सिर्फ़ [blur] पर (मेनू, टिकी पट्टी); बाकी "नकली काँच" (पारदर्शी भराव +
/// ढाल-किनार) जो सस्ते फ़ोन पर मुफ़्त है। lite में ठोस 96% पैनल।
/// ऐप-भर का एक ही काँच-कार्ड: मेरी प्रगति का `GlassCard` भी इसी को बुलाता है ([solid], [highlight], [fillEnd])।
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.accent,
    this.blur = false,
    this.chamfer = false,
    this.radius = 16,
    this.padding = const EdgeInsets.all(14),
    this.glow = false,
    this.fill,
    this.fillEnd,
    this.onTap,
    this.cut = 14,
    this.edgeWidth = 1.3,
    this.solid = false,
    this.highlight,
  });
  final Widget child;

  /// किनार का रंग (null = हल्की सफ़ेद किनार)
  final Color? accent;
  final bool blur, chamfer, glow;
  final double radius, cut, edgeWidth;
  final EdgeInsets padding;
  final Color? fill;

  /// ढाल का दूसरा (नीचे-दाएँ) रंग; null = fill से अपने-आप
  final Color? fillEnd;
  final VoidCallback? onTap;

  /// ऊपर तैरने वाली चीज़ें (popup, सूचना): पारदर्शी नहीं — पीछे का पाठ न झलके
  final bool solid;

  /// ऊपर-बाएँ कोने से हल्की रंगीन रोशनी (हीरो कार्ड)
  final Color? highlight;

  ShapeBorder _shape() {
    final a = accent;
    if (Plain.on) return SlantBorder(side: BorderSide(color: a == null || edgeWidth < 1.8 ? Plain.line : a, width: edgeWidth < 1.8 ? 1 : 1.5));
    final edge = a == null
        // v0.3.6: बिना रंग वाले डिब्बे का किनारा भी साफ़ दिखे (C.fieldLine, पन्ने पर 3.95:1)
        ? const OpLinear(colors: [Duo(0xFF7A8499, 0xFF7A8499, 0xFFB9C4D3), C.fieldLine, Duo(0xFF727C92, 0xFF727C92, 0xFFB9C4D3)])
        : neonEdge(a);
    return chamfer ? ChamferBorder(cut: cut, gradient: edge, width: edgeWidth) : RoundGradBorder(radius, edge);
  }

  @override
  Widget build(BuildContext context) {
    final lite = GfxScope.lite(context);
    final shape = _shape();
    final f = fill;
    // लाइट: गहरी पृष्ठभूमि पर आधा पारदर्शी हल्का कार्ड मटमैला दिखता है, इसलिए ठोस
    final solid = this.solid || Duo.golden;
    final a1 = solid ? 1.0 : (lite ? .97 : .80), a2 = solid ? 1.0 : (lite ? .97 : .70);
    final deco = ShapeDecoration(
      shape: shape,
      gradient: OpLinear(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          if (Plain.on) ...[f == null ? Plain.white : Color.alphaBlend(f, Plain.white), f == null ? Plain.white : Color.alphaBlend(f, Plain.white)] else ...[
          (f ?? const Duo(0xFF1A2130, 0xFFF4EBD3, 0xFFF3F6FA)).withValues(alpha: a1),
          (fillEnd ?? (f == null ? const Duo(0xFF111620, 0xFFFFFDF6, 0xFFFFFFFF) : Color.lerp(f, C.bg, .35)!)).withValues(alpha: a2),
          ],
        ],
      ),
      shadows: glow && !lite && accent != null ? [OpGlow(color: accent!.withValues(alpha: .26), blurRadius: 20, spreadRadius: -4)] : null,
    );
    Widget inner = Padding(padding: padding, child: child);
    if (highlight != null && !Plain.on) {
      inner = DecoratedBox(
        decoration: ShapeDecoration(
          shape: chamfer ? ChamferBorder(cut: cut, width: 0) : RoundedRectangleBorder(borderRadius: opRadius(radius)),
          gradient: OpRadial(
            center: const Alignment(-.85, -.9),
            radius: 1.25,
            colors: [highlight!.withValues(alpha: .30), highlight!.withValues(alpha: .07), highlight!.withValues(alpha: 0)],
            stops: const [0, .5, 1],
          ),
        ),
        child: inner,
      );
    }
    Widget box = Ink(decoration: deco, child: inner);
    if (onTap != null) {
      box = Material(
        type: MaterialType.transparency,
        child: InkWell(customBorder: shape, onTap: onTap, child: box),
      );
    } else {
      box = Material(type: MaterialType.transparency, child: box);
    }
    if (blur && !lite) {
      box = ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14), child: box),
      );
    }
    return box;
  }
}

class RoundGradBorder extends ShapeBorder {
  const RoundGradBorder(this.r, this.g, {this.w = 1.2});
  final double r, w;
  final Gradient g;
  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(w);
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => Path()..addRRect(RRect.fromRectAndRadius(rect.deflate(w), Radius.circular(r)));
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(r)));
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) => canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(w / 2), Radius.circular(r)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..shader = g.createShader(rect));
  @override
  ShapeBorder scale(double t) => this;
}

// ------------------------------------------------------------------ icons, badges
Path hexPath(Size s) {
  if (Plain.on) return Path()..addOval(Offset.zero & s); // oval-ok: सादे रूप में नाम/चिह्न का गोला
  final w = s.width, h = s.height;
  return Path()
    ..moveTo(w * .5, 0)
    ..lineTo(w, h * .25)
    ..lineTo(w, h * .75)
    ..lineTo(w * .5, h)
    ..lineTo(0, h * .75)
    ..lineTo(0, h * .25)
    ..close();
}

/// षट्कोण में दो-रंगी आइकन — हर फ़ीचर का अपना रंग (मिशन, मेनू)।
class HexIcon extends StatelessWidget {
  const HexIcon(this.icon, {super.key, required this.color, this.size = 40, this.done = false});
  final IconData icon;
  final Color color;
  final double size;
  final bool done;
  @override
  Widget build(BuildContext context) => Plain.on
      ? Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: done ? Plain.greenTint : Plain.tint2), // oval-ok: चिह्न का गोला
          child: Icon(done ? Icons.check_rounded : icon, size: size * .55, color: done ? Plain.green : Plain.snap(color)),
        )
      : SizedBox(
        width: size,
        height: size * 1.08,
        child: CustomPaint(
          painter: _HexPainter(color, GfxScope.lite(context)),
          child: Center(
            child: ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (r) => OpLinear(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.white, color]).createShader(r),
              child: Icon(done ? Icons.check_rounded : icon, size: size * .5),
            ),
          ),
        ),
      );
}

class _HexPainter extends CustomPainter {
  _HexPainter(this.c, this.lite);
  final Color c;
  final bool lite;
  @override
  void paint(Canvas canvas, Size s) {
    final p = hexPath(s);
    if (!lite) {
      canvas.drawPath(
          p,
          Paint()
            ..color = c.withValues(alpha: .30)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    }
    canvas.drawPath(p, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(s.width, s.height), [c.withValues(alpha: .40), const Duo(0xFF0E1420, 0xFFFFFDF6, 0xFFFFFFFF)]));
    canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..shader = ui.Gradient.linear(Offset.zero, Offset(s.width, s.height), [c, c.withValues(alpha: .25)]));
  }

  @override
  bool shouldRepaint(_HexPainter o) => o.c != c || o.lite != lite;
}

enum Metal {
  gold([Duo(0xFFFFF1B8, 0xFFFFF1B8, 0xFF1457B8), Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8), Duo(0xFFB8860B, 0xFFB8860B, 0xFF1457B8), Duo(0xFFFFE08A, 0xFFFFE08A, 0xFF1457B8)]),
  silver([Color(0xFFFFFFFF), Duo(0xFFC9D1DC, 0xFFC9D1DC, 0xFFD5DCE6), Duo(0xFF8792A2, 0xFF8792A2, 0xFFB9C4D3), Duo(0xFFE6EBF2, 0xFFE6EBF2, 0xFFFFFFFF)]),
  bronze([Duo(0xFFFFD9B0, 0xFFFFD9B0, 0xFF1457B8), Duo(0xFFD98E4A, 0xFFD98E4A, 0xFF1457B8), Duo(0xFF8A4E1E, 0xFF8A4E1E, 0xFF1457B8), Duo(0xFFF0B27A, 0xFFF0B27A, 0xFF1457B8)]),
  steel([Duo(0xFF9FB4D6, 0xFF9FB4D6, 0xFF1457B8), Duo(0xFF4F6A93, 0xFF4F6A93, 0xFF1457B8), Duo(0xFF26364F, 0xFF26364F, 0xFF1457B8), Duo(0xFF6F8BB5, 0xFF6F8BB5, 0xFF1457B8)]);

  const Metal(this.stops);
  final List<Color> stops;
  Color get main => stops[1];

  /// लीडरबोर्ड रैंक का धातु: #1 सोना, #2 चाँदी, #3 काँसा, बाकी स्टील
  static Metal forRank(int rank) => switch (rank) { 1 => gold, 2 => silver, 3 => bronze, _ => steel };
}

/// धातु-बिल्ला (लेवल का नाम: गोल्ड / सिल्वर …)
class MetalBadge extends StatelessWidget {
  const MetalBadge(this.label, {super.key, this.metal = Metal.gold, this.small = false});
  final String label;
  final Metal metal;
  final bool small;
  @override
  Widget build(BuildContext context) => Plain.on
      ? Container(
          padding: EdgeInsets.symmetric(horizontal: small ? 8 : 10, vertical: 2),
          decoration: BoxDecoration(color: Plain.tint, borderRadius: opRadius(6)),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: small ? 12 : 13, fontWeight: FontWeight.w700, color: Plain.navy, height: 1.2)),
        )
      : Container(
        height: small ? 22 : 26,
        padding: EdgeInsets.symmetric(horizontal: small ? 8 : 10),
        decoration: ShapeDecoration(
          shape: const ChamferBorder(cut: 6, corners: [true, true, true, true]),
          gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: metal.stops),
        ),
        alignment: Alignment.center,
        child: Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: small ? 12 : 13, fontWeight: FontWeight.w800, color: const Duo(0xFF1B1405, 0xFF1B1405, 0xFFFFFFFF), height: 1.1)),
      );
}

// ------------------------------------------------------------------ progress
/// खानेदार XP-पट्टी (गेम जैसी), हल्की चमक; भरना 300 ms में बढ़ता है (lite में तुरंत)।
class HudBar extends StatelessWidget {
  const HudBar({super.key, required this.value, this.segments = 16, this.color = C.gold, this.color2, this.height = 12});
  final double value;
  final int segments;
  final Color color;
  final Color? color2;
  final double height;
  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    final lite = GfxScope.lite(context);
    Widget bar(double x) => SizedBox(
          height: height,
          child: CustomPaint(painter: _HudBarPainter(x, segments, color, color2 ?? color, lite), size: Size.infinite),
        );
    if (lite) return bar(v);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: v),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      builder: (context, x, _) => bar(x),
    );
  }
}

class _HudBarPainter extends CustomPainter {
  _HudBarPainter(this.v, this.n, this.c1, this.c2, this.lite);
  final double v;
  final int n;
  final Color c1, c2;
  final bool lite;
  @override
  void paint(Canvas canvas, Size s) {
    if (Plain.on) {
      final h = math.min(s.height, 8.0), r = Radius.circular(2);
      final track = Rect.fromLTWH(0, (s.height - h) / 2, s.width, h);
      canvas.drawRRect(RRect.fromRectAndRadius(track, r), Paint()..color = Plain.line);
      if (v > 0) canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, track.top, s.width * v, h), r), Paint()..color = Plain.snap(c1));
      return;
    }
    const gap = 2.5;
    final w = (s.width - gap * (n - 1)) / n;
    final filled = v * n;
    final slant = math.min(3.0, w / 3);
    for (var i = 0; i < n; i++) {
      final x = i * (w + gap);
      final path = Path()
        ..moveTo(x + slant, 0)
        ..lineTo(x + w, 0)
        ..lineTo(x + w - slant, s.height)
        ..lineTo(x, s.height)
        ..close();
      canvas.drawPath(path, Paint()..color = C.hi.withValues(alpha: .08));
      final f = (filled - i).clamp(0.0, 1.0);
      if (f > 0) {
        final col = Color.lerp(c1, c2, n == 1 ? 0 : i / (n - 1))!;
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(x, 0, w * f, s.height));
        if (!lite) {
          canvas.drawPath(
              path,
              Paint()
                ..color = col.withValues(alpha: .5)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
        }
        canvas.drawPath(path, Paint()..shader = ui.Gradient.linear(Offset(x, 0), Offset(x, s.height), [opShade(col, Colors.white, .35), col]));
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_HudBarPainter o) => o.v != v || o.c1 != c1 || o.c2 != c2 || o.n != n;
}

/// परीक्षा-पैलेट जैसा क्रम-संख्या गोला (प्रगति)
class NumCircle extends StatelessWidget {
  const NumCircle(this.n, {super.key, this.fill, this.partial = 0, this.size = 40, this.current = false});
  final int n;
  final Color? fill;
  final double partial;
  final double size;
  final bool current;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _NumPainter(fill, partial, current),
          child: Center(child: Text('$n', style: numStyle(size * .36, color: fill != null ? C.onAccent : (current ? C.gold : C.text)))),
        ),
      );
}

class _NumPainter extends CustomPainter {
  _NumPainter(this.fill, this.partial, this.current);
  final Color? fill;
  final double partial;
  final bool current;
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2 - 2;
    final f = fill;
    if (f != null) {
      canvas.drawCircle(c, r, Paint()..shader = ui.Gradient.radial(c.translate(-r * .3, -r * .3), r * 1.4, [opShade(f, Colors.white, .35), f]));
    } else {
      canvas.drawCircle(c, r, Paint()..color = const Duo(0xFF121722, 0xFFFFFDF6, 0xFFFFFFFF));
      canvas.drawCircle(
          c,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = current ? 2 : 1.4
            ..color = current ? C.gold : C.hi.withValues(alpha: .22));
      if (partial > 0) {
        canvas.drawArc(
            Rect.fromCircle(center: c, radius: r),
            -math.pi / 2,
            2 * math.pi * partial,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..strokeCap = StrokeCap.round
              ..color = C.ol);
      }
    }
  }

  @override
  bool shouldRepaint(_NumPainter o) => o.fill != fill || o.partial != partial || o.current != current;
}

/// "अभी पढ़ रहे" का धड़कता बिंदु (lite में स्थिर)
class PulseDot extends StatefulWidget {
  const PulseDot({super.key, this.color = C.easy, this.size = 10});
  final Color color;
  final double size;
  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    GfxScope.still(context) ? _c.stop() : _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color, boxShadow: [ // oval-ok: चमकता सूचक-बिंदु
            OpGlow(color: widget.color.withValues(alpha: .35 + .35 * _c.value), blurRadius: 6 + 6 * _c.value, spreadRadius: 1),
          ]),
        ),
      );
}

/// हेडिंग का ⟦ निशान
class HudBracket extends StatelessWidget {
  const HudBracket({super.key, this.color = C.gold, this.height = 20});
  final Color color;
  final double height;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(10, height), painter: _BracketPainter(color));
}

class _BracketPainter extends CustomPainter {
  _BracketPainter(this.c);
  final Color c;
  @override
  void paint(Canvas canvas, Size s) {
    final p = Path()
      ..moveTo(s.width, 0)
      ..lineTo(2, 0)
      ..lineTo(2, s.height)
      ..lineTo(s.width, s.height);
    canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = c);
    canvas.drawCircle(Offset(s.width, s.height / 2), 1.6, Paint()..color = c);
  }

  @override
  bool shouldRepaint(_BracketPainter o) => o.c != c;
}

/// कण-विस्फोट (सिक्का, combo, टॉपिक पूरा) — 600 ms, एक बार। lite में कुछ नहीं।
class Sparkles extends StatefulWidget {
  const Sparkles({super.key, this.color = C.gold, this.count = 18, this.size = 160, this.seed = 3, this.t});
  final Color color;
  final int count, seed;
  final double size;

  /// स्थिर फ़्रेम (screenshots); null = चलता
  final double? t;
  @override
  State<Sparkles> createState() => _SparklesState();
}

class _SparklesState extends State<Sparkles> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.t == null && !GfxScope.still(context) && !_c.isAnimating && _c.value == 0) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (GfxScope.lite(context) && widget.t == null) return SizedBox(width: widget.size, height: widget.size);
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(widget.size, widget.size),
          // कम-एनिमेशन (पर lite नहीं): कण एक स्थिर फ़्रेम में
          painter: _SparkPainter(widget.t != null ? AlwaysStoppedAnimation(widget.t!) : (GfxScope.still(context) ? const AlwaysStoppedAnimation(.55) : _c), widget.color,
              widget.count, widget.seed),
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.t, this.c, this.n, this.seed) : super(repaint: t);
  final Animation<double> t;
  final Color c;
  final int n, seed;
  @override
  void paint(Canvas canvas, Size s) {
    final v = Curves.easeOutCubic.transform(t.value);
    if (v <= 0) return;
    final rnd = math.Random(seed);
    final o = s.center(Offset.zero);
    for (var i = 0; i < n; i++) {
      final a = rnd.nextDouble() * 2 * math.pi;
      final d = (.35 + rnd.nextDouble() * .65) * s.width / 2 * v;
      final p = o + Offset(math.cos(a) * d, math.sin(a) * d);
      final r = 1.2 + rnd.nextDouble() * 2.2;
      final fade = (1 - v * .7).clamp(0.0, 1.0);
      canvas.drawCircle(p, r * 2.2, Paint()..color = c.withValues(alpha: .22 * fade));
      canvas.drawCircle(p, r, Paint()..color = G.lift(c, .4).withValues(alpha: fade));
    }
  }

  @override
  bool shouldRepaint(_SparkPainter o) => o.c != c || o.n != n;
}

/// एक धीमी चमक-लकीर जो बाएँ से दाएँ गुज़रती है (गेम-बार, सोने का चबूतरा)। [period] में एक बार,
/// [offset] (0–1) से हर पंक्ति अलग समय पर — सब एक साथ न चमकें। lite/कम-एनिमेशन में कुछ नहीं।
class ShimmerSweep extends StatefulWidget {
  const ShimmerSweep({super.key, required this.child, this.period = const Duration(milliseconds: 4200), this.offset = 0, this.color = C.hi, this.strength = .16, this.shape});
  final Widget child;
  final Duration period;
  final double offset, strength;
  final Color color;

  /// चमक इसी आकार में कटे (null = आयत)
  final ShapeBorder? shape;
  @override
  State<ShimmerSweep> createState() => _ShimmerSweepState();
}

class _ShimmerSweepState extends State<ShimmerSweep> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.period);
  bool _run = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run = !GfxScope.still(context);
    if (_run) {
      _c.repeat();
      _c.value = widget.offset % 1;
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_run) return widget.child;
    // passthrough: बाहर की तय ऊँचाई अंदर तक जाए — वरना पट्टी का पाठ बीच में नहीं, ऊपर चिपकता था (केवल एनिमेशन चालू होने पर)
    return Stack(fit: StackFit.passthrough, children: [
      widget.child,
      Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(child: CustomPaint(painter: _SweepPainter(_c, widget.color, widget.strength, widget.shape))),
        ),
      ),
    ]);
  }
}

class _SweepPainter extends CustomPainter {
  _SweepPainter(this.t, this.c, this.k, this.shape) : super(repaint: t);
  final Animation<double> t;
  final Color c;
  final double k;
  final ShapeBorder? shape;
  @override
  void paint(Canvas canvas, Size s) {
    // चक्र के पहले 35% में लकीर गुज़रती है, बाकी में आराम
    final p = t.value / .35;
    if (p > 1) return;
    final x = -s.width * .4 + p * s.width * 1.8;
    final rect = Offset.zero & s;
    canvas.save();
    if (shape != null) canvas.clipPath(shape!.getOuterPath(rect));
    canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(Offset(x - 50, 0), Offset(x + 50, s.height * .4),
              [c.withValues(alpha: 0), c.withValues(alpha: k), c.withValues(alpha: 0)], const [0, .5, 1]));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SweepPainter o) => false;
}

/// पीछे से निकलती रोशनी की किरणें (podium के पीछे) — धीमे घूमती; lite में स्थिर।
class LightRays extends StatefulWidget {
  const LightRays({super.key, this.color = C.gold, this.rays = 9});
  final Color color;
  final int rays;
  @override
  State<LightRays> createState() => _LightRaysState();
}

class _LightRaysState extends State<LightRays> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    GfxScope.still(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Plain.on ? const SizedBox.expand() : IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _RaysPainter(_c, widget.color, widget.rays), size: Size.infinite)));
}

class _RaysPainter extends CustomPainter {
  _RaysPainter(this.t, this.c, this.n) : super(repaint: t);
  final Animation<double> t;
  final Color c;
  final int n;
  @override
  void paint(Canvas canvas, Size s) {
    if (Plain.on) return;
    final o = Offset(s.width / 2, s.height * .42);
    final r = s.longestSide * .75;
    final spin = math.sin(t.value * 2 * math.pi) * .12;
    for (var i = 0; i < n; i++) {
      final a = -math.pi / 2 + (i - (n - 1) / 2) * .22 + spin;
      final p = Path()
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + math.cos(a - .045) * r, o.dy + math.sin(a - .045) * r)
        ..lineTo(o.dx + math.cos(a + .045) * r, o.dy + math.sin(a + .045) * r)
        ..close();
      canvas.drawPath(p, Paint()..shader = ui.Gradient.radial(o, r, [c.withValues(alpha: .16), c.withValues(alpha: 0)]));
    }
    canvas.drawCircle(o, s.shortestSide * .28, Paint()..shader = ui.Gradient.radial(o, s.shortestSide * .28, [c.withValues(alpha: .20), c.withValues(alpha: 0)]));
  }

  @override
  bool shouldRepaint(_RaysPainter o) => o.c != c;
}

/// धीरे "साँस लेता" (scale 1 → 1.06) — ताज/ट्रॉफ़ी। lite में स्थिर।
class Breathe extends StatefulWidget {
  const Breathe({super.key, required this.child, this.period = const Duration(milliseconds: 2400)});
  final Widget child;
  final Duration period;
  @override
  State<Breathe> createState() => _BreatheState();
}

class _BreatheState extends State<Breathe> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.period);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    GfxScope.still(context) ? _c.stop() : _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: ScaleTransition(scale: Tween(begin: 1.0, end: 1.06).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)), child: RepaintBoundary(child: widget.child)));
}
