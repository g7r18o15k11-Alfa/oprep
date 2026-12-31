import 'dart:math';

import '../core/progress.dart';
import 'drill.dart';

/// How an item is played.
enum DrillSkin {
  /// "प्रश्न-बारिश" / "शब्द-बारिश": question fixed in the bottom half, options fall from the
  /// top and reach the bottom when the time is up. Default for every short item.
  rain,

  /// Static arena: options stay as glowing cards (long / complex items).
  arena,

  /// "जोड़ी मिलाओ": hands-on match board (सुमेलन with a certain mapping).
  match,

  /// "योद्धा vs राक्षस-लहर": monsters carry the question toward the warrior (fact drills).
  wave,

  /// "रॉकेट-रेस": every right answer boosts the rocket (fact drills).
  rocket,

  /// "वाक्य-क्रम" (type b): empty slots fall slowly; tap the scattered words in order.
  builder,
}

/// Every feel/timing number in one place (research: Kahoot / Duolingo / Quizizz choreography).
class FeelTimings {
  FeelTimings._();

  /// Coin/particle burst after the press-down spark (the tap counts on press-DOWN).
  static const burst = Duration(milliseconds: 80);

  /// Score count-up start; the whole reward is done by [rewardDone].
  static const countUp = Duration(milliseconds: 140);
  static const rewardDone = Duration(milliseconds: 400);

  /// Feedback banner slide-in (ease-out).
  static const banner = Duration(milliseconds: 200);

  /// Button press: 100 ms, 4 px of 3D depth.
  static const press = Duration(milliseconds: 100);
  static const pressDepth = 4.0;

  /// Particle burst length.
  static const particles = Duration(milliseconds: 400);

  /// Pause after a right answer before the next item (speech may extend it).
  static const nextAfterCorrect = Duration(milliseconds: 700);

  /// Pause after a wrong answer (the right option and a one-line rule are shown).
  static const nextAfterWrong = Duration(milliseconds: 1900);

  /// The sentence-builder hint before every type-(b) round.
  static const builderHint = Duration(seconds: 3);

  /// Sentence-builder time: per word, plus a base (before the fall-speed factor).
  static const builderPerWord = 1.8;
  static const builderBase = 5.0;
}

/// Scoring, streak, round and skin rules (one tested place).
///
/// Points use a FIXED-step streak bonus, not a multiplier (multipliers make comebacks
/// impossible): `points = 500 + 500·(1 − elapsed/limit)`, `bonus = min(100·(n−1), 500)` for a
/// streak n ≥ 2. A wrong answer resets the streak and deducts nothing.
class DrillRules {
  DrillRules._();

  /// Items per round (10–15 → 3–5 minutes).
  static const roundSize = 12;

  /// Game-mode practice: at most 15 questions per round.
  static const maxPracticeRound = 15;

  /// The last items of a round come from the easiest tier (every round ends on a win).
  static const easyFinish = 2;

  /// Shields (lives) inside one round. A round can always be replayed at once, for free.
  static const shields = 3;

  /// Power-ups usable per round.
  static const maxPowerUpsPerRound = 3;

  /// Rocket race length (seconds).
  static const rocketSeconds = 60;

  /// Options longer than this (characters) never fall — they would be unreadable.
  static const fallMaxChars = 28;

  /// Question types that always use the static arena (or the match board).
  static const heavyTypes = {'match', 'statement', 'assertion', 'sequence'};

  static int points({required double elapsedSec, required double limitSec}) {
    final f = limitSec <= 0 ? 0.0 : (1 - elapsedSec / limitSec).clamp(0.0, 1.0);
    return (500 + 500 * f).round();
  }

  static int streakBonus(int streak) => streak >= 2 ? min(100 * (streak - 1), 500) : 0;

  /// Streak milestones get a banner with a bigger effect; claps at 5, 10, 15…
  static bool isMilestone(int streak) => streak == 3 || (streak > 0 && streak % 5 == 0);
  static bool claps(int streak) => streak > 0 && streak % 5 == 0;

  /// Pitch / effect tier (0..4) — rises with the streak.
  static int effectTier(int streak) => streak >= 10
      ? 4
      : streak >= 7
      ? 3
      : streak >= 5
      ? 2
      : streak >= 3
      ? 1
      : 0;

