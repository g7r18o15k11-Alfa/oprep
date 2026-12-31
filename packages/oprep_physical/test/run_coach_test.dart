// दौड़ का बोलने वाला कोच: हर 200 मीटर की पंक्ति, हौसला, सुरक्षा, नाम, और दो आवाज़ें कभी एक-दूसरे पर नहीं।
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/theme.dart' show PSwitch;
import 'package:oprep_physical/src/run_coach.dart';
import 'package:oprep_style/oprep_style.dart' show Duo;

import 'run_bands_test.dart' show Runner, expectFits, expectGaps, f, hi, m;
import 'support.dart';

typedef Legs = List<(double, double)>;
const _end = 1e6;

Finder _key(String k) => find.byKey(ValueKey(k));

bool isPoint(String x) => RegExp(r'^\d+ (मीटर।|metres\.)').hasMatch(x);

/// Every encouragement line, without the numbers and the name.
List<String> cheerLines(String lang) {
  final s = PStrings(lang);
  return [
    for (final q in RunCoach.quarterCues)
      for (final k in q) s.t(k),
    s.t('v_c_unsteady'),
  ];
}

bool _isCheer(String x) =>
    cheerLines('hi').any(x.contains) || x.contains('लय बढ़िया है') || x.contains(' तेज़, ') || x.contains('पिछली सबसे अच्छी दौड़') || x.contains('आख़िरी 200 मीटर');

RunSession _best(double sec, {PetExam exam = PetExam.sipahi, PetGender gender = m, double target = oneMileMeters, bool reached = true}) => RunSession(
    startedAt: DateTime(2026, 11, 1),
    exam: exam,
    gender: gender,
    targetMeters: target,
    distanceMeters: reached ? target : 900,
    elapsedMs: (sec * 1000).round(),
    reachedTarget: reached,
    targetTimeMs: reached ? (sec * 1000).round() : null);

