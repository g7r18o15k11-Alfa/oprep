import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'models.dart';
import 'track_laps.dart';

/// One GPS fix (from geolocator in the app, synthetic in tests).
class RunFix {
  const RunFix({required this.lat, required this.lon, this.accuracy = 5});
  final double lat;
  final double lon;

  /// Horizontal accuracy radius in metres (68% confidence, as reported by Android).
  final double accuracy;
}

/// Great-circle distance in metres (haversine, mean Earth radius 6,371,008.8 m).
double haversineMeters(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371008.8;
  final p1 = lat1 * math.pi / 180, p2 = lat2 * math.pi / 180;
  final dp = (lat2 - lat1) * math.pi / 180, dl = (lon2 - lon1) * math.pi / 180;
  final a = math.sin(dp / 2) * math.sin(dp / 2) + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) * math.sin(dl / 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(a)));
}

/// Pace (seconds per km) from metres and seconds; null when too little data.
double? paceSecPerKm(double meters, double seconds) => meters < 1 || seconds <= 0 ? null : seconds / (meters / 1000);

/// Interpolated time (ms) at which `mark` metres were crossed on a segment from (d0,t0) to (d1,t1).
int interpolateMs(double d0, int t0, double d1, int t1, double mark) {
  if (d1 <= d0) return t1;
  final f = ((mark - d0) / (d1 - d0)).clamp(0.0, 1.0);
  return (t0 + (t1 - t0) * f).round();
}

/// Durations of each split from cumulative split times.
List<int> splitDurations(List<int> cumulativeMs) =>
    [for (var i = 0; i < cumulativeMs.length; i++) cumulativeMs[i] - (i == 0 ? 0 : cumulativeMs[i - 1])];

/// Projected finish time (s) if the runner keeps `speedMps` for the remaining distance.
double? projectFinishSeconds({required double elapsedSec, required double distance, required double target, required double? speedMps}) {
  if (speedMps == null || speedMps < 0.3) return null;
  final remaining = math.max(0, target - distance);
  return elapsedSec + remaining / speedMps;
}

enum RunState { idle, running, paused, finished }

sealed class RunEvent {
  const RunEvent();
}

class SplitEvent extends RunEvent {
  const SplitEvent(this.index, this.splitMs, this.cumulativeMs);

  /// 1-based split number.
  final int index;
  final int splitMs;
  final int cumulativeMs;
}

/// Projected marks (scored) or pass→fail (qualifying) got worse.
class PaceDropEvent extends RunEvent {
  const PaceDropEvent({required this.projectedSec, required this.level, required this.previousLevel});
  final double projectedSec;

  /// Grade level: marks for scored exams, 1 = pass / 0 = fail for qualifying runs, -1 = fail.
  final int level;
  final int previousLevel;
}

/// Every [RunTracker.checkpointMeters] metres while a finish time can be projected.
class CheckpointEvent extends RunEvent {
  const CheckpointEvent({required this.meters, required this.atMs, required this.lastMs, required this.projectedSec});

  /// The mark just crossed (200, 400, …).
  final double meters;

  /// When the mark was crossed, and the time of the stretch before it (both interpolated between GPS points, pauses excluded).
  final int atMs;
  final int lastMs;

  /// [atMs] plus the rest of the distance at the speed of that stretch.
  final double projectedSec;
}

class FinishEvent extends RunEvent {
  const FinishEvent(this.targetTimeMs);
  final int targetTimeMs;
}

/// The speed was a vehicle's for so long that this run does not count (see [RunTracker.vehicleRules]). Once per run.
class VehicleEvent extends RunEvent {
  const VehicleEvent();
}

/// The start line of the track was crossed again ([RunTracker.trackLapM]). Sent before the [SplitEvent]s and the
/// [CheckpointEvent] of the same mark.
class LapEvent extends RunEvent {
  const LapEvent({required this.index, required this.lapMs, required this.atMs, required this.corrected});

  /// Laps done, 1 = the first.
  final int index;

  /// Time of this lap (pauses excluded), and when the line was crossed. After a crossing that the GPS missed: the mean
  /// of the laps since the last one.
  final int lapMs;
  final int atMs;

  /// The distance was set to the full lap ([RunTracker.lastLapCorrected]).
  final bool corrected;
}

