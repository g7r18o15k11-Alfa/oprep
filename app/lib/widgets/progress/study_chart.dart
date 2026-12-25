import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../fx/fx.dart';
import '../fx/reveal.dart';

/// पढ़ाई-समय के खड़े स्तंभ: एक-एक कर उठते (stagger), आज का स्तंभ चमकता, लक्ष्य की रेखा, छूने पर मान।
class StudyBarsChart extends StatefulWidget {
  const StudyBarsChart({
    super.key,
    required this.id,
    required this.seconds,
    required this.labels,
    required this.goalSec,
    required this.goalLabel,
    required this.fmt,
    this.highlight,
    this.height = 196,
  });
  final String id;
  final List<int> seconds;
  final List<String> labels;
  final int goalSec;
  final String goalLabel;
  final String Function(int sec) fmt;

  /// आज/यह सप्ताह (चमकता स्तंभ)
  final int? highlight;
  final double height;

  @override
  State<StudyBarsChart> createState() => _StudyBarsChartState();
}

class _StudyBarsChartState extends State<StudyBarsChart> {
  int? _sel;

  @override
  void didUpdateWidget(StudyBarsChart old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id || old.seconds.length != widget.seconds.length) _sel = null;
  }

  @override
  Widget build(BuildContext context) {
    final lite = FxScope.lite(context);
    final sum = widget.seconds.fold(0, (a, b) => a + b);
    final sel = _sel ?? widget.highlight;
    return LayoutBuilder(builder: (context, box) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final n = widget.seconds.length;
          final i = ((d.localPosition.dx - StudyBarsPainter.left) / ((box.maxWidth - StudyBarsPainter.left) / n)).floor();
          if (i >= 0 && i < n) {
            fxHaptic();
            setState(() => _sel = i);
          }
        },
        child: Reveal(
          // डेटा बदले (कुल सेकंड) तो फिर से उठें
          id: widget.id,
          value: sum.toDouble(),
          duration: Duration(milliseconds: 520 + 90 * widget.seconds.length),
          builder: (context, p, from, to) => SizedBox(
            height: widget.height,
            width: double.infinity,
            child: CustomPaint(
              painter: StudyBarsPainter(
                seconds: widget.seconds,
                labels: widget.labels,
                goalSec: widget.goalSec,
                goalLabel: widget.goalLabel,
                highlight: widget.highlight,
                selected: sel,
                // ख़ाली दिन पर अपने-आप "0 मि" का बुलबुला नहीं (छूने पर ही)
                selText: sel == null || sel >= widget.seconds.length || (_sel == null && widget.seconds[sel] == 0) ? null : widget.fmt(widget.seconds[sel]),
                p: p,
                lite: lite,
              ),
            ),
          ),
        ),
      );
    });
  }
}

class StudyBarsPainter extends CustomPainter {
  StudyBarsPainter({
    required this.seconds,
    required this.labels,
    required this.goalSec,
    required this.goalLabel,
    required this.highlight,
    required this.selected,
    required this.selText,
    required this.p,
    required this.lite,
  });
  final List<int> seconds;
  final List<String> labels;
  final int goalSec;
  final String goalLabel;
  final int? highlight, selected;
  final String? selText;
  final double p;
  final bool lite;

  static const left = 4.0, bottom = 24.0, top = 30.0;

