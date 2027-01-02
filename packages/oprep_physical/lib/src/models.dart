// Data models. The host app owns storage: every model has toJson/fromJson.

/// Exams with a physical page. `id` matches the folder name in `content/<exam>/`, except [homeguard]: it is not a
/// study exam of the app (no content folder), only a choice on the physical page.
/// An exam with a physical test. Six are built in; the host may add more from its rules file (rule_book.dart), so this is
/// not an enum. There is one object per id: compare with ==.
class PetExam {
  const PetExam._(this.id);
  final String id;

  static const sipahi = PetExam._('sipahi'),
      daroga = PetExam._('daroga'),
      sscgd = PetExam._('sscgd'),
      agniveer = PetExam._('agniveer'),
      ntpc = PetExam._('ntpc'),
      homeguard = PetExam._('homeguard');
  static const builtIn = [sipahi, daroga, sscgd, agniveer, ntpc, homeguard];

  static final Map<String, PetExam> _more = {};

  /// Built in first, then those of the rules file.
  static List<PetExam> get values => [...builtIn, ..._more.values];

  /// Only for the rules file.
  static PetExam add(String id) => builtIn.where((e) => e.id == id).firstOrNull ?? (_more[id] ??= PetExam._(id));

  static PetExam fromId(String id) => values.firstWhere((e) => e.id == id, orElse: () => throw ArgumentError('unknown exam: $id'));

  @override
  String toString() => 'PetExam.$id';
}

enum PetGender {
  male('male'),
  female('female');

  const PetGender(this.id);
  final String id;

  static PetGender fromId(String id) => id == 'female' || id == 'f' ? PetGender.female : PetGender.male;
}

/// SSC GD has separate race standards for the Ladakh region (info.json → sscgd.pet.race).
enum PetRegion {
  general('general'),
  ladakh('ladakh');

  const PetRegion(this.id);
  final String id;

  static PetRegion fromId(String? id) => id == 'ladakh' ? PetRegion.ladakh : PetRegion.general;
}

enum PetEvent {
  run('run'),
  highJump('high_jump'),
  longJump('long_jump'),
  shotPut('shot_put'),
  pullUps('pull_ups'),
  ditch('ditch'),
  zigzag('zigzag');

  const PetEvent(this.id);
  final String id;

  static PetEvent fromId(String id) => PetEvent.values.firstWhere((e) => e.id == id);
}

/// What the student measured. Jumps/throws in whole inches, run in seconds.
class PetResults {
  const PetResults({
    this.runSeconds,
    this.highJumpInches,
    this.longJumpInches,
    this.shotPutInches,
    this.pullUps,
    this.ditchPassed,
    this.zigzagPassed,
  });

  final double? runSeconds;
  final int? highJumpInches;
  final int? longJumpInches;
  /// Inches. Exams with `EventRule.wholeFeet` (daroga) enter whole feet × 12, and old entries with inches
  /// are floored when scored or shown; Sipahi and Home Guard entries keep their inches.
  final int? shotPutInches;

  /// Whole feet part of the shot put (what daroga counts).
  int? get shotPutFeet => shotPutInches == null ? null : shotPutInches! ~/ 12;
  final int? pullUps;
  final bool? ditchPassed;
  final bool? zigzagPassed;

  /// Reverse of [valueOf]: event → value (bool events: ≥1 = passed).
  factory PetResults.fromValues(Map<PetEvent, num> v) => PetResults(
        runSeconds: v[PetEvent.run]?.toDouble(),
        highJumpInches: v[PetEvent.highJump]?.toInt(),
        longJumpInches: v[PetEvent.longJump]?.toInt(),
        shotPutInches: v[PetEvent.shotPut]?.toInt(),
        pullUps: v[PetEvent.pullUps]?.toInt(),
        ditchPassed: v[PetEvent.ditch] == null ? null : v[PetEvent.ditch]! >= 1,
        zigzagPassed: v[PetEvent.zigzag] == null ? null : v[PetEvent.zigzag]! >= 1,
      );

  /// [other]'s entered events win; everything else stays as it was.
  PetResults merge(PetResults other) =>
      PetResults.fromValues({for (final e in PetEvent.values) e: ?(other.valueOf(e) ?? valueOf(e))});