/// The first lap is not 400 m long (or never came back to the start): the distance is GPS alone from here. Once per run.
class NotTrackEvent extends RunEvent {
  const NotTrackEvent();
}

/// Pure GPS run logic: filtering, distance, splits, pace, projection, auto-stop.
class RunTracker extends ChangeNotifier {
  RunTracker({
    required this.targetMeters,
    this.splitMeters = 1000,
    this.checkpointMeters,
    this.trackLapM,
    this.maxAccuracy = 25,
    this.maxSpeedMps = 10,
    this.grade,
    this.onEvent,
    Duration Function()? clock,
  })  : _clock = clock ?? _stopwatchClock(),
        _line = trackLapM == null ? null : TrackLine(minLapMeters: trackLapM * .75);

  /// Exam distance — tracking stops automatically here.
  final double targetMeters;
  final double splitMeters;

  /// Distance between [CheckpointEvent]s; null = none.
  final double? checkpointMeters;

  /// Length of a lap when the run is on a track (400): laps are counted by themselves and the distance is set to the
  /// full lap at the line. null = off.
  final double? trackLapM;

  /// A lap counts as [trackLapM] when it measures within this share of it (400 ± 40 m).
  static const trackTolerance = .1;

  /// Fixes worse than this (metres) are ignored.
  final double maxAccuracy;

  /// Jumps faster than this (m/s) are treated as GPS glitches.
  final double maxSpeedMps;

  /// Grade for a finish time at the exam distance: marks (scored), 1/0 for pass, -1 for fail.
  final int Function(double seconds)? grade;
  final void Function(RunEvent event)? onEvent;
  final Duration Function() _clock;

  static Duration Function() _stopwatchClock() {
    final sw = Stopwatch()..start();
    return () => sw.elapsed;
  }

  /// A vehicle: this average speed (m/s) held for this long. One rule that holds is enough.
  ///
  /// A false alarm takes a real run away from a student, so both limits lie above what a recruit can do:
  /// * 7.0 m/s for 45 s = 315 m at a 57 s lap. Full marks in the fastest PET here (1600 m in 5:00) are 5.3 m/s, a strong
  ///   last 200 m is 6.5–6.8 m/s and over in 30 s, and a 100 m sprint at 9 m/s over in 11 s: 45 s always contain the
  ///   slower running around them.
  /// * 6.6 m/s for 2 min = 800 m in 2:01, national class. It catches a scooter at a steady 25 km/h (6.9 m/s), which
  ///   stays below the first limit.
  ///
  /// GPS noise: a path through points one second apart is some percent too long, enough to turn a fast runner into a
  /// scooter. So this check measures its own path, through points 5 s apart ([_checkVehicle]); test/vehicle_test.dart
  /// runs it with a 2 m error on every point. A burst of false speed is kept out by [vehicleEvenness]. A bicycle at 20 km/h (5.5 m/s) is as fast as a good runner: speed alone cannot tell them apart.
  static const vehicleRules = [(ms: 45000, mps: 7.0), (ms: 120000, mps: 6.6)];

  /// Each third of the window must also have this share of the limit: a burst of a few seconds fills only one third.
  static const vehicleEvenness = .9;

  /// True once a [VehicleEvent] was sent; stays true for the whole run.
  bool vehicle = false;

  RunState state = RunState.idle;
  double distance = 0;
  final List<int> splitsMs = [];

  /// When every 50 m mark was crossed (interpolated, pauses excluded): [0] = 50 m, [1] = 100 m, … Kept for the whole
  /// run. A 50 m stretch is far too noisy to judge (±5 m of GPS is 10 %): it only feeds the windows below, all ≥ 100 m.
  final List<int> marksMs = [];
  static const markMeters = 50.0;
  final List<List<double>> route = [];

  /// [distance] at each point of [route] (same length). Not the length of the drawn line: that also has stretches
  /// that do not count (moving while paused, GPS jumps).
  final List<double> routeMeters = [];
  int? targetTimeMs;
  RunFix? lastFix;

  int _startMs = 0;
  int _pausedTotalMs = 0;
  int? _pausedAtMs;
  int? _finishedElapsedMs;
  RunFix? _anchor;
  int _anchorMs = 0;
  int _rejects = 0;
  double? _lat0, _lon0;
  final List<(int, double)> _samples = []; // (elapsedMs, distance)

