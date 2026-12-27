import 'dart:math';

/// The real exam's pace for the student's selected exam: duration ÷ number of questions.
/// The APP supplies it (from info.json / the official notification); the package never
/// hard-codes exam figures.
class ExamPace {
  const ExamPace({required this.secondsPerQuestion, required this.examNameHi, String? examNameEn, this.examId}) : examNameEn = examNameEn ?? examNameHi;

  /// e.g. 72 for 100 questions in 120 minutes.
  final double secondsPerQuestion;
  final String examNameHi;
  final String examNameEn;
  final String? examId;

  String examName(String lang) => lang == 'en' ? examNameEn : examNameHi;

  /// From an exam pattern: [minutes] for [questions].
  factory ExamPace.fromPattern({required int questions, required int minutes, required String examNameHi, String? examNameEn, String? examId}) =>
      ExamPace(secondsPerQuestion: minutes * 60 / questions, examNameHi: examNameHi, examNameEn: examNameEn, examId: examId);

  Map<String, Object?> toJson() => {'spq': secondsPerQuestion, 'hi': examNameHi, 'en': examNameEn, 'id': examId};
}

/// Optional speed levels on top of the exam pace.
enum SpeedLevel {
  /// "परीक्षा-गति" — exactly the exam pace (default).
  exam(1.0),

  /// "तेज़" — 75 % of the exam pace.
  fast(0.75),

  /// "टॉपर-गति" — 50 % of the exam pace.
  topper(0.5);

  const SpeedLevel(this.factor);
  final double factor;
}

/// Time multiplier per question type (heavier types carry 4+ facts). Configurable by the app.
class QTypeTimes {
  const QTypeTimes([this.overrides = const {}]);
  final Map<String, double> overrides;

  static const Map<String, double> defaults = {
    'simple': 1.0,
    'negative': 1.0,
    'numeric': 1.25,
    'statement': 1.5,
    'assertion': 1.5,
    'sequence': 1.5,
    'match': 1.75,
  };

  double multiplier(String qtype) => overrides[qtype] ?? defaults[qtype] ?? 1.0;
}

/// All timer maths in one tested place.
class DrillTiming {
  DrillTiming._();

  /// Exam-type MCQ: pace × qtype multiplier × speed level, at least 3 s.
  static double examSeconds(ExamPace pace, {String qtype = 'simple', SpeedLevel speed = SpeedLevel.exam, QTypeTimes times = const QTypeTimes()}) =>
      max(3.0, pace.secondsPerQuestion * times.multiplier(qtype) * speed.factor);

  /// Fact recall drill (Essential Kit, tables, one-liners): starts at 8 s (10 s on the
  /// number pad) and tightens by level to 3 s (4 s).
  static double factSeconds(int level, {bool numpad = false}) {
    final l = level.clamp(1, 20) - 1;
    return numpad ? max(4.0, 10.0 - 0.65 * l) : max(3.0, 8.0 - 0.55 * l);
  }

  /// Under 100 s in seconds ("72 से" / "72 s"), else minutes ("2 मि 6 से" / "2 min 6 s").
  /// [long]: inside a sentence, "72 सेकंड" (a bare "से" would read as "than/from").
  static String format(double seconds, String lang, {bool long = false}) {
    final s = seconds.round();
    final m = s ~/ 60, r = s % 60;
    final en = lang == 'en';
    final sec = en ? 's' : (long ? 'सेकंड' : 'से'), min = en ? 'min' : (long ? 'मिनट' : 'मि');
    if (s < 100) return '$s $sec';
    return r == 0 ? '$m $min' : '$m $min $r $sec';
  }
}

/// Speed levels the student has opened: "तेज़" after a game round (≥ 10 exam items) with
/// ≥ 80 % correct and an average within the exam pace; "टॉपर-गति" after the same at "तेज़".
class SpeedUnlock {
  SpeedUnlock._();
  static const minItems = 10;
  static const minAccuracy = 0.8;

  /// [unlocked]: 0 = exam only, 1 = + fast, 2 = + topper. Returns the new value.
  static int after({
    required int unlocked,
    required SpeedLevel played,
    required int answered,
    required int correct,
    required double avgSeconds,
    required double paceSeconds,
  }) {
    if (answered < minItems || correct / answered + 1e-9 < minAccuracy || avgSeconds > paceSeconds * played.factor + 1e-9) return unlocked;
    final earned = switch (played) {
      SpeedLevel.exam => 1,
      SpeedLevel.fast => 2,
      SpeedLevel.topper => 2,
    };
    return max(unlocked, earned);
  }

  static bool isOpen(SpeedLevel s, int unlocked) => s.index <= unlocked;
}
