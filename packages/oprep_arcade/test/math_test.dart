import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

/// Independent check of a fact's answer (rational arithmetic written separately from the lib).
(int, int) _rat(int n, int d) {
  final g = gcd(n, d);
  return (n ~/ g, d ~/ g);
}

void _checkAnswer(MathFact f) {
  final a = f.args;
  final v = f.answer;
  switch (f.op) {
    case 'add':
      expect((v as IntV).v, a[0] + a[1]);
    case 'bond':
      expect((v as IntV).v, a[1] - a[0]);
      expect(v.v, greaterThan(0));
    case 'sub':
      expect((v as IntV).v, a[0] - a[1]);
      expect(v.v, greaterThanOrEqualTo(0), reason: 'no negative answers: ${f.key}');
    case 'mul' || 'tnear':
      expect((v as IntV).v, a[0] * a[1]);
    case 't11':
      expect((v as IntV).v, a[0] * 11);
    case 't5':
      expect((v as IntV).v, a[0] * 5);
    case 't25':
      expect((v as IntV).v, a[0] * 25);
    case 'div':
      expect(a[0] % a[1], 0, reason: 'division must be exact: ${f.key}');
      expect((v as IntV).v * a[1], a[0]);
    case 'divr':
      final r = v as RemV;
      expect(r.q * a[1] + r.r, a[0]);
      expect(r.r, inInclusiveRange(1, a[1] - 1));
    case 'fadd' || 'fsub':
      final n = f.op == 'fadd' ? a[0] * a[3] + a[2] * a[1] : a[0] * a[3] - a[2] * a[1];
      final fr = v as FracV;
      expect((fr.n, fr.d), _rat(n, a[1] * a[3]));
      expect(gcd(fr.n, fr.d), 1, reason: 'simplified: ${f.key}');
      expect(fr.n, greaterThan(0));
    case 'fsimp':
      final fr = v as FracV;
      expect(fr.n * a[1], fr.d * a[0], reason: 'same value');
      expect(gcd(fr.n, fr.d), 1, reason: 'lowest terms');
    case 'fof':
      expect((a[2] * a[0]) % a[1], 0);
      expect((v as IntV).v, a[2] * a[0] ~/ a[1]);
    case 'dadd' || 'dsub' || 'dmuli' || 'dmul':
      final scaled = switch (f.op) {
        'dadd' => (a[0] + a[1]) / pow(10, a[2]),
        'dsub' => (a[0] - a[1]) / pow(10, a[2]),
        'dmuli' => a[0] * a[2] / pow(10, a[1]),
        _ => a[0] * a[2] / pow(10, a[1] + a[3]),
      };
      expect(double.parse(v.show('en')), closeTo(scaled, 1e-9));
      if (v.show('en').contains('.')) expect(v.show('en'), isNot(endsWith('0')), reason: 'no trailing zeros after the point: ${v.show('en')}');
    case 'pof':
      expect((a[0] * a[1]) % 100, 0, reason: 'percent exact');
      expect((v as IntV).v, a[0] * a[1] ~/ 100);
    case 'pchg':
      expect(((a[1] - a[0]) * 100) % a[0], 0, reason: 'percent change exact');
      expect((v as PctChangeV).v, (a[1] - a[0]) * 100 ~/ a[0]);
    case 'prev':
      expect((v as IntV).v * a[0], a[1] * 100);
    case 'sq' || 'tsq5':
      expect((v as IntV).v, a[0] * a[0]);
    case 'cube':
      expect((v as IntV).v, a[0] * a[0] * a[0]);
    case 'sqrt':
      expect((v as IntV).v * v.v, a[0]);
    case 'cbrt':
      expect((v as IntV).v * v.v * v.v, a[0]);
    case 'bod1':
      expect((v as IntV).v, a[0] + a[1] * a[2]);
    case 'bod2':
      expect((v as IntV).v, (a[0] + a[1]) * a[2]);
    case 'bod3':
      expect(a[1] % a[2], 0);
      expect((v as IntV).v, a[0] - a[1] ~/ a[2]);
      expect(v.v, greaterThanOrEqualTo(0));
    case 'bod4':
      expect((v as IntV).v, a[0] * a[1] - a[2] * a[3]);
      expect(v.v, greaterThanOrEqualTo(0));
    case 'bod5':
      expect((v as IntV).v, a[0] + (a[1] - a[2]) * a[3]);
    case 'tpct':
      final p = kPercentFractions[a[0]];
      expect((a[1] * p.num) % p.den, 0);
      expect((v as IntV).v, a[1] * p.num ~/ p.den);
    case 'p2f':
      final p = kPercentFractions[a[0]];
      expect((v as FracV).n * p.den, v.d * p.num);
    case 'f2p':
      expect((v as LabelV).label, kPercentFractions[a[0]].label);
    case 'f2d':
      final fr = kDecimalFractions[a[0]];
      expect(double.parse(v.show('en')), closeTo(fr.$1 / fr.$2, 1e-12));
    default:
      fail('unchecked op ${f.op}');
  }
}

