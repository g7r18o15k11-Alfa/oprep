import 'models.dart';
import 'pet_rules.dart';

enum TipKind {
  /// Reach the next better mark band.
  nextBand,

  /// Currently failing — this much improvement is needed to pass.
  toPass,

  /// Pass/fail event already passed — this is the safety margin.
  margin,
}

/// "How much to improve" for one event. `delta` is seconds (run), inches (jump/throw) or reps.
class PetTip {
  const PetTip({required this.event, required this.kind, required this.delta, required this.gainMarks, this.target, this.wholeFeet = false});
  final PetEvent event;
  final TipKind kind;
  final num delta;
  final int gainMarks;

  /// Value to reach (seconds / inches / reps).
  final num? target;

  /// Shot put only: true when the exam ignores inches ([EventRule.wholeFeet]).
  final bool wholeFeet;
}

class EventScore {
  const EventScore({
    required this.rule,
    required this.value,
    required this.passed,
    required this.marks,
    this.bandIndex,
    this.tip,
  });

  final EventRule rule;
  final num? value;
  final bool passed;
  final int marks;

  /// 0 = best band; null when failing, not entered, or below every band of a [EventRule.zeroBelow] event.
  final int? bandIndex;
  final PetTip? tip;

  PetEvent get event => rule.event;
  bool get entered => value != null;
  int get maxMarks => rule.maxMarks;
}

class PetScore {
  const PetScore({required this.rules, required this.events, required this.tips});
  final ExamPetRules rules;
  final List<EventScore> events;

  /// Sorted: events needed to pass first, then biggest mark gain.
  final List<PetTip> tips;

  int get total => events.fold(0, (s, e) => s + e.marks);
  int get maxTotal => rules.maxTotal;
  bool get scored => rules.scored;

  /// Every event entered.
  bool get complete => events.every((e) => e.entered);

  /// Every event entered and passed (a failed event ends the real PET).
  bool get qualified => complete && events.every((e) => e.passed);
  List<EventScore> get failed => [for (final e in events) if (e.entered && !e.passed) e];

  /// Event most worth training (lowest share of marks / smallest margin; failures first).
  PetEvent? get weakest => PetEngine.weakestOf(this);
}

/// Exam-wise PET rules engine. Pure Dart, no Flutter.
class PetEngine {
  PetEngine._();

  static ExamPetRules rules(PetExam exam, PetGender gender, {PetRegion region = PetRegion.general}) =>
      petRulesFor(exam, gender, region: region);

  static PetScore score(PetExam exam, PetGender gender, PetResults results, {PetRegion region = PetRegion.general}) {
    final r = rules(exam, gender, region: region);
    final evs = [for (final rule in r.events) scoreEvent(rule, results.valueOf(rule.event))];
    final tips = [for (final e in evs) if (e.tip != null && e.tip!.kind != TipKind.margin) e.tip!]
      ..sort((a, b) {
        if (a.kind != b.kind) return a.kind == TipKind.toPass ? -1 : 1;
        return b.gainMarks.compareTo(a.gainMarks);
      });
    return PetScore(rules: r, events: evs, tips: tips);
  }

  /// [EventRule.wholeFeet] only (daroga shot put): 17 ft 6 in → 17 ft (204 in). Every other value stays as measured.
  static num normalize(EventRule rule, num value) => rule.wholeFeet ? (value / 12).floor() * 12 : value;

  static EventScore scoreEvent(EventRule rule, num? raw) {
    if (raw == null) return EventScore(rule: rule, value: null, passed: false, marks: 0);
    final value = normalize(rule, raw);
    int? idx;
    for (var i = 0; i < rule.bands.length; i++) {
      if (rule.bands[i].contains(value, lowerIsBetter: rule.lowerIsBetter)) {
        idx = i;
        break;
      }
    }
    final passed = idx != null || rule.zeroBelow;
    final marks = idx != null && rule.scored ? rule.bands[idx].marks : 0;
    return EventScore(
      rule: rule,
      value: value,
      passed: passed,
      marks: marks,
      bandIndex: idx,
      tip: _tip(rule, value, idx, marks),
    );
  }