  PetResults withoutRun() => PetResults.fromValues({for (final e in PetEvent.values) if (e != PetEvent.run) e: ?valueOf(e)});

  /// Numeric value of an event (bool events → 1/0), or null when not entered.
  num? valueOf(PetEvent e) => switch (e) {
        PetEvent.run => runSeconds,
        PetEvent.highJump => highJumpInches,
        PetEvent.longJump => longJumpInches,
        PetEvent.shotPut => shotPutInches,
        PetEvent.pullUps => pullUps,
        PetEvent.ditch => ditchPassed == null ? null : (ditchPassed! ? 1 : 0),
        PetEvent.zigzag => zigzagPassed == null ? null : (zigzagPassed! ? 1 : 0),
      };

  Map<String, dynamic> toJson() => {
        if (runSeconds != null) 'run_s': runSeconds,
        if (highJumpInches != null) 'hj_in': highJumpInches,
        if (longJumpInches != null) 'lj_in': longJumpInches,
        if (shotPutInches != null) 'sp_in': shotPutInches,
        if (pullUps != null) 'pull_ups': pullUps,
        if (ditchPassed != null) 'ditch': ditchPassed,
        if (zigzagPassed != null) 'zigzag': zigzagPassed,
      };

  factory PetResults.fromJson(Map<String, dynamic> j) => PetResults(
        runSeconds: (j['run_s'] as num?)?.toDouble(),
        highJumpInches: (j['hj_in'] as num?)?.toInt(),
        longJumpInches: (j['lj_in'] as num?)?.toInt(),
        shotPutInches: (j['sp_in'] as num?)?.toInt(),
        pullUps: (j['pull_ups'] as num?)?.toInt(),
        ditchPassed: j['ditch'] as bool?,
        zigzagPassed: j['zigzag'] as bool?,
      );
}

/// One weekly PET self-test (Monday is test day — the host decides when entry is open).
/// The score is NOT stored: compute it with `PetEngine.score` so rule updates apply to history.
class PetTestEntry {
  const PetTestEntry({
    required this.date,
    required this.exam,
    required this.gender,
    required this.results,
    this.region = PetRegion.general,
    this.runAt,
  });

  final DateTime date;
  final PetExam exam;
  final PetGender gender;
  final PetRegion region;
  final PetResults results;

  /// When the run time was entered (null in old entries) — orders it against GPS runs of the same day.
  final DateTime? runAt;

  PetTestEntry withResults(PetResults r, {DateTime? runAt}) =>
      PetTestEntry(date: date, exam: exam, gender: gender, region: region, results: r, runAt: runAt ?? this.runAt);

  /// Same day's entry with [other]'s measurements laid over this one's.
  PetTestEntry mergedWith(PetTestEntry other) =>
      withResults(results.merge(other.results), runAt: other.results.runSeconds == null ? null : other.runAt);

  Map<String, dynamic> toJson() => {
        'date': _day(date),
        'exam': exam.id,
        'gender': gender.id,
        if (region != PetRegion.general) 'region': region.id,
        'results': results.toJson(),
        if (runAt != null) 'run_at': runAt!.toIso8601String(),
      };

  factory PetTestEntry.fromJson(Map<String, dynamic> j) => PetTestEntry(
        date: DateTime.parse(j['date'] as String),
        exam: PetExam.fromId(j['exam'] as String),
        gender: PetGender.fromId(j['gender'] as String),
        region: PetRegion.fromId(j['region'] as String?),
        results: PetResults.fromJson((j['results'] as Map).cast<String, dynamic>()),
        runAt: DateTime.tryParse('${j['run_at']}'),
      );
}

/// A finished GPS run.
/// What a run was for. Only a [test] gets marks and counts for bests, charts and targets.
enum RunKind { test, practice, rhythm, easy, tempo }

class RunSession {
  const RunSession({
    required this.startedAt,
    required this.exam,
    required this.gender,
    required this.targetMeters,
    required this.distanceMeters,
    required this.elapsedMs,
    required this.reachedTarget,
    this.targetTimeMs,
    this.splitsMs = const [],
    this.splitMeters = 1000,
    this.route = const [],
    this.routeMeters = const [],
    this.lapsMs = const [],
    this.targetSec,
    this.marks,
    this.passed,
    this.vehicle = false,
    this.kind = RunKind.test,
    this.partsMs = const [],
  });

