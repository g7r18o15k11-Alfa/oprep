// 25 दिसं 2026 (निदेशक): "Study Bot बटन सुनहरा हो, और कोई प्रभाव लूप में चलता रहे जो लोगों को खींचे" और
// "दोस्त जोड़ने का बटन छोटा हो, ध्यान खींचने के लिए लूप में पॉप/ब्लिंक हो"। दोनों का एक साझा बटन: [LoopBtn]।
//
// एक ही AnimationController (3 सेकंड) से: साँस लेती बाहरी चमक · तिरछी रोशनी की लकीर · आइकन का हल्का पॉप · दो टिमटिमाते तारे।
// हर फ़्रेम केवल repaint/transform (RepaintBoundary में); छिपे टैब में TickerMode से रुका; "एनिमेशन बंद"/lite में स्थिर।
import 'package:oprep_style/plain.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'gfx/game.dart';

class LoopBtn extends StatefulWidget {
  const LoopBtn({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.colors = G.goldGrad,
    this.lip = G.goldLip,
    this.ink = G.onGold,
    this.glow = G.gold2,
    this.height = 38,
    this.fontSize = 15,
    this.expand = true,
    this.arrow = true,
    this.semantic,
  });
  final String label;
  final String? semantic;
  final VoidCallback onTap;
  final IconData? icon;

  /// ऊपर → नीचे का ठोस भराव (पारदर्शी नहीं)
  final List<Color> colors;
  final Color lip, ink, glow;
  final double height, fontSize;
  final bool expand, arrow;
  @override
  State<LoopBtn> createState() => _LoopBtnState();
}

class _LoopBtnState extends State<LoopBtn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000));
  bool _down = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (GfxScope.still(context) || Plain.on) {
      _c
        ..stop()
        ..value = 0;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// चक्कर के पहले हिस्से में दो छोटे उछाल, फिर आराम
  static double _pop(double v) => v < .36 ? math.sin(v / .36 * 2 * math.pi).abs() * (1 - v / .36 * .5) : 0;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    if (Plain.on) {
      return Semantics(
        button: true,
        label: w.semantic ?? w.label,
        excludeSemantics: true,
        child: PlainTap(
          onTap: w.onTap,
          child: PlainBtnFace(label: w.label, icon: w.icon, expand: w.expand, fontSize: w.fontSize, tone: plainTone(w.colors[w.colors.length ~/ 2]), trailing: w.arrow ? const Icon(Icons.chevron_right_rounded, size: 18, color: Plain.white) : null),
        ),
      );
    }
    const shape = SlantBorder(slant: 9);
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(mainAxisSize: w.expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        if (w.icon != null) ...[
          AnimatedBuilder(
            animation: _c,
            builder: (_, c) => Transform.scale(scale: 1 + .22 * _pop(_c.value), child: c),
            child: Icon(w.icon, size: w.fontSize + 5, color: w.ink),
          ),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(w.label, maxLines: 1, style: TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: w.fontSize, color: w.ink, height: 1.15)),
          ),
        ),
        if (w.arrow) ...[
          const SizedBox(width: 2),
          AnimatedBuilder(
            animation: _c,
            builder: (_, c) => Transform.translate(offset: Offset(3 * _pop(_c.value), 0), child: c),
            child: Icon(Icons.chevron_right_rounded, size: w.fontSize + 6, color: w.ink),
          ),
        ],
      ]),
    );
    final body = Container(
      height: w.height,
      decoration: ShapeDecoration(
        shape: shape,
        gradient: OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: w.colors),
        shadows: [OpGlow(color: w.lip, offset: Offset(0, _down ? 1 : 3))],
      ),
      child: Stack(fit: StackFit.passthrough, children: [
        row,
        Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _LoopSheen(_c, shape)))),
      ]),
    );
    return Semantics(
      button: true,
      label: w.semantic ?? w.label,
      excludeSemantics: true,
      child: OpGesture(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: w.onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: GameBtn.touch),
          child: Center(
            heightFactor: 1,
            widthFactor: w.expand ? null : 1,
            child: RepaintBoundary(
              child: CustomPaint(painter: GfxScope.lite(context) ? null : _LoopGlow(_c, w.glow, shape), child: body),
            ),
          ),
        ),
      ),
    );
  }
}

/// बाहर की साँस लेती चमक (बटन के पीछे)
class _LoopGlow extends CustomPainter {
  _LoopGlow(this.t, this.color, this.shape) : super(repaint: t);
  final Animation<double> t;
  final Color color;
  final ShapeBorder shape;
  @override
  void paint(Canvas canvas, Size s) {
    final b = .5 - .5 * math.cos(t.value * 4 * math.pi); // 3 सेकंड में दो साँस
    canvas.drawPath(
      shape.getOuterPath((Offset.zero & s).inflate(1 + 2 * b)),
      Paint()
        ..color = color.withValues(alpha: .30 + .45 * b)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 + 5 * b),
    );
  }

  @override
  bool shouldRepaint(_LoopGlow o) => o.color != color;
}

/// ऊपर से गुज़रती तिरछी रोशनी + दो टिमटिमाते तारे (आकार के अंदर कटे)
class _LoopSheen extends CustomPainter {
  _LoopSheen(this.t, this.shape) : super(repaint: t);
  final Animation<double> t;
  final ShapeBorder shape;
  @override
  void paint(Canvas canvas, Size s) {
    final v = t.value;
    if (v == 0) return;
    canvas.save();
    canvas.clipPath(shape.getOuterPath(Offset.zero & s));
    // लकीर: हर चक्कर के बीच के 45% में एक बार
    final k = (v - .36) / .45;
    if (k > 0 && k < 1) {
      final band = s.height * 1.1;
      final x = -band + (s.width + band * 2) * k;
      final r = Rect.fromLTWH(x - band / 2, 0, band, s.height);
      canvas.save();
      canvas.translate(r.center.dx, 0);
      canvas.skew(-.45, 0);
      canvas.translate(-r.center.dx, 0);
      canvas.drawRect(r, Paint()..shader = OpLinear(colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: .46), Colors.white.withValues(alpha: 0)]).createShader(r));
      canvas.restore();
    }
    void star(double fx, double fy, double at, double size) {
      final d = ((v - at) % 1) / .28;
      if (d >= 1) return;
      final a = math.sin(d * math.pi), c = Offset(s.width * fx, s.height * fy), q = size * a;
      final p = Path()
        ..moveTo(c.dx, c.dy - q)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + q, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + q)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - q, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - q);
      canvas.drawPath(p, Paint()..color = C.hi.withValues(alpha: .95 * a));
    }

    star(.08, .28, .10, 6);
    star(.92, .70, .60, 5);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LoopSheen o) => false;
}
