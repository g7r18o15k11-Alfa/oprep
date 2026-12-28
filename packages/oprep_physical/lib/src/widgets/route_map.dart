import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show ChamferShape, G;
import 'package:oprep_style/plain.dart';

import '../strings.dart';
import '../theme.dart';

/// A distance mark on the route: where [meters] was reached (metres east/north) and the unit direction of running there.
class RouteTick {
  const RouteTick(this.meters, this.x, this.y, this.dx, this.dy);
  final int meters;
  final double x, y, dx, dy;

  /// Every 400 m (one lap of a track) is drawn bolder.
  bool get major => meters % 400 == 0;
}

/// Everything about a route that does not depend on the size of the picture. Built once per new GPS point.
class RouteShape {
  RouteShape._(this.points, this.gaps, this.ticks, this.minX, this.maxX, this.minY, this.maxY, this.heading, this.length);

  /// [route]: [x east, y north] in metres. [meters]: the run's own distance at each point (RunTracker.routeMeters);
  /// without it (or if it does not match) the length of the line itself is used.
  factory RouteShape.of(List<List<double>> route, {List<double>? meters}) {
    final pts = [for (final p in route) Offset(p[0], p[1])];
    final n = pts.length;
    if (n == 0) return RouteShape._(const [], const {}, const [], 0, 0, 0, 0, null, 0);
    final own = meters != null && meters.length == n ? meters : null;
    var minX = pts[0].dx, maxX = minX, minY = pts[0].dy, maxY = minY;
    final ticks = <RouteTick>[];
    final gaps = <int>{};
    var d = own?.first ?? 0.0;
    var mark = (d / 100).floor() * 100 + 100;
    for (var i = 1; i < n; i++) {
      final a = pts[i - 1], b = pts[i];
      minX = math.min(minX, b.dx);
      maxX = math.max(maxX, b.dx);
      minY = math.min(minY, b.dy);
      maxY = math.max(maxY, b.dy);
      final chord = (b - a).distance;
      final to = own?[i] ?? d + chord;
      // the runner moved while paused, or GPS jumped: that stretch is not part of the run
      final gap = chord > (to - d) * 1.5 + 3;
      if (gap) gaps.add(i);
      while (mark <= to + 1e-6) {
        final f = gap || to <= d ? 1.0 : ((mark - d) / (to - d)).clamp(0.0, 1.0);
        final at = Offset.lerp(a, b, f)!;
        final dir = chord == 0 ? const Offset(0, 1) : (b - a) / chord;
        ticks.add(RouteTick(mark, at.dx, at.dy, dir.dx, dir.dy));
        mark += 100;
      }
      d = to;
    }
    return RouteShape._(pts, gaps, ticks, minX, maxX, minY, maxY, _heading(pts), d);
  }

  final List<Offset> points;

  /// Indexes i whose segment (i-1 → i) was not run.
  final Set<int> gaps;
  final List<RouteTick> ticks;
  final double minX, maxX, minY, maxY;

  /// Unit direction (east, north) of the last ~8 m; null before that.
  final Offset? heading;

  /// Metres run at the last point.
  final double length;

  bool get drawable => points.length > 1 && (maxX - minX > .5 || maxY - minY > .5);

  static Offset? _heading(List<Offset> pts) {
    for (var i = pts.length - 2; i >= 0; i--) {
      final v = pts.last - pts[i];
      if (v.distance >= 8) return v / v.distance;
    }
    return null;
  }
}

/// North-up fit of a [RouteShape] into [area]; never closer than [minSpan] metres, so a short or straight run
/// does not fill the picture with GPS noise.
class RouteFit {
  RouteFit(RouteShape s, this.area)
      : spanX = math.max(s.maxX - s.minX, minSpan),
        spanY = math.max(s.maxY - s.minY, minSpan),
        _cx = (s.minX + s.maxX) / 2,
        _cy = (s.minY + s.maxY) / 2;

  static const minSpan = 80.0;

  final Rect area;
  final double spanX, spanY;
  final double _cx, _cy;

  /// Pixels per metre.
  late final double scale = math.max(1e-6, math.min(area.width / spanX, area.height / spanY));

  Offset map(double x, double y) => area.center + Offset((x - _cx) * scale, (_cy - y) * scale);
}

/// The longest 1/2/5 × 10ⁿ metres that is at most [max].
double scaleBarMeters(double max) {
  final e = math.pow(10, (math.log(max) / math.ln10).floor()).toDouble();
  for (final m in [5, 2]) {
    if (m * e <= max) return m * e;
  }
  return e;
}

/// The run's path, drawn without any map or network: thick line, start flag, a mark every 100 m, where the runner
/// is now, scale and north. Used live and on the result page. In the light theme the page is dark, so the map is too (`.pg`).
class RouteMap extends StatefulWidget {
  const RouteMap({super.key, required this.route, this.meters, required this.s, this.live = false, this.header, this.emptyText, this.framed = true});

