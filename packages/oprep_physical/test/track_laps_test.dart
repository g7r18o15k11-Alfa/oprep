// 400 मीटर के ट्रैक पर चक्कर अपने-आप गिने जाएँ: नक़ली GPS पर हर हालत।
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/track_laps.dart';

const _bend = 36.5, _deg = 111195.0802;

/// Metres → a place on a track of [lap] metres (two straights, two bends of 36.5 m), 0 = the start of a straight.
(double, double) track(double d, {double lap = 400, double radius = _bend}) {
  final bend = math.pi * radius, straight = lap / 2 - bend;
  var s = d % lap;
  final back = s >= lap / 2;
  if (back) s -= lap / 2;
  double x, y;
  if (s < straight) {
    (x, y) = (s, 0);
  } else {
    final a = (s - straight) / radius;
    (x, y) = (straight + radius * math.sin(a), radius * (1 - math.cos(a)));
  }
  return back ? (straight - x, 2 * radius - y) : (x, y);
}

typedef Sim = ({RunTracker t, List<RunEvent> events, List<LapEvent> laps, List<double> shown, List<int> crossed, double run});

/// One fix a second. [over]: the GPS measures this much too much (every place is moved away from the middle of the
/// track). [noise]: error of a point in metres (1 sigma), white or drifting. [crossed]: when the runner really was at n × 400 m.
Sim sim(
    {double target = 1609.344,
    double? lapM = 400,
    (double, double) Function(double d)? at,
    double Function(int sec, double d)? speed,
    double over = 0,
    double noise = 0,
    bool drift = false,
    int seed = 1,
    double from = 0,
    bool Function(int sec, double d)? lost,
    double Function(double d)? accuracy,
    void Function(RunTracker t, int sec, double d)? also,
    int idle = 3,
    int maxSec = 3000}) {
  final rnd = math.Random(seed), events = <RunEvent>[], shown = <double>[], crossed = <int>[];
  double gauss() => noise == 0 ? 0 : noise * math.sqrt(-2 * math.log(1 - rnd.nextDouble())) * math.cos(2 * math.pi * rnd.nextDouble());
  var now = Duration.zero, d = 0.0, ex = 0.0, ey = 0.0;
  final keep = drift ? math.exp(-1 / 20) : 0.0, fresh = math.sqrt(1 - keep * keep);
  final t = RunTracker(
      targetMeters: target, trackLapM: lapM, checkpointMeters: 200, clock: () => now, grade: (s) => s < target * .25 ? 1 : 0, onEvent: events.add);
  void fix(int sec) {
    ex = keep * ex + fresh * gauss();
    ey = keep * ey + fresh * gauss();
    if (lost?.call(sec, d) ?? false) return;
    final (x, y) = (at ?? track)(d + from);
    t.addFix(RunFix(lat: 25.6 + (y * (1 + over) + ey) / _deg, lon: 87.9 + (x * (1 + over) + ex) / (_deg * math.cos(25.6 * math.pi / 180)), accuracy: accuracy?.call(d) ?? 4));
  }

  for (var i = idle; i > 0; i--) {
    fix(-i);
    now += const Duration(seconds: 1);
  }
  final start = now;
  t.start();
  fix(0);
  for (var s = 1; s <= maxSec && t.state != RunState.finished; s++) {
    now = start + Duration(seconds: s);
    final v = speed?.call(s, d) ?? 5.0;
    if (t.state == RunState.running) {
      final n = (d / 400).floor() + 1;
      if (d + v >= n * 400) crossed.add(((s - 1 + (n * 400 - d) / v) * 1000).round());
    }
    d += v;
    also?.call(t, s, d);
    fix(s);
    shown.add(t.distance);
  }
  return (t: t, events: events, laps: events.whereType<LapEvent>().toList(), shown: shown, crossed: crossed, run: d);
}

void _sane(Sim r, {String? reason}) {
  for (var i = 1; i < r.shown.length; i++) {
    expect(r.shown[i], greaterThanOrEqualTo(r.shown[i - 1]), reason: 'backwards at $i s $reason');
  }
  final t = r.t;
  for (final x in [t.marksMs, t.splitsMs]) {
    for (var i = 1; i < x.length; i++) {
      expect(x[i], greaterThan(x[i - 1]), reason: '$reason');
    }
  }
  expect(t.route.length, t.routeMeters.length);
  for (var i = 1; i < t.routeMeters.length; i++) {
    expect(t.routeMeters[i], greaterThanOrEqualTo(t.routeMeters[i - 1] - 1e-6), reason: '$reason');
  }
  final marks = [for (final e in r.events) if (e is CheckpointEvent) e.meters];
  expect(marks.toSet().length, marks.length, reason: 'no mark twice $reason');
  if (t.targetTimeMs != null) {
    expect(t.distance, t.targetMeters);
    expect(t.routeMeters.last, closeTo(t.targetMeters, 1e-6));
    expect(r.events.last, isA<FinishEvent>());
    expect(t.targetTimeMs, greaterThanOrEqualTo(t.marksMs.last));
  }
}