  /// Marks / pass for a run time at the exam distance (used by the GPS watch for "marks at this pace").
  static EventScore? runScore(PetExam exam, PetGender gender, double seconds, {PetRegion region = PetRegion.general}) {
    final r = rules(exam, gender, region: region).run;
    return r == null ? null : scoreEvent(r, seconds);
  }

  /// Smallest measurable step: 1 s for runs, 1 inch for jumps/throws, 1 rep for pull-ups.
  static num _target(EventRule rule, Band b) {
    if (b.inclusive) return b.limit;
    return rule.lowerIsBetter ? b.limit - 1 : b.limit + 1;
  }

  /// How much more is needed to reach [band] from [value] (seconds / inches / reps), rounded up.
  static num gapTo(EventRule rule, num value, Band band) {
    final v = normalize(rule, value), t = _target(rule, band);
    return _clean(rule.lowerIsBetter ? v - t : t - v);
  }

  static PetTip? _tip(EventRule rule, num value, int? idx, int marks) {
    if (rule.boolean) {
      return idx == null ? PetTip(event: rule.event, kind: TipKind.toPass, delta: 0, gainMarks: 0) : null;
    }
    num deltaTo(num target) => rule.lowerIsBetter ? value - target : target - value;

    if (idx == null) {
      final b = rule.passBand;
      final t = _target(rule, b);
      return PetTip(event: rule.event, kind: rule.zeroBelow ? TipKind.nextBand : TipKind.toPass, delta: _clean(deltaTo(t)), gainMarks: rule.scored ? b.marks : 0, target: t, wholeFeet: rule.wholeFeet);
    }
    if (!rule.scored) {
      final t = rule.passBand.limit;
      final d = rule.lowerIsBetter ? t - value : value - t;
      return PetTip(event: rule.event, kind: TipKind.margin, delta: _clean(d, up: false), gainMarks: 0, target: t, wholeFeet: rule.wholeFeet);
    }
    if (idx == 0) return null; // already in the top band
    final b = rule.bands[idx - 1];
    final t = _target(rule, b);
    return PetTip(event: rule.event, kind: TipKind.nextBand, delta: _clean(deltaTo(t)), gainMarks: b.marks - marks, target: t, wholeFeet: rule.wholeFeet);
  }

  /// Whole units: round improvements up (safe), margins down (conservative).
  static int _clean(num d, {bool up = true}) {
    final r = d.round();
    if ((d - r).abs() < 1e-6) return r;
    return up ? d.ceil() : d.floor();
  }

  static PetEvent? weakestOf(PetScore s) {
    final entered = [for (final e in s.events) if (e.entered && !e.rule.boolean) e];
    if (entered.isEmpty) return null;
    final failing = [for (final e in entered) if (!e.passed) e];
    if (failing.isNotEmpty) {
      // the failing event that is furthest (relative) from passing
      failing.sort((a, b) => _relGap(b).compareTo(_relGap(a)));
      return failing.first.event;
    }
    if (s.scored) {
      final scored = [for (final e in entered) if (e.rule.scored) e]
        ..sort((a, b) => (a.marks / a.maxMarks).compareTo(b.marks / b.maxMarks));
      if (scored.isEmpty) return null;
      // all full marks → nothing weak
      if (scored.first.marks == scored.first.maxMarks) return null;
      return scored.first.event;
    }
    entered.sort((a, b) => _relGap(b).compareTo(_relGap(a)));
    return entered.first.event;
  }

  /// Positive = worse. Relative distance to the pass standard.
  static double _relGap(EventScore e) {
    final limit = e.rule.passBand.limit;
    final v = e.value!.toDouble();
    return e.rule.lowerIsBetter ? (v - limit) / limit : (limit - v) / limit;
  }
}