void main() {
  setUpAll(loadFonts);

  Future<Runner> run(WidgetTester t, PetExam e, PetGender g, Legs legs,
      {String lang = 'hi', String? name, List<RunSession> history = const [], bool voice = true, bool cheer = true}) async {
    final r = Runner(t)
      ..coachName = name
      ..history = history;
    await r.open(e, g, lang: lang, h: 1800);
    if (!voice) await t.tap(_key('rw_voice_switch'));
    if (!cheer) await t.tap(_key('rw_cheer_switch'));
    await t.pump();
    await r.start(PStrings(lang).t('start_run'));
    for (final (to, v) in legs) {
      await r.run(to, v);
    }
    expect(t.takeException(), isNull);
    return r;
  }

  String at(Runner r, int d) => r.said.singleWhere((x) => x.$3.startsWith(RegExp('$d (मीटर|metres)'))).$3;

  testWidgets('the exact 200 m lines: first and later, Hindi and English', (t) async {
    for (final (e, g, sec, lang, first, later) in <(PetExam, PetGender, double, String, String, String)>[
      (
        PetExam.sipahi, m, 327.7, 'hi', //
        '200 मीटर। पिछले 200 मीटर 41 सेकंड में। इसी रफ़्तार से पूरी दौड़ 5 मिनट 28 सेकंड, 30 अंक।',
        '800 मीटर। 200 मीटर 41 सेकंड। पूरी दौड़ 5 मिनट 28 सेकंड, 30 अंक। हर 200 में 2 सेकंड कम, तो 40 अंक।',
      ),
      (
        PetExam.sipahi, m, 327.7, 'en', //
        '200 metres. Last 200 metres in 41 seconds. At this pace, whole run 5 minutes 28 seconds, 30 marks.',
        '800 metres. 200 metres in 41 seconds. Whole run 5 minutes 28 seconds, 30 marks. Cut 2 seconds per 200 for 40 marks.',
      ),
      (
        PetExam.sipahi, m, 290.5, 'hi', // top band
        '200 मीटर। पिछले 200 मीटर 36 सेकंड में। इसी रफ़्तार से पूरी दौड़ 4 मिनट 51 सेकंड, 50 अंक।',
        '800 मीटर। 200 मीटर 36 सेकंड। पूरी दौड़ 4 मिनट 51 सेकंड, 50 अंक। लय ठीक है।',
      ),
      (
        PetExam.daroga, m, 369.5, 'hi', // pass
        '200 मीटर। पिछले 200 मीटर 46 सेकंड में। इसी रफ़्तार से पूरी दौड़ 6 मिनट 10 सेकंड, पास।',
        '800 मीटर। 200 मीटर 46 सेकंड। पूरी दौड़ 6 मिनट 10 सेकंड, पास। लय ठीक है।',
      ),
      (
        PetExam.daroga, m, 399.5, 'hi', // late
        '200 मीटर। पिछले 200 मीटर 50 सेकंड में। इसी रफ़्तार से पूरी दौड़ 6 मिनट 40 सेकंड, समय-सीमा से 10 सेकंड देर।',
        '800 मीटर। 200 मीटर 50 सेकंड। पूरी दौड़ 6 मिनट 40 सेकंड, समय-सीमा से 10 सेकंड देर। हर 200 में 3 सेकंड कम, तो पास।',
      ),
      (
        PetExam.daroga, m, 399.5, 'en', //
        '200 metres. Last 200 metres in 50 seconds. At this pace, whole run 6 minutes 40 seconds, 10 seconds over the limit.',
        '800 metres. 200 metres in 50 seconds. Whole run 6 minutes 40 seconds, 10 seconds over the limit. Cut 3 seconds per 200 to pass.',
      ),
      (
        PetExam.homeguard, f, 309.5, 'hi', // 800 m
        '200 मीटर। पिछले 200 मीटर 77 सेकंड में। इसी रफ़्तार से पूरी दौड़ 5 मिनट 10 सेकंड, समय-सीमा से 10 सेकंड देर।',
        '400 मीटर। 200 मीटर 77 सेकंड। पूरी दौड़ 5 मिनट 10 सेकंड, समय-सीमा से 10 सेकंड देर। हर 200 में 5 सेकंड कम, तो पास।',
      ),
      (
        PetExam.sscgd, m, 1459.5, 'hi', // 5 km
        '200 मीटर। पिछले 200 मीटर 58 सेकंड में। इसी रफ़्तार से पूरी दौड़ 24 मिनट 20 सेकंड, समय-सीमा से 20 सेकंड देर।',
        '3000 मीटर। 200 मीटर 58 सेकंड। पूरी दौड़ 24 मिनट 20 सेकंड, समय-सीमा से 20 सेकंड देर। हर 200 में 2 सेकंड कम, तो पास।',
      ),
    ]) {
      final dist = PetEngine.rules(e, g).run!.distanceMeters!;
      final r = await run(t, e, g, [(_end, dist / sec)], lang: lang);
      expect(at(r, 200), first);
      expect(at(r, int.parse(later.split(' ').first)), later);
      expectGaps(r, lang);
      expect(r.said.where((x) => isPoint(x.$3) && dist - x.$2 < 60), isEmpty);
    }
  });

  test('step to the next level: only when reachable, enough, and with the numbers of PetEngine', () {
    var steps = 0;
    for (final e in PetExam.values) {
      for (final g in PetGender.values) {
        final rule = PetEngine.rules(e, g).run;
        if (rule == null) continue;
        final dist = rule.distanceMeters!;
        for (var mark = 200.0; dist - mark >= 60; mark += 200) {
          for (var tenths = rule.bands.first.limit.round() * 10 - 300; tenths < rule.passBand.limit * 10 + 900; tenths += 17) {
            final sec = tenths / 10;
            final v = dist / sec;
            final text = RunCoach.pointText(rule, 'hi',
                CheckpointEvent(meters: mark, atMs: (mark / v * 1000).round(), lastMs: (200000 / v).round(), projectedSec: sec),
                full: false);
            final sc = PetEngine.scoreEvent(rule, sec.ceil());
            expect(text, contains(!sc.passed ? 'समय-सीमा से' : (rule.scored ? ', ${sc.marks} अंक।' : ', पास।')));
            final step = RegExp(r'हर 200 में (\d+) सेकंड कम, तो (?:(\d+) अंक|पास)।$').firstMatch(text);
            expect(text.endsWith('यही रफ़्तार बनाए रखें।'), sc.bandIndex == 0);
            if (sc.bandIndex == 0) {
              expect(step, isNull);
              continue;
            }
            final stretches = (dist - mark) / 200, need = (sc.tip!.delta / stretches - 1e-9).ceil();
            expect(step != null, stretches >= 1 && need <= 6, reason: text);
            if (step == null) continue;
            steps++;
            final x = int.parse(step[1]!);
            expect(x, need);
            // doing it really gets there
            final then = PetEngine.scoreEvent(rule, sec.ceil() - x * stretches);
            expect(then.passed, isTrue);
            expect(step[2] == null, !sc.passed);
            if (step[2] != null) expect(then.marks, greaterThanOrEqualTo(int.parse(step[2]!)));
            if (step[2] != null) expect(int.parse(step[2]!), rule.bands[sc.bandIndex! - 1].marks);
          }
        }
      }
    }
    expect(steps, greaterThan(100));
  });

  test('speech estimate: numbers as they are read; the longest lines', () {
    expect([for (final n in [0, 5, 28, 100, 200, 1000, 1200]) spokenNumberWords(n, en: false)], [1, 1, 1, 2, 2, 2, 4]);
    expect([for (final n in [5, 20, 28, 100, 1200]) spokenNumberWords(n, en: true)], [1, 1, 2, 2, 4]);
    expect(speechMs('आप कर सकते हैं।', 'hi'), 400 + 4 * 1000 ~/ 3 + 250);
    for (final (lang, full, max) in [('hi', true, 15.0), ('hi', false, 13.5), ('en', true, 18.0), ('en', false, 15.0)]) {
      var longest = '';
      for (final e in PetExam.values) {
        for (final g in PetGender.values) {
          final rule = PetEngine.rules(e, g).run;
          if (rule == null) continue;
          for (var mark = 200.0; rule.distanceMeters! - mark >= 60 && (!full || mark == 200); mark += 200) {
            for (var sec = 240.0; sec < 2400; sec += 1) {
              final x = RunCoach.pointText(
                  rule, lang, CheckpointEvent(meters: mark, atMs: 0, lastMs: (sec * 200000 / rule.distanceMeters!).round(), projectedSec: sec),
                  full: full);
              if (speechMs(x, lang) > speechMs(longest, lang)) longest = x;
            }
          }
        }
      }
      debugPrint('$lang full=$full ${speechMs(longest, lang) / 1000} s: $longest');
      expect(speechMs(longest, lang), lessThan(max * 1000));
    }
  });

  testWidgets('no line starts before the previous one is over: steady, faster, slower, stop-and-go', (t) async {
    final rnd = math.Random(11);
    final legs = <String, Legs>{
      'steady': [(_end, 4.8)],
      'fast': [(_end, 6.4)],
      'faster': [for (var i = 1; i <= 30; i++) (i * 180, 3.2 + i * .1)],
      'slower': [for (var i = 1; i <= 40; i++) (i * 130, 6 - i * .1)],
      'stop and go': [for (var i = 1; i <= 60; i++) (i * 90, i.isEven ? .6 : 5.5)],
      'random': [for (var i = 1; i <= 90; i++) (i * 60, 1 + rnd.nextDouble() * 5)],
    };
    for (final (e, g) in [(PetExam.sipahi, m), (PetExam.homeguard, f), (PetExam.sscgd, m)]) {
      for (final lang in ['hi', 'en']) {
        for (final MapEntry(:key, :value) in legs.entries) {
          final r = await run(t, e, g, value, lang: lang, name: 'मनोज', history: [_best(700)]);
          expectGaps(r, lang);
          expect(r.said.length, greaterThan(3), reason: key);
          // a 200 m line starts within seconds of its mark
          for (final x in r.said.where((x) => isPoint(x.$3))) {
            final mark = int.parse(x.$3.split(' ').first);
            expect(x.$2 - mark, inInclusiveRange(-.01, 5 * 6.5), reason: '$key $x');
          }
          final dist = PetEngine.rules(e, g).run!.distanceMeters!;
          expect(r.said.where((x) => dist - x.$2 < 53 && !x.$3.contains(RegExp('दौड़ पूरी|un complete'))), isEmpty, reason: key);
        }
      }
    }
  });

  test('a 200 m line that cannot start in time is skipped, not spoken late', () {
    var ms = 0;
    final said = <(int, String)>[];
    final rule = PetEngine.rules(PetExam.sipahi, m).run!;
    late RunCoach coach;
    final tr = RunTracker(targetMeters: rule.distanceMeters!, clock: () => Duration(milliseconds: ms))..start();
    void second(double metres) {
      ms += 1000;
      tr.addFix(RunFix(lat: 25.6 + metres / 111195.0802, lon: 87.9, accuracy: 4));
      coach.tick();
    }

    coach = RunCoach(rule: rule, tracker: tr, lang: 'hi', speak: (x) => said.add((ms, x)), encourage: false);
    CheckpointEvent mark(double meters) => CheckpointEvent(meters: meters, atMs: ms, lastMs: 41000, projectedSec: 328);
    tr.addFix(const RunFix(lat: 25.6, lon: 87.9, accuracy: 4));
    coach.start(); // the voice is taken until 8.0 s
    var d = 0.0;
    for (var i = 0; i < 3; i++) {
      second(d += 5);
    }
    coach.onEvent(mark(200)); // 5 s before the voice is free: too old by then
    for (var i = 0; i < 12; i++) {
      second(d += 5);
    }
    expect(said.length, 1);
    coach.onEvent(mark(400));
    second(d += 5);
    expect(said.last.$2, startsWith('400 मीटर।'));
    final free = said.last.$1 + RunCoach.gapMs(said.last.$2, 'hi');
    while (free - ms > 2500) {
      second(d += 5);
    }
    coach.onEvent(mark(600)); // under 4 s to wait: spoken as soon as the voice is free
    for (var i = 0; i < 4; i++) {
      second(d += 5);
    }
    expect(said.last.$2, startsWith('600 मीटर।'));
    expect(said.last.$1, greaterThanOrEqualTo(free));
  });

  testWidgets('encouragement: one per 400 m between two 200 m lines, never twice, by the phase of the run', (t) async {
    for (final (e, g, sec, n) in [
      (PetExam.sipahi, m, 345.0, 4),
      (PetExam.sipahi, f, 270.0, 2),
      (PetExam.homeguard, f, 280.0, 2),
      (PetExam.agniveer, m, 350.0, 4),
      (PetExam.sscgd, m, 1400.0, 12),
      (PetExam.sscgd, m, 1500.0, 12),
    ]) {
      final dist = PetEngine.rules(e, g).run!.distanceMeters!;
      final r = await run(t, e, g, [(_end, dist / sec)], name: 'मनोज');
      final cheers = [for (final x in r.said) if (_isCheer(x.$3)) x];
      final last = cheers.removeLast();
      expect(last.$3, 'मनोज, आख़िरी 200 मीटर, अब पूरा ज़ोर।');
      expect(dist - last.$2, inInclusiveRange(100, 200));
      expect(cheers.length, n, reason: '$cheers');
      final cues = [for (final x in cheers) if (!x.$3.contains('लय बढ़िया है')) x.$3.replaceFirst('मनोज, ', '')];
      expect(cues.toSet().length, cues.length);
      for (final (i, x) in cheers.indexed) {
        final slot = 100 + 400 * i;
        expect(x.$2 - slot, inInclusiveRange(-.01, 50));
        if (x.$3.contains('बस ')) continue; // the nudge with numbers
        if (x.$3.contains('लय बढ़िया है')) {
          expect(x.$3, startsWith('शाबाश मनोज, '));
          continue;
        }
        final own = [for (final k in RunCoach.quarterCues[slot * 4 ~/ dist]) hi.t(k)];
        expect(own.any(x.$3.endsWith), isTrue, reason: '$slot of $dist: $x');
        expect(x.$3.startsWith('मनोज, '), i.isOdd);
      }
      // praise only for a runner who keeps the band
      if (sec == 1400) expect(cheers.where((x) => x.$3.contains('लय बढ़िया है')).length, greaterThan(2));
      if (sec == 1500) expect(cheers.where((x) => x.$3.contains('शाबाश') || x.$3.contains('अच्छा कर रहे')), isEmpty);
    }
  });

  testWidgets('the nudge with numbers: only when the next level is close, with the engine\'s numbers', (t) async {
    final r = await run(t, PetExam.sipahi, m, [(_end, oneMileMeters / 327.7)]);
    final x = r.said.singleWhere((x) => x.$3.startsWith('बस ')).$3;
    final tip = PetEngine.scoreEvent(PetEngine.rules(PetExam.sipahi, m).run!, 328).tip!;
    expect(x, 'बस ${tip.delta} सेकंड तेज़, ${tip.gainMarks} अंक और।');
    for (final (e, sec) in [(PetExam.sipahi, 338.0), (PetExam.sipahi, 290.0), (PetExam.daroga, 395.0)]) {
      expect((await run(t, e, m, [(_end, oneMileMeters / sec)])).said.where((x) => x.$3.startsWith('बस ')), isEmpty);
    }
  });

  testWidgets('switches: encouragement off, voice off', (t) async {
    final off = await run(t, PetExam.sipahi, m, [(_end, 4.9)], cheer: false, name: 'मनोज', history: [_best(400)]);
    expect(off.said.where((x) => _isCheer(x.$3)), isEmpty);
    expect(off.said.where((x) => isPoint(x.$3)).length, 7);
    final silent = await run(t, PetExam.sipahi, m, [(700, 4.9), (800, 1), (_end, 4.9)], voice: false, name: 'मनोज');
    expect(silent.said, isEmpty);
    // off also stops the coach's switch
    final r = Runner(t);
    await r.open(PetExam.sipahi, m, h: 1800);
    await t.tap(_key('rw_voice_switch'));
    await t.pump();
    expect(t.widget<PSwitch>(_key('rw_cheer_switch')).onChanged, isNull);
    expect(t.widget<PSwitch>(_key('rw_cheer_switch')).value, isFalse);
  });

  testWidgets('a crawling runner hears the safety line once and no push until the pace is back', (t) async {
    const safety = 'सीने में दर्द या चक्कर हो तो रुक जाएँ।';
    final r = await run(t, PetExam.sscgd, m, [(1000, 3.6), (1250, 1.2), (2200, 3.8), (2400, 1.1), (_end, 3.8)]);
    final safe = [for (final x in r.said) if (x.$3 == safety) x];
    expect(safe.single.$2, inInclusiveRange(1000, 1060));
    for (final (from, to) in [(safe.single.$2, 1250.0), (2235.0, 2400.0)]) {
      expect(r.said.where((x) => x.$2 > from && x.$2 < to && (_isCheer(x.$3) || x.$3.contains('कम, तो'))), isEmpty);
    }
    expect(r.said.where((x) => x.$2 > 2500 && _isCheer(x.$3)), isNotEmpty);
    // spoken with the encouragement off too
    final off = await run(t, PetExam.sscgd, m, [(1000, 3.6), (1100, 1.2)], cheer: false);
    expect(off.said.where((x) => x.$3 == safety), hasLength(1));
    // the pace drops below a pass
    final drop = await run(t, PetExam.daroga, m, [(700, 4.5), (1100, 3.4), (_end, 6)]);
    expect(drop.said.where((x) => x.$3 == safety), hasLength(1));
    expect(drop.said.where((x) => x.$3.startsWith('रफ़्तार कम हुई')), isNotEmpty);
    // paused is not crawling
    final p = await run(t, PetExam.sipahi, m, [(500, 4.9)]);
    p.state.tracker!.pause();
    p.sec += 120;
    await t.pump(const Duration(seconds: 1));
    p.state.tracker!.resume();
    await p.run(_end, 4.9);
    expect(p.said.where((x) => x.$3 == safety), isEmpty);
    expectGaps(p);
  });

  testWidgets('own record: only with a saved finished run of the same exam, gender and distance, and only when ahead', (t) async {
    Future<List<String>> record(List<RunSession> h, {double sec = 327.7}) async =>
        [for (final x in (await run(t, PetExam.sipahi, m, [(_end, oneMileMeters / sec)], history: h)).said) if (x.$3.contains('पिछली')) x.$3];
    expect(await record([_best(340), _best(350)]), ['पिछली सबसे अच्छी दौड़ से 12 सेकंड आगे चल रहे हैं।']);
    expect(await record([]), isEmpty);
    expect(await record([_best(320), _best(350)]), isEmpty); // behind the best one
    expect(await record([_best(340, exam: PetExam.daroga), _best(340, gender: f), _best(340, target: 1000), _best(340, reached: false)]), isEmpty);
  });

  test('name: first word, letters only', () {
    for (final (raw, name) in [
      ('मनोज कुमार', 'मनोज'), ('  Manoj  Kumar ', 'Manoj'), ('प्रियंका', 'प्रियंका'), ('कृष्ण', 'कृष्ण'), ('José', 'José'), //
      ('', null), (null, null), ('   ', null), ('राजू123', null), ('9876543210', null), ('मनोज😀', null), ('😀', null), ('Md. Arif', null), ('a_b', null),
    ]) {
      expect(coachNameOf(raw), name, reason: '$raw');
    }
  });

  testWidgets('name: in the start, some encouragement, the final push and the finish; never in a 200 m line', (t) async {
    final r = await run(t, PetExam.sipahi, m, [(_end, 4.8)], name: 'मनोज कुमार');
    expect(r.said.first.$3, 'मनोज, दौड़ शुरू।');
    expect(r.said.map((x) => x.$3), contains('मनोज, नाक से साँस लें, मुँह से छोड़ें।'));
    expect(r.said.last.$3, startsWith('शाबाश मनोज। दौड़ पूरी। समय 5 मिनट'));
    expect(r.said.where((x) => isPoint(x.$3) && x.$3.contains('मनोज')), isEmpty);
    expect(r.said.where((x) => x.$3.contains('कुमार')), isEmpty);
    final no = await run(t, PetExam.sipahi, m, [(_end, 4.8)], name: 'मनोज1');
    expect(no.said.first.$3, 'दौड़ शुरू।');
    expect(no.said.map((x) => x.$3), contains('नाक से साँस लें, मुँह से छोड़ें।'));
    expect(no.said.last.$3, startsWith('दौड़ पूरी। समय 5 मिनट'));
    final en = await run(t, PetExam.sipahi, m, [(_end, 4.8)], name: 'Manoj', lang: 'en');
    expect(en.said.first.$3, 'Manoj, run started.');
    expect(en.said.map((x) => x.$3), containsAll(['Manoj, breathe in by the nose, out by the mouth.', 'Manoj, last 200 metres, give it everything.']));
    expect(en.said.last.$3, startsWith('Well done Manoj. Run complete. Time 5 minutes'));
  });

  testWidgets('name field: filled in, at most 20 letters, handed back once, used in the run', (t) async {
    final r = Runner(t)..coachName = 'मनोज';
    await r.open(PetExam.sipahi, m, h: 1800);
    final field = _key('rw_coach_name');
    expect(t.widget<TextField>(field).controller!.text, 'मनोज');
    await t.enterText(field, 'abcdefghijklmnopqrstuvwxyz');
    expect(t.widget<TextField>(field).controller!.text.length, 20);
    await t.enterText(field, 'रानी');
    expect(r.names, isEmpty); // not on every letter
    await r.start();
    expect(r.names, ['रानी']);
    expect(r.said.single.$3, 'रानी, दौड़ शुरू।');
  });

  testWidgets('home: the name reaches the watch; an edit is handed back on leaving and kept', (t) async {
    t.view.physicalSize = const Size(400 * 3, 2400 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final names = <String>[];
    await t.pumpWidget(MaterialApp(
      builder: (c, x) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: x!),
      home: PhysicalHome(exam: PetExam.sipahi, gender: m, lang: 'hi', showAppBar: true, coachName: 'मनोज', onCoachNameChanged: names.add),
    ));
    await t.pumpAndSettle();
    Future<RunWatchScreen> open() async {
      final start = find.text('दौड़ शुरू करें');
      await t.scrollUntilVisible(start, 200, scrollable: find.byType(Scrollable).first);
      await t.tap(start);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      return t.widget<RunWatchScreen>(find.byType(RunWatchScreen));
    }

    final w = await open();
    expect(w.coachName, 'मनोज');
    w.onCoachNameChanged!('रानी');
    Navigator.of(t.element(find.byType(RunWatchScreen))).pop();
    await t.pumpAndSettle();
    expect(names, ['रानी']);
    expect((await open()).coachName, 'रानी');
  });

  testWidgets('leaving the watch without a run hands the typed name back', (t) async {
    final r = Runner(t);
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(
      navigatorKey: nav,
      builder: (c, x) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: x!),
      home: const SizedBox(),
    ));
    nav.currentState!.push(MaterialPageRoute<void>(
        builder: (_) => RunWatchScreen(exam: PetExam.sipahi, gender: m, lang: 'hi', locationSource: r.src, voice: r, onCoachNameChanged: r.names.add)));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(_key('rw_coach_name'), 150, scrollable: find.byType(Scrollable).first);
    await t.enterText(_key('rw_coach_name'), ' सीता ');
    nav.currentState!.pop();
    await t.pumpAndSettle();
    expect(r.names, ['सीता']);
    expect(t.takeException(), isNull);
  });

  /// What a sipahi-male runner named मनोज hears in a 5:28 mile (target 5:00, the default: out of reach from 800 m on).
  testWidgets('worked example: a 5:28 mile', (t) async {
    final r = await run(t, PetExam.sipahi, m, [(_end, oneMileMeters / 327.7)], name: 'मनोज');
    final lines = [for (final x in r.said) '${fmtClock(x.$1)} · ${math.min(x.$2, oneMileMeters).round()} m · ${x.$3}'];
    expect(lines, workedExample);
    expectGaps(r);
    // कूल-डाउन: नतीजे के पन्ने पर सूची, डेढ़ मिनट बाद स्ट्रेचिंग की एक याद
    expect(find.byKey(const ValueKey('rw_cool'), skipOffstage: false), findsOneWidget);
    await t.pump(const Duration(seconds: 91));
    expect(r.said.last.$3, 'अब अच्छी तरह स्ट्रेचिंग करें।');
  });

  for (final light in [false, true]) {
    for (final lang in ['hi', 'en']) {
      testWidgets('ready phase fits 320×640 @1.3 ${light ? 'light' : 'dark'} $lang; the coach\'s controls are whole', (t) async {
        Duo.light = light;
        addTearDown(() => Duo.light = false);
        final r = Runner(t)..coachName = 'मनोज';
        await r.open(PetExam.sipahi, m, lang: lang, w: 320, h: 640, scale: 1.3);
        await expectFits(t, 'ready');
        for (final k in ['rw_cheer_switch', 'rw_coach_name']) {
          await t.scrollUntilVisible(_key(k), 120, scrollable: find.byType(Scrollable).first);
          await t.ensureVisible(_key(k));
          await t.pump();
          final box = t.getRect(_key(k));
          expect(box.left >= 0 && box.right <= 320, isTrue);
        }
        for (final p in t.renderObjectList<RenderParagraph>(find.byType(RichText))) {
          expect(p.didExceedMaxLines, isFalse);
        }
        expect(t.takeException(), isNull);
      });
    }
  }

  // ---- निदेशक के लिए चित्र (केवल --update-goldens पर बनते हैं) ----
  testWidgets('चित्र 13', (t) async {
    Future<void> shot(String n, {double w = 360, double h = 800, double scale = 1}) async {
      final r = Runner(t)..coachName = 'मनोज';
      await r.open(PetExam.sipahi, m, w: w, h: h, scale: scale);
      await t.scrollUntilVisible(_key('rw_voice_test'), 100, scrollable: find.byType(Scrollable).first);
      await t.pumpAndSettle();
      await golden(find.byType(MaterialApp), n);
    }

    await shot('physical_13a_coach_ready');
    await shot('physical_13b_coach_ready_320', w: 320, h: 640, scale: 1.3);
    Duo.light = true;
    addTearDown(() => Duo.light = false);
    await shot('x_coach_light');
  });
}

