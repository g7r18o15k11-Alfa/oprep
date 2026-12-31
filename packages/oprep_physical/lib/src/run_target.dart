// The runner's own target ("लक्ष्य") and the lap band that leads to it. Pure Dart.

import 'models.dart';
import 'pet_rules.dart';

/// A stretch of the run compared with the lap band.
enum PaceZone { faster, inside, slower }

/// A finish time to run for, and the 400 m lap for it: from [coachLapSec] (seconds in hand for the end, when everyone
/// tires) to [evenLapSec] (an even run that arrives exactly on time).
class RunTarget {
  const RunTarget({required this.seconds, required this.inclusive, required this.meters, required this.coachLapSec, this.marks});

  /// The target finish time as the exam's table writes it (300 = "5:00").
  final int seconds;

  /// false: strictly under [seconds] ("5:00 से कम").
  final bool inclusive;

  /// Exam distance.
  final double meters;
  final int coachLapSec;

  /// Marks for it; null = pass/fail exam.
  final int? marks;

  static const lapMeters = 400.0;

  /// GPS error allowed on both sides of the band.
  static const tolerance = .02;

  /// ASSUMPTION, waiting for the director's confirmation: he gave the lap for two targets only (see [_directorLap]); for
  /// every other one the coach's lap is this share of the even lap (his own two are .89 and .94), to the nearest second.
  static const coachShare = .93;

  /// The director's own numbers: Home Guard men 6:00 → 80 s a lap, Sipahi men under 5:00 → 70 s.
  static int? _directorLap(PetExam exam, PetGender gender, int seconds) => switch ((exam, gender, seconds)) {
        (PetExam.homeguard, PetGender.male, 360) => 80,
        (PetExam.sipahi, PetGender.male, 300) => 70,
        _ => null,
      };

  double get evenLapSec => seconds * lapMeters / meters;

  /// The slowest whole-second finish that still meets the target (299 for "under 5:00").
  int get lastSecond => inclusive ? seconds : seconds - 1;

  /// Seconds of a [window]-metre stretch at the two ends of the band.
  double coachSec(double window) => coachLapSec * window / lapMeters;
  double evenSec(double window) => evenLapSec * window / lapMeters;

  PaceZone zone(int ms, double window) => ms < coachSec(window) * 1000 * (1 - tolerance)
      ? PaceZone.faster
      : (ms > evenSec(window) * 1000 * (1 + tolerance) ? PaceZone.slower : PaceZone.inside);

  static RunTarget _of(PetExam exam, PetGender gender, EventRule rule, int seconds, {bool inclusive = true, int? marks}) => RunTarget(
        seconds: seconds,
        inclusive: inclusive,
        meters: rule.distanceMeters!,
        marks: marks,
        coachLapSec: _directorLap(exam, gender, seconds) ?? (seconds * lapMeters / rule.distanceMeters! * coachShare).round(),
      );

  /// What the student can choose, hardest first: the bands of a scored exam; for a pass/fail exam the limit and two
  /// harder times (15 s apart for 1600 m, a minute for 5 km).
  static List<RunTarget> choices(PetExam exam, PetGender gender, EventRule rule) {
    if (rule.scored) {
      return [for (final b in rule.bands) _of(exam, gender, rule, b.limit.round(), inclusive: b.inclusive, marks: b.marks)];
    }
    final limit = rule.passBand.limit.round(), step = limit < 540 ? 15 : (limit / 24 / 15).round() * 15;
    return [for (var i = 2; i >= 0; i--) _of(exam, gender, rule, limit - i * step, inclusive: i > 0 || rule.passBand.inclusive)];
  }

  /// The best band of a scored exam, the limit of a pass/fail one.
  static RunTarget defaultFor(PetExam exam, PetGender gender, EventRule rule) {
    final all = choices(exam, gender, rule);
    return rule.scored ? all.first : all.last;
  }

  /// The saved choice, if it is still one of the [choices]; otherwise the default.
  static RunTarget pick(PetExam exam, PetGender gender, EventRule rule, int? seconds) =>
      choices(exam, gender, rule).where((t) => t.seconds == seconds).firstOrNull ?? defaultFor(exam, gender, rule);

  /// Key under which the host keeps the choice ("sipahi_male").
  static String keyOf(PetExam exam, PetGender gender) => '${exam.id}_${gender.id}';
}
