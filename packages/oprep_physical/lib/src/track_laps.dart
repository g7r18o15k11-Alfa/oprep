// Laps of a running track without a button: when did the runner cross the start line again? Pure Dart; the metres are
// the tracker's business (run_tracker.dart).

import 'dart:math' as math;

import 'run_tracker.dart' show RunFix, toLocalXY;

/// The start line was crossed at [ms]; [poor] = the GPS there was too weak to correct the distance with it.
typedef LineHit = ({int ms, bool poor});

/// Knows the start point and finds every later crossing of the line through it.
///
/// The crossing is not the first point inside a circle but the closest approach: a straight line is laid through the
/// points of the last [fitMs], and its foot under the start point is the crossing. That takes the noise of single
/// points out of the lap time. It is known [settleMs] after the runner has passed.
class TrackLine {
  TrackLine({required this.minLapMeters});

  /// Measured metres since the last crossing before the next one can count.
  final double minLapMeters;

  /// … and the runner must have been this far away from the line.
  static const awayMeters = 60.0;

  /// Above this accuracy (m) at the line a lap is counted but the distance is not corrected.
  static const goodAccuracy = 15.0;

  static const fitMs = 6000, settleMs = 2000;

  /// Without points for longer than this the crossing is taken from the straight line over the gap; after a gap
  /// longer than [longGapMs] it is not good enough for a correction.
  static const gapMs = 4000, longGapMs = 15000;

  /// Slower than this is standing.
  static const standMps = .8;

  final List<(int, RunFix)> _start = [];
  bool _open = true;
  double _lat = 0, _lon = 0, _acc = 0;

  /// Direction of the first metres: a runner who comes back the way he went is not on a track.
  (double, double)? _way;
  bool _away = false;
  final List<({int ms, double x, double y, double acc})> _near = [];
  int? _passed;

  /// He came near the line from behind it. Who went out and back never does.
  bool _behind = false;

  /// Distance of the last point from the start point.
  double fromStart = 0;

  /// The line's half width at a point of [accuracy]: eight lanes are 10 m.
  double radius(double accuracy) => math.max(18.0, math.min(35.0, 12 + math.max(_acc, accuracy)));

  /// The start point is the mean of the points around the start signal: up to ten seconds before it while the runner
  /// stands there, and until he has moved three metres.
  void addStart(int ms, RunFix f) {
    if (!_open) return;
    _start
      ..add((ms, f))
      ..removeWhere((x) {
        final p = toLocalXY(x.$2.lat, x.$2.lon, f.lat, f.lon);
        return ms - x.$1 > 10000 || math.sqrt(p[0] * p[0] + p[1] * p[1]) > 10;
      });
    double mean(double Function(RunFix f) of) => _start.fold(0.0, (a, x) => a + of(x.$2)) / _start.length;
    _lat = mean((f) => f.lat);
    _lon = mean((f) => f.lon);
    _acc = mean((f) => f.accuracy);
  }

  /// Forget the points before a pause or a jump of the GPS; a line just passed still counts.
  void cut() => _near.clear();

  LineHit? _hit(int ms, {bool gap = false}) {
    final poor = gap || _acc > goodAccuracy || _near.any((p) => p.acc > goodAccuracy && (p.ms - ms).abs() <= fitMs);
    _away = _behind = false;
    _passed = null;
    cut();
    return (ms: ms, poor: poor);
  }

  /// A point of the run; [lapMeters] = measured since the last crossing. The crossing, if this point settles one.
  LineHit? add(int ms, RunFix f, double lapMeters) {
    var p = toLocalXY(f.lat, f.lon, _lat, _lon);
    fromStart = math.sqrt(p[0] * p[0] + p[1] * p[1]);
    if (_open) {
      if (fromStart <= 3 && ms <= 5000) {
        addStart(ms, f);
        p = toLocalXY(f.lat, f.lon, _lat, _lon);
      } else {
        _open = false;
      }
    }
    if (_way == null && lapMeters >= 25 && fromStart >= 10) _way = (p[0] / fromStart, p[1] / fromStart);
    if (fromStart >= awayMeters) _away = true;
    final last = _near.lastOrNull;
    final now = (ms: ms, x: p[0], y: p[1], acc: f.accuracy);
    if (last != null && ms <= last.ms) return null;
    _near.add(now);
    while (ms - _near.first.ms > 20000) {
      _near.removeAt(0);
    }
    if (!_away || lapMeters < minLapMeters) return null;
    if (last == null) return _passed == null ? null : _hit(_passed!);
    final r = radius(f.accuracy);
    if (_way case final w? when !_behind) {
      _behind = [last, now].any((q) => q.x * w.$1 + q.y * w.$2 < -10);
      if (!_behind) return null;
    }

    // the points of the last seconds, back to the last gap
    var from = _near.length - 1;
    while (from > 0 && ms - _near[from - 1].ms <= fitMs && _near[from].ms - _near[from - 1].ms <= gapMs) {
      from--;
    }
    final pts = _near.sublist(from);
    if (pts.length < 4) {
      if (_passed case final at?) return _hit(at); // passed just before the gap
      final sx = now.x - last.x, sy = now.y - last.y, s2 = sx * sx + sy * sy, dt = ms - last.ms;
      if (s2 < 1) return null;
      final k = -(last.x * sx + last.y * sy) / s2;
      if (k <= 0 || k > 1 || !_sameWay(sx, sy)) return null;
      // the straight line over a long gap cuts the bend
      if ((last.x * sy - last.y * sx).abs() / math.sqrt(s2) > r + (dt > gapMs ? 10 : 0)) return null;
      return _hit(last.ms + (dt * k).round(), gap: dt > longGapMs);
    }

    final n = pts.length;
    final t0 = pts.fold(0.0, (a, q) => a + (q.ms - ms)) / n, x0 = pts.fold(0.0, (a, q) => a + q.x) / n, y0 = pts.fold(0.0, (a, q) => a + q.y) / n;
    var tt = 0.0, tx = 0.0, ty = 0.0;
    for (final q in pts) {
      final dt = q.ms - ms - t0;
      tt += dt * dt;
      tx += dt * (q.x - x0);
      ty += dt * (q.y - y0);
    }
    final vx = tx / tt, vy = ty / tt, v2 = vx * vx + vy * vy, v = math.sqrt(v2) * 1000; // m/ms, m/s
    if (v < standMps) {
      // the race ends on the line and the runner stops there
      final way = _way, along = way == null ? fromStart : (x0 * way.$1 + y0 * way.$2).abs();
      if (math.sqrt(x0 * x0 + y0 * y0) > r || along > 8) return null;
      if (_passed case final at?) return _hit(at);
      var i = _near.length - 1;
      while (i > 0 && _near[i - 1].ms >= 0 && _dist(_near[i - 1].x - x0, _near[i - 1].y - y0) <= 4) {
        i--;
      }
      return _hit(_near[i].ms);
    }
    final foot = t0 - (x0 * vx + y0 * vy) / v2, side = (x0 * vy - y0 * vx).abs() / math.sqrt(v2);
    if (side > r || foot > 0 || foot < pts.first.ms - ms - 1000 || !_sameWay(vx, vy)) {
      _passed = null;
      return null;
    }
    _passed = ms + foot.round();
    return -foot >= settleMs ? _hit(_passed!) : null;
  }

  static double _dist(double x, double y) => math.sqrt(x * x + y * y);

  bool _sameWay(double x, double y) {
    final way = _way;
    return way == null || x * way.$1 + y * way.$2 > .2 * _dist(x, y);
  }
}