const workedExample = [
  '0:00 · 0 m · मनोज, दौड़ शुरू।',
  '0:21 · 103 m · अपनी लय में दौड़ें, अभी किसी को ओवरटेक नहीं।',
  '0:41 · 201 m · 200 मीटर। पिछले 200 मीटर 41 सेकंड में। इसी रफ़्तार से पूरी दौड़ 5 मिनट 28 सेकंड, 30 अंक।',
  '1:22 · 403 m · 400 मीटर। 200 मीटर 41 सेकंड। पूरी दौड़ 5 मिनट 28 सेकंड, 30 अंक। हर 200 में 5 सेकंड कम, तो 50 अंक।',
  '1:42 · 501 m · मनोज, नाक से साँस लें, मुँह से छोड़ें।',
  '2:03 · 604 m · 600 मीटर। 200 मीटर 41 सेकंड। पूरी दौड़ 5 मिनट 28 सेकंड, 30 अंक। हर 200 में 6 सेकंड कम, तो 50 अंक।',
  '2:43 · 800 m · 800 मीटर। 200 मीटर 41 सेकंड। पूरी दौड़ 5 मिनट 28 सेकंड, 30 अंक। हर 200 में 2 सेकंड कम, तो 40 अंक।',
  '3:04 · 904 m · बस 8 सेकंड तेज़, 10 अंक और।',
  '3:24 · 1002 m · 1000 मीटर। 200 मीटर 41 सेकंड। पूरी दौड़ 5 मिनट 28 सेकंड, 30 अंक। हर 200 में 3 सेकंड कम, तो 40 अंक।',
  '4:05 · 1203 m · 1200 मीटर। 200 मीटर 41 सेकंड। पूरी दौड़ 5 मिनट 28 सेकंड, 30 अंक। हर 200 में 4 सेकंड कम, तो 40 अंक।',
  '4:25 · 1301 m · मनोज, अब पूरी ताक़त, साँस ज़ोर से खींचें।',
  '4:46 · 1405 m · 1400 मीटर। 200 मीटर 41 सेकंड। पूरी दौड़ 5 मिनट 28 सेकंड, 30 अंक।',
  '4:54 · 1444 m · मनोज, आख़िरी 200 मीटर, अब पूरा ज़ोर।',
  '5:28 · 1609 m · शाबाश मनोज। दौड़ पूरी। समय 5 मिनट 28 सेकंड। 30 अंक। अचानक न रुकें, धीरे-धीरे चलते रहें।',
];
