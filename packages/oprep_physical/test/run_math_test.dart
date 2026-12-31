import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_physical/oprep_physical.dart';

const metersPerDegLat = 111195.0802; // π/180 × 6,371,008.8

/// Synthetic runner going north from (25.6, 87.9) (Kishanganj-ish latitude).
RunFix north(double meters, {double acc = 5, double east = 0}) => RunFix(
      lat: 25.6 + meters / metersPerDegLat,
      lon: 87.9 + east / (metersPerDegLat * math.cos(25.6 * math.pi / 180)),
      accuracy: acc,
    );

void main() {
  test('haversine: 1° of latitude ≈ 111.195 km; 1 km north', () {
    expect(haversineMeters(0, 0, 1, 0), closeTo(111195.08, 0.5));
    final a = north(0), b = north(1000);
    expect(haversineMeters(a.lat, a.lon, b.lat, b.lon), closeTo(1000, 0.01));
  });

  test('pace, interpolation, split durations, projection', () {
    expect(paceSecPerKm(1600, 400), 250);
    expect(paceSecPerKm(0, 10), isNull);
    expect(interpolateMs(990, 247500, 1010, 252500, 1000), 250000);
    expect(splitDurations([250000, 520000, 800000]), [250000, 270000, 280000]);
    expect(projectFinishSeconds(elapsedSec: 200, distance: 800, target: 1600, speedMps: 4), 400);
    expect(projectFinishSeconds(elapsedSec: 200, distance: 800, target: 1600, speedMps: 0.1), isNull);
    expect(fmtClock(338), '5:38');
    expect(fmtClock(3725), '1:02:05');
    expect(fmtFinish(402.31), '6:42.4');
    expect(fmtFinish(300), '5:00.0');
    expect(fmtPace(const PStrings('en'), 250), '4:10 /km');
  });

  group('RunTracker', () {
    late Duration now;
    Duration clock() => now;

    RunTracker make({double target = oneMileMeters, int Function(double)? grade, void Function(RunEvent)? onEvent}) {
      now = Duration.zero;
      return RunTracker(targetMeters: target, clock: clock, grade: grade, onEvent: onEvent);
    }

    test('steady 4 m/s: distance, km split, auto-stop at 1 mile with interpolated time', () {
      final events = <RunEvent>[];
      final t = make(onEvent: events.add)..start();
      for (var s = 0; s <= 420 && t.state != RunState.finished; s++) {
        now = Duration(seconds: s);
        t.addFix(north(4.0 * s));
      }
      expect(t.state, RunState.finished);
      expect(t.distance, closeTo(oneMileMeters, 1e-6));
      expect(t.splitsMs.single, closeTo(250000, 5));
      expect(t.targetTimeMs! / 1000, closeTo(oneMileMeters / 4, 0.01)); // 402.336 s
      expect(t.elapsedMs, t.targetTimeMs);
      expect(events.whereType<SplitEvent>().single.index, 1);
      expect(events.whereType<FinishEvent>().length, 1);
      expect(t.avgPaceSecPerKm, closeTo(250, 0.5));
      final session = t.toSession(startedAt: DateTime(2026, 11, 30), exam: PetExam.sipahi, gender: PetGender.male);
      expect(session.reachedTarget, isTrue);
      expect(session.route.length, lessThanOrEqualTo(600));
      // route is local metres: last point ≈ 1609 m north
      expect(session.route.last[1], closeTo(oneMileMeters, 5));
    });

    test('current pace uses the last ~20 s', () {
      final t = make(target: 5000)..start();
      var d = 0.0;
      for (var s = 0; s <= 120; s++) {
        now = Duration(seconds: s);
        d += s <= 60 ? 5 : 3; // 5 m/s then 3 m/s
        t.addFix(north(d));
      }
      expect(t.currentPaceSecPerKm, closeTo(1000 / 3, 1));
      expect(t.distance, closeTo(d - 5, 6)); // first fix only anchors
      expect(t.avgPaceSecPerKm, closeTo(1000 / (t.distance / 120), 0.5));
      // projection with current speed
      expect(t.projectedFinishSec, closeTo(120 + (5000 - t.distance) / 3, 2));
    });

    test('standing still with GPS jitter adds (almost) no distance', () {
      final t = make()..start();
      final rnd = math.Random(7);
      for (var s = 0; s < 120; s++) {
        now = Duration(seconds: s);
        t.addFix(north(rnd.nextDouble() * 4 - 2, east: rnd.nextDouble() * 4 - 2, acc: 6));
      }
      expect(t.distance, lessThan(15));
    });

    test('poor-accuracy fixes are ignored; a single 200 m glitch is rejected', () {
      final t = make(target: 5000)..start();
      for (var s = 0; s <= 50; s++) {
        now = Duration(seconds: s);
        if (s == 20) {
          t.addFix(north(4.0 * s + 200)); // glitch
        } else if (s == 30) {
          t.addFix(north(4.0 * s + 500, acc: 60)); // bad accuracy
        } else {
          t.addFix(north(4.0 * s));
        }
      }
      expect(t.distance, closeTo(200, 10));
    });

    test('pause stops the clock and no distance is added across the pause', () {
      final t = make(target: 5000)..start();
      for (var s = 0; s <= 10; s++) {
        now = Duration(seconds: s);
        t.addFix(north(4.0 * s));
      }
      t.pause();
      now = const Duration(seconds: 70);
      t.addFix(north(500)); // walked away while paused
      expect(t.elapsedMs, 10000);
      t.resume();
      now = const Duration(seconds: 71);
      t.addFix(north(504));
      now = const Duration(seconds: 72);
      t.addFix(north(510));
      expect(t.elapsedMs, 12000);
      expect(t.distance, closeTo(40 + 6, 0.5)); // first fix after resume only anchors
    });

    test('pace-drop event when projected marks fall (Sipahi male bands)', () {
      final rule = PetEngine.rules(PetExam.sipahi, PetGender.male).run!;
      int grade(double s) {
        final e = PetEngine.scoreEvent(rule, s);
        return e.passed ? e.marks : -1;
      }

      final events = <RunEvent>[];
      final t = make(grade: grade, onEvent: events.add)..start();
      var d = 0.0;
      for (var s = 0; s <= 300 && t.state != RunState.finished; s++) {
        now = Duration(seconds: s);
        d += s < 90 ? 5.6 : 3.5; // under-5:00 pace, then slows to ~7:40 pace
        t.addFix(north(d));
      }
      final drops = events.whereType<PaceDropEvent>().toList();
      expect(drops, isNotEmpty);
      expect(drops.first.previousLevel, 50);
      expect(drops.first.level, lessThan(50));
      // announcements are at least 30 s apart
      expect(drops.length, lessThanOrEqualTo(6));
    });

    test('checkpoint: time of the last 200 m interpolated, pauses excluded, projection at that speed', () {
      now = Duration.zero;
      final events = <CheckpointEvent>[];
      final t = RunTracker(
          targetMeters: 1600,
          checkpointMeters: 200,
          clock: () => now,
          onEvent: (e) {
            if (e is CheckpointEvent) events.add(e);
          })
        ..start();
      var d = 0.0, s = 0;
      void go(double to, double v) {
        while (d < to) {
          now = Duration(seconds: ++s);
          t.addFix(north(d += v));
        }
      }

      t.addFix(north(0));
      go(200, 5);
      t.pause();
      s += 60;
      now = Duration(seconds: s);
      t.resume();
      t.addFix(north(d));
      go(640, 4.3);
      expect([for (final e in events) e.meters], [200, 400, 600]);
      expect(events[0].lastMs, closeTo(40000, 30));
      expect(events[0].projectedSec, closeTo(320, .3));
      for (final e in events.skip(1)) {
        expect(e.lastMs / 1000, closeTo(200 / 4.3, .1));
        expect(e.atMs / 1000, closeTo(40 + (e.meters - 200) / 4.3, .2));
        expect(e.projectedSec, closeTo(e.atMs / 1000 + (1600 - e.meters) / 4.3, .6));
      }
    });

    test('speed now: standing still counts, a lost GPS signal is unknown', () {
      now = Duration.zero;
      final t = make(target: 5000)..start();
      for (var s = 0; s <= 60; s++) {
        now = Duration(seconds: s);
        t.addFix(north(4.0 * s));
        if (s < 20) expect(t.speedNowMps, isNull);
      }
      expect(t.speedNowMps, closeTo(4, .1));
      for (var s = 61; s <= 80; s++) {
        now = Duration(seconds: s);
        t.addFix(north(240));
      }
      expect(t.speedNowMps, closeTo(0, .1));
      expect(t.currentSpeedMps, closeTo(4, .1)); // only looks at the points that moved
      now = const Duration(seconds: 90);
      expect(t.speedNowMps, isNull);
    });

    test('manual stop before target keeps distance and marks no target time', () {
      final t = make()..start();
      for (var s = 0; s <= 60; s++) {
        now = Duration(seconds: s);
        t.addFix(north(4.0 * s));
      }
      t.stop();
      expect(t.state, RunState.finished);
      expect(t.targetTimeMs, isNull);
      expect(t.distance, closeTo(240, 1));
      final r = t.toSession(startedAt: DateTime(2026), exam: PetExam.sipahi, gender: PetGender.male);
      expect(r.reachedTarget, isFalse);
    });
  });

  test('simplifyRoute keeps ends and caps size', () {
    final pts = [for (var i = 0; i < 2000; i++) [i.toDouble(), 0.0]];
    final s = simplifyRoute(pts, 600);
    expect(s.length, 600);
    expect(s.first, pts.first);
    expect(s.last, pts.last);
  });
}
