import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:oprep_style/oprep_style.dart';

import '../theme.dart';

class ChartPoint {
  const ChartPoint(this.label, this.y);
  final String label;
  final double y;
}

/// A labelled horizontal reference line (pass limit, full marks).
class ChartRef {
  const ChartRef(this.value, this.label, this.color);
  final double value;
  final String label;
  final Color color;
}

/// Simple line chart (CustomPainter) — no chart package needed.
class LineChartView extends StatelessWidget {
  const LineChartView({
    super.key,
    required this.points,
    required this.yLabel,
    this.height = 170,
    this.color = PC.lime,
    this.lowerIsBetter = false,
    this.bands = const [],
    this.refs = const [],
    this.steps = const [],
  });

  final List<ChartPoint> points;
  final String Function(double v) yLabel;
  final double height;
  final Color color;

  /// Run times: draw the axis upside-down so "better" is always up.
  final bool lowerIsBetter;

  /// Horizontal reference lines without a label.
  final List<double> bands;

  /// Horizontal reference lines with a label on the line.
  final List<ChartRef> refs;

  /// Allowed axis steps, ascending (e.g. 5/10/30/60 seconds): the axis then only shows round values.
  /// Empty = four equal divisions.
  final List<double> steps;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _LinePainter(List.of(points), yLabel, color, lowerIsBetter, bands, refs, steps,
              MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3)),
        ),
      );
}