void main() {
  group('Math Gym generators', () {
    test('every track and level: correct answers, 4 unique options, hints', () {
      final rnd = Random(42);
      for (final t in kGymTracks) {
        for (var l = 0; l < t.levels.length; l++) {
          for (var k = 0; k < 300; k++) {
            final f = t.levels[l].gen(rnd);
            _checkAnswer(f);
            expect(f.options.length, 4, reason: f.key);
            expect(f.options.toSet().length, 4, reason: 'unique options ${f.key} ${f.options}');
            expect(f.options[f.answerIndex], f.answer);
            expect(f.options.where((o) => o == f.answer).length, 1, reason: 'answer once: ${f.key}');
            for (final o in f.options) {
              if (o is IntV) expect(o.v, greaterThanOrEqualTo(0), reason: 'no negative distractor ${f.key}');
              if (o is FracV) expect(o.n > 0 && o.d > 0, isTrue);
            }
            final shown = [for (final o in f.options) o.show('en')];
            expect(shown.toSet().length, 4, reason: 'options look different: ${f.key} $shown');
            for (final lang in ['hi', 'en']) {
              expect(f.prompt(lang), isNotEmpty);
              expect(f.hint(lang), contains(f.answer.show(lang)), reason: 'hint ends at the answer: ${f.key} ${f.hint(lang)}');
            }
          }
        }
      }
    });

    test('ranges per level stay as stated', () {
      final rnd = Random(7);
      for (var k = 0; k < 500; k++) {
        final m1 = gymTrack('mul').levels[1].gen(rnd);
        expect(m1.args.every((x) => x >= 2 && x <= 9), isTrue);
        final m3 = gymTrack('mul').levels[3].gen(rnd);
        expect(m3.args.every((x) => x >= 10 && x <= 99), isTrue, reason: '2-digit × 2-digit');
        final a2 = gymTrack('add').levels[2].gen(rnd);
        expect(a2.args.every((x) => x >= 10 && x <= 99), isTrue);
        final d2 = gymTrack('div').levels[2].gen(rnd);
        expect(d2.args[0], inInclusiveRange(10, 99));
        expect(d2.args[1], inInclusiveRange(2, 9));
        final d3 = gymTrack('div').levels[3].gen(rnd);
        expect(d3.args[0], inInclusiveRange(100, 999));
        final dr = gymTrack('div').levels[4].gen(rnd);
        expect(dr.op, 'divr');
        final sq = gymTrack('sqcube').levels[1].gen(rnd);
        expect(sq.args[0], inInclusiveRange(11, 30));
        final f1 = gymTrack('frac').levels[1].gen(rnd);
        expect(f1.args[1], f1.args[3], reason: 'same denominators');
        final f2 = gymTrack('frac').levels[2].gen(rnd);
        expect(f2.args[1] == f2.args[3], isFalse, reason: 'different denominators');
      }
    });

    test('division is exact everywhere except the remainder level', () {
      final rnd = Random(3);
      for (var l = 0; l < 4; l++) {
        for (var k = 0; k < 400; k++) {
          final f = gymTrack('div').levels[l].gen(rnd);
          expect(f.op, 'div');
          expect(f.args[0] % f.args[1], 0);
        }
      }
    });

    test('fractions: simplest form is in lowest terms, distractors include a non-simplified form', () {
      final rnd = Random(5);
      var sawPartial = false;
      for (var k = 0; k < 400; k++) {
        final f = gymTrack('frac').levels[3].gen(rnd);
        final a = f.answer as FracV;
        expect(gcd(a.n, a.d), 1);
        if (f.options.any((o) => o is FracV && o != a && o.n * a.d == a.n * o.d)) sawPartial = true;
      }
      expect(sawPartial, isTrue);
      expect(FracV(12, 18).show('en'), '2/3');
      expect(FracV(6, 3).show('en'), '2');
    });

    test('decimals are exact (no floating point), percentages exact', () {
      expect(DecV(25 + 175, 2).show('en'), '2');
      expect(DecV(12, 2).show('en'), '0.12');
      expect(DecV(1250, 3).show('en'), '1.25');
      expect(decimalOf(1, 8).show('en'), '0.125');
      expect(decimalOf(1, 40).show('en'), '0.025');
      expect(() => decimalOf(1, 3), throwsArgumentError);
      expect(MathFacts.solve('pof', [15, 240]), const IntV(36));
      expect(MathFacts.solve('pchg', [200, 250]), const PctChangeV(25));
      expect(MathFacts.solve('pchg', [200, 150]), const PctChangeV(-25));
      expect(() => MathFacts.solve('pof', [7, 30]), throwsArgumentError, reason: 'non-exact percent refused');
    });

    test('percent ↔ fraction table is exact', () {
      for (final p in kPercentFractions) {
        // pctNum/pctDen % == num/den  ⇔  pctNum * den == 100 * num * pctDen
        expect(p.pctNum * p.den, 100 * p.num * p.pctDen, reason: p.label);
      }
    });

    test('facts rebuild from their review key', () {
      final rnd = Random(1);
      for (final t in kGymTracks) {
        for (final l in t.levels) {
          final f = l.gen(rnd);
          final g = MathFacts.fromKey(f.key, rnd)!;
          expect(g.answer, f.answer);
          expect(g.prompt('hi'), f.prompt('hi'));
        }
      }
      expect(MathFacts.fromKey('nope|1', rnd), isNull);
      expect(MathFacts.fromKey('div|7|2', rnd), isNull, reason: 'inexact division is not a valid fact');
    });

    test('step hint example from the brief', () {
      expect(MathFacts.hint('mul', [7, 8], 'en'), '7 × 8 = 7 × (10 − 2) = 70 − 14 = 56');
    });
  });

  group('tricks (property tests)', () {
    test('×11 equals n×11 for every 2- and 3-digit n', () {
      for (var n = 10; n <= 999; n++) {
        expect(Tricks.times11(n).result, n * 11, reason: '$n');
      }
    });
    test('×5 equals n×5', () {
      for (var n = 1; n <= 2000; n++) {
        expect(Tricks.times5(n).result, n * 5, reason: '$n');
      }
    });
    test('×25 equals n×25', () {
      for (var n = 1; n <= 2000; n++) {
        expect(Tricks.times25(n).result, n * 25, reason: '$n');
      }
    });
    test('square ending in 5', () {
      for (var a = 0; a <= 30; a++) {
        final n = 10 * a + 5;
        expect(Tricks.squareEnding5(n).result, n * n, reason: '$n');
      }
    });
    test('near base 100 (with and without carry)', () {
      for (var a = 80; a <= 100; a++) {
        for (var b = 80; b <= 100; b++) {
          expect(Tricks.nearBase(a, b).result, a * b, reason: '$a×$b');
        }
      }
    });
    test('percent shortcuts equal y × p / 100 exactly', () {
      for (var i = 0; i < kPercentFractions.length; i++) {
        final p = kPercentFractions[i];
        for (var m = 1; m <= 40; m++) {
          final y = p.den * m;
          // exact: y × (pctNum/pctDen) / 100
          expect(Tricks.percentShortcut(i, y).result * 100 * p.pctDen, y * p.pctNum, reason: '${p.label} of $y');
        }
      }
    });
    test('trick steps are written in both languages', () {
      for (final lang in ['hi', 'en']) {
        expect(Tricks.times11(47).steps(lang), contains('517'));
        expect(Tricks.nearBase(97, 96).steps(lang), contains('9312'));
        expect(Tricks.times25(37).steps(lang), contains('925'));
      }
    });
  });

  group('MathSkill picker (fun games)', () {
    test('a fill-in-the-blank fact is not given a second "= ?"', () {
      expect(MathFacts.fromKey('bond|5|10', Random(1))!.toQuestion('hi').text, '5 + ? = 10');
      expect(MathFacts.fromKey('mul|7|8', Random(1))!.toQuestion('hi').text, '7 × 8 = ?');
    });

    test('default ladder ramps up with difficulty', () {
      double meanRank(int d) {
        final p = MathQuestionPicker().pool(d);
        return p.map((e) => MathQuestionPicker.rank(e.$1, e.$2)).reduce((a, b) => a + b) / p.length;
      }

      for (var d = 1; d < 10; d++) {
        expect(meanRank(d + 1), greaterThanOrEqualTo(meanRank(d)), reason: 'difficulty $d → ${d + 1}');
        expect(MathQuestionPicker().pool(d + 1).length, greaterThan(MathQuestionPicker().pool(d).length));
      }
      expect(MathQuestionPicker().pool(1).every((e) => e.$2 <= 1), isTrue, reason: 'starts with easy facts');
    });

    test('with progress: only unlocked levels, plus review facts', () {
      final p = ArcadeProgress(session: 10);
      p.track('gym.mul').unlocked = 1;
      p.track('gym.mul').tests = 1;
      p.track('gym.add').unlocked = 2;
      p.track('gym.add').tests = 2;
      p.reviewWrong('gym:mul:mul|7|8');
      final skill = MathSkill.fromProgress(p);
      expect(skill.unlocked, {'add': 2, 'mul': 1});
      expect(skill.reviewKeys, ['mul|7|8']);
      final picker = MathQuestionPicker(skill: skill, rnd: Random(2), reviewChance: 0.3);
      for (var d = 1; d <= 10; d++) {
        for (final (t, l) in picker.pool(d)) {
          expect((t == 'add' && l <= 2) || (t == 'mul' && l <= 1), isTrue, reason: '$t L$l at d$d');
        }
      }
      var sawReview = false;
      for (var k = 0; k < 200; k++) {
        if (picker.next(5).key == 'mul|7|8') sawReview = true;
      }
      expect(sawReview, isTrue);
      expect(MathSkill.fromJson(skill.toJson()).unlocked, skill.unlocked);
    });
  });
}
