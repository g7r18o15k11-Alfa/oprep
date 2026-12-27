import 'package:oprep_style/plain.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ProgressHue;
import 'package:oprep_style/oprep_style.dart' show Duo, G;

import '../fx/fx.dart';
import '../fx/reveal.dart';

/// भराई का हिस्सा (0..1 of p) — बाक़ी समय सिरे पर कणों का छोटा विस्फोट
const fillShare = .72;

/// p (0..1) → भराई का अनुपात 0..1 (ease-out)
double fillT(double p) => Curves.easeOutCubic.transform((p / fillShare).clamp(0.0, 1.0));

/// p → विस्फोट 0..1 (भराई पूरी होने के बाद)
double burstT(double p) => p <= fillShare ? 0 : ((p - fillShare) / (1 - fillShare)).clamp(0.0, 1.0);

/// दिखते ही 0 से [value] (0..1) तक भरने वाली पट्टी — आगे चमक, अंत में चिंगारी, फिर स्थिर।
/// [label] को अभी का (गिनती वाला) अनुपात मिलता है: "50% पढ़ लिया"।
class RevealFillBar extends StatelessWidget {
  const RevealFillBar({
    super.key,
    required this.id,
    required this.value,
    this.color = PX.violet,
    this.color2 = PX.pink,
    this.height = 12,
    this.label,
    this.leading,
    this.delay = Duration.zero,
    this.segments = 0,
    this.graded = false,
  });
  final String id;
  final double value;
  final Color color, color2;
  final double height;
  final Widget Function(double shown)? label;
  final Widget? leading;
  final Duration delay;

  /// >0 हो तो HUD-खाँचे वाली पट्टी
  final int segments;

  /// true = भरते-भरते रंग बदले (लाल→नारंगी→पीला→हरा→आसमानी); color/color2 अनदेखे
  final bool graded;

  @override
  Widget build(BuildContext context) {
    final lite = FxScope.lite(context);
    final v = value.clamp(0.0, 1.0);
    return Reveal(
      id: id,
      value: v,
      delay: delay,
      duration: const Duration(milliseconds: 1250),
      builder: (context, p, from, to) {
        final f = from + (to - from) * fillT(p);
        final moving = p > 0 && p < fillShare;
        final bar = SizedBox(
          height: height + 8,
          child: CustomPaint(
            painter: FillBarPainter(
              value: f,
              c1: graded ? ProgressHue.gradient(f)[0] : color,
              c2: graded ? ProgressHue.at(f) : color2,
              barH: height,
              lite: lite,
              edge: moving ? 1 : 0,
              burst: to > from ? burstT(p) : 0,
              segments: segments,
            ),
            size: Size.infinite,
          ),
        );
        if (label == null && leading == null) return bar;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            if (leading != null) Expanded(child: leading!),
            if (label != null) label!(f),
          ]),
          const SizedBox(height: 4),
          bar,
        ]);
      },
    );
  }
}

class FillBarPainter extends CustomPainter {
  FillBarPainter({
    required this.value,
    required this.c1,
    required this.c2,
    required this.barH,
    required this.lite,
    this.edge = 0,
    this.burst = 0,
    this.segments = 0,
  });
  final double value, barH, edge, burst;
  final Color c1, c2;
  final bool lite;
  final int segments;

  @override
  void paint(Canvas canvas, Size s) {
    final top = (s.height - barH) / 2;
    final r = Radius.circular(barH / 2);
    if (Plain.on) {
      canvas.drawRRect(RRect.fromLTRBR(0, top, s.width, top + barH, r), Paint()..color = Plain.line);
      if (value > 0) canvas.drawRRect(RRect.fromLTRBR(0, top, math.max(s.width * value, barH), top + barH, r), Paint()..color = c2);
      return;
    }
    final track = RRect.fromLTRBR(0, top, s.width, top + barH, r);
    canvas.drawRRect(track, Paint()..color = G.hi.withValues(alpha: .07));
    canvas.drawRRect(
        track,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = G.hi.withValues(alpha: .06));
    final w = s.width * value;
    if (w > .5) {
      final fill = RRect.fromLTRBR(0, top, math.max(w, barH), top + barH, r);
      if (!lite) {
        canvas.drawRRect(fill, Paint()..color = c2.withValues(alpha: .35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
      }
      canvas.drawRRect(fill, Paint()..shader = ui.Gradient.linear(Offset(0, top), Offset(math.max(w, barH), top), [c1, c2]));
      // ऊपर की चमकती धार (काँच जैसा)
      canvas.save();
      canvas.clipRRect(fill);
      canvas.drawRect(
          Rect.fromLTWH(0, top, w, barH * .45),
          Paint()
            ..shader = ui.Gradient.linear(
                Offset(0, top), Offset(0, top + barH * .45), [G.hi.withValues(alpha: .38), G.hi.withValues(alpha: 0)]));
      // HUD खाँचे
      if (segments > 0) {
        final gap = Paint()..color = const Duo(0xFF0B0E14, 0xFFFFFDF6, 0xFFFFFFFF).withValues(alpha: .55);
        for (var i = 1; i < segments; i++) {
          final x = s.width * i / segments;
          if (x > w) break;
          canvas.drawRect(Rect.fromLTWH(x - 1, top, 2, barH), gap);
        }
      }
      canvas.restore();
      // सिरा: भरते समय तेज़ चमक, बाद में हल्की स्थिर
      final tip = Offset(w.clamp(barH / 2, s.width), top + barH / 2);
      final glowR = barH * (edge > 0 ? 1.9 : 1.1);
      final a = edge > 0 ? .95 : .28;
      canvas.drawCircle(
          tip,
          glowR,
          Paint()
            ..shader = ui.Gradient.radial(
                tip, glowR, [(Duo.golden ? const Color(0xFFFFFFFF) : G.hi).withValues(alpha: a), c2.withValues(alpha: a * .5), c2.withValues(alpha: 0)], [0, .35, 1]));
    }
    if (burst > 0 && burst < 1 && w > 0) {
      final tip = Offset(w, top + barH / 2);
      final n = lite ? 4 : 9;
      final fade = 1 - Curves.easeIn.transform(burst);
      final e = Curves.easeOutCubic.transform(burst);
      for (var i = 0; i < n; i++) {
        final ang = -math.pi / 2 + (i - (n - 1) / 2) * (math.pi * 1.6 / n) + (i.isEven ? .15 : -.1);
        final d = barH * (1.2 + (i % 3) * .55) * e + barH * .3;
        final pt = tip + Offset(math.cos(ang) * d, math.sin(ang) * d * .9);
        final col = opShade(c2, Colors.white, i.isEven ? .55 : .15).withValues(alpha: fade);
        if (i % 3 == 0) {
          drawStar(canvas, pt, barH * .42 * (1 - burst * .4), col);
        } else {
          canvas.drawCircle(pt, 1.6, Paint()..color = col);
        }
      }
    }
  }

  @override
  bool shouldRepaint(FillBarPainter o) =>
      o.value != value || o.edge != edge || o.burst != burst || o.c1 != c1 || o.c2 != c2 || o.lite != lite || o.barH != barH;
}
