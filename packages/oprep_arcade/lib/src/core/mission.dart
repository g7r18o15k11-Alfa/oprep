import '../math/curriculum.dart';
import '../sentences/sentence_data.dart';
import '../strings.dart';
import '../vocab/vocab.dart';
import 'catalog.dart';
import 'progress.dart';

/// Mission rule: one level test, or this many active minutes, in a mission session.
const int kMissionMinutes = 10;

/// Today's suggested learning game for the host's daily mission
/// "आज एक सीखने वाला खेल खेलें". Mission sessions are free (0 coins).
class ArcadeMissionTask {
  const ArcadeMissionTask({required this.gameId, required this.trackId, required this.level});

  /// math_gym / sentence_builder / vocab_builder
  final String gameId;

  /// Math Gym track id (e.g. `mul`), vocab track id (e.g. `en.syn`) or `sent`.
  final String trackId;

  /// Suggested level index inside the track.
  final int level;

  /// Weekday rotation (Mon/Thu Math Gym, Tue/Fri Sentence Builder, Wed/Sat Vocab Builder,
  /// Sun the weakest game). Inside the game: the weakest track (lowest accuracy, never-played
  /// counts as 0.5, due review items make it weaker).
  static ArcadeMissionTask forDay(ArcadeProgress p, DateTime day) {
    const rotation = {
      DateTime.monday: ArcadeGames.mathGym,
      DateTime.tuesday: ArcadeGames.sentenceBuilder,
      DateTime.wednesday: ArcadeGames.vocabBuilder,
      DateTime.thursday: ArcadeGames.mathGym,
      DateTime.friday: ArcadeGames.sentenceBuilder,
      DateTime.saturday: ArcadeGames.vocabBuilder,
    };
    final candidates = {ArcadeGames.mathGym: _weakestGym(p), ArcadeGames.sentenceBuilder: _sentence(p), ArcadeGames.vocabBuilder: _weakestVocab(p)};
    final g = rotation[day.weekday];
    if (g != null) return candidates[g]!.$1;
    final sorted = candidates.values.toList()..sort((a, b) => a.$2.compareTo(b.$2));
    return sorted.first.$1;
  }

  static double _score(ArcadeProgress p, String progressId, String reviewPrefix) {
    final tp = p.peek(progressId);
    final base = (tp == null || tp.questions == 0) ? 0.5 : tp.accuracy;
    return base + 0.02 * (tp?.unlocked ?? 0) - 0.03 * p.due(reviewPrefix).length;
  }

  static (ArcadeMissionTask, double) _weakestGym(ArcadeProgress p) {
    ArcadeMissionTask? best;
    var bestScore = 99.0;
    for (final t in kGymTracks) {
      final s = _score(p, t.progressId, 'gym:${t.id}:');
      if (s < bestScore - 1e-9) {
        bestScore = s;
        best = ArcadeMissionTask(gameId: ArcadeGames.mathGym, trackId: t.id, level: p.peek(t.progressId)?.unlocked ?? 0);
      }
    }
    return (best!, bestScore);
  }

  static (ArcadeMissionTask, double) _sentence(ArcadeProgress p) {
    final tp = p.peek('sent');
    final level = (tp?.unlocked ?? 0).clamp(0, kGrammarTopics.length - 1);
    return (ArcadeMissionTask(gameId: ArcadeGames.sentenceBuilder, trackId: 'sent', level: level), _score(p, 'sent', 'sent:'));
  }

  static (ArcadeMissionTask, double) _weakestVocab(ArcadeProgress p) {
    ArcadeMissionTask? best;
    var bestScore = 99.0;
    for (final t in kVocabTracks) {
      final s = _score(p, t.progressId, 'voc:${t.id}_');
      if (s < bestScore - 1e-9) {
        bestScore = s;
        best = ArcadeMissionTask(gameId: ArcadeGames.vocabBuilder, trackId: t.id, level: p.peek(t.progressId)?.unlocked ?? 0);
      }
    }
    return (best!, bestScore);
  }

  /// e.g. "गणित-शाला · गुणा · लेवल 2"
  String title(String lang) {
    final s = ArcadeStrings(lang);
    final game = s.t('g.$gameId');
    final track = switch (gameId) {
      ArcadeGames.mathGym => s.t('gym.track.$trackId'),
      ArcadeGames.vocabBuilder => vocabTrack(trackId).title(lang),
      _ => kGrammarTopics[level].title(lang),
    };
    return gameId == ArcadeGames.sentenceBuilder ? '$game · $track' : '$game · $track · ${s.f('gym.level', {'n': level + 1})}';
  }

  Map<String, Object?> toJson() => {'game': gameId, 'track': trackId, 'level': level};

  @override
  String toString() => 'ArcadeMissionTask(${toJson()})';
}
