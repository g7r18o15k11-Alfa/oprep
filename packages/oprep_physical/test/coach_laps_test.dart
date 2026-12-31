// कोच की चक्कर वाली पंक्तियाँ: 400 मीटर की लाइन पर एक ही छोटा वाक्य, कतार नहीं, और रिकॉर्ड न हो तो दो आवाज़ें नहीं।
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/coach_clips.dart';
import 'package:oprep_physical/src/run_coach.dart';

import 'track_laps_test.dart' show track;

const _m = PetGender.male, _deg = 111195.0802;

/// A run on a track with the coach: (second, metres really run, line).
({List<(int, double, String)> said, RunTracker t}) _run(PetExam e, double Function(double d) speed,
    {String lang = 'hi', int? target, double over = .02, (double, double) Function(double d)? at, int? Function(String)? lineMs, bool countedDown = false, bool cheer = true}) {
  final rule = PetEngine.rules(e, _m).run!;
  var s = 0, d = 0.0;
  final said = <(int, double, String)>[];
  late final RunCoach coach;
  final t = RunTracker(
      targetMeters: rule.distanceMeters!,
      trackLapM: 400,
      checkpointMeters: RunCoach.everyMeters,
      clock: () => Duration(seconds: s),
      grade: (x) {
        final sc = projectedScore(rule, x);
        return !sc.passed ? -1 : (rule.scored ? sc.marks : 1);
      },
      onEvent: (x) => coach.onEvent(x));
  coach = RunCoach(rule: rule, tracker: t, lang: lang, target: RunTarget.pick(e, _m, rule, target), lineMs: lineMs, encourage: cheer, speak: (x) => said.add((s, d, x)));
  void fix() {
    final (x, y) = (at ?? track)(d);
    t.addFix(RunFix(lat: 25.6 + y * (1 + over) / _deg, lon: 87.9 + x * (1 + over) / (_deg * math.cos(25.6 * math.pi / 180)), accuracy: 4));
  }

  t.start();
  fix();
  coach.start(countedDown: countedDown);
  while (t.state == RunState.running && s < 3000) {
    s++;
    d += speed(d);
    fix();
    coach.tick();
  }
  return (said: said, t: t);
}

int _ms(String x) => speechMs(x, 'hi');

