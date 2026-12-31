import 'package:oprep_style/plain.dart';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../drill/engine.dart';
import 'package:oprep_style/oprep_style.dart';
import 'theme.dart';

/// One particle burst ("धमाका") or a floating score pop.
class FxBurst {
  FxBurst({required this.at, required this.start, required this.color, this.count = 24, this.seed = 1, this.big = false, this.text});
  final Offset at;
  final Duration start;
  final Color color;
  final int count;
  final int seed;
  final bool big;

  /// When set, a floating "+750" score pop instead of particles.
  final String? text;
}

/// Drives all bursts with ONE ticker (cheap: one CustomPainter repaints, no widget rebuilds).
class FxController extends ChangeNotifier {
  FxController({this.lite = false, this.reduceMotion = false});
  bool lite;
  bool reduceMotion;
  final List<FxBurst> _bursts = [];
  Duration now = Duration.zero;
  Ticker? _ticker;

  /// For goldens: freeze the clock at a fixed time.
  Duration? frozen;

  List<FxBurst> get bursts => _bursts;

  void attach(TickerProvider vsync) {
    _ticker ??= vsync.createTicker((d) {
      now = frozen ?? d;
      _bursts.removeWhere((b) => now - b.start > const Duration(milliseconds: 900));
      if (_bursts.isEmpty) _ticker?.stop();
      notifyListeners();
    });
  }

  /// The clock base for new bursts (0 in frozen golden mode).
  Duration _base() {
    if (frozen != null) {
      now = frozen!;
      return Duration.zero;
    }
    final t = _ticker;
    if (t != null && !t.isActive) {
      now = Duration.zero;
      t.start();
    }
    return now;
  }

  void burst(Offset at, Color color, {bool big = false, int seed = 1}) {
    final n = reduceMotion ? 8 : (lite ? 10 : (big ? 34 : 22));
    _bursts.add(FxBurst(at: at, start: _base() + FeelTimings.burst, color: color, count: n, seed: seed, big: big));
    notifyListeners();
  }

  void pop(Offset at, String text, Color color) {
    _bursts.add(FxBurst(at: at, start: _base() + FeelTimings.countUp, color: color, text: text));
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }
}

/// Paints every live burst: sparks + stars flying out, then a floating score pop.
class FxPainter extends CustomPainter {
  FxPainter(this.c) : super(repaint: c);
  final FxController c;
  static const _palette = [AC.lime, AC.yellow, AC.pink, AC.teal, AC.orange, AC.blue];

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in c.bursts) {
      final ms = (c.now - b.start).inMilliseconds;
      if (ms < 0) continue;
      if (b.text != null) {
        final t = (ms / 700).clamp(0.0, 1.0);
        final dy = c.reduceMotion ? 0.0 : -46 * Curves.easeOut.transform(t);
        final a = t < 0.7 ? 1.0 : (1 - (t - 0.7) / 0.3);
        final tp = TextPainter(
          text: TextSpan(
            text: b.text,
            style: TextStyle(
              fontFamily: 'SpaceGrotesk',
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: b.color.withValues(alpha: a),
              shadows: [OpTextGlow(color: Colors.black.withValues(alpha: 0.6 * a), blurRadius: 6)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, b.at + Offset(-tp.width / 2, dy - tp.height / 2));
        continue;
      }
      final t = (ms / FeelTimings.particles.inMilliseconds).clamp(0.0, 1.0);
      final e = Curves.easeOutCubic.transform(t);
      final fade = 1 - t;
      final rnd = math.Random(b.seed);
      // core flash, then a ring
      canvas.drawCircle(b.at, (b.big ? 34 : 24) * (0.6 + 0.4 * e), Paint()..color = G.hi.withValues(alpha: 0.55 * (1 - t) * (1 - t)));
      canvas.drawCircle(b.at, (b.big ? 26 : 18) * (0.6 + 0.4 * e), Paint()..color = b.color.withValues(alpha: 0.6 * (1 - t)));
      canvas.drawCircle(
        b.at,
        (b.big ? 70 : 46) * e,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6 * fade
          ..color = b.color.withValues(alpha: 0.55 * fade),
      );
      if (c.reduceMotion) {
        canvas.drawCircle(b.at, 30, Paint()..color = b.color.withValues(alpha: 0.25 * fade));
        continue;
      }
      final p = Paint();
      for (var i = 0; i < b.count; i++) {
        final ang = rnd.nextDouble() * math.pi * 2;
        final sp = (b.big ? 120 : 80) * (0.5 + rnd.nextDouble());
        final pos = b.at + Offset(math.cos(ang), math.sin(ang)) * sp * e + Offset(0, 40 * t * t);
        p.color = (i % 3 == 0 ? b.color : _palette[i % _palette.length]).withValues(alpha: fade);
        final r = (3 + rnd.nextDouble() * 4) * (1 - 0.4 * t);
        if (i % 4 == 0) {
          _star(canvas, pos, r * 1.8, p, ang + t * 4);
        } else {
          canvas.drawCircle(pos, r, p);
        }
      }
    }
  }

  static void _star(Canvas c, Offset o, double r, Paint p, double rot) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isEven ? r : r * 0.45;
      final a = rot + i * math.pi / 5;
      final pt = o + Offset(math.cos(a), math.sin(a)) * rr;
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    c.drawPath(path..close(), p);
  }

  @override
  bool shouldRepaint(FxPainter old) => false;
}

