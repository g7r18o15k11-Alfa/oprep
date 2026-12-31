import 'dart:math' as math;

/// Accuracy needed to pass a level test (and unlock the next level).
const double kPassAccuracy = 0.8;

/// Per-track learning progress (a "track" is a Math Gym operation, the Sentence Builder
/// ladder, or one Vocab Builder category).
class TrackProgress {
  TrackProgress({this.unlocked = 0, List<int>? stars, this.tests = 0, this.questions = 0, this.correct = 0, this.totalMs = 0, this.bestScore = 0})
    : stars = stars ?? <int>[];

  /// Highest unlocked level index (0-based). Level 0 is always open.
  int unlocked;

  /// Best stars per level (0..3). Missing entries = 0.
  final List<int> stars;
  int tests;
  int questions;
  int correct;
  int totalMs;
  int bestScore;

  int starsAt(int level) => level < stars.length ? stars[level] : 0;
  int get totalStars => stars.fold(0, (a, b) => a + b);
  int levelsDone() => stars.where((s) => s > 0).length;
  double get accuracy => questions == 0 ? 0 : correct / questions;
  double get avgSeconds => questions == 0 ? 0 : totalMs / questions / 1000;

  void setStars(int level, int s) {
    while (stars.length <= level) {
      stars.add(0);
    }
    stars[level] = math.max(stars[level], s);
  }

  Map<String, Object?> toJson() => {'u': unlocked, 's': stars, 't': tests, 'q': questions, 'c': correct, 'ms': totalMs, 'b': bestScore};

  factory TrackProgress.fromJson(Map<String, Object?> j) => TrackProgress(
    unlocked: (j['u'] as num?)?.toInt() ?? 0,
    stars: [for (final s in (j['s'] as List?) ?? const []) (s as num).toInt()],
    tests: (j['t'] as num?)?.toInt() ?? 0,
    questions: (j['q'] as num?)?.toInt() ?? 0,
    correct: (j['c'] as num?)?.toInt() ?? 0,
    totalMs: (j['ms'] as num?)?.toInt() ?? 0,
    bestScore: (j['b'] as num?)?.toInt() ?? 0,
  );

  TrackProgress copy() => TrackProgress.fromJson(toJson());
}

/// One item in the spaced-review queue.
class ReviewEntry {
  ReviewEntry({required this.key, this.box = 0, required this.lastSession, this.misses = 1});

  /// e.g. `gym:mul|7|8`, `sent:pc_03`, `voc:en_syn_12`.
  final String key;

  /// Leitner box: 0 after a miss; +1 for each correct answer in a later session.
  int box;
  int lastSession;
  int misses;

  Map<String, Object?> toJson() => {'k': key, 'b': box, 'l': lastSession, 'm': misses};
  factory ReviewEntry.fromJson(Map<String, Object?> j) => ReviewEntry(
    key: j['k'] as String,
    box: (j['b'] as num?)?.toInt() ?? 0,
    lastSession: (j['l'] as num?)?.toInt() ?? 0,
    misses: (j['m'] as num?)?.toInt() ?? 1,
  );
}

/// Spaced-review rules.
///
/// * Math Gym facts and sentences (`gym:`, `sent:`): a wrong item comes back in the NEXT
///   session and leaves the queue after it is answered correctly twice (in two sessions).
/// * Vocab (`voc:`): Leitner boxes 0→1→2→out; box b is due again after b+1 sessions; a miss
///   sends it back to box 0.
class ReviewRules {
  ReviewRules._();
  static int graduateAt(String key) => key.startsWith('voc:') ? 3 : 2;
  static int interval(String key, int box) => key.startsWith('voc:') ? box + 1 : 1;
}

/// Everything the arcade wants the host to persist. Call [toJson] / [ArcadeProgress.fromJson].
class ArcadeProgress {
  ArcadeProgress({
    this.session = 0,
    Map<String, TrackProgress>? tracks,
    Map<String, ReviewEntry>? review,
    Map<String, int>? best,
    Set<String>? howToSeen,
    this.soundOn = true,
    this.studyMusicOn = true,
    Map<String, (int, int)>? streaks,
  }) : tracks = tracks ?? {},
       streaks = streaks ?? {},
       review = review ?? {},
       best = best ?? {},
       howToSeen = howToSeen ?? {};

  /// Current session number. [beginSession] sets it to the day number, so "next session"
  /// for spaced review means the next day the student plays.
  int session;
  final Map<String, TrackProgress> tracks;
  final Map<String, ReviewEntry> review;

  /// Best score per game id (and per sub-mode key such as `math_grid.6`).
  final Map<String, int> best;
  final Set<String> howToSeen;
  bool soundOn;

  /// v0.5.1: फ़्लैश कार्ड / तेज़ MCQ का पृष्ठभूमि-संगीत (पन्ने का 🎵 बटन) — ऐप की "खेल का संगीत" सेटिंग के ऊपर
  bool studyMusicOn;

  /// Mastery streaks for drill items: key → (right-and-fast days in a row, last session).
  /// See `MasteryRules`.
  final Map<String, (int, int)> streaks;