  /// Clock at one, two and three quarters of the distance; empty in older and unfinished runs.
  final List<int> partsMs;

  final RunKind kind;

  /// A run of the exam's own test, on foot.
  bool get counts => kind == RunKind.test && !vehicle;

  final DateTime startedAt;
  final PetExam exam;
  final PetGender gender;

  /// Exam distance (auto-stop point).
  final double targetMeters;
  final double distanceMeters;
  final int elapsedMs;

  /// Time at which the exam distance was crossed (interpolated), when reached.
  final int? targetTimeMs;
  final bool reachedTarget;

  /// Cumulative elapsed time at each full split (e.g. every 1000 m).
  final List<int> splitsMs;
  final double splitMeters;

  /// Route as metres east/north of the start point (no map tiles needed).
  final List<List<double>> route;

  /// Distance run at each point of [route]; empty in runs saved before the result card.
  final List<double> routeMeters;

  /// Cumulative elapsed time at each full 400 m lap; empty in runs saved before the result card.
  final List<int> lapsMs;

  /// The target finish time the student ran for (RunTarget.seconds); null in runs saved before the result card.
  final int? targetSec;

  /// Marks for the exam run at `targetTimeMs` (scored exams), null otherwise.
  final int? marks;
  final bool? passed;

  /// Ridden, not run (RunTracker.vehicleRules): kept in the history, but no marks, no best, no chart, no sharing.
  final bool vehicle;

  String get id => startedAt.millisecondsSinceEpoch.toString();

  /// Average pace in seconds per km (null for very short runs).
  double? get paceSecPerKm => distanceMeters < 50 ? null : elapsedMs / 1000 / (distanceMeters / 1000);

  Map<String, dynamic> toJson() => {
        'started': startedAt.toIso8601String(),
        'exam': exam.id,
        'gender': gender.id,
        'target_m': targetMeters,
        'dist_m': double.parse(distanceMeters.toStringAsFixed(1)),
        'elapsed_ms': elapsedMs,
        if (targetTimeMs != null) 'target_ms': targetTimeMs,
        'reached': reachedTarget,
        'splits_ms': splitsMs,
        'split_m': splitMeters,
        'route': [for (final p in route) [double.parse(p[0].toStringAsFixed(1)), double.parse(p[1].toStringAsFixed(1))]],
        if (routeMeters.isNotEmpty) 'route_m': [for (final m in routeMeters) m.round()],
        if (lapsMs.isNotEmpty) 'laps_ms': lapsMs,
        if (kind != RunKind.test) 'kind': kind.name,
        if (partsMs.isNotEmpty) 'parts_ms': partsMs,
        if (targetSec != null) 'target_s': targetSec,
        if (marks != null) 'marks': marks,
        if (passed != null) 'passed': passed,
        if (vehicle) 'vehicle': true,
      };

  factory RunSession.fromJson(Map<String, dynamic> j) => RunSession(
        startedAt: DateTime.parse(j['started'] as String),
        exam: PetExam.fromId(j['exam'] as String),
        gender: PetGender.fromId(j['gender'] as String),
        targetMeters: (j['target_m'] as num).toDouble(),
        distanceMeters: (j['dist_m'] as num).toDouble(),
        elapsedMs: (j['elapsed_ms'] as num).toInt(),
        targetTimeMs: (j['target_ms'] as num?)?.toInt(),
        reachedTarget: j['reached'] as bool? ?? false,
        splitsMs: [for (final x in (j['splits_ms'] as List? ?? const [])) (x as num).toInt()],
        splitMeters: (j['split_m'] as num?)?.toDouble() ?? 1000,
        route: [
          for (final p in (j['route'] as List? ?? const []))
            [((p as List)[0] as num).toDouble(), (p[1] as num).toDouble()]
        ],
        routeMeters: [for (final x in (j['route_m'] as List? ?? const [])) (x as num).toDouble()],
        lapsMs: [for (final x in (j['laps_ms'] as List? ?? const [])) (x as num).toInt()],
        targetSec: (j['target_s'] as num?)?.toInt(),
        marks: (j['marks'] as num?)?.toInt(),
        passed: j['passed'] as bool?,
        vehicle: j['vehicle'] == true,
        partsMs: [for (final x in (j['parts_ms'] as List? ?? const [])) (x as num).toInt()],
        kind: j['kind'] == null ? RunKind.test : RunKind.values.asNameMap()[j['kind']] ?? RunKind.practice,
      );
}

