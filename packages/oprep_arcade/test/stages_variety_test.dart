// v0.3.2 (director): गणित-बारिश / फ़ास्ट-फ़ायर maths — no repeated answers in a round, no repeated operand pair,
// stages inside a level (2.1 … 2.5) with auto level-up, and "पहले ये याद कर लें" rule.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

DrillRun _run(int right, int total, {double timeFrac = .5, int timeouts = 0}) {
  final r = DrillRun(roundSize: total, shields: null);
  final it = DrillItem(id: 'x', prompt: '2 + 3 = ?', options: const ['5', '6'], correctIndex: 0);
  for (var i = 0; i < total; i++) {
    final ok = i < right;
    final to = !ok && i - right < timeouts;
    r.submit(item: it, isCorrect: ok, ms: (timeFrac * 10000).round(), allottedSec: 10, chosenIndex: to ? null : (ok ? 0 : 1));
  }
  return r;
}

void main() {
  group('generator variety (200 rounds per level)', () {
    final course = mathRainCourse('hi');
    for (final lv in course.levels.where((l) => !l.mixed)) {
      test('${lv.id}: within a round no repeated answer (when the range allows) and no repeated operand pair', () async {
        final rnd = Random(lv.id.hashCode);
        // how many distinct answers / pairs can the level make at all?
        final probe = lv.source(false) as GymLevelSource;
        final t = gymTrack(probe.trackId);
        final answers = <String>{}, pairs = <String>{};
        for (var i = 0; i < 3000; i++) {
          final f = t.levels[probe.level].gen(rnd);
          answers.add(MathVariety.answerKey(f));
          pairs.add(MathVariety.pairKey(f));
        }
        final answerRoom = answers.length >= 3 * DrillRules.roundSize;
        var repeatedAnswers = 0, repeatedPairs = 0;
        for (var round = 0; round < 200; round++) {
          final src = lv.stageSource!(round % StageRules.stages, false);
          final items = <DrillItem>[];
          while (items.length < DrillRules.roundSize) {
            items.addAll(await src.items(count: 4, lang: 'hi', rnd: rnd));
          }
          final a = [for (final it in items.take(DrillRules.roundSize)) it.answer];
          final p = [for (final it in items.take(DrillRules.roundSize)) it.id];
          repeatedAnswers += a.length - a.toSet().length;
          repeatedPairs += p.length - p.toSet().length;
          // distractors: never equal to each other or to the answer
          for (final it in items) {
            expect(it.options.toSet().length, it.options.length, reason: '${it.prompt} ${it.options}');
          }
        }
        if (answerRoom) expect(repeatedAnswers, 0, reason: '${lv.id}: ${answers.length} possible answers');
        if (pairs.length >= 3 * DrillRules.roundSize) expect(repeatedPairs, 0, reason: lv.id);
      });
    }

    test('जोड़ी संख्याएँ asks the missing part ("7 + ? = 10"), so answers vary', () {
      final f = MathFacts.build('bond', [7, 10], Random(1));
      expect(f.prompt('hi'), '7 + ? = 10');
      expect(f.answer.show('hi'), '3');
      final g = gymTrack('add').levels.first;
      final ans = {for (var i = 0; i < 200; i++) g.gen(Random(i)).answer.show('en')};
      expect(ans.length, greaterThan(15));
    });

    test('add: a "forgot the carry" distractor; carries and no-carries both appear', () {
      final f = MathFacts.build('add', [47, 38], Random(2));
      expect(f.options.map((o) => o.show('en')), contains('75'));
      final src = GymLevelSource('add', 2);
      final rnd = Random(3);
      var carry = 0, plain = 0;
      for (var k = 0; k < 30; k++) {
        final v = MathVariety();
        for (var i = 0; i < 12; i++) {
          final x = v.pick(() => gymTrack('add').levels[2].gen(rnd), rnd)!;
          MathVariety.carries(x) ? carry++ : plain++;
        }
      }
      expect(carry, greaterThan(100));
      expect(plain, greaterThan(100));
      expect(src.id, 'gym.add.2');
    });

    test('stages take a harder slice: stage 5 operands bigger than stage 1 on average', () async {
      final rnd = Random(9);
      double avg(int stage) {
        final v = MathVariety();
        var s = 0.0;
        for (var i = 0; i < 300; i++) {
          s += MathVariety.difficulty(v.pick(() => gymTrack('add').levels[2].gen(rnd), rnd, stage: stage, stages: 5)!);
        }
        return s / 300;
      }

      expect(avg(4), greaterThan(avg(0) + .3));
    });
  });

  group('stage rules', () {
    test('≥ 90% and under 60% of the time → auto next; ≥ 80% → unlock; less → stay', () {
      expect(StageRules.outcome(_run(11, 12, timeFrac: .4)), StageOutcome.autoNext);
      expect(StageRules.outcome(_run(11, 12, timeFrac: .7)), StageOutcome.unlock);
      expect(StageRules.outcome(_run(10, 12, timeFrac: .3)), StageOutcome.unlock);
      expect(StageRules.outcome(_run(9, 12, timeFrac: .3)), StageOutcome.stay);
      expect(StageRules.label(1, 2), '2.3');
      expect(StageRules.stages, 5);
    });
    test('every गणित-बारिश level (not the mixed one) has 5 stages', () {
      final c = mathRainCourse('en');
      for (final l in c.levels) {
        expect(l.stages, l.mixed ? 1 : 5, reason: l.id);
      }
    });
  });

  group('पहले ये याद कर लें', () {
    test('below 70% or 3+ timeouts → suggest the deck', () {
      expect(StudyFirstRules.weak(_run(8, 12)), isTrue); // 67%
      expect(StudyFirstRules.weak(_run(9, 12)), isFalse); // 75%
      expect(StudyFirstRules.weak(_run(9, 12, timeouts: 3)), isTrue);
      expect(_run(9, 12, timeouts: 3).timeouts, 3);
    });
  });
}