  TextPainter _tp(String s, double size, Color c, {FontWeight w = FontWeight.w700}) => TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontFamily: 'Mukta', fontFamilyFallback: const ['SpaceGrotesk', 'OPrepSymbols'], fontSize: size, color: c, fontWeight: w, height: 1.1)),
      textDirection: TextDirection.ltr)
    ..layout();

  /// स्तंभ i का अपना 0..1 (एक के बाद एक)
  double barT(int i) {
    final n = seconds.length;
    final span = .5;
    final start = n <= 1 ? 0.0 : (1 - span) * i / (n - 1);
    return Curves.easeOutBack.transform(((p - start) / span).clamp(0.0, 1.0)).clamp(0.0, 1.08);
  }

  @override
  void paint(Canvas canvas, Size s) {
    final n = seconds.length;
    if (n == 0) return;
    final h = s.height - bottom - top;
    final maxV = math.max(seconds.fold(0, math.max), goalSec) * 1.08;
    final colW = (s.width - left) / n;
    final barW = math.min(colW * .58, 34.0);
    double y(num v) => top + h * (1 - v / maxV);

    // आधार-रेखाएँ
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: .06)
      ..strokeWidth = 1;
    for (var k = 1; k <= 3; k++) {
      final gy = top + h * k / 4;
      canvas.drawLine(Offset(left, gy), Offset(s.width, gy), grid);
    }
    canvas.drawLine(Offset(left, top + h), Offset(s.width, top + h), Paint()..color = Colors.white.withValues(alpha: .16));

    // लक्ष्य की रेखा (टूटी, सुनहरी)
    final gy = y(goalSec);
    final dash = Paint()
      ..color = PX.gold.withValues(alpha: .75)
      ..strokeWidth = 1.4;
    for (double x = left; x < s.width; x += 9) {
      canvas.drawLine(Offset(x, gy), Offset(math.min(x + 5, s.width), gy), dash);
    }
    // दौर 2: लक्ष्य अब ग्राफ़ के ऊपर बड़े अक्षरों में ([goalLabel] ख़ाली = यहाँ छोटा लेबल नहीं)
    if (goalLabel.isNotEmpty) {
      final gl = _tp(goalLabel, 10.5, PX.gold);
      // बाईं ओर — दाईं ओर आज का स्तंभ और उसका मान-बुलबुला रहता है
      final glr = RRect.fromRectAndRadius(Rect.fromLTWH(left + 2, gy - gl.height - 6, gl.width + 8, gl.height + 4), const Radius.circular(6));
      canvas.drawRRect(glr, Paint()..color = const Color(0xE60B0E14));
      gl.paint(canvas, Offset(glr.left + 4, glr.top + 2));
    }

    for (var i = 0; i < n; i++) {
      final cx = left + colW * (i + .5);
      final t = barT(i);
      final v = seconds[i] * t;
      final isHi = i == highlight;
      final reached = seconds[i] >= goalSec;
      // ख़ाली खाँचा (स्तंभ कहाँ उठेगा)
      final slot = RRect.fromRectAndCorners(Rect.fromLTRB(cx - barW / 2, top, cx + barW / 2, top + h), topLeft: const Radius.circular(8), topRight: const Radius.circular(8));
      canvas.drawRRect(slot, Paint()..color = Colors.white.withValues(alpha: isHi ? .05 : .025));
      // दौर 2 (निदेशक): ख़ाली (या अधूरे) स्तंभ की पूरी आउटलाइन — कहाँ तक भरना है साफ़ दिखे
      canvas.drawRRect(
          slot.deflate(.6),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = (isHi ? PX.gold : PX.violet).withValues(alpha: isHi ? .55 : .38));
      if (seconds[i] > 0 && t > 0) {
        final by = math.min(y(v), top + h - 3);
        final rect = Rect.fromLTRB(cx - barW / 2, by, cx + barW / 2, top + h);
        final rr = RRect.fromRectAndCorners(rect, topLeft: const Radius.circular(8), topRight: const Radius.circular(8));
        final c1 = isHi ? PX.gold : (reached ? PX.easy : PX.violet);
        final c2 = isHi ? PX.goldDeep : (reached ? const Color(0xFF1F8F55) : PX.violetDeep);
        if (isHi && !lite) {
          canvas.drawRRect(rr.inflate(2), Paint()..color = PX.gold.withValues(alpha: .45)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
        }
        canvas.drawRRect(rr, Paint()..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, [Color.lerp(c1, Colors.white, .25)!, c1, c2.withValues(alpha: .85)], [0, .3, 1]));
        // बीच की चमकती पट्टी (काँच)
        canvas.drawRRect(
            RRect.fromRectAndCorners(Rect.fromLTWH(rect.left + barW * .18, rect.top + 3, barW * .16, math.max(0, rect.height - 6)), topLeft: const Radius.circular(3), topRight: const Radius.circular(3)),
            Paint()..color = Colors.white.withValues(alpha: .18));
        // ऊपर की चमकती टोपी
        canvas.drawRRect(
            RRect.fromRectAndCorners(Rect.fromLTWH(rect.left, rect.top, barW, math.min(4, rect.height)), topLeft: const Radius.circular(8), topRight: const Radius.circular(8)),
            Paint()..color = Colors.white.withValues(alpha: isHi ? .75 : .45));
        if (reached && t >= 1) {
          // लक्ष्य पूरा — छोटा तारा
          drawStar(canvas, Offset(cx, rect.top - 8), 6, PX.gold);
        }
      }
      // नीचे का लेबल
      if (i < labels.length) {
        final lt = _tp(labels[i], 11.5, isHi ? PX.gold : C.muted, w: isHi ? FontWeight.w800 : FontWeight.w600);
        lt.paint(canvas, Offset(cx - lt.width / 2, top + h + 6));
      }
    }

    // चुना हुआ स्तंभ: मान का बुलबुला
    final sel = selected;
    if (sel != null && sel < n && selText != null && p >= .55) {
      final a = ((p - .55) / .25).clamp(0.0, 1.0);
      final cx = left + colW * (sel + .5);
      final v = seconds[sel] * barT(sel);
      final by = seconds[sel] == 0 ? top + h - 3 : math.min(y(v), top + h - 3);
      final tp = _tp(selText!, 12.5, C.bg, w: FontWeight.w800);
      final bw = tp.width + 14, bh = tp.height + 8;
      final bx = (cx - bw / 2).clamp(0.0, s.width - bw);
      final byy = math.max(0.0, by - bh - (seconds[sel] >= goalSec ? 16 : 8));
      final bubble = RRect.fromRectAndRadius(Rect.fromLTWH(bx, byy, bw, bh), const Radius.circular(8));
      final col = sel == highlight ? PX.gold : PX.violet;
      canvas.drawRRect(bubble, Paint()..color = col.withValues(alpha: a));
      final tri = Path()
        ..moveTo(cx - 5, byy + bh)
        ..lineTo(cx + 5, byy + bh)
        ..lineTo(cx, byy + bh + 5)
        ..close();
      canvas.drawPath(tri, Paint()..color = col.withValues(alpha: a));
      canvas.saveLayer(null, Paint()..color = Colors.white.withValues(alpha: a));
      tp.paint(canvas, Offset(bx + 7, byy + 4));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(StudyBarsPainter o) =>
      o.p != p || o.selected != selected || o.seconds != seconds || o.highlight != highlight || o.lite != lite || o.selText != selText;
}

