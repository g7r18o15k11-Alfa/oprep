import 'package:oprep_style/plain.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// रेखा-चार्ट (मॉक के अंकों का रुझान) — CustomPainter, बिना बाहरी package
class LineChart extends StatelessWidget {
  const LineChart({super.key, required this.values, required this.labels, this.height = 150, this.minY = 0, this.maxY = 100, this.suffix = '%'});
  final List<double> values;
  final List<String> labels;
  final double height, minY, maxY;
  final String suffix;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _LinePainter(values, labels, minY, maxY, suffix)),
      );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.v, this.labels, this.minY, this.maxY, this.suffix);
  final List<double> v;
  final List<String> labels;
  final double minY, maxY;
  final String suffix;

  TextPainter _tp(String s, double size, Color c) =>
      TextPainter(text: TextSpan(text: s, style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: size, color: c)), textDirection: TextDirection.ltr)..layout();

  @override
  void paint(Canvas canvas, Size size) {
    const left = 30.0, bottom = 20.0, top = 14.0;
    final w = size.width - left - 8, h = size.height - bottom - top;
    final grid = Paint()..color = C.line..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = top + h * i / 4;
      canvas.drawLine(Offset(left, y), Offset(size.width - 8, y), grid);
      final val = maxY - (maxY - minY) * i / 4;
      _tp(val.round().toString(), 10, C.faint).paint(canvas, Offset(0, y - 6));
    }
    if (v.isEmpty) return;
    Offset pt(int i) {
      final x = left + (v.length == 1 ? w / 2 : w * i / (v.length - 1));
      final y = top + h * (1 - ((v[i] - minY) / (maxY - minY)).clamp(0, 1));
      return Offset(x, y);
    }

    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < v.length; i++) {
      path.lineTo(pt(i).dx, pt(i).dy);
    }
    final fill = Path.from(path)
      ..lineTo(pt(v.length - 1).dx, top + h)
      ..lineTo(pt(0).dx, top + h)
      ..close();
    canvas.drawPath(fill, Paint()..color = C.lime.withValues(alpha: .12));
    canvas.drawPath(path, Paint()
      ..color = C.lime
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round);
    for (var i = 0; i < v.length; i++) {
      canvas.drawCircle(pt(i), 4, Paint()..color = C.lime);
      canvas.drawCircle(pt(i), 2, Paint()..color = C.bg);
      if (i == v.length - 1 || v.length <= 6) {
        final t = _tp('${v[i].round()}$suffix', 10, C.text);
        t.paint(canvas, Offset(pt(i).dx - t.width / 2, pt(i).dy - 16));
      }
      if (i < labels.length && (v.length <= 6 || i % (v.length / 6).ceil() == 0)) {
        final t = _tp(labels[i], 9.5, C.faint);
        t.paint(canvas, Offset((pt(i).dx - t.width / 2).clamp(left - 4, size.width - t.width), top + h + 5));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => old.v != v || old.labels != labels;
}

/// आड़ी पट्टियाँ (विषय-महारत, गति)
class HBars extends StatelessWidget {
  const HBars({super.key, required this.items, this.max = 100, this.suffix = '%', this.colorFor});
  final List<(String label, double value)> items;
  final double max;
  final String suffix;
  final Color Function(double v)? colorFor;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      for (final (label, value) in items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            SizedBox(width: 112, child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
            const SizedBox(width: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: opRadius(99), // oval-ok: ग्राफ़/प्रगति-पट्टी (बटन नहीं)
                child: LinearProgressIndicator(
                  value: (value / math.max(max, 1)).clamp(0, 1).toDouble(),
                  minHeight: 10,
                  backgroundColor: C.line,
                  color: (colorFor ?? _defaultColor)(value),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(width: 48, child: Text('${value.round()}$suffix', textAlign: TextAlign.right, style: numStyle(13, color: C.muted))),
          ]),
        ),
    ]);
  }

  static Color _defaultColor(double v) => v >= 80 ? C.green : (v >= 60 ? C.lime : (v >= 40 ? C.yellow : C.red));
}

/// छोटे खड़े स्तंभ (पिछले 7 दिन का पढ़ाई-समय)
class MiniColumns extends StatelessWidget {
  const MiniColumns({super.key, required this.values, required this.labels, this.target, this.height = 90});
  final List<double> values;
  final List<String> labels;
  final double? target;
  final double height;

  @override
  Widget build(BuildContext context) {
    final mx = math.max(values.fold<double>(0, math.max), target ?? 0);
    return SizedBox(
      height: height + 20,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < values.length; i++)
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              Container(
                height: mx == 0 ? 3 : math.max(3, height * values[i] / mx),
                margin: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: target != null && values[i] >= target! ? C.lime : C.lime.withValues(alpha: .45),
                  borderRadius: opRadius(6),
                ),
              ),
              const SizedBox(height: 4),
              Text(i < labels.length ? labels[i] : '', style: tiny),
            ]),
          ),
      ]),
    );
  }
}
