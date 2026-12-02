import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

DrillItem item(String id, {DrillKind kind = DrillKind.fact, String qtype = 'simple', List<String>? options, String prompt = '2 + 3 = ?'}) =>
    DrillItem(id: id, prompt: prompt, options: options ?? const ['5', '6', '4', '7'], correctIndex: 0, kind: kind, qtype: qtype);

void main() {
  group('scoring (fixed-step streak, no multiplier)', () {
    test('points: 500 + 500·(1 − elapsed/limit), clamped', () {
      expect(DrillRules.points(elapsedSec: 0, limitSec: 10), 1000);
      expect(DrillRules.points(elapsedSec: 5, limitSec: 10), 750);
      expect(DrillRules.points(elapsedSec: 10, limitSec: 10), 500);
      expect(DrillRules.points(elapsedSec: 30, limitSec: 10), 500);
    });
    test('streak bonus: 0, then +100 per step up to +500', () {
      expect([for (var n = 0; n <= 8; n++) DrillRules.streakBonus(n)], [0, 0, 100, 200, 300, 400, 500, 500, 500]);
    });
    test('a wrong answer resets the streak and deducts nothing', () {
      final r = DrillRun(roundSize: 0, shields: null);
      for (var i = 0; i < 3; i++) {
        r.submit(item: item('a$i'), isCorrect: true, ms: 5000, allottedSec: 10);
      }
      expect(r.streak, 3);
      expect(r.score, 3 * 750 + 100 + 200);
      final before = r.score;
      final a = r.submit(item: item('w'), isCorrect: false, ms: 2000, allottedSec: 10);
      expect(a.total, 0);
      expect(r.score, before);
      expect(r.streak, 0);
      expect(r.bestStreak, 3);
      expect(r.mistakes.single.id, 'w');
    });
    test('milestones, claps, praise and effect tiers rise with the streak', () {
      expect(DrillRules.isMilestone(3), isTrue);
      expect(DrillRules.isMilestone(4), isFalse);
      expect(DrillRules.claps(5), isTrue);
      expect(DrillRules.claps(6), isFalse);
      expect(DrillRules.praiseKey(1), 'ff.praise1');
      expect(DrillRules.praiseKey(4), 'ff.praise2');
      expect(DrillRules.praiseKey(9), 'ff.praise3');
      expect([0, 3, 5, 7, 10].map(DrillRules.effectTier), [0, 1, 2, 3, 4]);
    });
    test('combo-shield keeps the streak once', () {
      final r = DrillRun(roundSize: 0, shields: null);
      r.submit(item: item('a'), isCorrect: true, ms: 1000, allottedSec: 10);
      r.submit(item: item('b'), isCorrect: true, ms: 1000, allottedSec: 10);
      r.comboShieldArmed = true;
      final a = r.submit(item: item('c'), isCorrect: false, ms: 1000, allottedSec: 10);
      expect(a.shielded, isTrue);
      expect(r.streak, 2);
      r.submit(item: item('d'), isCorrect: false, ms: 1000, allottedSec: 10);
      expect(r.streak, 0);
    });
  });

  group('round', () {
    test('ends after roundSize items or when the 3 shields are gone; progress moves ½ on a wrong', () {
      final r = DrillRun(roundSize: 12);
      r.submit(item: item('a'), isCorrect: true, ms: 1000, allottedSec: 8);
      r.submit(item: item('b'), isCorrect: false, ms: 1000, allottedSec: 8);
      expect(r.progress, closeTo(1.5 / 12, 1e-9));
      expect(r.shieldsLeft, 2);
      r.submit(item: item('c'), isCorrect: false, ms: 1000, allottedSec: 8);
      expect(r.over, isFalse);
      final last = r.submit(item: item('d'), isCorrect: false, ms: 1000, allottedSec: 8);
      expect(last.ended, isTrue);
      expect(r.outOfShields, isTrue);
      final r2 = DrillRun(roundSize: 3);
      for (var i = 0; i < 3; i++) {
        r2.submit(item: item('x$i'), isCorrect: true, ms: 100, allottedSec: 8);
      }
      expect(r2.over, isTrue);
      expect(r2.progress, 1.0);
    });
    test('easy finish: the last 2 items of a round', () {
      final r = DrillRun(roundSize: 12);
      for (var i = 0; i < 9; i++) {
        r.submit(item: item('i$i'), isCorrect: true, ms: 100, allottedSec: 8);
      }
      expect(r.inEasyFinish, isFalse);
      r.submit(item: item('i9'), isCorrect: true, ms: 100, allottedSec: 8);
      expect(r.inEasyFinish, isTrue);
    });
    test('redemption rounds never lose shields', () {
      final r = DrillRun(roundSize: 2, redemption: true);
      r.submit(item: item('a'), isCorrect: false, ms: 1, allottedSec: 8);
      r.submit(item: item('a'), isCorrect: false, ms: 1, allottedSec: 8);
      expect(r.outOfShields, isFalse);
      expect(r.results.length, 2);
    });
    test('exam items are timed against their allotted pace', () {
      final r = DrillRun(roundSize: 0, shields: null);
      r.submit(item: item('q1', kind: DrillKind.exam), isCorrect: true, ms: 30000, allottedSec: 72);
      r.submit(item: item('q2', kind: DrillKind.exam), isCorrect: false, ms: 46000, allottedSec: 72);
      r.submit(item: item('f1'), isCorrect: true, ms: 2000, allottedSec: 8);
      expect(r.examAnswered, 2);
      expect(r.examAvgSeconds, 38);
      expect(r.examAvgAllotted, 72);
      expect(r.results[1].chosenIndex, isNull);
      expect(r.results[1].allottedMs, 72000);
    });
    test('power-ups: at most 3 per round', () {
      final r = DrillRun();
      expect(r.canUsePowerUp(), isTrue);
      r.powerUpsUsed = 3;
      expect(r.canUsePowerUp(), isFalse);
    });
  });

  group('adaptive tier & fall speed', () {
    test('+1 tier after 3 right in a row, −1 after 2 wrong in the last 4', () {
      final t = AdaptiveTier();
      expect([t.record(true), t.record(true), t.record(true)], [0, 0, 1]);
      expect(t.tier, 2);
      t.record(true);
      t.record(false);
      expect(t.record(false), -1);
      expect(t.tier, 1);
      t.record(false);
      expect(t.record(false), 0, reason: 'never below tier 1');
      for (var i = 0; i < 9; i++) {
        t.record(true);
      }
      expect(t.tier, 3, reason: 'never above tier 3');
    });
    test('v0.3.2 fall time: 15 s base; 10 % faster after 3 right, slower after 2 wrong; never below 10 s', () {
      expect(FallRules.baseFor(RainSpeed.slow), 20);
      expect(FallRules.baseFor(RainSpeed.normal), 15);
      expect(FallRules.baseFor(RainSpeed.fast), 10);
      expect(FallRules.minSeconds, 10);
      final f = FallSpeed.forLevel(0);
      expect(f.seconds, 15);
      for (var i = 0; i < 3; i++) {
        f.record(true);
      }
      expect(f.seconds, closeTo(15 / 1.1, 1e-9));
      f.record(false);
      f.record(false);
      expect(f.seconds, closeTo(15, 1e-9));
      for (var i = 0; i < 90; i++) {
        f.record(true);
      }
      expect(f.seconds, 10, reason: 'adaptive speeding stops at 10 s (not 5 s)');
      for (var i = 0; i < 40; i++) {
        f.record(false);
      }
      expect(f.seconds, closeTo(15 * FallRules.slowdownCap, 1e-9), reason: 'wrong answers still slow it down');
      // speeds and stages: 🐢 20 s, ⚡ 10 s; about 1 s faster per stage, minimum 10 s
      expect(FallSpeed.forLevel(0, speed: RainSpeed.slow).seconds, 20);
      expect(FallSpeed.forLevel(0, speed: RainSpeed.fast).seconds, 10);
      expect([for (var s = 0; s < 5; s++) FallSpeed.forLevel(s).seconds], [15, 14, 13, 12, 11]);
      expect(FallSpeed.forLevel(4, speed: RainSpeed.slow).seconds, closeTo(20 - 4 * 20 / 15, 1e-9));
      expect(FallSpeed.forLevel(9).seconds, 10);
      // changing speed mid-round
      f.rebase(RainSpeed.slow);
      expect(f.seconds, 20);
    });
    test('speed choice is remembered per game (ArcadeProgress.best)', () {
      final p = ArcadeProgress();
      expect(FallRules.read(p.best, 'wr.en'), RainSpeed.normal);
      FallRules.write(p.best, 'wr.en', RainSpeed.slow);
      FallRules.write(p.best, 'mr.math', RainSpeed.fast);
      final back = ArcadeProgress.fromJson(p.toJson());
      expect(FallRules.read(back.best, 'wr.en'), RainSpeed.slow);
      expect(FallRules.read(back.best, 'mr.math'), RainSpeed.fast);
      expect(FallRules.read(back.best, 'wr.hi'), RainSpeed.normal);
    });
  });

  group('timer: exam pace × qtype × speed level', () {
    const daroga = ExamPace(secondsPerQuestion: 72, examNameHi: 'दरोगा', examNameEn: 'Daroga');
    test('default = exactly the exam pace', () {
      expect(DrillTiming.examSeconds(daroga), 72);
      expect(ExamPace.fromPattern(questions: 80, minutes: 60, examNameHi: 'SSC GD').secondsPerQuestion, 45);
      expect(ExamPace.fromPattern(questions: 100, minutes: 90, examNameHi: 'NTPC').secondsPerQuestion, 54);
    });
    test('qtype multipliers (defaults and overrides)', () {
      expect(DrillTiming.examSeconds(daroga, qtype: 'negative'), 72);
      expect(DrillTiming.examSeconds(daroga, qtype: 'numeric'), 90);
      expect(DrillTiming.examSeconds(daroga, qtype: 'statement'), 108);
      expect(DrillTiming.examSeconds(daroga, qtype: 'match'), 126);
      expect(DrillTiming.examSeconds(daroga, qtype: 'match', times: const QTypeTimes({'match': 2.0})), 144);
      expect(DrillTiming.examSeconds(daroga, qtype: 'unknown'), 72);
    });
    test('speed levels 100 / 75 / 50 %', () {
      expect(DrillTiming.examSeconds(daroga, speed: SpeedLevel.fast), 54);
      expect(DrillTiming.examSeconds(daroga, speed: SpeedLevel.topper), 36);
      expect(DrillTiming.examSeconds(daroga, qtype: 'match', speed: SpeedLevel.topper), 63);
    });
    test('fact drills tighten by level; number pad gets more time', () {
      expect(DrillTiming.factSeconds(1), 8);
      expect(DrillTiming.factSeconds(5), closeTo(5.8, 1e-9));
      expect(DrillTiming.factSeconds(30), 3);
      expect(DrillTiming.factSeconds(1, numpad: true), 10);
      expect(DrillTiming.factSeconds(30, numpad: true), 4);
    });
    test('formatting', () {
      expect(DrillTiming.format(72, 'hi'), '72 से');
      expect(DrillTiming.format(126, 'hi'), '2 मि 6 से');
      expect(DrillTiming.format(120, 'en'), '2 min');
      expect(DrillTiming.format(126, 'en'), '2 min 6 s');
    });
    test('speed unlocks: ≥10 items, ≥80 %, within pace', () {
      int after(SpeedLevel p, int n, int c, double avg) => SpeedUnlock.after(unlocked: 0, played: p, answered: n, correct: c, avgSeconds: avg, paceSeconds: 72);
      expect(after(SpeedLevel.exam, 10, 8, 60), 1);
      expect(after(SpeedLevel.exam, 9, 9, 60), 0);
      expect(after(SpeedLevel.exam, 10, 7, 60), 0);
      expect(after(SpeedLevel.exam, 10, 10, 80), 0);
      expect(SpeedUnlock.after(unlocked: 1, played: SpeedLevel.fast, answered: 12, correct: 11, avgSeconds: 50, paceSeconds: 72), 2);
      expect(SpeedUnlock.isOpen(SpeedLevel.topper, 1), isFalse);
    });
  });

  group('skin selection: readable first', () {
    test('short → preferred; long option / heavy type → arena; playable match → board', () {
      expect(DrillRules.skinFor(item('a'), DrillSkin.rain), DrillSkin.rain);
      expect(DrillRules.skinFor(item('a'), DrillSkin.wave), DrillSkin.wave);
      final long = item('b', options: ['यह एक बहुत लंबा हिंदी विकल्प है जो गिर नहीं सकता', 'x', 'y', 'z']);
      expect(DrillRules.skinFor(long, DrillSkin.rain), DrillSkin.arena);
      expect(DrillRules.skinFor(item('c', qtype: 'statement'), DrillSkin.rain), DrillSkin.arena);
      expect(DrillRules.skinFor(item('d', qtype: 'assertion'), DrillSkin.rain), DrillSkin.arena);
      final m = MatchSpec(l1: const [('A', 'x'), ('B', 'y')], l2: const [('1', 'p'), ('2', 'q')], answerCode: 'A-2, B-1');
      final mi = DrillItem(id: 'm', prompt: 'मिलान', options: const ['A-2, B-1', 'A-1, B-2'], correctIndex: 0, qtype: 'match', match: m);
      expect(DrillRules.skinFor(mi, DrillSkin.rain), DrillSkin.match);
      expect(DrillRules.skinFor(mi, DrillSkin.rain, matchBoard: false), DrillSkin.arena);
      final bad = DrillItem(
        id: 'm2',
        prompt: 'मिलान',
        options: const ['A-3, B-1', 'x'],
        correctIndex: 0,
        qtype: 'match',
        match: MatchSpec(l1: m.l1, l2: m.l2, answerCode: 'A-3, B-1'),
      );
      expect(DrillRules.skinFor(bad, DrillSkin.rain), DrillSkin.arena, reason: 'unresolvable code → static arena');
    });
  });

  group('match mapping', () {
    const l1abcd = ['A', 'B', 'C', 'D'], l1lower = ['a', 'b', 'c', 'd'], n4 = ['1', '2', '3', '4'], r4 = ['i', 'ii', 'iii', 'iv'];
    test('all code formats from the packs', () {
      expect(deriveMatchMapping(l1lower, n4, 'a-2, b-1, c-4, d-3'), {'a': '2', 'b': '1', 'c': '4', 'd': '3'});
      expect(deriveMatchMapping(l1lower, r4, '(a)-(iv) (b)-(ii) (c)-(i) (d)- (iii)'), {'a': 'iv', 'b': 'ii', 'c': 'i', 'd': 'iii'});
      expect(deriveMatchMapping(l1abcd, n4, '1 4 2 3'), {'A': '1', 'B': '4', 'C': '2', 'D': '3'});
      expect(deriveMatchMapping(l1abcd, n4, '3, 4, 1, 2'), {'A': '3', 'B': '4', 'C': '1', 'D': '2'});
      expect(deriveMatchMapping(l1abcd, n4, '2143'), {'A': '2', 'B': '1', 'C': '4', 'D': '3'});
      expect(deriveMatchMapping(n4, l1abcd, '1-D, 2-C, 3-B, 4-A'), {'1': 'D', '2': 'C', '3': 'B', '4': 'A'});
      expect(deriveMatchMapping(l1abcd, n4, 'A - 3, B - 4, C - 2, D - 1'), {'A': '3', 'B': '4', 'C': '2', 'D': '1'});
      expect(deriveMatchMapping(l1abcd, n4, 'A–4, B–3, C–2, D–1'), {'A': '4', 'B': '3', 'C': '2', 'D': '1'});
      expect(deriveMatchMapping(const ['i', 'ii', 'iii'], const ['P', 'Q', 'R'], 'i-Q, ii-P, iii-R'), {'i': 'Q', 'ii': 'P', 'iii': 'R'});
      expect(deriveMatchMapping(n4, const ['क', 'ख', 'ग', 'घ'], '1-ख, 2-घ, 3-ग, 4-क'), {'1': 'ख', '2': 'घ', '3': 'ग', '4': 'क'});
      expect(deriveMatchMapping(l1abcd, r4, 'A– (ii), B–(iii), C–(iv), D–(i)'), {'A': 'ii', 'B': 'iii', 'C': 'iv', 'D': 'i'});
      expect(deriveMatchMapping(const ['I', 'II', 'III', 'IV'], r4, 'I-iii, II-ii, III-iv, IV-i'), {'I': 'iii', 'II': 'ii', 'III': 'iv', 'IV': 'i'});
      expect(deriveMatchMapping(l1lower, const ['I', 'II', 'III', 'IV'], 'a-II, b-I, c-IV, d-III'), {'a': 'II', 'b': 'I', 'c': 'IV', 'd': 'III'});
    });
    test('case-insensitive only when unique', () {
      expect(deriveMatchMapping(l1abcd, n4, 'a-2, b-1, c-4, d-3'), {'A': '2', 'B': '1', 'C': '4', 'D': '3'});
    });
    test('spare List-II item (5 for 4)', () {
      final m = deriveMatchMapping(l1lower, const ['i', 'ii', 'iii', 'iv', 'v'], 'a - ii, b - i, c - iii, d - iv');
      expect(m, {'a': 'ii', 'b': 'i', 'c': 'iii', 'd': 'iv'});
    });
    test('fallback conditions: missing items, duplicates, wrong count, garbage', () {
      expect(deriveMatchMapping(l1lower, n4, 'a-2, b-1, c-4'), isNull, reason: 'd missing');
      expect(deriveMatchMapping(l1lower, n4, 'a-2, b-2, c-4, d-3'), isNull, reason: 'duplicate target');
      expect(deriveMatchMapping(l1lower, n4, 'a-5, b-1, c-4, d-3'), isNull, reason: 'unknown label');
      expect(deriveMatchMapping(l1abcd, n4, '1 4 2'), isNull, reason: 'count mismatch');
      expect(deriveMatchMapping(l1abcd, n4, 'केवल 1 और 2'), isNull);
      expect(deriveMatchMapping(l1abcd, n4, ''), isNull);
      expect(MatchSpec.fromLayout({'l1': 'x'}, 'a-1'), isNull);
      expect(MatchSpec.fromLayout(null, 'a-1'), isNull);
    });
    test('MatchSpec from the app layout (ml) and the solution indexes', () {
      final spec = MatchSpec.fromLayout({
        's': 'सूची-I का सूची-II से मिलान कीजिए:',
        'l1': [
          ['A', 'सांभर'],
          ['B', 'लोनार'],
          ['C', 'पुलीकट'],
          ['D', 'नौकुचिया'],
        ],
        'l2': [
          ['1', 'तमिलनाडु'],
          ['2', 'उत्तराखण्ड'],
          ['3', 'राजस्थान'],
          ['4', 'महाराष्ट्र'],
        ],
      }, '3, 4, 1, 2')!;
      expect(spec.playable, isTrue);
      expect(spec.solution, [2, 3, 0, 1]);
      expect(spec.stem, startsWith('सूची-I'));
    });
  });

  group('match board', () {
    final spec = MatchSpec(
      l1: const [('A', 'a'), ('B', 'b'), ('C', 'c'), ('D', 'd')],
      l2: const [('1', 'p'), ('2', 'q'), ('3', 'r'), ('4', 's'), ('5', 'spare')],
      answerCode: 'A-2, B-1, C-4, D-3',
    );
    test('never starts solved; spare slot; swap; scoring = all pairs right', () {
      for (var seed = 0; seed < 200; seed++) {
        final b = MatchBoard(spec, rnd: Random(seed));
        expect(b.isSolved, isFalse, reason: 'seed $seed');
        expect(b.order.toSet().length, 5);
      }
      final b = MatchBoard(spec, rnd: Random(1), start: const [1, 0, 3, 4, 2]);
      expect(b.spareSlots, 1);
      expect(b.check(), [true, true, true, false]);
      expect(b.rightCount, 3);
      expect(b.isSolved, isFalse, reason: 'correct only if ALL pairs are right');
      b.swap(3, 4);
      expect(b.isSolved, isTrue);
      expect(b.solvedOrder.take(4), [1, 0, 3, 2]);
      expect(b.solvedOrder.last, 4);
    });
  });

  group('number pad', () {
    test('instant correct when the value matches', () {
      final p = NumPadInput(56);
      expect(p.type(5), NumPadStatus.typing);
      expect(p.type(6), NumPadStatus.correct);
      expect(p.type(1), NumPadStatus.correct, reason: 'ignored after done');
      expect(p.typed, '56');
    });
    test('wrong once as many digits as the answer', () {
      final p = NumPadInput(56);
      p.type(6);
      expect(p.type(5), NumPadStatus.wrong);
    });
    test('backspace / clear / leading zero / answer 0 / longer answers', () {
      final p = NumPadInput(144);
      p.type(0);
      expect(p.typed, '', reason: 'leading zero ignored');
      p.type(1);
      p.type(5);
      p.back();
      expect(p.typed, '1');
      p.type(4);
      p.clear();
      expect(p.typed, '');
      p.type(1);
      p.type(4);
      expect(p.type(4), NumPadStatus.correct);
      expect(NumPadInput(0).type(0), NumPadStatus.correct);
      final q = NumPadInput(7);
      expect(q.type(3), NumPadStatus.wrong);
    });
  });

  group('sources and adapters', () {
    test('built-in decks give valid 4-option items; numeric decks have number answers', () async {
      for (final s in BuiltinDrills.all()) {
        final items = await s.items(count: 20, lang: 'hi', rnd: Random(4));
        expect(items, isNotEmpty, reason: s.id);
        for (final i in items) {
          expect(i.isValid, isTrue, reason: '${s.id} $i');
          if (s.numeric) expect(i.numericAnswer, isNotNull, reason: '${s.id} $i');
        }
      }
    });
    test('tiers make tables harder', () async {
      final easy = await BuiltinDrills.tables.items(count: 30, lang: 'hi', rnd: Random(1), tier: 1);
      final hard = await BuiltinDrills.tables.items(count: 30, lang: 'hi', rnd: Random(1), tier: 3);
      int a(DrillItem i) => int.parse(i.id.split('|')[1]);
      expect(easy.every((i) => a(i) <= 10), isTrue);
      expect(hard.every((i) => a(i) >= 11), isTrue);
    });
    test('alphabet A=1…Z=26', () async {
      final items = await BuiltinDrills.alphabet.items(count: 40, lang: 'en', rnd: Random(2));
      for (final i in items) {
        final l = i.prompt[0];
        expect(i.answer, '${'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.indexOf(l) + 1}');
      }
      final opp = await BuiltinDrills.alphabetOpposite.items(count: 20, lang: 'en', rnd: Random(2));
      for (final i in opp) {
        const abc = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
        expect(i.answer, abc[25 - abc.indexOf(i.prompt[0])]);
      }
    });
    test('Essential Kit cards → 4 options from the same deck, never the answer twice', () async {
      final deck = CardDeckSource(
        id: 'ess:squares',
        titleHi: 'वर्ग',
        subject: 'math',
        cards: [for (var n = 1; n <= 25; n++) DrillCard(id: 'sq$n', front: '$n²', back: '${n * n}')],
      );
      expect(deck.numeric, isTrue);
      final items = await deck.items(count: 25, lang: 'hi', rnd: Random(3));
      expect(items.length, 25);
      for (final i in items) {
        expect(i.isValid, isTrue);
        final n = int.parse(i.prompt.replaceAll('²', ''));
        expect(i.answer, '${n * n}');
      }
      final words = CardDeckSource(
        id: 'ess:ant',
        titleHi: 'विलोम',
        subject: 'english',
        cards: const [
          DrillCard(id: 'a1', front: 'Inhale का विलोम?', back: 'Exhale  (साँस लेना ↔ छोड़ना)'),
          DrillCard(id: 'a2', front: 'Ancient का विलोम?', back: 'Modern'),
          DrillCard(id: 'a3', front: 'Victory का विलोम?', back: 'Defeat'),
          DrillCard(id: 'a4', front: 'Arrive का विलोम?', back: 'Depart'),
          DrillCard(id: 'a5', front: 'Accept का विलोम?', back: 'Reject'),
        ],
      );
      final w = await words.items(count: 5, lang: 'hi', rnd: Random(1));
      final inhale = w.firstWhere((i) => i.id == 'a1');
      expect(inhale.answer, 'Exhale');
      expect(inhale.explanation, contains('साँस'));
      expect(shortAnswer('5 मीटर/सेकंड'), '5 मीटर/सेकंड');
      expect(shortAnswer('Telescope — दूरबीन'), 'Telescope');
    });
    test('one-liners → fill-in-the-blank from the same group', () async {
      final src = ClozeSource(
        id: 'ol',
        titleHi: 'राजधानियाँ',
        subject: 'gk',
        lines: const [
          DrillCloze(id: '1', text: 'बिहार की राजधानी पटना है।', answer: 'पटना', group: 'cap'),
          DrillCloze(id: '2', text: 'झारखंड की राजधानी राँची है।', answer: 'राँची', group: 'cap'),
          DrillCloze(id: '3', text: 'ओडिशा की राजधानी भुवनेश्वर है।', answer: 'भुवनेश्वर', group: 'cap'),
          DrillCloze(id: '4', text: 'असम की राजधानी दिसपुर है।', answer: 'दिसपुर', group: 'cap'),
        ],
      );
      final items = await src.items(count: 4, lang: 'hi', rnd: Random(1));
      expect(items.length, 4);
      final b = items.firstWhere((i) => i.id == '1');
      expect(b.prompt, 'बिहार की राजधानी ____ है।');
      expect(b.hasBlank, isTrue);
      expect(b.answer, 'पटना');
    });
    test('PracticeQuestion → exam DrillItem with language fallback and match spec', () {
      const q = PracticeQuestion(
        id: 'sipahi-q-000436',
        textHi: 'सूची-I एवं सूची-II को सुमेलित कीजिए',
        optionsHi: ['2, 3, 4, 1', '4, 3, 2, 1', '3, 1, 2, 4', '3, 4, 1, 2'],
        answer: 3,
        explanationHi: 'सांभर-राजस्थान…',
        qtype: 'match',
        ml: {
          'l1': [
            ['A', 'सांभर'],
            ['B', 'लोनार'],
            ['C', 'पुलीकट'],
            ['D', 'नौकुचिया'],
          ],
          'l2': [
            ['1', 'तमिलनाडु'],
            ['2', 'उत्तराखण्ड'],
            ['3', 'राजस्थान'],
            ['4', 'महाराष्ट्र'],
          ],
        },
      );
      final it = q.toDrillItem('en')!;
      expect(it.kind, DrillKind.exam);
      expect(it.prompt, startsWith('सूची'), reason: 'falls back to Hindi');
      expect(it.ref, 'sipahi-q-000436');
      expect(it.match!.playable, isTrue);
      expect(DrillRules.skinFor(it, DrillSkin.rain), DrillSkin.match);
      const blank = PracticeQuestion(id: 'q2', textHi: 'मानव शरीर में गुणसूत्रों की संख्या _______ होती है।', optionsHi: ['46', '44', '23', '48'], answer: 0);
      final b = blank.toDrillItem('hi')!;
      expect(b.displayPrompt, 'मानव शरीर में गुणसूत्रों की संख्या ____ होती है।');
      expect(DrillRules.skinFor(b, DrillSkin.rain), DrillSkin.rain);
      expect(const PracticeQuestion(id: 'x', textHi: 'q', optionsHi: ['a', 'b'], answer: 5).toDrillItem('hi'), isNull);
    });
    test('PracticeQuestion(recall: true) → fact item (short recall timer, no exam pace)', () {
      const q = PracticeQuestion(id: 'tables-7x8', textHi: '7 × 8 = ?', optionsHi: ['56', '54', '58', '63'], answer: 0, recall: true);
      expect(q.toDrillItem('hi')!.kind, DrillKind.fact);
      expect(const PracticeQuestion(id: 'q', textHi: 'q', optionsHi: ['a', 'b'], answer: 0).toDrillItem('hi')!.kind, DrillKind.exam);
    });
  });

  group('records & mastery', () {
    test('best score and best speed (≥10 answers at ≥80 %)', () {
      final p = ArcadeProgress();
      final r = DrillRun(roundSize: 0, shields: null);
      for (var i = 0; i < 10; i++) {
        r.submit(item: item('i$i'), isCorrect: i != 0, ms: 2000, allottedSec: 8);
      }
      expect(DrillRecords.save(p, 'tables.rain', r), (true, true));
      expect(DrillRecords.bestSpeed(p, 'tables.rain'), 2.0);
      final worse = DrillRun(roundSize: 0, shields: null)..submit(item: item('z'), isCorrect: true, ms: 1000, allottedSec: 8);
      expect(DrillRecords.save(p, 'tables.rain', worse), (false, false));
      final p2 = ArcadeProgress.fromJson(p.toJson());
      expect(DrillRecords.bestScore(p2, 'tables.rain'), r.score);
    });
    test('mastered after 3 fast right answers on 3 different days; wrong resets', () {
      final p = ArcadeProgress(session: 100);
      expect(MasteryRules.record(p, 'k', correct: true, fast: true), isFalse);
      expect(MasteryRules.record(p, 'k', correct: true, fast: true), isFalse, reason: 'same day counts once');
      p.session = 101;
      expect(MasteryRules.record(p, 'k', correct: true, fast: false), isFalse, reason: 'slow does not count');
      expect(MasteryRules.record(p, 'k', correct: true, fast: true), isFalse);
      p.session = 102;
      expect(MasteryRules.record(p, 'k', correct: false, fast: true), isFalse);
      expect(p.streaks['k']!.$1, 0);
      for (var d = 103; d < 106; d++) {
        p.session = d;
        final m = MasteryRules.record(p, 'k', correct: true, fast: true);
        expect(m, d == 105);
      }
      expect(p.streaks.containsKey('k'), isFalse);
      expect(MasteryRules.isFast(4000, 8), isTrue);
      expect(MasteryRules.isFast(5000, 8), isFalse);
      p.streaks['z'] = (2, 7);
      expect(ArcadeProgress.fromJson(p.toJson()).streaks['z'], (2, 7));
    });
  });
}