  /// (elapsedMs, metres moved) for [vehicleRules], and the last point used.
  final List<(int, double)> _moves = [];
  RunFix? _moveFix;
  int? _gradeBaseline;
  int _lastDropAnnounceMs = -1 << 30;
  int _lastGoodFixMs = -1 << 30;

  // ---- track laps
  final TrackLine? _line;

  /// Full laps done; 0 when [trackLapM] is off.
  int lapsDone = 0;

  /// The last lap set the distance to a full lap; false = the GPS distance was kept (weak GPS at the line, or a lap
  /// of another length).
  bool lastLapCorrected = false;

  /// The first lap was not one of [trackLapM]: no laps, GPS distance ([NotTrackEvent]).
  bool notTrack = false;

  /// Measured metres, already corrected at the lines. [distance] waits just before a full lap until the line is really
  /// crossed, so that a GPS that measures too much never has to turn it back.
  double _measured = 0;

  /// What the laps so far taught: true metres per measured metre.
  double _scale = 1;

  /// At the last line: [_measured], the metres it really was, the time.
  double _lineAt = 0, _lineTrue = 0;
  int _lineMs = 0;

  /// In this lap: weak or no GPS where the line was to be expected; the runner moved without being measured.
  bool _lapWeak = false, _lapBroken = false;
  RunFix? _pausedFix;
  LapEvent? _lapDone;

  int get _now => _clock().inMilliseconds;

  int get elapsedMs {
    if (state == RunState.idle) return 0;
    if (_finishedElapsedMs != null) return _finishedElapsedMs!;
    final now = _pausedAtMs ?? _now;
    return now - _startMs - _pausedTotalMs;
  }

  double get remainingMeters => math.max(0, targetMeters - distance);
  double get progress => (distance / targetMeters).clamp(0.0, 1.0);

  double? get avgSpeedMps => elapsedMs < 1000 || distance < 1 ? null : distance / (elapsedMs / 1000);
  double? get avgPaceSecPerKm => distance < 20 ? null : paceSecPerKm(distance, elapsedMs / 1000);

  /// Speed over roughly the last 20–30 seconds.
  double? get currentSpeedMps {
    if (_samples.length < 2) return null;
    final last = _samples.last;
    (int, double)? ref;
    for (var i = _samples.length - 2; i >= 0; i--) {
      ref = _samples[i];
      if (last.$1 - _samples[i].$1 >= 20000) break;
    }
    if (ref == null) return null;
    final dt = (last.$1 - ref.$1) / 1000;
    if (dt < 8) return null;
    return (last.$2 - ref.$2) / dt;
  }

  /// When [meters] were first crossed (interpolated); null = not yet, or no longer remembered.
  int? msAt(double meters) {
    if (meters <= 0) return 0;
    for (var i = _samples.length - 1; i > 0; i--) {
      final (t0, d0) = _samples[i - 1];
      final (t1, d1) = _samples[i];
      if (d0 < meters && meters <= d1 + 1e-6) return interpolateMs(d0, t0, d1, t1, meters);
    }
    return null;
  }

  /// Time (ms) of the [window] metres that end at [at] (both multiples of 50 m; default: the last 50 m mark crossed);
  /// null = not run yet.
  int? windowMs(double window, {double? at}) {
    final to = at == null ? marksMs.length : (at / markMeters).round(), from = to - (window / markMeters).round();
    if (from < 0 || to <= from || to > marksMs.length) return null;
    return marksMs[to - 1] - (from == 0 ? 0 : marksMs[from - 1]);
  }

  int? get last100Ms => windowMs(100);
  int? get last200Ms => windowMs(200);
  int? get last400Ms => windowMs(400);

  /// Times of the full [window]-metre stretches from the start.
  List<int> stretchesMs(double window) => [for (var m = window; m <= marksMs.length * markMeters; m += window) windowMs(window, at: m)!];
  List<int> get segments100Ms => stretchesMs(100);
  List<int> get lapsMs => stretchesMs(400);

  /// Time since the last full 400 m lap.
  int get lapElapsedMs {
    final done = lapsMs.length * 8;
    return elapsedMs - (done == 0 ? 0 : marksMs[done - 1]);
  }

