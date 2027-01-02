// लक्ष्य, लैप की पट्टी, लय और रफ़्तार की परख: कोच दौड़ को 50/100 मीटर पर नापता है, 200 मीटर पर बोलता है।
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/run_cue.dart';
import 'package:oprep_physical/src/widgets/watch_ui.dart' show Tap;
import 'package:oprep_physical/src/run_coach.dart';
import 'package:oprep_style/oprep_style.dart' show Duo;

import 'run_bands_test.dart' show Runner, expectFits, expectGaps, f, hi, m;
import 'support.dart';

typedef Legs = List<(double, double)>;
const _end = 1e6;
const _praise = 'लय बढ़िया है', _seesaw = 'आप बार-बार रफ़्तार बढ़ा-घटा रहे हैं', _fast = 'रफ़्तार लक्ष्य से तेज़ है';

Finder _key(String k) => find.byKey(ValueKey(k));
EventRule _rule(PetExam e, PetGender g) => PetEngine.rules(e, g).run!;
RunTarget _target(PetExam e, PetGender g, [int? sec]) => RunTarget.pick(e, g, _rule(e, g), sec);

/// Alternating 100 m at the two speeds.
Legs _alternate(double a, double b, double to) => [for (var i = 1; i * 100 <= to + 100; i++) (i * 100.0, i.isOdd ? a : b)];

/// A run without widgets: one fix a second, the line of each second.
({RunTracker tracker, List<(double, String)> said}) _sim(PetExam e, PetGender g, Legs legs,
    {int? target, String lang = 'hi', String? name, bool cheer = true, int variant = 0, int? bestMs}) {
  final rule = _rule(e, g);
  var ms = 0, d = 0.0;
  final said = <(double, String)>[];
  late final RunCoach coach;
  final tr = RunTracker(
      targetMeters: rule.distanceMeters!,
      checkpointMeters: RunCoach.everyMeters,
      clock: () => Duration(milliseconds: ms),
      grade: (x) {
        final sc = projectedScore(rule, x);
        return !sc.passed ? -1 : (rule.scored ? sc.marks : 1);
      },
      onEvent: (x) => coach.onEvent(x));
  coach = RunCoach(
      rule: rule, tracker: tr, lang: lang, name: name, encourage: cheer, target: _target(e, g, target), variant: variant, bestMs: bestMs, speak: (x) => said.add((d, x)));
  void fix() => tr.addFix(RunFix(lat: 25.6 + d / 111195.0802, lon: 87.9, accuracy: 4));
  tr.start();
  fix();
  coach.start();
  for (final (to, v) in legs) {
    while (d < to && tr.state == RunState.running) {
      ms += 1000;
      d += v;
      fix();
      coach.tick();
    }
  }
  return (tracker: tr, said: said);
}

/// 100 m times (ms) of a run at [speed] with GPS that drifts slowly by [sd] metres (correlated over 40 s).
List<int> _noisy(int seed, double sd, double Function(double d) speed) {
  final r = math.Random(seed);
  double gauss() => math.sqrt(-2 * math.log(1 - r.nextDouble())) * math.cos(2 * math.pi * r.nextDouble());
  final a = math.exp(-1 / 40), b = sd * math.sqrt(1 - a * a);
  var ms = 0, d = 0.0, x = sd * gauss(), y = sd * gauss();
  final t = RunTracker(targetMeters: oneMileMeters, clock: () => Duration(milliseconds: ms))..start();
  const radius = 400 / (2 * math.pi), deg = 111195.0802;
  while (t.state == RunState.running) {
    t.addFix(RunFix(
        lat: 25.6 + (radius * math.sin(d / radius) + y + .4 * gauss()) / deg,
        lon: 87.9 + (radius * math.cos(d / radius) + x + .4 * gauss()) / (deg * math.cos(25.6 * math.pi / 180))));
    ms += 1000;
    d += speed(d);
    x = a * x + b * gauss();
    y = a * y + b * gauss();
  }
  return t.segments100Ms;
}