  /// Praise key: शाबाश → कमाल → धमाकेदार as the streak grows.
  static String praiseKey(int streak) => streak >= 6
      ? 'ff.praise3'
      : streak >= 3
      ? 'ff.praise2'
      : 'ff.praise1';

  /// Picks the skin for one item: readable first, fun second.
  static DrillSkin skinFor(DrillItem item, DrillSkin preferred, {bool matchBoard = true, bool rainOnly = false}) {
    if (item.order != null) return DrillSkin.builder;
    // MCQ-अभ्यास (rainOnly): विकल्प वाला हर प्रश्न रेन में — प्रश्न नीचे, विकल्प ऊपर से (लंबे विकल्प पूरी चौड़ाई में)
    if (rainOnly && item.options.length >= 2) return DrillSkin.rain;
    if (matchBoard && (item.match?.playable ?? false)) return DrillSkin.match;
    final heavy = heavyTypes.contains(item.qtype) || item.match != null || item.longestOption > fallMaxChars || item.prompt.length > 220;
    if (heavy) return DrillSkin.arena;
    return preferred == DrillSkin.match || preferred == DrillSkin.builder ? DrillSkin.rain : preferred;
  }
}

/// Adaptive difficulty: 3 tiers; +1 after 3 right in a row, −1 after 2 wrong in the last 4.
/// Aims at ~70–85 % accuracy.
class AdaptiveTier {
  AdaptiveTier({this.tier = 1});
  static const minTier = 1;
  static const maxTier = 3;
  int tier;
  int _run = 0;
  final List<bool> _recent = [];

  /// Records an answer; returns the tier change (−1, 0, +1).
  int record(bool correct) {
    _recent.add(correct);
    if (_recent.length > 4) _recent.removeAt(0);
    if (correct) {
      _run++;
      if (_run >= 3 && tier < maxTier) {
        tier++;
        _run = 0;
        _recent.clear();
        return 1;
      }
      return 0;
    }
    _run = 0;
    if (_recent.where((r) => !r).length >= 2 && tier > minTier) {
      tier--;
      _recent.clear();
      return -1;
    }
    return 0;
  }
}

/// Falling speed for word/answer rain: starts ~8 s across the screen, −10 % time after 3
/// right in a row, +10 % after 2 wrong in a row; kept within [fastest, slowest].
/// The student's fall-speed choice for a falling game (v0.3.2, director: "8–10 s is too fast to read").
enum RainSpeed { slow, normal, fast }

/// Fall-time rules for शब्द-बारिश (English + हिंदी), the falling sentence-builder rounds and गणित-बारिश.
/// (Exam-pace प्रश्न-बारिश timing is separate: [DrillTiming.examSeconds].)
class FallRules {
  FallRules._();

  /// Base seconds per item: 🐢 धीमी 20 · सामान्य 15 · ⚡ तेज़ 10.
  static const base = {RainSpeed.slow: 20.0, RainSpeed.normal: 15.0, RainSpeed.fast: 10.0};

  /// Adaptive speeding (3 right in a row → 10% faster) never goes below this.
  static const minSeconds = 10.0;

  /// Wrong answers slow it down — up to base × this.
  static const slowdownCap = 1.25;

  /// Stages inside a level get about 1 s faster each (at सामान्य; scaled by the chosen speed), never below [minSeconds].
  static const stageStep = 1.0;

  /// Small extra score per right answer at ⚡ तेज़ (the time bonus is already relative to the chosen limit).
  static const fastBonus = 50;

  static double baseFor(RainSpeed s) => base[s]!;

  /// Start seconds for a speed and a stage (0-based).
  static double startFor(RainSpeed s, {int stage = 0}) => max(minSeconds, baseFor(s) - stageStep * stage * baseFor(s) / base[RainSpeed.normal]!);

  /// The remembered choice is kept per game in `ArcadeProgress.best` under this key (0 slow, 1 normal, 2 fast).
  static String key(String game) => 'rspeed.$game';
  static RainSpeed read(Map<String, int> best, String game) => RainSpeed.values[(best[key(game)] ?? 1).clamp(0, 2)];
  static void write(Map<String, int> best, String game, RainSpeed s) => best[key(game)] = s.index;
}

class FallSpeed {
  FallSpeed({this.seconds = 15, this.fastest = FallRules.minSeconds, this.slowest = 15 * FallRules.slowdownCap});
  double seconds;
  double fastest;
  double slowest;
  int _right = 0, _wrong = 0;