  /// The [window] metres before [mark]: their time, and the finish time if the rest is run at that speed. A 200 m window
  /// carries about half the GPS jitter of the 20 s one, so a spoken projection does not jump between two announcements.
  ({int atMs, int lastMs, double projectedSec})? projectAt(double mark, double window) {
    if (mark < window) return null;
    final t0 = msAt(mark - window), t1 = msAt(mark);
    if (t0 == null || t1 == null || t1 <= t0) return null;
    final p = projectFinishSeconds(elapsedSec: t1 / 1000, distance: mark, target: targetMeters, speedMps: window * 1000 / (t1 - t0));
    return p == null ? null : (atMs: t1, lastMs: t1 - t0, projectedSec: p);
  }

  /// Speed over the last 20 s up to now; standing still counts, unlike in [currentSpeedMps]. null = too early in the run
  /// or no usable GPS point in the last 5 s (then nothing is known about the runner).
  double? get speedNowMps {
    final now = elapsedMs, from = now - 20000;
    if (from < 0 || _samples.isEmpty || now - _lastGoodFixMs > 5000) return null;
    var d = _samples.first.$2;
    for (var i = _samples.length - 1; i >= 0; i--) {
      final (t0, d0) = _samples[i];
      if (t0 > from) continue;
      d = d0;
      if (i + 1 < _samples.length) {
        final (t1, d1) = _samples[i + 1];
        d += (d1 - d0) * (from - t0) / (t1 - t0);
      }
      break;
    }
    return (_samples.last.$2 - d) / 20;
  }

  double? get currentPaceSecPerKm {
    final v = currentSpeedMps;
    return v == null || v < 0.3 ? null : 1000 / v;
  }

  /// Finish time at the exam distance if the current pace continues.
  double? get projectedFinishSec {
    if (state == RunState.finished && targetTimeMs != null) return targetTimeMs! / 1000;
    if (distance < 100) return null;
    return projectFinishSeconds(
        elapsedSec: elapsedMs / 1000, distance: _line == null ? distance : _measured, target: targetMeters, speedMps: currentSpeedMps ?? avgSpeedMps);
  }

  void start() {
    if (state != RunState.idle) return;
    _startMs = _now;
    state = RunState.running;
    notifyListeners();
  }

  void pause() {
    if (state != RunState.running) return;
    _pausedAtMs = _now;
    _pausedFix = lastFix;
    state = RunState.paused;
    notifyListeners();
  }

  void resume() {
    if (state != RunState.paused) return;
    _pausedTotalMs += _now - _pausedAtMs!;
    _pausedAtMs = null;
    _anchor = _moveFix = null; // never join a segment across a pause
    state = RunState.running;
    notifyListeners();
  }

  /// The runner pressed "finish" at the line on the ground: that time counts. GPS keeps its own reading in [gpsTimeMs].
  bool byHand = false;

  /// The time for the exam distance by GPS after a finish by hand (at the run's own average pace); null = GPS finished it.
  int? gpsTimeMs;

  /// From here on a press on "finish" is believed.
  bool get handReady => state == RunState.running && distance >= targetMeters * .75;

  void finishByHand() {
    if (!handReady) return;
    final t = elapsedMs;
    byHand = true;
    gpsTimeMs = (t * targetMeters / distance).round();
    _finishedElapsedMs = targetTimeMs = t;
    state = RunState.finished;
    onEvent?.call(FinishEvent(t));
    notifyListeners();
  }

  /// Manual stop (before the exam distance).
  void stop() {
    if (state == RunState.idle || state == RunState.finished) return;
    if (_pausedAtMs != null) {
      _pausedTotalMs += _now - _pausedAtMs!;
      _pausedAtMs = null;
    }
    _finishedElapsedMs = _now - _startMs - _pausedTotalMs;
    state = RunState.finished;
    notifyListeners();
  }