TextPainter _text(String s, double size, Color c, TextScaler scaler, {FontWeight w = FontWeight.w600}) => TextPainter(
      text: TextSpan(
          text: s, style: TextStyle(fontFamily: 'SpaceGrotesk', fontFamilyFallback: const ['Mukta'], fontSize: size, color: c, fontWeight: w)),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();

List<double> _ticks(double lo, double hi, List<double> steps) {
  if (steps.isEmpty) return [for (var k = 0; k <= 3; k++) lo + (hi - lo) * k / 3];
  final step = steps.firstWhere((s) => (hi - lo) / s <= 5, orElse: () => steps.last * ((hi - lo) / steps.last / 5).ceil());
  return [for (var k = (lo / step).ceil(); k * step <= hi + 1e-6; k++) k * step];
}

void _dashed(Canvas canvas, double y, double x0, double x1, Color c) {
  final p = Paint()
    ..color = c
    ..strokeWidth = 1.4;
  for (var x = x0; x < x1; x += 8) {
    canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, x1), y), p);
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.points, this.yLabel, this.color, this.invert, this.bands, this.refs, this.steps, this.scaler);
  final List<ChartPoint> points;
  final String Function(double) yLabel;
  final Color color;
  final bool invert;
  final List<double> bands;
  final List<ChartRef> refs;
  final List<double> steps;
  final TextScaler scaler;

  TextPainter _tp(String s, double size, Color c, {FontWeight w = FontWeight.w600}) => _text(s, size, c, scaler, w: w);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final ys = [...points.map((p) => p.y), ...bands, for (final r in refs) r.value];
    var lo = ys.reduce(math.min), hi = ys.reduce(math.max);
    if ((hi - lo).abs() < 1e-6) {
      lo -= 1;
      hi += 1;
    }
    final pad = (hi - lo) * (refs.isEmpty ? 0.12 : 0.16);
    final nonNegative = lo >= 0;
    lo -= pad;
    hi += pad;
    if (nonNegative && lo < 0) lo = 0;
    final ticks = _ticks(lo, hi, steps);
    final tickText = [for (final v in ticks) _tp(yLabel(v), 11, PC.faint)];
    final left = math.max(30.0, tickText.fold(0.0, (m, t) => math.max(m, t.width)) + 8);
    const right = 12.0, top = 14.0;
    final bottom = 8 + _tp('0', 10.5, PC.muted).height;
    final x1 = size.width - right;
    final w = x1 - left, h = size.height - top - bottom;
    double yPos(double v) {
      final f = (v - lo) / (hi - lo);
      return top + (invert ? f : 1 - f) * h;
    }

    // points keep clear of the axis so the first dot is not on it
    const inset = 8.0;
    double xPos(int i) => points.length == 1 ? left + w / 2 : left + inset + (w - 2 * inset) * i / (points.length - 1);

    final grid = Paint()
      ..color = PC.line.withValues(alpha: .6)
      ..strokeWidth = 1;
    for (var k = 0; k < ticks.length; k++) {
      final y = yPos(ticks[k]);
      canvas.drawLine(Offset(left, y), Offset(x1, y), grid);
      tickText[k].paint(canvas, Offset(left - tickText[k].width - 6, y - tickText[k].height / 2));
    }
    for (final b in bands) {
      _dashed(canvas, yPos(b), left, x1, PC.orange.withValues(alpha: 0.7));
    }
    for (final r in refs) {
      _dashed(canvas, yPos(r.value), left, x1, r.color);
    }
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final o = Offset(xPos(i), yPos(points[i].y));
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round);
    final dots = points.length <= 24;
    for (var i = 0; i < points.length; i++) {
      if (!dots && i != points.length - 1) continue;
      final o = Offset(xPos(i), yPos(points[i].y));
      canvas.drawCircle(o, 4.5, Paint()..color = PC.bg);
      canvas.drawCircle(o, 3.5, Paint()..color = color);
    }
    // dates: newest first, skipping repeats and anything that would touch its neighbour
    var limit = size.width;
    String? prev;
    for (var i = points.length - 1; i >= 0; i--) {
      if (points[i].label == prev) continue;
      final tp = _tp(points[i].label, 10.5, PC.muted);
      final x = (xPos(i) - tp.width / 2).clamp(0.0, size.width - tp.width);
      if (x + tp.width > limit) continue;
      tp.paint(canvas, Offset(x, size.height - bottom + 6));
      limit = x - 8;
      prev = points[i].label;
    }
    _refLabels(canvas, size, yPos, xPos, left, x1, top, top + h);
  }

  /// Reference labels: at the end (left/right) and side (above/below) of their line that covers the data line least,
  /// never over each other.
  void _refLabels(Canvas canvas, Size size, double Function(double) yPos, double Function(int) xPos, double x0, double x1, double y0, double y1) {
    final taken = <Rect>[];
    double overlap(Rect r) {
      var hits = 0.0;
      for (var i = 0; i + 1 < points.length; i++) {
        final a = Offset(xPos(i), yPos(points[i].y)), b = Offset(xPos(i + 1), yPos(points[i + 1].y));
        for (var k = 0; k <= 10; k++) {
          if (r.inflate(4).contains(Offset.lerp(a, b, k / 10)!)) hits++;
        }
      }
      for (final t in taken) {
        if (t.overlaps(r)) hits += 1000;
      }
      if (r.top < 0 || r.bottom > y1 + 1) hits += 500;
      return hits;
    }

    for (final ref in refs) {
      final tp = _tp(ref.label, 11, ref.color, w: FontWeight.w700);
      final y = yPos(ref.value);
      final options = [
        for (final top in [y - tp.height - 1, y + 2])
          for (final x in [x0 + 4, x1 - tp.width]) Rect.fromLTWH(x, top, tp.width, tp.height),
      ];
      final costs = [for (final o in options) overlap(o)];
      final best = options[costs.indexOf(costs.reduce(math.min))];
      taken.add(best);
      canvas.drawRect(best.inflate(1), Paint()..color = PC.card.withValues(alpha: .8));
      tp.paint(canvas, best.topLeft);
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => true;
}

/// Bar chart: one bar per practice, its value on top. Up is always better.
///
/// Bars start at zero, except run times (no meaningful zero): there the axis is upside-down and starts just past the
/// slowest value. The reference lines are named in a key above the plot, so the names never cover a bar.
class BarChartView extends StatelessWidget {
  const BarChartView({
    super.key,
    required this.points,
    required this.colors,
    required this.valueLabel,
    required this.yLabel,
    this.height = 200,
    this.lowerIsBetter = false,
    this.refs = const [],
    this.steps = const [],
  });

  final List<ChartPoint> points;

  /// One colour per point.
  final List<Color> colors;
  final String Function(double v) valueLabel, yLabel;
  final double height;
  final bool lowerIsBetter;
  final List<ChartRef> refs;
  final List<double> steps;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 14, children: [
          for (final r in refs)
            Row(mainAxisSize: MainAxisSize.min, children: [
              CustomPaint(size: const Size(20, 2), painter: _DashPainter(r.color)),
              const SizedBox(width: 5),
              Text(r.label, style: TextStyle(fontFamily: 'Mukta', fontSize: 12.5, fontWeight: FontWeight.w800, color: r.color)),
            ]),
        ]),
        SizedBox(
          height: height,
          child: CustomPaint(
            painter: _BarPainter(List.of(points), colors, valueLabel, yLabel, lowerIsBetter, refs, steps,
                MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3)),
          ),
        ),
      ]);
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) => _dashed(canvas, size.height / 2, 0, size.width, color);
  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.points, this.colors, this.valueLabel, this.yLabel, this.invert, this.refs, this.steps, this.scaler);
  final List<ChartPoint> points;
  final List<Color> colors;
  final String Function(double) valueLabel, yLabel;
  final bool invert;
  final List<ChartRef> refs;
  final List<double> steps;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final ys = [...points.map((p) => p.y), for (final r in refs) r.value];
    final min = ys.reduce(math.min), max = ys.reduce(math.max);
    // base = the bottom of the plot, tip = the top
    final double base, tip;
    if (invert) {
      final pad = math.max((max - min) * .18, 1.0);
      base = max + pad;
      tip = math.max(0, min - pad * .4);
    } else {
      base = 0;
      tip = max <= 0 ? 1 : max * 1.02;
    }
    final ticks = _ticks(math.min(base, tip), math.max(base, tip), steps);
    final tickText = [for (final v in ticks) _text(yLabel(v), 11, PC.faint, scaler)];
    final left = math.max(26.0, tickText.fold(0.0, (m, t) => math.max(m, t.width)) + 8);
    final labelH = _text('0', 12, PC.text, scaler).height;
    final top = labelH + 6, bottom = 8 + _text('0', 10.5, PC.muted, scaler).height;
    final w = size.width - left, h = size.height - top - bottom;
    double yPos(double v) => top + (1 - (v - base) / (tip - base)) * h;

    final grid = Paint()
      ..color = PC.line.withValues(alpha: .6)
      ..strokeWidth = 1;
    for (var k = 0; k < ticks.length; k++) {
      final y = yPos(ticks[k]);
      canvas.drawLine(Offset(left, y), Offset(size.width, y), grid);
      tickText[k].paint(canvas, Offset(left - tickText[k].width - 6, y - tickText[k].height / 2));
    }

    final slot = w / points.length;
    final barW = math.min(34.0, slot * .66);
    double xPos(int i) => left + slot * (i + .5);
    final floor = top + h;
    for (var i = 0; i < points.length; i++) {
      final x = xPos(i), y = math.min(yPos(points[i].y), floor - 2), cut = math.min(barW * .22, floor - y);
      // slanted top, like the app's buttons
      canvas.drawPath(
          Path()
            ..moveTo(x - barW / 2 + cut, y)
            ..lineTo(x + barW / 2, y)
            ..lineTo(x + barW / 2, floor)
            ..lineTo(x - barW / 2, floor)
            ..lineTo(x - barW / 2, y + cut)
            ..close(),
          Paint()..color = colors[i]);
    }
    for (final r in refs) {
      final y = yPos(r.value);
      // a dark (light theme: pale) bed keeps the dashes visible across a bar of a similar colour
      canvas.drawLine(
          Offset(left, y),
          Offset(size.width, y),
          Paint()
            ..color = PC.card.withValues(alpha: .75)
            ..strokeWidth = 3);
      _dashed(canvas, y, left, size.width, r.color);
    }

    // values and dates: newest first, skipping any that would touch the one already drawn
    var valueLimit = double.infinity, dateLimit = double.infinity;
    String? prev;
    for (var i = points.length - 1; i >= 0; i--) {
      final v = _text(valueLabel(points[i].y), 12, colors[i], scaler, w: FontWeight.w700);
      final vx = (xPos(i) - v.width / 2).clamp(left, size.width - v.width);
      if (vx + v.width <= valueLimit) {
        final o = Offset(vx, math.min(yPos(points[i].y), floor - 2) - v.height - 2);
        canvas.drawRect((o & v.size).inflate(1), Paint()..color = PC.card.withValues(alpha: .85));
        v.paint(canvas, o);
        valueLimit = vx - 5;
      }
      if (points[i].label == prev) continue;
      final d = _text(points[i].label, 10.5, PC.muted, scaler);
      final dx = (xPos(i) - d.width / 2).clamp(0.0, size.width - d.width);
      if (dx + d.width > dateLimit) continue;
      d.paint(canvas, Offset(dx, size.height - bottom + 6));
      dateLimit = dx - 8;
      prev = points[i].label;
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) => true;
}

