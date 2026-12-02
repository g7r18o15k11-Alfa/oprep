/// A multiple-choice question: 2–4 options, one correct.
class ArcadeQuestion {
  const ArcadeQuestion({required this.text, required this.options, required this.answerIndex, this.explanation, this.topic, this.id});

  final String text;
  final List<String> options;
  final int answerIndex;
  final String? explanation;
  final String? topic;
  final String? id;

  /// Host questions that break these rules are dropped (never shown).
  bool get isValid =>
      text.trim().isNotEmpty &&
      options.length >= 2 &&
      options.length <= 4 &&
      options.every((o) => o.trim().isNotEmpty) &&
      options.toSet().length == options.length &&
      answerIndex >= 0 &&
      answerIndex < options.length;

  String get answer => options[answerIndex];
}

/// Host-provided questions, e.g. the student's weak-topic MCQs. Return what you have; the
/// arcade validates each one and tops up with its own math questions when short or on error.
abstract class ArcadeQuestionSource {
  Future<List<ArcadeQuestion>> fetch({required int count, required String lang});
}

/// Simple source over a fixed list (handy for tests and for hosts with questions in memory).
class ListQuestionSource implements ArcadeQuestionSource {
  ListQuestionSource(this.questions);
  final List<ArcadeQuestion> questions;
  int _i = 0;
  @override
  Future<List<ArcadeQuestion>> fetch({required int count, required String lang}) async {
    final out = <ArcadeQuestion>[];
    for (var k = 0; k < count && questions.isNotEmpty; k++) {
      out.add(questions[_i++ % questions.length]);
    }
    return out;
  }
}

/// What a session produced. Games never award coins; the host may award badges.
class ArcadeResult {
  const ArcadeResult({
    required this.gameId,
    required this.score,
    required this.correct,
    required this.wrong,
    required this.durationSeconds,
    required this.isBest,
    required this.countsAsStudy,
    this.missionDone = false,
    this.timeUp = false,
    this.detail = const {},
  });

  final String gameId;
  final int score;
  final int correct;
  final int wrong;

  /// Active seconds (pauses and background excluded).
  final int durationSeconds;
  final bool isBest;

  /// true for learning games: the host adds [durationSeconds] to study time / the 4-hour goal.
  final bool countsAsStudy;

  /// Mission-mode session that met the mission rule (one level test or 10 active minutes).
  final bool missionDone;

  /// The session ended because the daily fun-game time ran out.
  final bool timeUp;

  /// Per-game details (e.g. distance, maxStreak, levelsPassed, track).
  final Map<String, Object?> detail;

  Map<String, Object?> toJson() => {
    'gameId': gameId,
    'score': score,
    'correct': correct,
    'wrong': wrong,
    'durationSeconds': durationSeconds,
    'isBest': isBest,
    'countsAsStudy': countsAsStudy,
    'missionDone': missionDone,
    'timeUp': timeUp,
    'detail': detail,
  };

  @override
  String toString() => 'ArcadeResult(${toJson()})';
}

/// Why the student cannot play more right now.
enum ArcadeNeedReason { coins, timeCap, level }

/// Passed to `onNeedMore`: the host shows its "study to earn more" popup.
class ArcadeNeed {
  const ArcadeNeed({required this.reason, required this.gameId, this.coinsShort, this.levelNeeded});
  final ArcadeNeedReason reason;
  final String gameId;

  /// How many more coins are needed (reason = coins).
  final int? coinsShort;

  /// Level name index needed (reason = level), same order as `WarriorLevel`.
  final int? levelNeeded;

  @override
  String toString() => 'ArcadeNeed($reason, $gameId, short: $coinsShort, level: $levelNeeded)';
}