/// A chunky 3D button that answers on press-DOWN (100 ms press, 4 px depth).
class PressButton extends StatefulWidget {
  const PressButton({
    super.key,
    required this.child,
    required this.onDown,
    this.color = AC.card,
    this.edge,
    this.border,
    this.radius = 16,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    this.glow,
    this.onLongPress,
    this.semanticsLabel,
    this.onTapDownAt,
    this.slant = 0,
  });
  final Widget child;
  final VoidCallback? onDown;

  /// दौर 2 (निदेशक, 20 दिसं): > 0 = आयताकार, बग़ली किनारे तिरछे कटे ([SlantBorder]) — गिरते MCQ-विकल्प अंडाकार नहीं
  final double slant;

  /// Like [onDown], with the global press position (for particle bursts).
  final ValueChanged<Offset>? onTapDownAt;
  final VoidCallback? onLongPress;
  final Color color;
  final Color? edge;
  final Color? border;
  final Color? glow;
  final double radius;
  final EdgeInsets padding;
  final String? semanticsLabel;

  @override
  State<PressButton> createState() => _PressButtonState();
}

class _PressButtonState extends State<PressButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    const d = FeelTimings.pressDepth;
    final edge = widget.edge ?? opShade(widget.color, Colors.black, 0.45);
    final enabled = widget.onDown != null || widget.onTapDownAt != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled
            ? (d) {
                setState(() => _down = true);
                widget.onDown?.call();
                widget.onTapDownAt?.call(d.globalPosition);
              }
            : null,
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onLongPress: widget.onLongPress,
        child: AnimatedContainer(
          duration: FeelTimings.press,
          curve: Curves.easeOut,
          margin: EdgeInsets.only(top: _down ? d : 0, bottom: _down ? 0 : d),
          decoration: widget.slant > 0
              ? ShapeDecoration(
                  color: widget.color,
                  shape: SlantBorder(slant: widget.slant, side: BorderSide(color: widget.border ?? G.lift(widget.color, 0.18), width: 1.5)),
                  shadows: [
                    OpGlow(color: edge, offset: Offset(0, _down ? 0 : d)),
                    if (widget.glow != null) OpGlow(color: widget.glow!.withValues(alpha: 0.45), blurRadius: 16, spreadRadius: 1),
                  ],
                )
              : BoxDecoration(
                  color: widget.color,
                  borderRadius: opRadius(widget.radius),
                  border: Border.all(color: widget.border ?? G.lift(widget.color, 0.18), width: 1.5),
                  boxShadow: [
                    OpGlow(color: edge, offset: Offset(0, _down ? 0 : d)),
                    if (widget.glow != null) OpGlow(color: widget.glow!.withValues(alpha: 0.45), blurRadius: 16, spreadRadius: 1),
                  ],
                ),
          padding: widget.padding,
          child: widget.child,
        ),
      ),
    );
  }
}