/// Route shape from local metres (x east, y north) — drawn without any map tiles.
class RouteView extends StatelessWidget {
  const RouteView({super.key, required this.route, this.height = 200, this.scaleLabel});
  final List<List<double>> route;
  final double height;

  /// Formats the scale-bar length (metres) for display.
  final String Function(double meters)? scaleLabel;

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        width: double.infinity,
        decoration: const ShapeDecoration(color: PC.card2, shape: ChamferShape(cut: 10, side: BorderSide(color: PC.line))),
        child: ClipPath(
          clipper: const ShapeBorderClipper(shape: ChamferShape(cut: 10)),
          child: CustomPaint(painter: _RoutePainter(List.of(route), scaleLabel)),
        ),
      );
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(this.route, this.scaleLabel);
  final List<List<double>> route;
  final String Function(double)? scaleLabel;

  @override
  void paint(Canvas canvas, Size size) {
    // faint grid for a sense of space
    final g = Paint()
      ..color = PC.line.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), g);
    }
    for (var y = 0.0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), g);
    }
    if (route.length < 2) return;
    var minX = route.first[0], maxX = minX, minY = route.first[1], maxY = minY;
    for (final p in route) {
      minX = math.min(minX, p[0]);
      maxX = math.max(maxX, p[0]);
      minY = math.min(minY, p[1]);
      maxY = math.max(maxY, p[1]);
    }
    const pad = 22.0;
    // नीचे की पट्टी पैमाने के लिए ख़ाली: रास्ता या बिंदु उस पर कभी न चढ़े
    final h = size.height - (scaleLabel != null ? 26.0 : 0.0);
    final spanX = math.max(maxX - minX, 10.0), spanY = math.max(maxY - minY, 10.0);
    final scale = math.min((size.width - 2 * pad) / spanX, (h - 2 * pad) / spanY);
    final ox = (size.width - (maxX - minX) * scale) / 2, oy = (h - (maxY - minY) * scale) / 2;
    Offset map(List<double> p) => Offset(ox + (p[0] - minX) * scale, h - (oy + (p[1] - minY) * scale));

    final path = Path()..moveTo(map(route.first).dx, map(route.first).dy);
    for (final p in route.skip(1)) {
      final o = map(p);
      path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = PC.lime
          ..strokeWidth = 4
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round);
    canvas.drawCircle(map(route.first), 7, Paint()..color = PC.green);
    canvas.drawCircle(map(route.last), 7, Paint()..color = PC.bg);
    canvas.drawCircle(map(route.last), 5, Paint()..color = PC.orange);

    // scale bar
    if (scaleLabel != null) {
      final target = (size.width * 0.25) / scale; // metres for ~quarter width
      final nice = _nice(target);
      final len = nice * scale;
      final y = size.height - 12;
      final p = Paint()
        ..color = PC.muted
        ..strokeWidth = 2;
      canvas.drawLine(Offset(12, y), Offset(12 + len, y), p);
      canvas.drawLine(Offset(12, y - 4), Offset(12, y + 1), p);
      canvas.drawLine(Offset(12 + len, y - 4), Offset(12 + len, y + 1), p);
      final tp = TextPainter(
        text: TextSpan(text: scaleLabel!(nice), style: const TextStyle(fontFamily: 'Mukta', fontSize: 11, color: PC.muted)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(16 + len, y - tp.height + 3));
    }
  }

  static double _nice(double v) {
    final e = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
    for (final m in [1, 2, 5, 10]) {
      if (m * e >= v) return m * e;
    }
    return 10 * e;
  }

  @override
  bool shouldRepaint(covariant _RoutePainter old) => old.route.length != route.length || (route.isNotEmpty && old.route.last != route.last);
}