  /// Start for the chosen speed and stage: 15 s (सामान्य), about 1 s faster per stage, never below 10 s.
  factory FallSpeed.forLevel(int stage, {RainSpeed speed = RainSpeed.normal}) {
    final s = FallRules.startFor(speed, stage: stage);
    return FallSpeed(seconds: s, fastest: min(s, FallRules.minSeconds), slowest: FallRules.baseFor(speed) * FallRules.slowdownCap);
  }

  /// The student changed the speed mid-round — applies from the next item.
  void rebase(RainSpeed speed, {int stage = 0}) {
    seconds = FallRules.startFor(speed, stage: stage);
    fastest = min(seconds, FallRules.minSeconds);
    slowest = FallRules.baseFor(speed) * FallRules.slowdownCap;
    _right = 0;
    _wrong = 0;
  }

  void record(bool correct) {
    if (correct) {
      _wrong = 0;
      if (++_right >= 3) {
        _right = 0;
        seconds = max(fastest, seconds / 1.1);
      }
    } else {
      _right = 0;
      if (++_wrong >= 2) {
        _wrong = 0;
        seconds = min(slowest, seconds * 1.1);
      }
    }
  }
}

/// Outcome of one answer.
class DrillAnswer {
  const DrillAnswer({
    required this.correct,
    required this.points,
    required this.bonus,
    required this.streak,
    required this.milestone,
    required this.ended,
    this.shielded = false,
  });
  final bool correct;

  /// Base points (500..1000) and the streak bonus (0..500).
  final int points;
  final int bonus;
  final int streak;
  final bool milestone;

  /// The round is over (all items answered or the shields are gone).
  final bool ended;

  /// A combo-shield kept the streak alive.
  final bool shielded;
  int get total => points + bonus;
}

/// Power-ups: earned only with study coins (host-side), never sold; ≤ 3 per round.
enum PowerUp {
  /// 50-50: removes two wrong options.
  fiftyFifty,

  /// समय-रोक: stops the timer for this question.
  timeFreeze,

  /// combo-रक्षक: the next wrong answer does not break the streak.
  comboShield,
}

/// One round (pure state; the screen drives it).
class DrillRun {
  DrillRun({this.roundSize = DrillRules.roundSize, int? shields = DrillRules.shields, this.redemption = false})
    : shieldsLeft = shields,
      hasShields = shields != null;

  /// First-pass items in this round (0 = endless, e.g. the rocket race).
  final int roundSize;
  final bool hasShields;
  int? shieldsLeft;

  /// A mistake-redemption round (free, no shields, results still reported).
  final bool redemption;

  int score = 0;
  int correct = 0;
  int wrong = 0;

  /// ग़लत में से वे जिनमें उत्तर दिया गया था (समय ख़त्म/छोड़ा नहीं) — माइनस मार्किंग इन्हीं पर
  int wrongAnswered = 0;
  int streak = 0;
  int bestStreak = 0;
  int totalMs = 0;
  bool comboShieldArmed = false;
  int powerUpsUsed = 0;

  /// Exam-type items only (for the "exam pace" comparison).
  int examAnswered = 0;
  int examMs = 0;
  double examAllottedSec = 0;
  final List<DrillItem> mistakes = [];
  final List<DrillQuestionResult> results = [];
  final AdaptiveTier tier = AdaptiveTier();

  int get answered => correct + wrong;
  bool get outOfShields => hasShields && !redemption && (shieldsLeft ?? 1) <= 0;
  bool get over => outOfShields || (roundSize > 0 && answered >= roundSize);
  double get accuracy => answered == 0 ? 0 : correct / answered;
  double get avgSeconds => answered == 0 ? 0 : totalMs / answered / 1000;
  double get examAvgSeconds => examAnswered == 0 ? 0 : examMs / examAnswered / 1000;
  double get examAvgAllotted => examAnswered == 0 ? 0 : examAllottedSec / examAnswered;

  /// Time ran out (no option chosen).
  int get timeouts => results.where((x) => !x.correct && x.chosenIndex == null && x.matchPairsTotal == null).length;

  /// Mean share of the time limit used (0..1) — "fast" = well under the limit.
  double get timeFraction {
    final r = results.where((x) => x.allottedMs > 0).toList();
    if (r.isEmpty) return 1;
    return r.fold(0.0, (a, x) => a + (x.ms / x.allottedMs).clamp(0.0, 1.0)) / r.length;
  }