  /// Feed a GPS fix. Returns true if it moved the runner.
  bool addFix(RunFix f) {
    lastFix = f;
    if (state != RunState.running) {
      if (state == RunState.idle && f.accuracy <= maxAccuracy) _line?.addStart(_now, f);
      notifyListeners();
      return false;
    }
    if (f.accuracy > maxAccuracy) {
      notifyListeners();
      return false;
    }
    final t = _lastGoodFixMs = elapsedMs;
    _checkVehicle(f, t); // before the finish: the time of a ride must not be announced as a result
    _lat0 ??= f.lat;
    _lon0 ??= f.lon;
    if (_anchor == null) {
      _setAnchor(f, t);
      _addRoutePoint(f, _line == null ? null : _measured);
      _samples.add((t, _line == null ? distance : _measured));
      if (_line case final line? when !notTrack) _trackBegins(line, f);
      notifyListeners();
      return false;
    }
    final seg = haversineMeters(_anchor!.lat, _anchor!.lon, f.lat, f.lon);
    final dt = (t - _anchorMs) / 1000;
    // Ignore movement smaller than the fix's own uncertainty (stops GPS drift adding distance
    // while standing still). Runners still get a point every 1–3 s.
    final minStep = f.accuracy.clamp(3.0, 10.0);
    final jump = seg >= minStep && dt > 0 && seg / dt > maxSpeedMps;
    if (_line != null && !jump) return _addTrackFix(f, t, seg, moved: seg >= minStep);
    if (seg < minStep) {
      notifyListeners();
      return false;
    }
    if (dt > 0 && seg / dt > maxSpeedMps) {
      if (++_rejects >= 3) {
        // GPS jumped and stayed there: restart the segment from here, add no distance.
        _setAnchor(f, t);
        _line?.cut();
        _lapBroken = true;
      }
      notifyListeners();
      return false;
    }
    _rejects = 0;
    final d0 = distance;
    var d1 = d0 + seg;
    final t0 = _anchorMs;
    // splits
    while ((splitsMs.length + 1) * splitMeters <= math.min(d1, targetMeters) + 1e-9) {
      final mark = (splitsMs.length + 1) * splitMeters;
      final ms = interpolateMs(d0, t0, d1, t, mark);
      final prev = splitsMs.isEmpty ? 0 : splitsMs.last;
      splitsMs.add(ms);
      onEvent?.call(SplitEvent(splitsMs.length, ms - prev, ms));
    }
    while ((marksMs.length + 1) * markMeters <= math.min(d1, targetMeters) + 1e-9) {
      marksMs.add(interpolateMs(d0, t0, d1, t, (marksMs.length + 1) * markMeters));
    }
    var finished = false;
    if (d1 >= targetMeters) {
      targetTimeMs = interpolateMs(d0, t0, d1, t, targetMeters);
      d1 = targetMeters;
      finished = true;
    }
    distance = d1;
    final anchor = _anchor!;
    _setAnchor(f, t);
    if (finished) {
      // end the route exactly at the exam distance
      final frac = ((targetMeters - d0) / seg).clamp(0.0, 1.0);
      _addRoutePoint(RunFix(
          lat: anchor.lat + (f.lat - anchor.lat) * frac, lon: anchor.lon + (f.lon - anchor.lon) * frac, accuracy: f.accuracy));
    } else {
      _addRoutePoint(f);
    }
    _samples.add((t, distance));
    if (_samples.length > 400) _samples.removeRange(0, 200);
    if (finished) {
      _finishedElapsedMs = targetTimeMs;
      state = RunState.finished;
      onEvent?.call(FinishEvent(targetTimeMs!));
    } else if (!vehicle) {
      _checkPace(t); // a pace drop comes before the checkpoint
      _checkCheckpoint(d0);
    }
    notifyListeners();
    return true;
  }

  // ---- track laps

  /// The first point of the run or after a pause.
  void _trackBegins(TrackLine line, RunFix f) {
    if (_pausedFix case final p?) {
      _pausedFix = null;
      line.cut();
      if (haversineMeters(p.lat, p.lon, f.lat, f.lon) > 20) _lapBroken = true;
    } else {
      line.addStart(_now, f);
    }
  }