/// ख़ाली ग्राफ़ (नया छात्र): धुंधले भूत-स्तंभ + लक्ष्य की रेखा
class GhostBarsPainter extends CustomPainter {
  GhostBarsPainter(this.labels, this.highlight);
  final List<String> labels;
  final int? highlight;
  @override
  void paint(Canvas canvas, Size s) {
    const heights = [.35, .55, .3, .7, .45, .6, .4];
    final n = labels.length;
    const top = 30.0, bottom = 24.0;
    final h = s.height - top - bottom;
    final colW = s.width / n;
    final barW = math.min(colW * .58, 34.0);
    for (var i = 0; i < n; i++) {
      final cx = colW * (i + .5);
      final bh = h * heights[i % heights.length];
      final r = RRect.fromRectAndCorners(Rect.fromLTRB(cx - barW / 2, top + h - bh, cx + barW / 2, top + h), topLeft: const Radius.circular(8), topRight: const Radius.circular(8));
      canvas.drawRRect(r, Paint()..color = Colors.white.withValues(alpha: .045));
      canvas.drawRRect(
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = (i == highlight ? PX.gold : PX.violet).withValues(alpha: .28));
      final tp = TextPainter(
          text: TextSpan(text: labels[i], style: TextStyle(fontFamily: 'Mukta', fontSize: 11.5, color: i == highlight ? PX.gold : C.faint, fontWeight: FontWeight.w700)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, Offset(cx - tp.width / 2, top + h + 6));
    }
    canvas.drawLine(Offset(0, top + h), Offset(s.width, top + h), Paint()..color = Colors.white.withValues(alpha: .12));
  }

  @override
  bool shouldRepaint(GhostBarsPainter o) => o.labels != labels;
}