  /// Top progress bar: a right answer = 1 step, a wrong one = ½ step (never stalls).
  double get progress => roundSize <= 0 ? 0 : ((correct + wrong * 0.5) / roundSize).clamp(0.0, 1.0);

  /// The last items of the round come from the easiest tier.
  bool get inEasyFinish => roundSize > 0 && roundSize - answered <= DrillRules.easyFinish;

  bool canUsePowerUp() => powerUpsUsed < DrillRules.maxPowerUpsPerRound;

  DrillAnswer submit({
    required DrillItem item,
    required bool isCorrect,
    required int ms,
    required double allottedSec,
    int? chosenIndex,
    int? matchRight,
    int? matchTotal,
    DrillSkin skinUsed = DrillSkin.rain,
    bool attempted = false,
  }) {
    totalMs += ms;
    if (item.kind == DrillKind.exam) {
      examAnswered++;
      examMs += ms;
      examAllottedSec += allottedSec;
    }
    results.add(
      DrillQuestionResult(
        itemId: item.id,
        ref: item.ref,
        correct: isCorrect,
        chosenIndex: chosenIndex,
        ms: ms,
        allottedMs: (allottedSec * 1000).round(),
        matchPairsRight: matchRight,
        matchPairsTotal: matchTotal,
        skin: skinUsed.name,
      ),
    );
    tier.record(isCorrect);
    if (!isCorrect) {
      wrong++;
      if (chosenIndex != null || attempted) wrongAnswered++;
      var shielded = false;
      if (comboShieldArmed && streak > 0) {
        comboShieldArmed = false;
        shielded = true;
      } else {
        streak = 0;
      }
      if (!mistakes.any((m) => m.id == item.id)) mistakes.add(item);
      if (hasShields && !redemption) shieldsLeft = max(0, (shieldsLeft ?? 0) - 1);
      return DrillAnswer(correct: false, points: 0, bonus: 0, streak: streak, milestone: false, ended: over, shielded: shielded);
    }
    correct++;
    streak++;
    bestStreak = max(bestStreak, streak);
    final pts = DrillRules.points(elapsedSec: ms / 1000, limitSec: allottedSec);
    final bonus = DrillRules.streakBonus(streak);
    score += pts + bonus;
    return DrillAnswer(correct: true, points: pts, bonus: bonus, streak: streak, milestone: DrillRules.isMilestone(streak), ended: over);
  }
}

/// आयोग वाली मार्किंग (निदेशक, 25 दिसं 2026): सही पर [right], ग़लत पर [wrong] कटे; छोड़ने पर 0। कुल माइनस में भी जा सकता है।
class McqMarking {
  const McqMarking(this.right, [this.wrong = 0, this.note, this.noCut = const {}]);
  final double right, wrong;

  /// जिन प्रश्नों पर आयोग कटौती नहीं करता (SSC MTS का सत्र 1): उनकी ID
  final Set<String> noCut;

  /// नियम पक्का न हो तो छोटी पंक्ति (जैसे "आधिकारिक अधिसूचना से मिलाएँ")
  final String? note;

  double gained(DrillRun r) => r.correct * right;
  double cut(DrillRun r) => (r.wrongAnswered - (noCut.isEmpty ? 0 : r.results.where((x) => !x.correct && (x.chosenIndex != null || x.matchPairsTotal != null) && noCut.contains(x.ref ?? x.itemId)).length)) * wrong;
  double total(DrillRun r) => gained(r) - cut(r);

  /// 14 · 11.2 · 2.33 · −0.5
  static String fmt(double v) {
    var t = v.abs().toStringAsFixed(2);
    t = t.replaceFirst(RegExp(r'\.?0+$'), '');
    return v < 0 && t != '0' ? '−$t' : t;
  }

  /// 1/3 को "1/3" ही लिखें
  String get wrongText => (wrong - 1 / 3).abs() < 1e-6 ? '1/3' : fmt(wrong);
}

/// Best score and best speed per deck/skin/input, stored in [ArcadeProgress.best].
class DrillRecords {
  DrillRecords._();

  /// A speed record needs at least this many answers at ≥ 80 % accuracy.
  static const speedMinAnswers = 10;

  static String scoreKey(String key) => 'ff.$key';
  /// MCQ (आयोग वाले अंक): सबसे अच्छा प्रतिशत — पुराने "1000 वाले" रिकॉर्ड से अलग key, इसलिए नए सिरे से
  static String percentKey(String key) => 'ff.$key.pct';