  /// [addFix] with [trackLapM]; the same rules for points, but the distance goes through the start line.
  bool _addTrackFix(RunFix f, int t, double seg, {required bool moved}) {
    final line = _line!, anchor = _anchor!, anchorMs = _anchorMs, before = distance;
    if (moved) {
      _measured += seg * _scale;
      _setAnchor(f, t);
      _samples.add((t, _measured));
      if (_samples.length > 400) _samples.removeRange(0, 200);
      _addRoutePoint(f, _measured);
    }
    if (!notTrack) {
      final lap = trackLapM!, near = lap * (1 - trackTolerance) - 20, m = (_measured - _lineAt) / _scale + (moved ? 0 : seg);
      if (m > near && (f.accuracy > TrackLine.goodAccuracy || t - _lineFixMs > TrackLine.gapMs)) _lapWeak = true;
      _lineFixMs = t;
      if (line.add(t, f, m) case final hit?) {
        _countLap(hit, f, t, moved ? 0 : seg);
      } else if (lapsDone == 0 && m > lap * (_lapWeak || _lapBroken ? 2 * (1 + trackTolerance) : 1 + trackTolerance) + 30) {
        _refuseTrack();
      }
    }
    final d1 = math.min(targetMeters, math.max(before, math.min(_measured, _gate(f.accuracy))));
    distance = d1;
    if (_lapDone case final e?) {
      _lapDone = null;
      onEvent?.call(e);
    }
    while ((splitsMs.length + 1) * splitMeters <= d1 + 1e-9) {
      final ms = msAt((splitsMs.length + 1) * splitMeters) ?? t, prev = splitsMs.isEmpty ? 0 : splitsMs.last;
      splitsMs.add(ms);
      onEvent?.call(SplitEvent(splitsMs.length, ms - prev, ms));
    }
    while ((marksMs.length + 1) * markMeters <= d1 + 1e-9) {
      marksMs.add(msAt((marksMs.length + 1) * markMeters) ?? t);
    }
    if (d1 >= targetMeters) {
      _finishedElapsedMs = targetTimeMs = msAt(targetMeters) ?? t;
      // end the route exactly at the exam distance
      while (routeMeters.isNotEmpty && routeMeters.last >= targetMeters) {
        routeMeters.removeLast();
        route.removeLast();
      }
      final k = t <= anchorMs ? 1.0 : ((targetTimeMs! - anchorMs) / (t - anchorMs)).clamp(0.0, 1.0);
      _addRoutePoint(RunFix(lat: anchor.lat + (f.lat - anchor.lat) * k, lon: anchor.lon + (f.lon - anchor.lon) * k, accuracy: f.accuracy));
      state = RunState.finished;
      onEvent?.call(FinishEvent(targetTimeMs!));
    } else if (!vehicle && d1 > before) {
      _checkPace(t);
      _checkCheckpoint(before);
    }
    notifyListeners();
    return d1 > before;
  }

  int _lineFixMs = 0;

  void _refuseTrack() {
    notTrack = true;
    onEvent?.call(const NotTrackEvent());
  }

  /// [distance] may not pass this: just before the next full lap while the runner can still be on the way to the line.
  /// If the line does not come within the tolerance, or he is too far away from it, the way is free.
  double _gate(double accuracy) {
    if (notTrack) return double.infinity;
    final lap = trackLapM!, m = (_measured - _lineAt) / _scale, slack = lap * trackTolerance;
    final k = math.max(1, ((m - slack - 20) / lap).ceil()), left = k * lap + slack - m;
    return _line!.fromStart > left + _line.radius(accuracy) + 20 ? double.infinity : _lineTrue + k * lap - .5;
  }

  /// The line was crossed. [ahead]: metres from the last counted point to [f].
  void _countLap(LineHit hit, RunFix f, int t, double ahead) {
    final lap = trackLapM!;
    if (ahead > 0) {
      // standing on the line: the last short step counts too
      _measured += ahead * _scale;
      _samples.add((t, _measured));
      _setAnchor(f, t);
    }
    final at = _measuredAt(hit.ms), m = (at - _lineAt) / _scale;
    var laps = math.max(1, (m / lap).round());
    final fits = (m - laps * lap).abs() <= lap * trackTolerance;
    // a lap with an unmeasured walk in it says nothing about the track
    if (lapsDone == 0 && !_lapBroken && !(fits && (laps == 1 || _lapWeak))) return _refuseTrack();
    if (!fits) laps = 1;
    final sure = fits && !_lapBroken, corrected = sure && !hit.poor;
    final to = _lineTrue + (sure ? laps * lap : m * _scale);
    if (corrected) {
      _correct(hit.ms, at, to, laps * lap / m);
    }
    _lineAt = corrected ? to : at;
    _lineTrue = to;
    lapsDone += laps;
    lastLapCorrected = corrected;
    _lapDone = LapEvent(index: lapsDone, lapMs: ((hit.ms - _lineMs) / laps).round(), atMs: hit.ms, corrected: corrected);
    _lineMs = hit.ms;
    _lapWeak = _lapBroken = false;
  }