  static int dayNumber(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

  void beginSession(DateTime now) => session = math.max(session, dayNumber(now));

  TrackProgress track(String id) => tracks.putIfAbsent(id, TrackProgress.new);
  TrackProgress? peek(String id) => tracks[id];

  // ---------------- review queue ----------------

  /// Record a wrong answer: the item enters (or goes back to box 0 of) the queue.
  void reviewWrong(String key) {
    final e = review[key];
    if (e == null) {
      review[key] = ReviewEntry(key: key, lastSession: session);
    } else {
      e
        ..box = 0
        ..lastSession = session
        ..misses += 1;
    }
  }

  /// Record a correct answer. Counts only when the item is due (a later session); returns
  /// true if the item just left the queue.
  bool reviewCorrect(String key) {
    final e = review[key];
    if (e == null || !isDue(e)) return false;
    e
      ..box += 1
      ..lastSession = session;
    if (e.box >= ReviewRules.graduateAt(key)) {
      review.remove(key);
      return true;
    }
    return false;
  }

  bool isDue(ReviewEntry e) => session - e.lastSession >= ReviewRules.interval(e.key, e.box);

  /// Due items whose key starts with [prefix] (e.g. `gym:mul|`), most-missed first.
  List<ReviewEntry> due(String prefix) {
    final l = review.values.where((e) => e.key.startsWith(prefix) && isDue(e)).toList()..sort((a, b) => b.misses.compareTo(a.misses));
    return l;
  }

  /// All queued items with [prefix] (the "weak facts" panel), most-missed first.
  List<ReviewEntry> weak(String prefix) {
    final l = review.values.where((e) => e.key.startsWith(prefix)).toList()..sort((a, b) => b.misses.compareTo(a.misses));
    return l;
  }

  void recordBest(String key, int score) {
    if (score > (best[key] ?? 0)) best[key] = score;
  }

  Map<String, Object?> toJson() => {
    'v': 1,
    'session': session,
    'tracks': {for (final e in tracks.entries) e.key: e.value.toJson()},
    'review': [for (final e in review.values) e.toJson()],
    'best': best,
    'howTo': howToSeen.toList()..sort(),
    'sound': soundOn,
    if (!studyMusicOn) 'smus': false,
    if (streaks.isNotEmpty)
      'st': {
        for (final e in streaks.entries) e.key: [e.value.$1, e.value.$2],
      },
  };

  factory ArcadeProgress.fromJson(Map<String, Object?> j) {
    final p = ArcadeProgress(session: (j['session'] as num?)?.toInt() ?? 0, soundOn: j['sound'] as bool? ?? true, studyMusicOn: j['smus'] as bool? ?? true);
    final t = j['tracks'];
    if (t is Map) {
      for (final e in t.entries) {
        p.tracks[e.key as String] = TrackProgress.fromJson((e.value as Map).cast<String, Object?>());
      }
    }
    final r = j['review'];
    if (r is List) {
      for (final e in r) {
        final re = ReviewEntry.fromJson((e as Map).cast<String, Object?>());
        p.review[re.key] = re;
      }
    }
    final b = j['best'];
    if (b is Map) {
      for (final e in b.entries) {
        p.best[e.key as String] = (e.value as num).toInt();
      }
    }
    final h = j['howTo'];
    if (h is List) p.howToSeen.addAll(h.cast<String>());
    final st = j['st'];
    if (st is Map) {
      for (final e in st.entries) {
        final v = e.value;
        if (v is List && v.length == 2) p.streaks[e.key as String] = ((v[0] as num).toInt(), (v[1] as num).toInt());
      }
    }
    return p;
  }

  ArcadeProgress copy() => ArcadeProgress.fromJson(toJson());
}

/// Result of one level test.
class LevelOutcome {
  const LevelOutcome({required this.accuracy, required this.avgSeconds, required this.passed, required this.stars, required this.unlockedNext});
  final double accuracy;
  final double avgSeconds;
  final bool passed;
  final int stars;
  final bool unlockedNext;
}

/// Unlock + star rules (one place, tested).
///
/// * Pass = accuracy ≥ 80% AND (no speed target OR average seconds ≤ target).
/// * Stars: pass → 1; pass with ≥ 90% → 2; 100% and average ≤ 75% of the target → 3.
/// * Passing level n unlocks level n+1 (when it exists).
class LevelRules {
  LevelRules._();

  static bool passes(double accuracy, double avgSeconds, double? targetSec) =>
      accuracy + 1e-9 >= kPassAccuracy && (targetSec == null || avgSeconds <= targetSec + 1e-9);

  static int stars(double accuracy, double avgSeconds, double? targetSec) {
    if (!passes(accuracy, avgSeconds, targetSec)) return 0;
    final fast = targetSec == null || avgSeconds <= targetSec * 0.75 + 1e-9;
    if (accuracy >= 1 - 1e-9 && fast) return 3;
    if (accuracy + 1e-9 >= 0.9) return 2;
    return 1;
  }

  /// Applies a finished test to [tp] and returns the outcome.
  static LevelOutcome applyTest(
    TrackProgress tp, {
    required int level,
    required int levelCount,
    required int correct,
    required int total,
    required int totalMs,
    double? targetSec,
    int score = 0,
  }) {
    final acc = total == 0 ? 0.0 : correct / total;
    final avg = total == 0 ? 0.0 : totalMs / total / 1000;
    final ok = passes(acc, avg, targetSec);
    final st = stars(acc, avg, targetSec);
    tp
      ..tests += 1
      ..questions += total
      ..correct += correct
      ..totalMs += totalMs
      ..bestScore = math.max(tp.bestScore, score);
    if (st > 0) tp.setStars(level, st);
    var unlockedNext = false;
    if (ok && level + 1 < levelCount && tp.unlocked < level + 1) {
      tp.unlocked = level + 1;
      unlockedNext = true;
    }
    return LevelOutcome(accuracy: acc, avgSeconds: avg, passed: ok, stars: st, unlockedNext: unlockedNext);
  }
}