/// "🔥 3 लगातार! +200" — slides in over 200 ms (ease-out).
class StreakBanner extends StatelessWidget {
  const StreakBanner({super.key, required this.text, required this.tier, this.praise});
  final String text;
  final String? praise;
  final int tier;

  static const _colors = [AC.lime, AC.yellow, AC.orange, AC.pink, AC.purple];

  @override
  Widget build(BuildContext context) {
    final c = _colors[tier.clamp(0, 4)];
    return TweenAnimationBuilder<double>(
      key: ValueKey(text),
      tween: Tween(begin: 0, end: 1),
      duration: FeelTimings.banner,
      curve: Curves.easeOut,
      builder: (_, v, child) => Transform.translate(
        offset: Offset(0, -16 * (1 - v)),
        child: Opacity(opacity: v, child: child),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 5, 12, 5),
        decoration: BoxDecoration(
          color: const Duo(0xE6141821, 0xFFFFFDF6, 0xE6FFFFFF),
          borderRadius: opRadius(20),
          border: Border.all(color: c, width: 1.6),
          boxShadow: [OpGlow(color: c.withValues(alpha: 0.35), blurRadius: 14)],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_fire_department_rounded, color: c, size: 20),
            const SizedBox(width: 4),
            if (praise != null) ...[Text(praise!, style: h3.copyWith(color: AC.text, height: 1.1)), const SizedBox(width: 6)],
            Text(text, style: h3.copyWith(color: c, height: 1.1)),
          ],
        ),
      ),
    );
  }
}

/// v0.3.9 (निदेशक, mockup ⑤): 5/10 लगातार सही का बड़ा बैनर — तिरछी नारंगी/सुनहरी पट्टी "🔥 5 STREAK!", नीचे सुनहरी
/// पंक्ति "शाबाश! लगातार 5 सही · बोनस +10 ₵"। [big] (10) = बैंगनी-गुलाबी किनारा, बड़ा। एक बार उछलकर आता है (event, loop नहीं)।
class BigStreakBanner extends StatelessWidget {
  const BigStreakBanner({super.key, required this.title, required this.sub, this.big = false, this.still = false});
  final String title;
  final String sub;
  final bool big;
  final bool still;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final card = Transform(
      alignment: Alignment.center,
      transform: Matrix4.skewX(-0.18),
      child: Container(
        constraints: BoxConstraints(maxWidth: w * 0.86),
        padding: EdgeInsets.symmetric(horizontal: big ? 22 : 18, vertical: big ? 10 : 8),
        decoration: BoxDecoration(
          borderRadius: opRadius(6),
          gradient: OpLinear(
            colors: big ? const [Duo(0xFF8B5CF6, 0xFF8B5CF6, 0xFF1457B8), Duo(0xFFEC4899, 0xFFEC4899, 0xFF1457B8), Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8)] : const [Duo(0xFFFF7A18, 0xFFFF7A18, 0xFF1457B8), Duo(0xFFFFB020, 0xFFFFB020, 0xFF1457B8), Duo(0xFFFFE08A, 0xFFFFE08A, 0xFF1457B8)],
          ),
          border: Border.all(color: big ? const Duo(0xFFFFE08A, 0xFF775903, 0xFF1457B8) : const Duo(0xFFFFF1C2, 0xFF725903, 0xFF1457B8), width: 1.6),
          boxShadow: [OpGlow(color: (big ? AC.pink : AC.orange).withValues(alpha: 0.55), blurRadius: 22, spreadRadius: 1)],
        ),
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.skewX(0.18),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              maxLines: 1,
              style: numStyle(big ? 34 : 28, color: G.hi, weight: FontWeight.w900).copyWith(
                fontStyle: FontStyle.italic,
                shadows: const [OpTextGlow(color: Duo(0x99000000, 0x00000000), offset: Offset(0, 2), blurRadius: 4)],
              ),
            ),
          ),
        ),
      ),
    );
    final col = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        card,
        const SizedBox(height: 8),
        Container(
          constraints: BoxConstraints(maxWidth: w * 0.92),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: const Duo(0xE6141821, 0xFFFFFDF6, 0xE6FFFFFF), borderRadius: opRadius(8)),
          child: Text(sub, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: h3.copyWith(fontSize: 14.5, color: AC.gold, height: 1.2)),
        ),
      ],
    );
    if (still) return col;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.elasticOut,
      builder: (_, v, child) => Transform.scale(scale: 0.4 + 0.6 * v, child: Opacity(opacity: v.clamp(0.0, 1.0), child: child)),
      child: col,
    );
  }
}