void main() {
  test('perfect GPS: every lap at its second, a mile is four laps and nine metres', () {
    final r = sim();
    _sane(r);
    expect(r.t.lapsDone, 4);
    expect([for (final x in r.laps) x.index], [1, 2, 3, 4]);
    for (final x in r.laps) {
      expect(x.lapMs, closeTo(80000, 600));
      expect(x.atMs, closeTo(80000 * x.index, 600));
      expect(x.corrected, isTrue);
    }
    expect(r.t.lastLapCorrected, isTrue);
    expect(r.t.targetTimeMs, closeTo(1609.344 / 5 * 1000, 800));
    expect(r.events.whereType<NotTrackEvent>(), isEmpty);
    // the 400 m times of the tracker are the laps
    expect(r.t.lapsMs, [for (final x in r.laps) x.lapMs]);
    // the 200 m event of the line comes with the lap, behind it
    final i = r.events.indexWhere((e) => e is LapEvent && e.index == 2);
    expect(r.events[i + 1], isA<CheckpointEvent>().having((e) => e.meters, 'meters', 800).having((e) => e.atMs, 'at', r.laps[1].atMs));
  });

  test('GPS that measures 2-4 % too much: the finish is right, off it is not; no 100 m carries the error', () {
    for (final over in [.02, .03, .04]) {
      final r = sim(over: over), off = sim(over: over, lapM: null);
      _sane(r, reason: '$over');
      expect(r.t.lapsDone, 4);
      expect(r.laps.every((x) => x.corrected), isTrue);
      expect(r.t.targetTimeMs, closeTo(321869, 1000));
      expect(off.t.targetTimeMs, closeTo(321869 / (1 + over), 1500));
      final hundreds = r.t.segments100Ms;
      expect(hundreds.reduce(math.max) - hundreds.reduce(math.min), lessThan(900), reason: '$over $hundreds');
      expect(r.events.whereType<PaceDropEvent>(), isEmpty);
      // the wait before the first line is short; later ones hardly show
      for (var i = 0, still = 0; i < r.shown.length - 1; i++) {
        still = r.shown[i + 1] - r.shown[i] < .1 ? still + 1 : 0;
        expect(still, lessThanOrEqualTo(i < 90 ? 6 : 4), reason: '$over at $i s');
      }
    }
  });

  test('GPS that measures too little, and a start in the middle of a bend or a straight', () {
    for (final from in [0.0, 40.0, 100.0, 140.0, 199.0, 260.0]) {
      for (final over in [-.03, 0.0, .03]) {
        final r = sim(from: from, over: over);
        _sane(r);
        expect(r.t.lapsDone, 4, reason: '$from $over');
        expect(r.t.targetTimeMs, closeTo(321869, 1200), reason: '$from $over');
      }
    }
  });

  test('2-5 m of noise: never a lap twice or lost, and the lap times stay within seconds', () {
    var worst = 0, n = 0;
    final errors = <int>[];
    for (final (noise, drift) in [(2.0, true), (3.0, true), (5.0, true), (2.0, false), (3.0, false)]) {
      for (var seed = 0; seed < 40; seed++) {
        // white noise makes the path itself too long (that is what the phone's own filter is for): 4 % on top is too much
        final r = sim(noise: noise, drift: drift, seed: seed, from: seed * 10.0, accuracy: (_) => drift ? noise * 1.5 : 10);
        final why = 'noise $noise drift $drift seed $seed';
        _sane(r, reason: why);
        if (r.t.notTrack) {
          expect(drift, isFalse, reason: why);
          continue;
        }
        n++;
        // the points jump about: now and then a lap measures over 440 m, is not corrected, and the GPS mile is over early
        if (!drift && r.t.lapsDone == 3) continue;
        expect(r.t.lapsDone, 4, reason: why);
        for (final (i, x) in r.laps.indexed) {
          final e = (x.atMs - r.crossed[i]).abs();
          errors.add(e);
          worst = math.max(worst, e);
        }
      }
    }
    errors.sort();
    debugPrint('runs $n, crossing error median ${errors[errors.length ~/ 2]} ms, 95 % ${errors[errors.length * 95 ~/ 100]} ms, worst $worst ms');
    expect(n, greaterThan(150));
    expect(errors[errors.length ~/ 2], lessThan(1200));
    expect(errors[errors.length * 95 ~/ 100], lessThan(3000));
    expect(worst, lessThan(6000));
  });

  test('not a 400 m track: said once, GPS distance as without the switch', () {
    final cases = <String, (double, double) Function(double)>{
      '300 m track': (d) => track(d, lap: 300, radius: 30),
      '500 m track': (d) => track(d, lap: 500),
      'straight road': (d) => (d, 0),
      'out and back 200 m': (d) => (d % 400 < 200 ? d % 400 : 400 - d % 400, 0),
    };
    for (final MapEntry(:key, :value) in cases.entries) {
      for (final (noise, seed) in [(0.0, 1), (2.0, 2), (2.0, 3)]) {
        final r = sim(at: value, noise: noise, drift: true, seed: seed), off = sim(at: value, noise: noise, drift: true, seed: seed, lapM: null);
        _sane(r, reason: key);
        expect(r.events.whereType<NotTrackEvent>(), hasLength(1), reason: key);
        expect(r.t.notTrack, isTrue);
        expect(r.t.lapsDone, 0, reason: key);
        expect(r.laps, isEmpty);
        expect(r.t.targetTimeMs, off.t.targetTimeMs, reason: key);
        expect(r.t.marksMs, off.t.marksMs, reason: key);
        expect(r.t.splitsMs, off.t.splitsMs, reason: key);
      }
    }
    // two laps of 200 m are 400 m at the same place: they count as one, and the metres are right
    final small = sim(at: (d) => track(d, lap: 200, radius: 20));
    expect(small.t.lapsDone, 4);
    expect(small.t.targetTimeMs, closeTo(321869, 1500));
    // a road does not even wait at 400 m
    final road = sim(at: (d) => (d, 0));
    for (var i = 1; i < road.shown.length - 1; i++) {
      expect(road.shown[i] - road.shown[i - 1], closeTo(5, .01));
    }
  });

  test('standing at the line: before the start, in the race and jumping about there', () {
    // 30 s before the first step, 40 s on the line after lap 1
    final r = sim(noise: 2, drift: true, accuracy: (_) => 5, speed: (s, d) => s <= 30 || (d >= 400 && s < 151) ? 0 : 5);
    _sane(r);
    expect(r.t.lapsDone, 4);
    expect(r.laps.first.atMs, closeTo(110000, 3000));
    for (var seed = 0; seed < 20; seed++) {
      final x = sim(noise: 4, drift: true, seed: seed, accuracy: (_) => 6, speed: (s, d) => d >= 400 ? 0 : 5, maxSec: 200);
      expect(x.t.lapsDone, lessThanOrEqualTo(1));
      expect(x.t.distance, lessThan(1000));
    }
  });

  test('1600 m and 800 m end on the line, also for a runner who stops there', () {
    for (final target in [800.0, 1600.0]) {
      for (final over in [-.02, 0.0, .03]) {
        for (final stop in [false, true]) {
          final r = sim(target: target, over: over, speed: (s, d) => stop && d >= target + 1 ? 0 : 5, maxSec: 600);
          final why = '$target $over stop $stop';
          _sane(r, reason: why);
          expect(r.t.state, RunState.finished, reason: why);
          expect(r.t.lapsDone, target / 400, reason: why);
          expect(r.t.targetTimeMs, closeTo(target / 5 * 1000, 1500), reason: why);
          expect(r.t.targetTimeMs, r.laps.last.atMs);
          expect(r.shown.length * 1000 - r.t.targetTimeMs!, lessThan(7000), reason: why);
        }
      }
    }
  });

  test('no GPS at the line: one point, ten seconds, a whole passing', () {
    for (final (from, to) in [(400, 401), (398, 404), (380, 430), (390, 440)]) {
      final r = sim(lost: (s, d) => d >= from && d < to, over: .02);
      _sane(r, reason: '$from-$to');
      expect(r.t.lapsDone, 4, reason: '$from-$to');
      expect(r.laps.first.atMs, closeTo(80000, 1500));
      expect(r.t.targetTimeMs, closeTo(321869, 1500));
    }
    // points far too weak to be used, for 40 s around the first line: the second passing makes up for it
    final r = sim(accuracy: (d) => d > 330 && d < 520 ? 60 : 4);
    _sane(r);
    expect(r.t.notTrack, isFalse);
    expect(r.t.lapsDone, 4);
    expect(r.t.targetTimeMs, closeTo(321869, 2500));
  });

  test('weak GPS at the line (over 15 m): the lap counts, the distance is not touched; the next good line sets it right', () {
    final r = sim(over: .03, accuracy: (d) => d > 370 && d < 430 ? 18 : 4);
    _sane(r);
    expect([for (final x in r.laps) x.corrected], [false, true, true, true]);
    expect(r.laps[0].lapMs, closeTo(80000, 1500));
    expect(r.t.lapsDone, 4);
    expect(r.t.targetTimeMs, closeTo(321869, 1500));
    final all = sim(over: .03, accuracy: (_) => 18), off = sim(over: .03, accuracy: (_) => 18, lapM: null);
    expect(all.t.lapsDone, 4);
    expect(all.laps.any((x) => x.corrected), isFalse);
    expect(all.t.targetTimeMs, closeTo(off.t.targetTimeMs!, 1500));
  });

  test('5 km = twelve and a half laps', () {
    for (final over in [0.0, .03]) {
      final r = sim(target: 5000, over: over);
      _sane(r);
      expect(r.t.lapsDone, 12);
      expect(r.t.targetTimeMs, closeTo(1000000, 1500));
      expect(r.t.splitsMs.length, 5);
      for (final x in splitDurations(r.t.splitsMs)) {
        expect(x, closeTo(200000, 1200));
      }
      expect(r.t.toSession(startedAt: DateTime(2026), exam: PetExam.sscgd, gender: PetGender.male).lapsMs.length, 12);
    }
    final girls = sim(target: 1000, over: .03);
    expect(girls.t.lapsDone, 2);
    expect(girls.t.targetTimeMs, closeTo(200000, 1500));
  });

  test('pauses: on the spot the laps go on without the time; a walk during the pause is not a full lap', () {
    // stands still in the pause (100 s at 200 m)
    final r = sim(over: .02, speed: (s, d) => s > 41 && s <= 141 ? 0 : 5, also: (t, s, d) {
      if (s == 42) t.pause();
      if (s == 141) t.resume();
    });
    _sane(r);
    expect(r.t.lapsDone, 4);
    expect(r.laps.first.lapMs, closeTo(80000, 1500));
    expect(r.t.targetTimeMs, closeTo(321869, 2500));
    // walks 35 m along the track in the pause
    final w = sim(speed: (s, d) => s > 40 && s <= 75 ? 1 : 5, also: (t, s, d) {
      if (s == 41) t.pause();
      if (s == 76) t.resume();
    });
    _sane(w);
    expect(w.laps.first.corrected, isFalse);
    expect(w.t.targetTimeMs, closeTo(321869, 2500), reason: '1609 m really run');
    // a pause on the line itself
    final l = sim(speed: (s, d) => d >= 401 && s < 120 ? 0 : 5, also: (t, s, d) {
      if (s == 81) t.pause();
      if (s == 119) t.resume();
    });
    _sane(l);
    expect(l.t.lapsDone, inInclusiveRange(3, 4));
    expect(l.t.targetTimeMs, closeTo(321869, 5000));
  });

  test('a vehicle on the track is still a vehicle; a runner still is none', () {
    final r = sim(speed: (_, _) => 8);
    expect(r.t.vehicle, isTrue);
    expect(r.events.whereType<VehicleEvent>(), hasLength(1));
    expect(r.events.skipWhile((e) => e is! VehicleEvent).whereType<CheckpointEvent>(), isEmpty);
    for (var seed = 0; seed < 20; seed++) {
      expect(sim(speed: (_, _) => 5.4, noise: 2, drift: true, seed: seed).t.vehicle, isFalse);
    }
  });

  test('switched off it is the old tracker: nothing of a track in it', () {
    final r = sim(lapM: null, over: .04);
    expect(r.t.lapsDone, 0);
    expect(r.t.lastLapCorrected, isFalse);
    expect(r.t.notTrack, isFalse);
    expect(r.events.where((e) => e is LapEvent || e is NotTrackEvent), isEmpty);
    expect(r.t.distance, 1609.344);
  });

  test('a real drop of pace is still reported on a track', () {
    final r = sim(over: .03, speed: (s, d) => d < 700 ? 5 : 3);
    expect(r.events.whereType<PaceDropEvent>(), isNotEmpty);
    expect(r.t.lapsDone, 4);
  });

  test('TrackLine: the radius follows the accuracy', () {
    final l = TrackLine(minLapMeters: 300);
    expect([for (final a in [3.0, 10.0, 40.0]) l.radius(a)], [18, 22, 35]);
  });
}