void main() {
  test('a mile on the track: the lap and the 400 m line are one short sentence, 200 m lines between them', () {
    final r = _run(PetExam.sipahi, (_) => 400 / 75);
    final at = [for (final x in r.said) if (x.$3.startsWith('चक्कर')) x];
    expect([for (final x in at) x.$3], [
      for (var n = 1; n <= 3; n++) matches(RegExp('^चक्कर $n पूरा, 1 मिनट 1[456] सेकंड। पूरी दौड़ 5 मिनट \\d सेकंड, 40 अंक।')), //
    ]);
    // the fourth line is nine metres before the finish: only the result
    expect(r.said.last.$3, startsWith('दौड़ पूरी। समय 5 मिनट'));
    for (final (i, x) in at.indexed) {
      expect(x.$2 - 400 * (i + 1), inInclusiveRange(0, 25), reason: 'said right after the line');
      expect(_ms(x.$3), lessThanOrEqualTo(RunCoach.maxLapMs('hi')));
    }
    expect([for (final x in r.said) if (x.$3.contains(RegExp(r'^\d+ मीटर'))) x.$3.split(' ').first], ['200', '600', '1000', '1400']);
    for (var i = 1; i < r.said.length - 1; i++) {
      expect((r.said[i].$1 - r.said[i - 1].$1) * 1000, greaterThanOrEqualTo(_ms(r.said[i - 1].$3)), reason: '${r.said[i]}');
    }
    final en = _run(PetExam.sipahi, (_) => 400 / 75, lang: 'en').said.map((x) => x.$3);
    expect(en, contains(matches(RegExp(r'^Lap 2 done, 1 minute 1[456] seconds\. Whole run 5 minutes'))));
  });

  test('the words of the lap line: clause only when something is to change; whole minutes without "0 seconds"', () {
    final rule = PetEngine.rules(PetExam.sipahi, _m).run!;
    LapEvent lap(int sec) => LapEvent(index: 2, lapMs: sec * 1000, atMs: 0, corrected: true);
    CheckpointEvent p(double sec) => CheckpointEvent(meters: 800, atMs: 0, lastMs: 37000, projectedSec: sec);
    String text(int sec, [double? all, PointVerdict? v]) => RunCoach.lapText(rule, 'hi', lap(sec), all == null ? null : p(all), verdict: v);
    expect(text(75), 'चक्कर 2 पूरा, 1 मिनट 15 सेकंड।');
    expect(text(60), 'चक्कर 2 पूरा, 1 मिनट।');
    expect(text(120), 'चक्कर 2 पूरा, 2 मिनट।');
    expect(text(58), 'चक्कर 2 पूरा, 58 सेकंड।');
    const ok = (kind: PaceVerdict.onPlan, line: 'लय ठीक है।'), cut = (kind: PaceVerdict.cut, line: 'हर 200 में 2 सेकंड कम, तो 50 अंक।');
    expect(text(75, 290, ok), 'चक्कर 2 पूरा, 1 मिनट 15 सेकंड। पूरी दौड़ 4 मिनट 50 सेकंड, 50 अंक।');
    expect(text(75, 302, cut), 'चक्कर 2 पूरा, 1 मिनट 15 सेकंड। पूरी दौड़ 5 मिनट 2 सेकंड, 40 अंक। हर 200 में 2 सेकंड कम, तो 50 अंक।');
    expect(text(100, 400), 'चक्कर 2 पूरा, 1 मिनट 40 सेकंड। पूरी दौड़ 6 मिनट 40 सेकंड, समय-सीमा से 40 सेकंड देर।');
    expect(text(900, 3600), 'चक्कर 2 पूरा, 15 मिनट। इस रफ़्तार पर समय-सीमा पार हो जाएगी।');
  });

  test('a pace drop at the line is in the lap line, not a second one', () {
    final r = _run(PetExam.sipahi, (d) => d < 600 ? 400 / 72 : 400 / 86);
    for (final x in r.said.where((x) => x.$3.startsWith('चक्कर'))) {
      expect(r.said.where((y) => y.$3.startsWith('रफ़्तार कम हुई') && y.$1 > x.$1 && y.$1 - x.$1 < 12), isEmpty);
    }
  });

  test('a lap cuts off a long cheer, an alert the numbers; otherwise they wait for the last word, not eight seconds', () {
    final rule = PetEngine.rules(PetExam.sipahi, _m).run!;
    var ms = 0;
    final said = <(int, String)>[];
    ({RunTracker t, RunCoach c}) fresh() {
      ms = 0;
      said.clear();
      final t = RunTracker(targetMeters: rule.distanceMeters!, clock: () => Duration(milliseconds: ms))..start();
      final c = RunCoach(rule: rule, tracker: t, lang: 'hi', encourage: false, speak: (x) => said.add((ms, x)), lineMs: (x) => x.length > 60 ? 9000 : 3000);
      return (t: t, c: c);
    }

    void until(RunCoach c, int to) {
      while (ms < to) {
        ms += 500;
        c.tick();
      }
    }

    // a short line (3 s) blocks a lap for three seconds
    var x = fresh();
    x.c.start();
    until(x.c, 1000);
    x.c.onEvent(LapEvent(index: 1, lapMs: 75000, atMs: ms, corrected: true));
    until(x.c, 6000);
    expect(said.map((x) => x.$1), [0, 3000]);
    // a 200 m line of nine seconds: the vehicle line comes at once, a lap waits for its end
    for (final (event, at) in [(const VehicleEvent() as RunEvent, 10500), (LapEvent(index: 1, lapMs: 75000, atMs: 10000, corrected: false), 18000)]) {
      x = fresh();
      until(x.c, 9000);
      x.c.onEvent(CheckpointEvent(meters: 200, atMs: ms, lastMs: 41000, projectedSec: 328));
      until(x.c, 10000);
      expect(said.single.$1, 9500);
      if (event is VehicleEvent) x.t.vehicle = true;
      x.c.onEvent(event);
      until(x.c, 18000);
      // the lap is then over eight seconds old: not said at all
      expect(said.length, event is VehicleEvent ? 2 : 1);
      if (event is VehicleEvent) expect(said.last.$1, at);
    }
  });

  test('not a 400 m track: once, then the ordinary lines', () {
    final r = _run(PetExam.sipahi, (_) => 400 / 75, at: (d) => (d, 0));
    final line = const PStrings('hi').t('v_not_track');
    expect(r.said.where((x) => x.$3 == line), hasLength(1));
    expect(r.said.where((x) => x.$3.startsWith('चक्कर')), isEmpty);
    expect(r.said.where((x) => x.$3.contains(RegExp(r'^\d+ मीटर'))).length, greaterThan(5));
  });

  test('countdown: its own line; after it no second start signal', () {
    expect(RunCoach.countdown('hi'), 'तीन, दो, एक, दौड़ो!');
    expect(_run(PetExam.sipahi, (_) => 5, countedDown: true).said.first.$3, isNot(contains('दौड़ शुरू')));
    expect(_run(PetExam.sipahi, (_) => 5).said.first.$3, 'दौड़ शुरू।');
  });

  test('one voice: while the lap clips are not recorded, the 400 m line is said instead; with them, the lap', () {
    final all = CoachClips.fromManifest(File('../oprep_coach_voice/assets/coach/hi/manifest.json').readAsStringSync(), (_) async => ByteData(0));
    final without = CoachClips({for (final MapEntry(:key, :value) in all.clips.entries) if (!key.startsWith('lap_')) key: value}, rate: all.rate, missing: 0, read: all.read);
    final with_ = CoachClips({...without.clips, for (var n = 1; n <= 12; n++) 'lap_$n': (text: 'चक्कर $n पूरा', ms: 900, pre: 30, post: 40)}, rate: all.rate, missing: 0, read: all.read);
    for (final (clips, laps) in [(without, 0), (with_, 3)]) {
      int? ms(String x) => switch (clips.lineOf(x)) { final l? => clips.lineMs(l), null => null };
      final r = _run(PetExam.sipahi, (_) => 400 / 75, lineMs: ms);
      expect([for (final x in r.said) if (clips.lineOf(x.$3) == null) x.$3], isEmpty, reason: 'nothing for the phone');
      expect(r.said.where((x) => x.$3.startsWith('चक्कर')).length, laps);
      expect(r.said.where((x) => x.$3.startsWith('800 मीटर')).length, laps == 0 ? 1 : 0);
      // English, or no clips at all: every line is the phone's, the laps too
      final phone = _run(PetExam.sipahi, (_) => 400 / 75, lineMs: (_) => null);
      expect(phone.said.where((x) => x.$3.startsWith('चक्कर')).length, 3);
    }
  });
}