void main() {
  setUpAll(loadFonts);
  tearDown(() {
    Duo.light = false;
  });

  group('segment times', () {
    test('100, 200 and 400 m times follow the pace within a second; pauses do not count', () {
      final r = _sim(PetExam.sipahi, m, [(400, 400 / 62), (800, 5), (1200, 4), (_end, 5.5)]).tracker;
      expect(r.marksMs.length, 32);
      for (final (i, s) in [62.0, 80.0, 100.0, 400 / 5.5].indexed) {
        expect(r.lapsMs[i] / 1000, closeTo(s, 1), reason: 'lap $i');
      }
      expect(r.lapsMs.length, 4);
      expect(r.segments100Ms.length, 16);
      for (final (i, x) in r.segments100Ms.indexed) {
        expect(x / 1000, closeTo(100 / [400 / 62, 5, 4, 5.5][i ~/ 4], 1), reason: '100 m no. $i');
      }
      expect(r.last100Ms! / 1000, closeTo(100 / 5.5, 1));
      expect(r.last200Ms! / 1000, closeTo(200 / 5.5, 1));
      expect(r.last400Ms, r.lapsMs.last);
      expect(r.windowMs(200, at: 400)! + r.windowMs(200, at: 200)!, r.lapsMs.first);
      expect(r.windowMs(200, at: 1800), isNull);
      expect(r.windowMs(400, at: 200), isNull);
    });

    test('a long run keeps the marks of its start; a pause is left out', () {
      final long = _sim(PetExam.sscgd, m, [(_end, 3.5)]).tracker;
      expect(long.lapsMs.length, 12);
      expect(long.lapsMs.first / 1000, closeTo(400 / 3.5, 1));
      var ms = 0;
      final t = RunTracker(targetMeters: 1600, clock: () => Duration(milliseconds: ms))..start();
      void run(int from, int to) {
        for (var i = from; i <= to; i++) {
          t.addFix(RunFix(lat: 25 + i * 5 / 111195.0802, lon: 87, accuracy: 4));
          ms += 1000;
        }
      }

      run(0, 50);
      t.pause();
      ms += 90000;
      t.resume();
      run(50, 82);
      expect(t.lapsMs.single / 1000, closeTo(80, 2));
      expect(t.lapElapsedMs, lessThan(5000));
    });
  });

  group('target and lap band', () {
    test('the director\'s own laps, and about 20 seconds in hand for the rest', () {
      final hg = _target(PetExam.homeguard, m), sp = _target(PetExam.sipahi, m);
      expect((hg.seconds, hg.coachLapSec, hg.evenLapSec), (360, 80, 90));
      expect((sp.seconds, sp.coachLapSec, sp.evenLapSec.round(), sp.lastSecond), (300, 67, 75, 299));
      for (final e in PetExam.values) {
        for (final g in PetGender.values) {
          final rule = PetEngine.rules(e, g).run;
          if (rule == null) continue;
          for (final t in RunTarget.choices(e, g, rule)) {
            expect(t.evenLapSec, closeTo(t.seconds * 400 / rule.distanceMeters!, 1e-9));
            expect(t.coachLapSec, lessThan(t.evenLapSec));
            if (g == m && rule.distanceMeters! < 1700 && t.seconds >= 340 && t.seconds <= 360) {
              expect(t.coachLapSec, 80); // 1600 m in 6:00 or a little less: his 80, in every exam
              continue;
            }
            if (e == PetExam.sipahi || e == PetExam.homeguard && t.seconds == (g == m ? 360 : 300)) continue;
            final inHand = t.seconds - t.coachLapSec * rule.distanceMeters! / 400;
            expect(inHand, rule.distanceMeters! < 1100 ? inInclusiveRange(12, 62) : closeTo(20, 7), reason: '${e.id} ${g.id} ${t.seconds} ${t.coachLapSec}');
          }
        }
      }
    });

    test('women: 90 for 50 marks, 100 to pass; Home Guard 2:15', () {
      expect([for (final t in RunTarget.choices(PetExam.sipahi, f, _rule(PetExam.sipahi, f))) t.coachLapSec], [90, 93, 97, 100]);
      expect([for (final t in RunTarget.choices(PetExam.sipahi, m, _rule(PetExam.sipahi, m))) t.coachLapSec], [67, 75, 80, 80]);
      expect(_target(PetExam.homeguard, f).coachLapSec, 135);
    });

    test('choices come from the exam\'s bands; pass/fail exams: the limit and two harder times', () {
      List<String> of(PetExam e, PetGender g) => [for (final t in RunTarget.choices(e, g, _rule(e, g))) '${fmtClock(t.seconds)}${t.marks == null ? '' : ' ${t.marks}'}'];
      expect(of(PetExam.sipahi, m), ['5:00 50', '5:20 40', '5:40 30', '6:00 20']);
      expect(of(PetExam.sipahi, f), ['4:00 50', '4:20 40', '4:40 30', '5:00 20']);
      expect(of(PetExam.agniveer, f), ['7:30 60', '8:00 48']);
      expect(of(PetExam.homeguard, m), ['5:30', '5:45', '6:00']);
      expect(of(PetExam.homeguard, f), ['4:30', '4:45', '5:00']);
      expect(of(PetExam.sscgd, m), ['22:00', '23:00', '24:00']);
      expect(_target(PetExam.sipahi, m).marks, 50);
      expect(_target(PetExam.daroga, m).seconds, 390);
      expect(_target(PetExam.sipahi, m, 340).marks, 30);
      expect(_target(PetExam.sipahi, m, 341).seconds, 300); // not a choice any more
    });

    testWidgets('chosen before the run, handed back once, remembered, used by the coach', (t) async {
      bool? on(int sec) => t.widget<Tap>(_key('rw_target_$sec')).selected;
      Future<String> band() async {
        await openSettings(t, feedback: true);
        final x = t.widget<Text>(_key('rw_target_band')).data!;
        await closeSettings(t);
        return x;
      }

      final r = Runner(t);
      await r.open(PetExam.sipahi, m, h: 1800);
      expect([on(300), on(320), on(340), on(360)], [true, false, false, false]);
      expect(await band(), 'लक्ष्य 5:00 · 400 मीटर की लय 67 सेकंड');
      await t.tap(_key('rw_target_340'));
      await t.pump();
      await t.tap(_key('rw_target_340'));
      await t.pump();
      expect(r.chosen, [('sipahi_male', 340)]);
      expect([on(300), on(320), on(340), on(360)], [false, false, true, false]);
      expect(await band(), 'लक्ष्य 5:40 · 400 मीटर की लय 80 सेकंड');
      await r.start();
      await r.run(420, 200 / 41); // 5:30: inside 39.5–42 for 5:40
      expect(r.said.last.$3, endsWith('30 अंक। लय ठीक है।'));
      expect(r.state.cue, RunCue.onPace); // the screen says the same
      expect(t.widget<Text>(_key('rw_left')).data, '${fmtClock(340 - r.sec)}.0');
      // the next time the watch opens
      final again = Runner(t)..targets = const {'sipahi_male': 340, 'homeguard_male': 330};
      await again.open(PetExam.sipahi, m, h: 1800);
      expect(on(340), isTrue);
      await again.open(PetExam.homeguard, m, h: 1800);
      expect(on(330), isTrue);
      expect(find.descendant(of: _key('rw_target_330'), matching: find.text('5:30')), findsOneWidget);
    });
  });

  group('the clause of the 200 m line', () {
    /// An event at [mark] with [last] seconds for these 200 m, after [before] seconds for all earlier ones.
    CheckpointEvent at(RunTarget t, double mark, double last, {double? before}) {
      final ms = ((mark / 200 - 1) * (before ?? last) + last) * 1000;
      return CheckpointEvent(meters: mark, atMs: ms.round(), lastMs: (last * 1000).round(), projectedSec: ms / 1000 + (t.meters - mark) / 200 * last);
    }

    test('inside the band: no correction, also when faster than the time before; slower with time in hand: keep it', () {
      for (final (e, g) in [(PetExam.sipahi, m), (PetExam.homeguard, m), (PetExam.sscgd, m), (PetExam.agniveer, f)]) {
        final rule = _rule(e, g), t = _target(e, g);
        for (var x = t.coachSec(200); x < t.evenSec(200) - .2; x += .1) {
          for (final before in [x, t.evenSec(200) - .1]) {
            final v = RunCoach.verdictOf(rule, 'hi', t, at(t, 800, x, before: before), beforeMs: (before * 1000).round());
            expect((v.kind, v.line), (PaceVerdict.onPlan, 'लय ठीक है।'), reason: '${e.id} $x');
          }
        }
      }
      final t = _target(PetExam.sipahi, m);
      final v = RunCoach.verdictOf(_rule(PetExam.sipahi, m), 'hi', t, at(t, 1200, 39, before: 35), beforeMs: 35000);
      expect((v.kind, v.line), (PaceVerdict.keep, 'यही रफ़्तार बनाए रखें।'));
    });

    test('2 % over the band once is GPS; twice in a row it is a pace that misses the target', () {
      final rule = _rule(PetExam.sipahi, m), t = _target(PetExam.sipahi, m);
      final e = at(t, 800, 37.8); // a steady 5:04
      expect(RunCoach.verdictOf(rule, 'hi', t, e, beforeMs: 37000).kind, PaceVerdict.onPlan);
      expect(RunCoach.verdictOf(rule, 'hi', t, e, beforeMs: 37800).line, 'हर 200 में 2 सेकंड कम, तो 50 अंक।');
    });

    test('slower: the seconds named really reach the target, or the next level when it is out of reach; never more than 6', () {
      var toTarget = 0, fallback = 0, silent = 0;
      for (final e in PetExam.values) {
        for (final g in PetGender.values) {
          final rule = PetEngine.rules(e, g).run;
          if (rule == null) continue;
          for (final t in RunTarget.choices(e, g, rule)) {
            for (var mark = 400.0; t.meters - mark >= 60; mark += 200) {
              for (var x = t.evenSec(200) * 1.021; x < t.evenSec(200) * 1.6; x += .37) {
                final ev = at(t, mark, x);
                final v = RunCoach.verdictOf(rule, 'hi', t, ev, beforeMs: ev.lastMs);
                final sc = projectedScore(rule, ev.projectedSec), left = (t.meters - mark) / 200;
                final needTarget = ((sc.value! - t.lastSecond) / left - 1e-9).ceil();
                final step = v.line == null ? null : RegExp(r'^हर 200 में (\d+) सेकंड कम, तो (?:(\d+) अंक|पास|लक्ष्य पूरा)।$').firstMatch(v.line!);
                if (step == null) {
                  expect((v.kind, v.line), (PaceVerdict.none, null));
                  expect(left < 1 || needTarget > 6, isTrue);
                  silent++;
                  continue;
                }
                expect(v.kind, PaceVerdict.cut);
                final cut = int.parse(step[1]!);
                expect(cut, inInclusiveRange(1, 6));
                final then = PetEngine.scoreEvent(rule, sc.value! - cut * left);
                expect(then.passed, isTrue);
                if (needTarget <= 6) {
                  toTarget++;
                  expect(cut, needTarget);
                  expect(then.value! <= t.lastSecond + 1e-6, isTrue);
                  if (rule.scored) expect(int.parse(step[2]!), t.marks);
                  if (!rule.scored) expect(step[0]!.endsWith('पास।'), t.seconds == rule.passBand.limit);
                } else {
                  fallback++;
                  if (rule.scored) {
                    expect(int.parse(step[2] ?? '${rule.passBand.marks}'), lessThan(t.marks!));
                    expect(then.marks, greaterThanOrEqualTo(int.parse(step[2] ?? '0')));
                  }
                }
              }
            }
          }
        }
      }
      expect([toTarget, fallback, silent].every((n) => n > 50), isTrue, reason: '$toTarget $fallback $silent');
    });

    test('faster: silent unless both 200 m were over 5 % faster, 450 m are left and the target is in hand', () {
      final rule = _rule(PetExam.sipahi, m), t = _target(PetExam.sipahi, m);
      PointVerdict v(double mark, double last, double before, {bool mayWarn = true}) =>
          RunCoach.verdictOf(rule, 'hi', t, at(t, mark, last, before: before), beforeMs: (before * 1000).round(), mayWarn: mayWarn, name: 'मनोज');
      expect((v(400, 31, 31).kind, v(400, 31, 31).line), (PaceVerdict.tooFast, 'मनोज, रफ़्तार लक्ष्य से तेज़ है। 34 सेकंड की लय रखें।'));
      for (final x in [v(400, 31, 36), v(400, 32.5, 31), v(400, 32.4, 32.4), v(1200, 31, 31), v(1400, 28, 28), v(600, 31, 31, mayWarn: false), v(800, 31, 60)]) {
        expect((x.kind, x.line), (PaceVerdict.none, null));
      }
    });

    test('every 200 m line with its clause stays inside 11.5 s in Hindi', () {
      for (final (lang, max) in [('hi', 11500), ('en', 13500)]) {
        var longest = '';
        final cut = <String>{};
        for (final e in PetExam.values) {
          for (final g in PetGender.values) {
            final rule = PetEngine.rules(e, g).run;
            if (rule == null) continue;
            for (final t in RunTarget.choices(e, g, rule)) {
              for (var mark = 200.0; t.meters - mark >= 60; mark += 200) {
                for (var x = t.evenSec(200) * .6; x < t.evenSec(200) * 2.4; x += .25) {
                  for (final before in [x, t.evenSec(200)]) {
                    final ev = at(t, mark, x, before: before);
                    final v = RunCoach.verdictOf(rule, lang, t, ev, beforeMs: (before * 1000).round(), name: 'मनोज');
                    final line = RunCoach.pointText(rule, lang, ev, full: mark == 200, verdict: v);
                    if (speechMs(line, lang) > speechMs(longest, lang)) longest = line;
                    if (mark > 200 && v.line != null && !line.endsWith(v.line!)) cut.add('${e.id} ${mark.round()}');
                  }
                }
              }
            }
          }
        }
        debugPrint('$lang longest with clause ${speechMs(longest, lang) / 1000} s: $longest; clause dropped: $cut');
        expect(speechMs(longest, lang), lessThanOrEqualTo(max));
        // the clause is never lost on the short distances
        expect(cut.where((x) => !x.startsWith('sscgd')), isEmpty);
      }
    });
  });

  group('too fast, in a run', () {
    List<double> warned(List<(double, String)> said) => [for (final (d, x) in said) if (x.contains(_fast)) d];

    test('at most twice, 400 m apart, never in the last lap; a burst or a pace inside the band never', () {
      for (final (e, g) in [(PetExam.sipahi, m), (PetExam.homeguard, m), (PetExam.sscgd, m)]) {
        final t = _target(e, g);
        final all = warned(_sim(e, g, [(_end, 400 / (t.coachLapSec * .88))]).said);
        expect(all.length, 2, reason: '$all');
        expect(all[1] - all[0], greaterThan(380));
        expect(all.last, lessThan(t.meters - 400));
        // inside the band, slowly faster all the time
        final v0 = 400 / t.evenLapSec, v1 = 400 / t.coachLapSec;
        final build = _sim(e, g, [for (var d = 100.0; d < t.meters + 100; d += 100) (d, v0 + (v1 - v0) * d / t.meters)]);
        expect(warned(build.said), isEmpty);
        expect(build.said.where((x) => x.$2.contains('कम, तो') || x.$2.contains(_seesaw)), isEmpty);
        // one fast 200 m, and a fast finish
        expect(warned(_sim(e, g, [(400, v1), (600, v1 * 1.15), (t.meters - 400, v1), (_end, v1 * 1.25)]).said), isEmpty);
      }
    });
  });

  group('rhythm', () {
    test('unsteady = up and down, not a fade, a build-up or one change of pace', () {
      for (final (four, unsteady, steady) in [
        ([17000, 21000, 17000, 21000], true, false),
        ([21000, 17000, 17500, 21000], true, false),
        ([17000, 18500, 20000, 21500], false, false),
        ([21500, 20000, 18500, 17000], false, false),
        ([17000, 17100, 21000, 21100], false, false),
        ([19000, 19500, 18700, 19300], false, true),
        ([18000, 19300, 18100, 19900], false, false), // 10 %
        ([17000, 21000, 17000], false, false), // too early
      ]) {
        expect((RunCoach.isUnsteady(four), RunCoach.isSteady(four)), (unsteady, steady), reason: '$four');
      }
    });

    test('GPS noise: an even run is hardly ever called unsteady, a real seesaw nearly always', () {
      double share(double sd, double Function(double) speed) {
        var n = 0, hit = 0;
        for (var seed = 0; seed < 150; seed++) {
          final x = _noisy(seed, sd, speed);
          for (var end = 4; end <= x.length; end += 2) {
            n++;
            if (RunCoach.isUnsteady(x.sublist(end - 4, end))) hit++;
          }
        }
        return hit / n;
      }

      for (final sd in [2.0, 3.0]) {
        final even = share(sd, (_) => 5.2), fade = share(sd, (d) => 5.8 - 1.2 * d / 1600), seesaw = share(sd, (d) => d ~/ 100 % 2 == 0 ? 5.67 : 4.73);
        debugPrint('GPS ±$sd m: unsteady in $even of the checks of an even run, $fade of a fade, $seesaw of a ±9 % seesaw');
        expect(even, lessThan(.01));
        expect(fade, lessThan(.01));
        expect(seesaw, greaterThan(.7));
      }
    });

    test('the line comes only for a seesaw, takes the slot, not again within 600 m; off with the switch', () {
      for (final (e, g) in [(PetExam.sipahi, m), (PetExam.sscgd, m)]) {
        final v = 400 / _target(e, g).evenLapSec;
        final said = _sim(e, g, _alternate(v * 1.12, v * .9, 5200)).said;
        final lines = [for (final (d, x) in said) if (x.contains(_seesaw)) d];
        expect(lines, hasLength(e == PetExam.sipahi ? 2 : 6), reason: '$lines');
        for (var i = 1; i < lines.length; i++) {
          expect(lines[i] - lines[i - 1], greaterThan(600));
        }
        expect(said.where((x) => x.$2.contains(_praise)), isEmpty);
        // the "pace dropped to n marks" line does not come with every slow 100 m as well
        expect(said.where((x) => x.$1 > 410 && x.$2.contains('रफ़्तार कम हुई') && x.$2.contains('अंक')), isEmpty);
        final off = _sim(e, g, _alternate(v * 1.12, v * .9, 5200), cheer: false).said;
        expect(off.where((x) => x.$2.contains(_seesaw)), isEmpty);
        for (final legs in <Legs>[
          [for (var i = 1; i <= 52; i++) (i * 100, v * (1.15 - .3 * i * 100 / _target(e, g).meters))], // fade
          [for (var i = 1; i <= 52; i++) (i * 100, v * (.95 + .3 * i * 100 / _target(e, g).meters))], // build-up
          [(_end, v)],
        ]) {
          expect(_sim(e, g, legs).said.where((x) => x.$2.contains(_seesaw)), isEmpty);
        }
      }
    });

    test('praise by name for a steady rhythm in the band, at most once per 800 m; not when the coach would correct the pace', () {
      List<(double, String)> praise(PetExam e, double lap, {String? name = 'मनोज', bool cheer = true}) =>
          [for (final x in _sim(e, m, [(_end, 400 / lap)], name: name, cheer: cheer).said) if (x.$2.contains(_praise)) x];
      expect(praise(PetExam.sipahi, 72).single.$2, 'शाबाश मनोज, लय बढ़िया है, यही बनाए रखें।');
      expect(praise(PetExam.homeguard, 80, name: null).single.$2, 'शाबाश, लय बढ़िया है, यही बनाए रखें।');
      final long = praise(PetExam.sscgd, 110);
      expect(long.length, greaterThanOrEqualTo(4));
      for (var i = 1; i < long.length; i++) {
        expect(long[i].$1 - long[i - 1].$1, greaterThan(790));
      }
      for (final lap in [60.0, 76.0, 82.0]) {
        expect(praise(PetExam.sipahi, lap), isEmpty, reason: '$lap');
      }
      expect(praise(PetExam.sipahi, 72, cheer: false), isEmpty);
    });
  });

  test('cues: every quarter its own, no repeats, one per 400 m; they take turns from run to run', () {
    final heard = <String>{};
    for (var variant = 0; variant < 3; variant++) {
      // slower than the band: neither praise nor the nudge with numbers takes a slot
      final said = _sim(PetExam.sipahi, m, [(_end, oneMileMeters / 338)], variant: variant).said;
      final cues = [for (final q in RunCoach.quarterCues) [for (final k in q) hi.t(k)]];
      final mine = [for (final x in said) if (cues.any((q) => q.contains(x.$2))) x];
      expect(mine.length, 4);
      for (final (i, x) in mine.indexed) {
        expect(x.$1, inInclusiveRange(100 + 400 * i, 150 + 400 * i));
        expect(cues[i], contains(x.$2));
      }
      expect(mine.first.$2, 'अपनी लय में दौड़ें, अभी किसी को ओवरटेक नहीं।'); // the rule for the first laps, every time
      heard.addAll([for (final x in mine) x.$2]);
    }
    expect(heard.length, 1 + 3 * 3);
    for (final lang in ['hi', 'en']) {
      for (final k in RunCoach.quarterCues.expand((q) => q)) {
        final words = PStrings(lang).t(k).split(' ').length;
        expect(words, inInclusiveRange(4, 9), reason: k);
      }
    }
  });

  /// What the director reads in voice_lines.md. The file is written by `--update-goldens`, never by hand.
  testWidgets('transcripts of four runs', (t) async {
    final out = StringBuffer();
    for (final (title, e, legs) in <(String, PetExam, Legs)>[
      ('sipahi steady 70', PetExam.sipahi, [(_end, 400 / 70)]),
      ('sipahi 62 then fading to 80', PetExam.sipahi, [(400, 400 / 62), (800, 400 / 74), (_end, 400 / 80)]),
      ('sipahi up and down', PetExam.sipahi, _alternate(100 / 17, 100 / 21, 1700)),
      ('homeguard steady 80', PetExam.homeguard, [(_end, 400 / 80)]),
    ]) {
      final r = Runner(t)..coachName = 'मनोज';
      await r.open(e, m, h: 1800);
      await r.start();
      for (final (to, v) in legs) {
        await r.run(to, v);
      }
      expectGaps(r);
      expect(r.said.last.$3, contains('दौड़ पूरी'));
      final done = r.state.tracker!;
      out.writeln('# $title · ${fmtClock((done.targetTimeMs! / 1000).round())} · ${[for (final x in done.lapsMs) (x / 1000).round()].join(' ')}');
      for (final x in r.said) {
        out.writeln('${fmtClock(x.$1)} · ${math.min(x.$2, done.targetMeters).round()} m · ${x.$3}');
      }
    }
    final file = File('test/coach_transcripts.txt');
    if (autoUpdateGoldenFiles) file.writeAsStringSync('$out');
    expect('$out', file.readAsStringSync());
  });

  testWidgets('live and result: distance, coach line, cue by the band, laps; "धूप" is the usual look', (t) async {
    expect(const RunSettings().sun, isTrue);
    final r = Runner(t);
    r.settings = const RunSettings(sun: false);
    await r.open(PetExam.sipahi, m);
    await r.start();
    RunCue cue() => r.state.cue;
    expect(t.widget<Text>(_key('rw_dist')).data, '1 मील');
    expect(t.widget<Text>(_key('rw_say')).data, 'दौड़ शुरू।');
    await r.run(450, 400 / 72);
    expect(cue(), RunCue.onPace);
    await r.run(850, 400 / 60);
    expect(cue(), RunCue.slower);
    await r.run(1250, 400 / 90);
    expect(cue(), RunCue.faster);
    t.view.physicalSize = const Size(360 * 3, 2400 * 3);
    await r.run(_end, 400 / 72);
    expect(t.widget<Text>(_key('rw_done_title')).data, 'बिहार पुलिस सिपाही · 1 मील');
    final laps = find.descendant(of: _key('rw_laps'), matching: find.byType(Text));
    expect([for (final x in t.widgetList<Text>(laps)) x.data].skip(1).take(4), ['लक्ष्य 5:00 · लय 67 सेकंड', 'लैप 1', '1:12', 'समय पर']);
    expect(find.descendant(of: _key('rw_laps'), matching: find.text('तेज़')), findsOneWidget);
    expect(find.descendant(of: _key('rw_laps'), matching: find.text('सुधार यहाँ')), findsOneWidget);
  });

  for (final light in [false, true]) {
    testWidgets('target choices and result fit 320×640 @1.3, ${light ? 'light' : 'dark'}', (t) async {
      Duo.light = light;
      for (final (e, g) in [(PetExam.sipahi, m), (PetExam.sscgd, m), (PetExam.agniveer, m), (PetExam.homeguard, f)]) {
        for (final lang in ['hi', 'en']) {
          final r = Runner(t);
          await r.open(e, g, lang: lang, w: 320, h: 640, scale: 1.3);
          await expectFits(t, 'ready ${e.id} $lang');
          await r.start(PStrings(lang).t('start_run'));
          await r.run(500, 4);
          await expectFits(t, 'live ${e.id} $lang');
          for (final k in ['rw_exam', 'rw_voice', 'rw_left', 'rw_laps_row', 'rw_say']) {
            expect(_key(k), findsOneWidget);
          }
          await r.run(_end, 4);
          await expectFits(t, 'done ${e.id} $lang');
        }
      }
    });
  }

  // ---- निदेशक के लिए चित्र (केवल --update-goldens पर बनते हैं) ----
  testWidgets('चित्र 14', (t) async {
    Future<Runner> open({double w = 360, double h = 800, double scale = 1}) async {
      final r = Runner(t)..coachName = 'मनोज';
      await r.open(PetExam.sipahi, m, w: w, h: h, scale: scale);
      return r;
    }

    await open();
    await golden(find.byType(MaterialApp), 'physical_14c_target_choose');
    for (final light in [false, true]) {
      Duo.light = light;
      final x = light ? 'x_light_' : '';
      var r = await open();
      await r.start();
      await r.run(910, 400 / 72.5);
      await golden(find.byType(MaterialApp), '${x}physical_14a_live_v2');
      r = await open(w: 320, h: 640, scale: 1.3);
      await r.start();
      await r.run(910, 400 / 72.5);
      await golden(find.byType(MaterialApp), '${x}physical_14b_live_v2_320');
    }
    Duo.light = false;
    final r = await open();
    await r.start();
    for (final (to, v) in [(400.0, 400 / 67), (800.0, 400 / 72), (1200.0, 400 / 74), (_end, 400 / 79)]) {
      await r.run(to, v);
    }
    await t.drag(pageList, const Offset(0, -330));
    await t.pumpAndSettle();
    await golden(find.byType(MaterialApp), 'physical_14d_done_laps');
  });
}