  double _measuredAt(int ms) {
    for (var i = _samples.length - 1; i > 0; i--) {
      final (t0, d0) = _samples[i - 1];
      final (t1, d1) = _samples[i];
      if (ms >= t0) return t1 <= t0 ? d1 : d0 + (d1 - d0) * math.min(1, (ms - t0) / (t1 - t0));
    }
    return _samples.first.$2;
  }

  /// The [at] measured metres of time [ms] are really [to]: the whole lap is stretched evenly, so that no single 100 m
  /// carries the error, and the times of its marks follow. [scale] is used from here on.
  void _correct(int ms, double at, double to, double scale) {
    final from = _lineAt, a = (to - from) / (at - from), b = scale / _scale;
    double fix(double x) => x <= from ? x : (x <= at ? from + (x - from) * a : to + (x - at) * b);
    for (var i = _samples.length - 1; i >= 0 && _samples[i].$2 > from; i--) {
      _samples[i] = (_samples[i].$1, fix(_samples[i].$2));
    }
    final next = _samples.indexWhere((x) => x.$1 >= ms);
    if (next < 0) {
      _samples.add((ms, to));
    } else if (_samples[next].$1 == ms) {
      _samples[next] = (ms, to);
    } else {
      _samples.insert(next, (ms, to));
    }
    for (var i = routeMeters.length - 1; i >= 0 && routeMeters[i] > from; i--) {
      routeMeters[i] = fix(routeMeters[i]);
    }
    _measured = math.max(to, fix(_measured));
    void again(List<int> times, double step) {
      for (var i = times.length - 1; i >= 0 && (i + 1) * step > from; i--) {
        times[i] = msAt((i + 1) * step) ?? times[i];
      }
    }

    again(marksMs, markMeters);
    again(splitsMs, splitMeters);
    _scale = scale;
    // a new measure is no change of pace
    if ((to - at).abs() > 6) _gradeBaseline = null;
  }

  void _checkVehicle(RunFix f, int t) {
    if (vehicle) return;
    final from = _moveFix;
    if (from == null) {
      _moveFix = f;
      _moves.add((t, _moves.isEmpty ? 0 : _moves.last.$2));
      return;
    }
    final dt = t - _moves.last.$1;
    if (dt < 5000) return;
    _moveFix = f;
    // Movement above [maxSpeedMps] does not count for [distance], but here it does, as [maxSpeedMps]: a fast motorbike
    // is seen too, and a GPS jump of 300 m is not a ride. After a gap without GPS such a jump says nothing.
    final step = haversineMeters(from.lat, from.lon, f.lat, f.lon), most = maxSpeedMps * dt / 1000;
    _moves.add((t, _moves.last.$2 + (step <= most ? step : (dt > 10000 ? 0 : most))));
    // one point older than the longest window is enough
    while (_moves.length > 2 && t - _moves[1].$1 >= vehicleRules.last.ms) {
      _moves.removeAt(0);
    }
    for (final (:ms, :mps) in vehicleRules) {
      if (t - _moves.first.$1 < ms) continue;
      final at = [for (var i = 0; i <= 3; i++) _movedAt(t - ms + ms * i ~/ 3)], third = ms / 3000;
      if (at[3] - at[0] < mps * third * 3) continue;
      if ([for (var i = 0; i < 3; i++) at[i + 1] - at[i]].any((d) => d < mps * third * vehicleEvenness)) continue;
      vehicle = true;
      _moves.clear();
      onEvent?.call(const VehicleEvent());
      return;
    }
  }

  /// Metres moved up to [ms], interpolated between the points of [_moves].
  double _movedAt(int ms) {
    for (var i = _moves.length - 1; i > 0; i--) {
      final (t0, d0) = _moves[i - 1];
      final (t1, d1) = _moves[i];
      if (ms >= t0) return t1 <= t0 ? d1 : d0 + (d1 - d0) * math.min(1, (ms - t0) / (t1 - t0));
    }
    return _moves.first.$2;
  }