  /// इतने उत्तर से कम पर प्रतिशत का रिकॉर्ड नहीं (एक प्रश्न करके 100% नहीं)
  static const percentMinAnswers = 5;
  static String speedKey(String key) => 'ff.$key.ms';

  /// Saves the run; returns (new best score?, new best speed?).
  static (bool, bool) save(ArcadeProgress p, String key, DrillRun run, {bool percent = false}) {
    final sk = percent ? percentKey(key) : scoreKey(key), vk = speedKey(key);
    final val = !percent ? run.score : (run.answered < percentMinAnswers ? 0 : (run.accuracy * 100).round());
    final newScore = val > 0 && val > (p.best[sk] ?? 0);
    if (newScore) p.best[sk] = val;
    var newSpeed = false;
    if (run.answered >= speedMinAnswers && run.accuracy + 1e-9 >= 0.8) {
      final ms = (run.avgSeconds * 1000).round();
      final prev = p.best[vk];
      if (prev == null || ms < prev) {
        newSpeed = true;
        p.best[vk] = ms;
      }
    }
    return (newScore, newSpeed);
  }

  static int bestScore(ArcadeProgress p, String key) => p.best[scoreKey(key)] ?? 0;

  /// Best average seconds per question, or null.
  static double? bestSpeed(ArcadeProgress p, String key) {
    final v = p.best[speedKey(key)];
    return v == null ? null : v / 1000;
  }
}

/// Mastery: an item is mastered after [streak] right-and-fast answers on [streak] DIFFERENT
/// days (spaced). A wrong answer resets it. "Fast" = within [fastFraction] of the time limit.
class MasteryRules {
  MasteryRules._();
  static const streak = 3;
  static const fastFraction = 0.6;
  static const maxTracked = 3000;

  static bool isFast(int ms, double allottedSec) => ms <= allottedSec * 1000 * fastFraction;

  /// Records one answer; returns true when [key] has just become mastered.
  static bool record(ArcadeProgress p, String key, {required bool correct, required bool fast}) {
    final cur = p.streaks[key];
    if (!correct) {
      if (cur != null) p.streaks[key] = (0, p.session);
      return false;
    }
    if (!fast) return false;
    if (cur != null && cur.$2 == p.session && cur.$1 > 0) return false; // once per day
    final next = (cur?.$1 ?? 0) + 1;
    if (next >= streak) {
      p.streaks.remove(key);
      return true;
    }
    p.streaks[key] = (next, p.session);
    if (p.streaks.length > maxTracked) {
      final oldest = p.streaks.entries.reduce((a, b) => a.value.$2 <= b.value.$2 ? a : b).key;
      p.streaks.remove(oldest);
    }
    return false;
  }
}

/// What happens after a stage round (गणित-बारिश stages 2.1 … 2.5 inside a level; v0.3.2).
enum StageOutcome { stay, unlock, autoNext }

/// Stage rules (one tested place).
class StageRules {
  StageRules._();

  /// Stages inside every गणित-बारिश level.
  static const stages = 5;

  /// ≥ 80% → the next stage unlocks (the student taps "अगला गेम").
  static const unlockAccuracy = 0.8;

  /// ≥ 90% and on average under 60% of the time limit → it unlocks AND starts by itself
  /// after a short "लेवल अप!" celebration.
  static const autoAccuracy = 0.9;
  static const autoTimeFraction = 0.6;

  static StageOutcome outcome(DrillRun r) {
    if (r.answered == 0) return StageOutcome.stay;
    if (r.accuracy >= autoAccuracy && r.timeFraction < autoTimeFraction) return StageOutcome.autoNext;
    if (r.accuracy >= unlockAccuracy) return StageOutcome.unlock;
    return StageOutcome.stay;
  }

  /// "2.3" — level and stage as the student sees them (1-based).
  static String label(int level, int stage) => '${level + 1}.${stage + 1}';
}

/// "पहले ये याद कर लें" (v0.3.2): after a weak round from an Essential Kit deck (or a maths generator with a matching deck),
/// suggest studying that deck first.
class StudyFirstRules {
  StudyFirstRules._();
  static const accuracyBelow = 0.7;
  static const timeoutsAtLeast = 3;
  static bool weak(DrillRun r) => r.answered > 0 && (r.accuracy < accuracyBelow || r.timeouts >= timeoutsAtLeast);
}
