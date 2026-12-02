import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

void main() {
  // 30 Nov 2026 is a Monday.
  final mon = DateTime(2026, 11, 30);

  test('weekday rotation', () {
    final p = ArcadeProgress();
    expect(ArcadeMissionTask.forDay(p, mon).gameId, ArcadeGames.mathGym);
    expect(ArcadeMissionTask.forDay(p, mon.add(const Duration(days: 1))).gameId, ArcadeGames.sentenceBuilder);
    expect(ArcadeMissionTask.forDay(p, mon.add(const Duration(days: 2))).gameId, ArcadeGames.vocabBuilder);
    expect(ArcadeMissionTask.forDay(p, mon.add(const Duration(days: 3))).gameId, ArcadeGames.mathGym);
    expect(ArcadeMissionTask.forDay(p, mon.add(const Duration(days: 4))).gameId, ArcadeGames.sentenceBuilder);
    expect(ArcadeMissionTask.forDay(p, mon.add(const Duration(days: 5))).gameId, ArcadeGames.vocabBuilder);
  });

  test('prefers the weakest track', () {
    final p = ArcadeProgress(session: 5);
    for (final t in kGymTracks) {
      p.track(t.progressId)
        ..questions = 20
        ..correct = 18;
    }
    p.track('gym.frac')
      ..questions = 20
      ..correct = 9
      ..unlocked = 1;
    final m = ArcadeMissionTask.forDay(p, mon);
    expect(m.trackId, 'frac');
    expect(m.level, 1);
    expect(m.title('hi'), contains('भिन्न'));
    expect(m.title('en'), contains('Fractions'));
  });

  test('Sunday picks the weakest game overall', () {
    final p = ArcadeProgress();
    for (final t in kGymTracks) {
      p.track(t.progressId)
        ..questions = 10
        ..correct = 10;
    }
    for (final t in kVocabTracks) {
      p.track(t.progressId)
        ..questions = 10
        ..correct = 10;
    }
    p.track('sent')
      ..questions = 10
      ..correct = 3;
    expect(ArcadeMissionTask.forDay(p, DateTime(2026, 12, 6)).gameId, ArcadeGames.sentenceBuilder);
  });
}