  /// May be the tracker's own growing list.
  final List<List<double>> route;

  /// Distance run at each point of [route] (RunTracker.routeMeters).
  final List<double>? meters;
  final PStrings s;

  /// Pulses the position dot (not when the phone asks for no animations).
  final bool live;

  /// Chips along the top, in a strip of their own that the path never enters ([headerHeight]).
  final Widget? header;
  final String? emptyText;

  /// Cut corners and a border; false = edge to edge.
  final bool framed;

  static const headerHeight = 48.0;

  @override
  State<RouteMap> createState() => RouteMapState();
}

class RouteMapState extends State<RouteMap> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  List<List<double>>? _route;
  int _len = -1;
  List<double>? _last;
  late RouteShape _shape;

  /// Exposed for tests: rebuilt only when the route has changed.
  @visibleForTesting
  RouteShape get shape => _shape;
  @visibleForTesting
  bool get pulsing => _pulse.isAnimating;

  void _sync() {
    final r = widget.route;
    final last = r.isEmpty ? null : r.last;
    if (identical(r, _route) && r.length == _len && identical(last, _last)) return;
    _route = r;
    _len = r.length;
    _last = last;
    _shape = RouteShape.of(r, meters: widget.meters);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _sync();
    final pulse = widget.live && _shape.drawable && !MediaQuery.disableAnimationsOf(context);
    if (pulse && !_pulse.isAnimating) _pulse.repeat();
    if (!pulse && _pulse.isAnimating) _pulse.reset();
    final top = widget.header == null ? 0.0 : RouteMap.headerHeight;
    final text = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final s = widget.s;
    const shape = ChamferShape(cut: 10);
    Widget map = ColoredBox(
      color: PC.card2.pg,
      child: Stack(fit: StackFit.expand, children: [
        RepaintBoundary(
          child: CustomPaint(painter: _MapPainter(_shape, top, text, Plain.on, s.t('rm_north'), (m) => m < 1000 ? '${m.round()} ${s.t('m')}' : '${(m / 1000).round()} ${s.t('km')}')),
        ),
        if (_shape.drawable)
          RepaintBoundary(child: CustomPaint(painter: _HerePainter(_shape, top, Plain.on, _pulse, pulse)))
        else
          Padding(
            padding: EdgeInsets.fromLTRB(20, top, 20, _bottomStrip),
            child: Center(child: Text(widget.emptyText ?? s.t('rm_wait'), textAlign: TextAlign.center, style: pBody.copyWith(fontSize: 17, color: PC.text.pg))),
          ),
        if (widget.header != null) Positioned(left: 0, right: 0, top: 0, height: RouteMap.headerHeight, child: widget.header!),
      ]),
    );
    if (widget.framed) {
      map = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(shape: ChamferShape(cut: 10, side: BorderSide(color: PC.line.pg, width: 1.2))),
        child: ClipPath(clipper: const ShapeBorderClipper(shape: shape), child: map),
      );
    }
    return Semantics(container: true, label: s.t('rm_label'), child: map);
  }
}

/// Strip at the bottom for the scale and the north arrow; the path never enters it.
const _bottomStrip = 28.0;

/// Where the path may go: clear of both strips, with room for the markers and labels.
Rect _pathArea(Size size, double top) {
  final r = Rect.fromLTRB(34, top + (top > 0 ? 14 : 28), size.width - 34, size.height - _bottomStrip - 14);
  return r.width > 0 && r.height > 0 ? r : Rect.fromCenter(center: size.center(Offset.zero), width: 1, height: 1);
}

/// Colours of a drawn route: the screen's theme, or the fixed palette of the result picture.
class RouteLook {
  const RouteLook({
    required this.page,
    required this.grid,
    required this.skipped,
    required this.glow,
    required this.edge,
    required this.line,
    required this.text,
    required this.start,
    required this.arrow,
  });

  /// The map of the running screens.
  factory RouteLook.screen({required bool light}) => RouteLook(
        page: PC.card2.pg,
        grid: PC.line.pg.withValues(alpha: .38),
        skipped: PC.faint.pg.withValues(alpha: .6),
        glow: G.gold2.pg,
        edge: light ? G.goldLip.pg : G.goldB.pg,
        line: light ? G.goldB.pg : G.goldA.pg,
        text: PC.text.pg,
        start: PC.green.pg,
        arrow: G.gold2.pg,
      );
  final Color page, grid, skipped, glow, edge, line, text, start, arrow;
}

/// Draws the route, its distance marks, start flag, scale and north on any canvas: the screen's [RouteMap] and the
/// result picture (buildRunCard).
class RouteDrawing {
  const RouteDrawing(this.shape, {required this.look, required this.north, required this.scaleLabel, this.top = 0, this.text = TextScaler.noScaling, this.lapsOnly = false});
  final RouteShape shape;
  final RouteLook look;

