import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:oprep_style/oprep_style.dart';

import '../theme.dart';

class ChartPoint {
  const ChartPoint(this.label, this.y);
  final String label;
  final double y;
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
  });

  final List<ChartPoint> points;
  final String Function(double v) yLabel;
  final double height;
  final Color color;

  /// Run times: draw the axis upside-down so "better" is always up.
  final bool lowerIsBetter;

  /// Horizontal reference lines (e.g. pass limit).
  final List<double> bands;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _LinePainter(List.of(points), yLabel, color, lowerIsBetter, bands)),
      );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.points, this.yLabel, this.color, this.invert, this.bands);
  final List<ChartPoint> points;
  final String Function(double) yLabel;
  final Color color;
  final bool invert;
  final List<double> bands;

  TextPainter _tp(String s, double size, Color c, {FontWeight w = FontWeight.w600}) => TextPainter(
        text: TextSpan(
            text: s, style: TextStyle(fontFamily: 'SpaceGrotesk', fontFamilyFallback: const ['Mukta'], fontSize: size, color: c, fontWeight: w)),
        textDirection: TextDirection.ltr,
      )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final ys = [...points.map((p) => p.y), ...bands];
    var lo = ys.reduce(math.min), hi = ys.reduce(math.max);
    if ((hi - lo).abs() < 1e-6) {
      lo -= 1;
      hi += 1;
    }
    final pad = (hi - lo) * 0.12;
    lo -= pad;
    hi += pad;
    const left = 46.0, right = 12.0, top = 14.0, bottom = 24.0;
    final w = size.width - left - right, h = size.height - top - bottom;
    double yPos(double v) {
      final f = (v - lo) / (hi - lo);
      return top + (invert ? f : 1 - f) * h;
    }

    double xPos(int i) => points.length == 1 ? left + w / 2 : left + w * i / (points.length - 1);

    final grid = Paint()
      ..color = PC.line
      ..strokeWidth = 1;
    for (var k = 0; k <= 3; k++) {
      final v = lo + (hi - lo) * k / 3;
      final y = yPos(v);
      canvas.drawLine(Offset(left, y), Offset(size.width - right, y), grid);
      final tp = _tp(yLabel(v), 11, PC.faint);
      tp.paint(canvas, Offset(left - tp.width - 6, y - tp.height / 2));
    }
    final bandPaint = Paint()
      ..color = PC.orange.withValues(alpha: 0.7)
      ..strokeWidth = 1.4;
    for (final b in bands) {
      final y = yPos(b);
      for (var x = left; x < size.width - right; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width - right), y), bandPaint);
      }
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
    final step = math.max(1, (points.length / 6).ceil());
    for (var i = 0; i < points.length; i++) {
      final o = Offset(xPos(i), yPos(points[i].y));
      canvas.drawCircle(o, 4.5, Paint()..color = PC.bg);
      canvas.drawCircle(o, 3.5, Paint()..color = color);
      if (i % step == 0 || i == points.length - 1) {
        final tp = _tp(points[i].label, 10.5, PC.muted);
        final x = (o.dx - tp.width / 2).clamp(0.0, size.width - tp.width);
        tp.paint(canvas, Offset(x, size.height - bottom + 6));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => true;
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
    final spanX = math.max(maxX - minX, 10.0), spanY = math.max(maxY - minY, 10.0);
    final scale = math.min((size.width - 2 * pad) / spanX, (size.height - 2 * pad) / spanY);
    final ox = (size.width - (maxX - minX) * scale) / 2, oy = (size.height - (maxY - minY) * scale) / 2;
    Offset map(List<double> p) => Offset(ox + (p[0] - minX) * scale, size.height - (oy + (p[1] - minY) * scale));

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