/// Horizontal coloured BMI bar with a marker.
class BmiGauge extends StatelessWidget {
  const BmiGauge({super.key, required this.value, required this.cuts, required this.colors, this.min = 12, this.max = 40});
  final double value;

  /// Boundaries between segments (ascending), e.g. [18.5, 25, 30].
  final List<double> cuts;
  final List<Color> colors;
  final double min;
  final double max;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 30,
        width: double.infinity,
        child: CustomPaint(painter: _GaugePainter(value, cuts, colors, min, max)),
      );
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.v, this.cuts, this.colors, this.min, this.max);
  final double v, min, max;
  final List<double> cuts;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    double x(double b) => ((b - min) / (max - min)).clamp(0.0, 1.0) * size.width;
    final edges = [min, ...cuts, max];
    const barTop = 10.0, barH = 12.0;
    for (var i = 0; i < edges.length - 1; i++) {
      final r = Rect.fromLTRB(x(edges[i]), barTop, x(edges[i + 1]), barTop + barH);
      canvas.drawRect(r, Paint()..color = colors[i % colors.length]);
    }
    final mx = x(v);
    final tri = Path()
      ..moveTo(mx - 7, 0)
      ..lineTo(mx + 7, 0)
      ..lineTo(mx, barTop + 1)
      ..close();
    canvas.drawPath(tri, Paint()..color = PC.text);
    canvas.drawRect(Rect.fromLTWH(mx - 1.5, barTop, 3, barH + 6), Paint()..color = PC.text);
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) => old.v != v;
}
