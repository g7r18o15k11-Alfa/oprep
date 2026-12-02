import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

void main() {
  group('unlock + stars', () {
    test('pass needs ≥80% AND the speed target', () {
      expect(LevelRules.passes(0.8, 4, 4), isTrue);
      expect(LevelRules.passes(0.79, 1, 4), isFalse);
      expect(LevelRules.passes(1, 4.1, 4), isFalse);
      expect(LevelRules.passes(0.8, 99, null), isTrue, reason: 'no speed target');
    });
    test('stars 1–3', () {
      expect(LevelRules.stars(0.7, 1, 4), 0);
      expect(LevelRules.stars(0.8, 4, 4), 1);
      expect(LevelRules.stars(0.92, 3.9, 4), 2);
      expect(LevelRules.stars(1, 3.0, 4), 3);
      expect(LevelRules.stars(1, 3.5, 4), 2, reason: '100% but not fast enough for 3');
    });
    test('applyTest unlocks the next level only on a pass and keeps best stars', () {
      final tp = TrackProgress();
      var o = LevelRules.applyTest(tp, level: 0, levelCount: 5, correct: 7, total: 12, totalMs: 12 * 3000, targetSec: 4);
      expect(o.passed, isFalse);
      expect(tp.unlocked, 0);
      o = LevelRules.applyTest(tp, level: 0, levelCount: 5, correct: 12, total: 12, totalMs: 12 * 2500, targetSec: 4, score: 150);
      expect(o.passed, isTrue);
      expect(o.stars, 3);
      expect(o.unlockedNext, isTrue);
      expect(tp.unlocked, 1);
      LevelRules.applyTest(tp, level: 0, levelCount: 5, correct: 10, total: 12, totalMs: 12 * 3000, targetSec: 4);
      expect(tp.starsAt(0), 3, reason: 'best stars kept');
      expect(tp.bestScore, 150);
      expect(tp.tests, 3);
      expect(tp.questions, 36);
      // last level never unlocks beyond the ladder
      final t2 = TrackProgress(unlocked: 4);
      expect(LevelRules.applyTest(t2, level: 4, levelCount: 5, correct: 10, total: 10, totalMs: 1000, targetSec: 4).unlockedNext, isFalse);
      expect(t2.unlocked, 4);
    });
  });

  group('review queue', () {
    test('Math/sentence: back next session, leaves after 2 correct answers in later sessions', () {
      final p = ArcadeProgress(session: 100);
      p.reviewWrong('gym:mul:mul|7|8');
      expect(p.due('gym:'), isEmpty, reason: 'not again in the same session');
      expect(p.reviewCorrect('gym:mul:mul|7|8'), isFalse);
      expect(p.review['gym:mul:mul|7|8']!.box, 0, reason: 'same-session correct does not count');
      p.session = 101;
      expect(p.due('gym:mul:').length, 1);
      expect(p.reviewCorrect('gym:mul:mul|7|8'), isFalse);
      expect(p.reviewCorrect('gym:mul:mul|7|8'), isFalse, reason: 'only once per session');
      p.session = 102;
      expect(p.reviewCorrect('gym:mul:mul|7|8'), isTrue, reason: 'second correct → out');
      expect(p.review, isEmpty);
    });
    test('a miss resets the box', () {
      final p = ArcadeProgress(session: 1);
      p.reviewWrong('sent:pc01');
      p.session = 2;
      p.reviewCorrect('sent:pc01');
      p.reviewWrong('sent:pc01');
      expect(p.review['sent:pc01']!.box, 0);
      expect(p.review['sent:pc01']!.misses, 2);
      expect(p.weak('sent:').single.key, 'sent:pc01');
    });
    test('Vocab Leitner: 3 boxes with growing intervals', () {
      final p = ArcadeProgress(session: 10);
      const k = 'voc:en.syn_001';
      p.reviewWrong(k);
      p.session = 11;
      expect(p.reviewCorrect(k), isFalse); // box 1
      p.session = 12;
      expect(p.due('voc:'), isEmpty, reason: 'box 1 waits 2 sessions');
      p.session = 13;
      expect(p.reviewCorrect(k), isFalse); // box 2
      p.session = 15;
      expect(p.due('voc:'), isEmpty, reason: 'box 2 waits 3 sessions');
      p.session = 16;
      expect(p.reviewCorrect(k), isTrue);
    });
    test('session = day number', () {
      final p = ArcadeProgress();
      p.beginSession(DateTime(2026, 12, 2, 9));
      final a = p.session;
      p.beginSession(DateTime(2026, 12, 2, 22));
      expect(p.session, a);
      p.beginSession(DateTime(2026, 12, 3, 1));
      expect(p.session, a + 1);
    });
  });

  test('ArcadeProgress JSON round trip', () {
    final p = ArcadeProgress(session: 7, soundOn: false);
    p.track('gym.mul')
      ..unlocked = 2
      ..setStars(0, 3)
      ..setStars(1, 1)
      ..questions = 24
      ..correct = 20
      ..totalMs = 60000
      ..bestScore = 210;
    p.reviewWrong('gym:mul:mul|7|8');
    p.recordBest('math_dash', 420);
    p.howToSeen.add('math_dash');
    final q = ArcadeProgress.fromJson(p.toJson());
    expect(q.toJson(), p.toJson());
    expect(q.track('gym.mul').accuracy, closeTo(20 / 24, 1e-9));
    expect(q.track('gym.mul').avgSeconds, 2.5);
    expect(q.soundOn, isFalse);
  });
}