  /// Height of the strip along the top that the path never enters.
  final double top;
  final TextScaler text;
  final String north;
  final String Function(double meters) scaleLabel;

  /// Marks every 400 m only.
  final bool lapsOnly;

  /// Where the last point of the path lies in a picture of [size].
  Offset end(Size size) => RouteFit(shape, _pathArea(size, top)).map(shape.points.last.dx, shape.points.last.dy);

  void paint(Canvas canvas, Size size) {
    _grid(canvas, size);
    if (!shape.drawable) return;
    final fit = RouteFit(shape, _pathArea(size, top));

    // points closer than 1.5 px add nothing to the picture
    final run = Path(), skipped = Path();
    final seen = <Offset>[];
    Offset? at;
    for (final (i, p) in shape.points.indexed) {
      final o = fit.map(p.dx, p.dy);
      final gap = shape.gaps.contains(i);
      if (at == null || gap) {
        if (at != null) {
          skipped
            ..moveTo(at.dx, at.dy)
            ..lineTo(o.dx, o.dy);
        }
        run.moveTo(o.dx, o.dy);
      } else {
        if ((o - at).distance < 1.5 && i < shape.points.length - 1) continue;
        run.lineTo(o.dx, o.dy);
      }
      at = o;
      seen.add(o);
    }
    Paint line(Color c, double w) => Paint()
      ..color = c
      ..strokeWidth = w
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawPath(skipped, line(look.skipped, 1.5))
      ..drawPath(run, line(look.glow.withValues(alpha: .16), 17))
      ..drawPath(run, line(look.glow.withValues(alpha: .28), 11))
      ..drawPath(run, line(look.edge, 6.5))
      ..drawPath(run, line(look.line, 3.5));

    _ticks(canvas, size, fit, seen);
    _flag(canvas, fit.map(shape.points.first.dx, shape.points.first.dy));
    _scale(canvas, size, fit);
  }