/// One weight measurement (the graph groups them by month).
class WeightEntry {
  const WeightEntry({required this.date, required this.kg});
  final DateTime date;
  final double kg;

  Map<String, dynamic> toJson() => {'date': _day(date), 'kg': kg};
  factory WeightEntry.fromJson(Map<String, dynamic> j) =>
      WeightEntry(date: DateTime.parse(j['date'] as String), kg: (j['kg'] as num).toDouble());
}

/// Body profile for BMI / height–weight checks.
class BodyProfile {
  const BodyProfile({this.heightCm, this.ageYears, this.ageMonths = 0});
  final double? heightCm;
  final int? ageYears;

  /// Extra months beyond [ageYears] (0–11); used for WHO BMI-for-age under 20.
  final int ageMonths;

  int? get totalMonths => ageYears == null ? null : ageYears! * 12 + ageMonths;

  BodyProfile copyWith({double? heightCm, int? ageYears, int? ageMonths}) => BodyProfile(
      heightCm: heightCm ?? this.heightCm, ageYears: ageYears ?? this.ageYears, ageMonths: ageMonths ?? this.ageMonths);

  Map<String, dynamic> toJson() => {
        if (heightCm != null) 'height_cm': heightCm,
        if (ageYears != null) 'age_y': ageYears,
        'age_m': ageMonths,
      };
  factory BodyProfile.fromJson(Map<String, dynamic> j) => BodyProfile(
        heightCm: (j['height_cm'] as num?)?.toDouble(),
        ageYears: (j['age_y'] as num?)?.toInt(),
        ageMonths: (j['age_m'] as num?)?.toInt() ?? 0,
      );
}

/// Personal-best notification sent to the host via `onRecord`.
class PhysicalRecord {
  const PhysicalRecord({
    required this.kind,
    required this.exam,
    required this.value,
    this.previous,
    required this.date,
  });

  /// One of: 'pet_total', 'run_time' (seconds, exam distance), 'high_jump', 'long_jump',
  /// 'shot_put' (inches), 'pull_ups' (count), 'gps_run_time' (seconds at exam distance).
  final String kind;
  final PetExam exam;
  final num value;
  final num? previous;
  final DateTime date;

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'exam': exam.id,
        'value': value,
        if (previous != null) 'previous': previous,
        'date': date.toIso8601String(),
      };
  factory PhysicalRecord.fromJson(Map<String, dynamic> j) => PhysicalRecord(
        kind: j['kind'] as String,
        exam: PetExam.fromId(j['exam'] as String),
        value: j['value'] as num,
        previous: j['previous'] as num?,
        date: DateTime.parse(j['date'] as String),
      );
}

/// The student's own photo of a jump or throw. It belongs to the practice day [date] of [event] in [exam].
class PhotoRef {
  const PhotoRef({required this.exam, required this.event, required this.date, required this.path});
  final PetExam exam;
  final PetEvent event;
  final DateTime date;

  /// The image file. The package needs an absolute path; the host may store a relative one ([withPath]).
  final String path;

  PhotoRef withPath(String path) => PhotoRef(exam: exam, event: event, date: date, path: path);

  Map<String, dynamic> toJson() => {'exam': exam.id, 'event': event.id, 'date': _day(date), 'path': path};
  factory PhotoRef.fromJson(Map<String, dynamic> j) => PhotoRef(
        exam: PetExam.fromId(j['exam'] as String),
        event: PetEvent.fromId(j['event'] as String),
        date: DateTime.parse(j['date'] as String),
        path: j['path'] as String,
      );

  @override
  bool operator ==(Object other) => other is PhotoRef && other.path == path && other.exam == exam && other.event == event && other.date == date;
  @override
  int get hashCode => Object.hash(path, exam, event, date);
}

/// Coin amounts the package suggests to the host through `onCoins`. The host may pass its own.
class PhysicalCoinRules {
  const PhysicalCoinRules({this.petTest = 10, this.runFinished = 10, this.personalBest = 5, this.weightLog = 2});
  final int petTest;
  final int runFinished;
  final int personalBest;
  final int weightLog;
}

String _day(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