  void _checkPace(int t) {
    final g = grade;
    if (g == null || distance < 200) return;
    final p = projectedFinishSec;
    if (p == null) return;
    final level = g(p);
    final base = _gradeBaseline;
    if (base == null || level > base) {
      _gradeBaseline = level;
      return;
    }
    if (level < base && t - _lastDropAnnounceMs >= 30000) {
      _lastDropAnnounceMs = t;
      _gradeBaseline = level;
      onEvent?.call(PaceDropEvent(projectedSec: p, level: level, previousLevel: base));
    }
  }

  void _checkCheckpoint(double from) {
    final step = checkpointMeters;
    if (step == null) return;
    final n = ((distance + 1e-9) / step).floor();
    if (n <= ((from + 1e-9) / step).floor()) return;
    final mark = n * step, p = projectAt(mark, step);
    if (p != null) onEvent?.call(CheckpointEvent(meters: mark, atMs: p.atMs, lastMs: p.lastMs, projectedSec: p.projectedSec));
  }

  void _setAnchor(RunFix f, int t) {
    _anchor = f;
    _anchorMs = t;
    _rejects = 0;
  }

  void _addRoutePoint(RunFix f, [double? meters]) {
    final p = toLocalXY(f.lat, f.lon, _lat0!, _lon0!);
    route.add(p);
    routeMeters.add(meters ?? distance);
    if (route.length > 3000) {
      // keep memory bounded on long runs
      final kept = [for (var i = 0; i < route.length; i += 2) route[i]];
      route
        ..clear()
        ..addAll(kept);
      final keptMeters = [for (var i = 0; i < routeMeters.length; i += 2) routeMeters[i]];
      routeMeters
        ..clear()
        ..addAll(keptMeters);
    }
  }

  /// Build the record to hand to the host.
  /// The clock at [m] metres, between the 50 m marks.
  int? _clockAt(double m) {
    final i = m ~/ markMeters, part = m / markMeters - i;
    if (i + (part > 0 ? 1 : 0) > marksMs.length) return null;
    final a = i == 0 ? 0 : marksMs[i - 1];
    return part == 0 ? a : (a + (marksMs[i] - a) * part).round();
  }

  RunSession toSession({
    required DateTime startedAt,
    required PetExam exam,
    required PetGender gender,
    int? targetSec,
    int? marks,
    bool? passed,
    RunKind kind = RunKind.test,
  }) {
    return RunSession(
      kind: kind,
      partsMs: targetTimeMs == null ? const [] : [for (final q in const [.25, .5, .75]) ?_clockAt(targetMeters * q)],
      startedAt: startedAt,
      exam: exam,
      gender: gender,
      targetMeters: targetMeters,
      distanceMeters: distance,
      elapsedMs: elapsedMs,
      targetTimeMs: targetTimeMs,
      reachedTarget: targetTimeMs != null,
      splitsMs: List.of(splitsMs),
      splitMeters: splitMeters,
      route: simplifyRoute(route, 600),
      routeMeters: simplifyRoute(routeMeters, 600),
      lapsMs: [for (var m = 400.0; m <= marksMs.length * markMeters; m += 400) windowMs(m, at: m)!],
      targetSec: targetSec,
      marks: vehicle ? null : marks,
      passed: vehicle ? null : passed,
      vehicle: vehicle,
    );
  }
}

/// Equirectangular projection to metres east/north of (lat0, lon0) — fine for a few km.
List<double> toLocalXY(double lat, double lon, double lat0, double lon0) {
  const r = 6371008.8;
  final x = (lon - lon0) * math.pi / 180 * r * math.cos(lat0 * math.pi / 180);
  final y = (lat - lat0) * math.pi / 180 * r;
  return [x, y];
}

/// Keep at most `maxPoints` points (uniform decimation, first and last kept).
List<T> simplifyRoute<T>(List<T> pts, int maxPoints) {
  if (pts.length <= maxPoints) return List.of(pts);
  final step = (pts.length - 1) / (maxPoints - 1);
  return [for (var i = 0; i < maxPoints; i++) pts[(i * step).round().clamp(0, pts.length - 1)]];
}