  void _grid(Canvas canvas, Size size) {
    final p = Paint()
      ..color = look.grid
      ..strokeWidth = 1;
    for (var x = 24.0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (var y = 24.0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
    // north
    final tp = _tp(north, 13, look.text, FontWeight.w800);
    final r = Offset(size.width - 14, size.height - _bottomStrip / 2);
    tp.paint(canvas, Offset(r.dx - 9 - tp.width, r.dy - tp.height / 2));
    canvas.drawPath(
        Path()
          ..moveTo(r.dx, r.dy - 9)
          ..lineTo(r.dx + 6, r.dy + 7)
          ..lineTo(r.dx, r.dy + 3)
          ..lineTo(r.dx - 6, r.dy + 7)
          ..close(),
        Paint()..color = look.arrow);
  }

  TextPainter _tp(String t, double size, Color c, FontWeight w, {Paint? stroke}) => TextPainter(
        text: TextSpan(
          text: t,
          style: TextStyle(fontFamily: 'Mukta', fontSize: size, fontWeight: w, height: 1.1, color: stroke == null ? c : null, foreground: stroke),
        ),
        textDirection: TextDirection.ltr,
        textScaler: text,
      )..layout();

  void _ticks(Canvas canvas, Size size, RouteFit fit, List<Offset> path) {
    Offset pos(RouteTick t) => fit.map(t.x, t.y);
    Offset normal(RouteTick t) => Offset(t.dy, t.dx); // screen y is down
    for (final t in shape.ticks) {
      if (lapsOnly && !t.major) continue;
      final o = pos(t), n = normal(t) * (t.major ? 9 : 6);
      canvas.drawLine(o - n, o + n, Paint()
        ..color = look.text
        ..strokeWidth = t.major ? 3 : 2);
    }
    // labels: 400 m marks first, newest first (on a track every lap passes the same spots); one that finds no
    // free place is left out. A long run is labelled every 400 m only.
    final allowed = Rect.fromLTRB(3, math.max(top, 2), size.width - 3, size.height - _bottomStrip);
    final start = fit.map(shape.points.first.dx, shape.points.first.dy);
    final here = fit.map(shape.points.last.dx, shape.points.last.dy);
    final taken = [Rect.fromLTRB(start.dx - 8, start.dy - 24, start.dx + 18, start.dy + 8), Rect.fromCircle(center: here, radius: 17)];
    final all = shape.ticks.reversed;
    final long = lapsOnly || shape.length > 2000;
    for (final t in [...all.where((t) => t.major), if (!long) ...all.where((t) => !t.major)]) {
      final size = t.major ? 14.5 : 12.0, weight = t.major ? FontWeight.w800 : FontWeight.w600;
      final tp = _tp('${t.meters}', size, look.text, weight);
      final o = pos(t), n = normal(t);
      final reach = (n.dx.abs() * tp.width + n.dy.abs() * tp.height) / 2 + (t.major ? 12 : 9);
      Rect? best;
      var bestHits = 1 << 30;
      for (final c in [o + n * reach, o - n * reach]) {
        final r = Rect.fromCenter(center: c, width: tp.width, height: tp.height);
        if (r.left < allowed.left || r.top < allowed.top || r.right > allowed.right || r.bottom > allowed.bottom) continue;
        if (taken.any(r.inflate(3).overlaps)) continue;
        final near = r.inflate(3);
        final hits = path.where(near.contains).length;
        if (hits < bestHits) {
          best = r;
          bestHits = hits;
        }
      }
      if (best == null) continue;
      taken.add(best);
      _tp('${t.meters}', size, look.page, weight,
              stroke: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 4
                ..strokeJoin = StrokeJoin.round
                ..color = look.page)
          .paint(canvas, best.topLeft);
      tp.paint(canvas, best.topLeft);
    }
  }

  void _flag(Canvas canvas, Offset o) {
    canvas
      ..drawCircle(o, 7, Paint()..color = look.page)
      ..drawCircle(o, 5, Paint()..color = look.start)
      ..drawLine(o, o - const Offset(0, 21), Paint()
        ..color = look.text
        ..strokeWidth = 2)
      ..drawPath(
          Path()
            ..moveTo(o.dx + 1, o.dy - 21)
            ..lineTo(o.dx + 15, o.dy - 16)
            ..lineTo(o.dx + 1, o.dy - 11)
            ..close(),
          Paint()..color = look.start);
  }

  void _scale(Canvas canvas, Size size, RouteFit fit) {
    final m = scaleBarMeters(size.width * .3 / fit.scale);
    final len = m * fit.scale, y = size.height - _bottomStrip / 2;
    final p = Paint()
      ..color = look.text
      ..strokeWidth = 2;
    canvas
      ..drawLine(Offset(14, y), Offset(14 + len, y), p)
      ..drawLine(Offset(14, y - 5), Offset(14, y + 5), p)
      ..drawLine(Offset(14 + len, y - 5), Offset(14 + len, y + 5), p);
    final tp = _tp(scaleLabel(m), 12.5, look.text, FontWeight.w600);
    tp.paint(canvas, Offset(20 + len, y - tp.height / 2));
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.shape, this.top, this.text, this.light, this.north, this.scaleLabel);
  final RouteShape shape;
  final double top;
  final TextScaler text;
  final bool light;
  final String north;
  final String Function(double meters) scaleLabel;

  @override
  void paint(Canvas canvas, Size size) =>
      RouteDrawing(shape, look: RouteLook.screen(light: light), top: top, text: text, north: north, scaleLabel: scaleLabel).paint(canvas, size);

  @override
  bool shouldRepaint(covariant _MapPainter old) =>
      !identical(old.shape, shape) || old.top != top || old.text != text || old.light != light || old.north != north;
}

/// Where the runner is: a dot with an arrow in the running direction. Its own layer, so that the pulse never
/// redraws the path.
class _HerePainter extends CustomPainter {
  _HerePainter(this.shape, this.top, this.light, this.pulse, this.pulsing) : super(repaint: pulse);
  final RouteShape shape;
  final double top;
  final bool light, pulsing;
  final Animation<double> pulse;

  /// सफ़ेद में रास्ता नीला है, इसलिए धावक का निशान काला
  static Color get _dot => Plain.on ? Plain.ink : G.cyan.pg;

  @override
  void paint(Canvas canvas, Size size) {
    final o = RouteFit(shape, _pathArea(size, top)).map(shape.points.last.dx, shape.points.last.dy);
    if (pulsing) canvas.drawCircle(o, 9 + 15 * pulse.value, Paint()..color = _dot.withValues(alpha: .45 * (1 - pulse.value)));
    if (shape.heading case final h?) {
      final d = Offset(h.dx, -h.dy), side = Offset(-d.dy, d.dx);
      final tip = o + d * 19, a = o + d * 9 + side * 7, b = o + d * 9 - side * 7;
      final arrow = Path()..addPolygon([tip, a, b], true);
      canvas
        ..drawPath(arrow, Paint()
          ..color = PC.card2.pg
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 4)
        ..drawPath(arrow, Paint()..color = _dot);
    }
    canvas
      ..drawCircle(o, 10, Paint()..color = PC.card2.pg)
      ..drawCircle(o, 8, Paint()..color = _dot)
      ..drawCircle(o, 3.5, Paint()..color = PC.card2.pg);
  }

  @override
  bool shouldRepaint(covariant _HerePainter old) =>
      !identical(old.shape, shape) || old.top != top || old.light != light || old.pulsing != pulsing;
}