/// A draining ring timer with the seconds left in the middle.
class TimerRing extends StatelessWidget {
  const TimerRing({super.key, required this.fraction, required this.secondsLeft, this.size = 46});

  /// Remaining fraction 1 → 0.
  final double fraction;
  final int secondsLeft;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = fraction > 0.5
        ? AC.lime
        : fraction > 0.25
        ? AC.yellow
        : AC.orange;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(fraction, c),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(size * 0.2),
            child: FittedBox(
              child: Text('$secondsLeft', style: numStyle(size * 0.36, color: c)),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.f, this.c);
  final double f;
  final Color c;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(3, 3, size.width - 6, size.height - 6);
    canvas.drawArc(
      r,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = AC.line,
    );
    canvas.drawArc(
      r,
      -math.pi / 2,
      math.pi * 2 * f.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..color = c,
    );
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.f != f || o.c != c;
}

/// Round progress bar (top): advances a full step on a right answer and half a step on a wrong one.
class RoundBar extends StatelessWidget {
  const RoundBar({super.key, required this.value, this.color = AC.lime});
  final double value;
  final Color color;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: opRadius(8),
    child: SizedBox(
      height: 10,
      child: LayoutBuilder(
        builder: (_, c) => Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: Duo(0xFF263040, 0xFFF4EBD3, 0xFFF3F6FA))),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: c.maxWidth * value.clamp(0.0, 1.0),
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: OpLinear(colors: [color, opShade(color, Colors.white, 0.35)])),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// v0.3.7 (निदेशक): गोल घड़ी की जगह आड़ी पट्टी — बाईं ओर बचे सेकंड, फिर घटती पट्टी (हरा → पीला → नारंगी)।
class TimerBar extends StatelessWidget {
  const TimerBar({super.key, required this.fraction, required this.secondsLeft, this.height = 12, this.semanticsLabel});

  /// बचा हिस्सा 1 → 0
  final double fraction;
  final int secondsLeft;
  final double height;
  final String? semanticsLabel;

  static Color colorFor(double f) => Plain.on ? (f > 0.25 ? Plain.green : Plain.red) : f > 0.5 ? AC.lime : (f > 0.25 ? AC.yellow : AC.orange);

  @override
  Widget build(BuildContext context) {
    final f = fraction.clamp(0.0, 1.0);
    final c = colorFor(f);
    return Semantics(
      label: semanticsLabel,
      excludeSemantics: semanticsLabel != null,
      child: LayoutBuilder(
        builder: (context, box) {
          // बहुत कम जगह (320 dp + लंबी पट्टी) — सिर्फ़ ⏱ और सेकंड, कभी overflow नहीं
          if (box.maxWidth < 96) {
            return FittedBox(
              key: const ValueKey('timer_bar'),
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.timer_rounded, size: 18, color: c),
                  const SizedBox(width: 3),
                  Text(
                    '$secondsLeft',
                    style: numStyle(17, color: c, weight: FontWeight.w800),
                  ),
                ],
              ),
            );
          }
          return Row(
            key: const ValueKey('timer_bar'),
            children: [
              Icon(Icons.timer_rounded, size: 18, color: c),
              const SizedBox(width: 4),
              SizedBox(
                width: 34,
                child: Text(
                  '$secondsLeft',
                  maxLines: 1,
                  style: numStyle(17, color: c, weight: FontWeight.w800),
                ),
              ),
              Expanded(
                child: Container(
                  height: height,
                  decoration: BoxDecoration(
                    color: const Duo(0xFF242C3B, 0xFFF4EBD3, 0xFFF3F6FA),
                    borderRadius: opRadius(height),
                    border: Border.all(color: const Duo(0xFF3A4458, 0xFFCDBF95, 0xFFD5DCE6)),
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: f,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: c,
                          borderRadius: opRadius(height),
                          boxShadow: [OpGlow(color: c.withValues(alpha: 0.45), blurRadius: 6)],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
