// The spoken running coach: what is said during a run, and when. Pure logic on top of [RunTracker]; every line is read
// by the phone's own voice or joined from recorded clips (coach_clips.dart).

import 'dart:math' as math;

import 'format.dart';
import 'pet_engine.dart';
import 'pet_rules.dart';
import 'run_target.dart';
import 'run_tracker.dart';
import 'strings.dart';

/// The name the coach calls: the first word of [raw], only if it is made of letters (any script). Anything else
/// (digits, emoji, dots, empty) → null, and the coach speaks without a name.
String? coachNameOf(String? raw) {
  final first = (raw ?? '').trim().split(RegExp(r'\s+')).first;
  // U+200C / U+200D join letters inside some Hindi spellings
  return RegExp(r'^\p{L}[\p{L}\p{M}\u200C\u200D]*$', unicode: true).hasMatch(first) ? first : null;
}

/// Score of a projected finish time. Whole seconds, rounded up, so the time shown or spoken, the marks and the lit box
/// always agree (5:40.4 shows as 5:41, which is past "5:40 तक").
EventScore projectedScore(EventRule rule, double seconds) => PetEngine.scoreEvent(rule, (seconds - 1e-6).ceil());

/// How many words a number has when read aloud: 28 → 1 in Hindi (अट्ठाईस), 2 in English; 1200 → 4 (एक हज़ार दो सौ).
int spokenNumberWords(int n, {required bool en}) {
  var words = 0;
  for (final unit in const [1000, 100]) {
    if (n >= unit) {
      words += spokenNumberWords(n ~/ unit, en: en) + 1;
      n %= unit;
    }
  }
  if (n == 0) return math.max(words, 1);
  return words + (en && n > 20 && n % 10 != 0 ? 2 : 1);
}

/// Estimated time (ms) the phone's voice needs for [text] at its normal rate: words (numbers as they are read) at 3.0 a
/// second in Hindi and 2.8 in English, 0.25 s per sentence, 0.15 s per comma and 0.4 s until the voice starts.
int speechMs(String text, String lang) {
  final en = lang == 'en';
  var words = 0;
  for (final x in RegExp(r"\d+|[\p{L}\p{M}'\u200C\u200D]+", unicode: true).allMatches(text)) {
    final n = int.tryParse(x[0]!);
    words += n == null ? 1 : spokenNumberWords(n, en: en);
  }
  int count(String p) => RegExp(p).allMatches(text).length;
  return (400 + words * 1000 / (en ? 2.8 : 3.0) + count('[।.?]') * 250 + count(',') * 150).round();
}

/// What a line is, and how much it matters ([RunCoach._maySay]).
enum _Kind {
  cheer(0),
  other(1),
  point(1),
  drop(2),
  lap(2),
  alert(3);

  const _Kind(this.rank);
  final int rank;
}

/// What the short clause at the end of a 200 m line says. [none]: nothing (also for a runner who is faster than the
/// band: speeding up is never criticised on its own).
enum PaceVerdict { none, onPlan, keep, cut, tooFast }

typedef PointVerdict = ({PaceVerdict kind, String? line});

/// What decides when to speak during a run.
abstract class RunSpeaker {
  void start({bool countedDown = false});
  void onEvent(RunEvent e);
  void tick();
}

/// Decides what to say. Call [start] once, pass every [RunEvent] to [onEvent] and call [tick] after every GPS point and
/// at least once a second. When lines compete: finish > safety > lap > pace drop > 200 m line > encouragement.
/// At most one line of a kind waits, and an important one does not wait behind a long unimportant one ([_maySay]).
class RunCoach implements RunSpeaker {
  RunCoach({
    required this.rule,
    required this.tracker,
    required this.lang,
    required this.speak,
    String? name,
    this.encourage = true,
    this.bestMs,
    this.target,
    this.variant = 0,
    this.lineMs,
  })  : name = coachNameOf(name),
        _s = PStrings(lang);

  final EventRule rule;
  final RunTracker tracker;
  final String lang;
  final void Function(String text) speak;
  final String? name;

  /// "कोच का हौसला". The safety line is not part of it: it is spoken whenever the voice is on.
  final bool encourage;

  /// Best saved time over this exam's distance, if there is one.
  final int? bestMs;

  /// The finish time the student runs for. null = no lap band: only the table's next level is spoken.
  final RunTarget? target;

  /// Which of the equal cues of a quarter comes first (the number of earlier runs), so that a short race does not have
  /// the same few cues every day.
  final int variant;

  /// The real length of a line that will be played from recorded clips; null (or null for a line) = [speechMs].
  final int? Function(String text)? lineMs;
  final PStrings _s;

  /// A status line every this many metres.
  static const everyMeters = 200.0;

  /// Only the finish line is spoken this close to the finish: it would cut off anything else.
  static const quietMeters = 60.0;

  /// Two lines never start closer than this, however short the first one is.
  static const minGapMs = 8000;

  /// A 200 m line that cannot start this soon after its mark is skipped: the next one is only 200 m away.
  static const maxLateMs = 4000;

  /// The lap line, counted from the crossing (which is known two seconds later).
  static const maxLapLateMs = 8000;

  /// Longest lap line with its clause; a longer one goes without.
  static int maxLapMs(String lang) => lang == 'en' ? 12500 : 10500;

  /// Laps with a number of their own (5 km = 12.5); after that only the 200 m lines speak.
  static const maxLaps = 12;

  /// From this many seconds on a time is not spoken: there is no such clip, and a forecast this far over every limit
  /// says no more than "too late".
  static const maxForecastSec = 41 * 60, maxFinishSec = 41 * 60;

  /// A line that is cut off has at least this much left; a shorter rest is waited for.
  static const minCutMs = 2000;

  /// The step to the next level is worth saying only up to this many seconds per 200 m.
  static const maxStepSec = 6;

  /// Longest 200 m line with its clause ([speechMs]); a longer one uses the shorter "late" wording.
  static int maxPointMs(String lang) => lang == 'en' ? 13500 : 11500;

  /// Encouragement falls midway between two 200 m lines, early in every 400 m lap: 100, 500, 900, 1300 …
  static const firstCheerMeters = 100.0, cheerEveryMeters = 400.0;

  // ---- "too fast": only when two 200 m stretches in a row were this much faster than the coach's lap …
  static const fastShare = .05;

  /// … at most this often in a run, not again within this many metres …
  static const maxFastWarnings = 2, fastEveryMeters = 400.0;

  /// … and never for the last lap. 450 and not 400, because a mile is four laps and 9 m.
  static const fastMinLeft = 450.0;

  // ---- rhythm, from the last four 100 m times. Chosen on simulated GPS noise (test/run_target_test.dart). With
  // the slow 2–3 m drift of an open ground an even run is called unsteady in under 1 of 100 checks and a real ±9 % seesaw
  // in about 8 of 10; with noise twice as nervous (trees, buildings) in 3–11 of 100. To be tuned on the field.
  /// Unsteady: slowest and fastest 100 m differ by more than this share of their mean …
  static const unsteadySpread = .12;

  /// … and the pace turned (faster, slower, faster), each turn by at least this share. A steady fade or build-up does not turn.
  static const swingShare = .10;

  /// Steady: all four within this share.
  static const steadySpread = .06;
  static const rhythmEveryMeters = 600.0, praiseEveryMeters = 800.0;

  /// A runner slower than [crawlMps] gets the safety line and no push until faster than [recoverMps].
  static const crawlMps = 1.5, recoverMps = 2.0;

  /// The coach's cues by quarter of the distance (a lap of 1600 m / 1 mile).
  static const quarterCues = [
    ['v_c_own', 'v_c_early1', 'v_c_early2', 'v_c_early3'],
    ['v_c_nose', 'v_c_upright', 'v_c_sync'],
    ['v_c_catch', 'v_c_arms_fast', 'v_c_fold', 'v_c_good', 'v_c_can'],
    ['v_c_power', 'v_c_hold', 'v_c_pass'],
  ];

  /// Cues in a quarter that take turns from run to run; the others keep their place behind them.
  static const _turns = [1, 3, 3, 3];

  static int gapMs(String text, String lang) => math.max(minGapMs, speechMs(text, lang));

  int _ms(String text) => lineMs?.call(text) ?? speechMs(text, lang);
  int _gapMs(String text) => math.max(minGapMs, _ms(text));

  /// The next ordinary line may start; the voice is really silent.
  int _freeAtMs = 0, _silentAtMs = 0;
  _Kind _lastKind = _Kind.other;
  LapEvent? _lap;
  bool _notTrackDue = false;
  bool _fullSaid = false;
  int? _pointLevel;
  CheckpointEvent? _point;
  PaceDropEvent? _drop;
  /// The vehicle line is waiting for the voice; after it the coach is silent for the rest of the run.
  bool _vehicleDue = false;
  bool _crawling = false, _dropToFail = false, _safetySaid = false;
  final Set<String> _used = {};
  int _cheers = 0;
  double _lastSlot = 0;
  PointVerdict _verdict = (kind: PaceVerdict.none, line: null);
  bool _unsteady = false, _steady = false;
  double _rhythmAt = double.negativeInfinity, _praiseAt = double.negativeInfinity, _fastAt = double.negativeInfinity;
  int _fastWarnings = 0;

  /// "तीन, दो, एक, दौड़ो!": one number a second, "दौड़ो!" three seconds after the first (clips; the phone's own voice has
  /// its own pace). Then [start] with countedDown: true.
  static String countdown(String lang) => PStrings(lang).t('v_countdown');

  /// [countedDown]: "दौड़ो!" was the start signal, no second one.
  @override
  void start({bool countedDown = false}) {
    if (!countedDown) _say(name == null ? _s.t('v_start') : _s.f('v_start_name', {'n': name!}));
  }

  void _say(String text, [_Kind kind = _Kind.other]) {
    _freeAtMs = tracker.elapsedMs + _gapMs(text);
    _silentAtMs = tracker.elapsedMs + _ms(text);
    _lastKind = kind;
    speak(text);
  }

  bool get _busy => tracker.elapsedMs < _freeAtMs;

  /// An ordinary line keeps the distance of [minGapMs]. A lap or an alert starts as soon as the voice is silent, and
  /// cuts off a much less important line that would go on for long: a lap a cheer, an alert also a 200 m line.
  bool _maySay(_Kind kind) {
    final now = tracker.elapsedMs;
    if (now >= _freeAtMs) return true;
    if (kind.rank < _Kind.lap.rank) return false;
    return now >= _silentAtMs || (kind.rank - _lastKind.rank >= 2 && _silentAtMs - now >= minCutMs);
  }

  int _level(EventScore sc) => !sc.passed ? -1 : (rule.scored ? sc.marks : 1);

  @override
  void onEvent(RunEvent e) {
    if (tracker.vehicle && e is! VehicleEvent) {
      // the finish of a ride has no result; only the vehicle line, if it is still waiting
      if (e is FinishEvent) _sayVehicle();
      return;
    }
    switch (e) {
      case VehicleEvent():
        _point = null;
        _drop = null;
        _lap = null;
        _notTrackDue = false;
        _vehicleDue = true;
      case LapEvent():
        if (e.index <= maxLaps) _lap = e;
      case NotTrackEvent():
        _notTrackDue = true;
      case SplitEvent():
        break; // the 200 m line speaks at every kilometre mark
      case PaceDropEvent():
        if (e.level < 0) _dropToFail = true;
        // the 200 m line being spoken right now already says so
        if (_busy && _lastKind == _Kind.point && _pointLevel == e.level) return;
        _drop = e;
      case CheckpointEvent():
        _measure(e);
        // a pace-drop line has just said the same thing
        if (_busy && _lastKind == _Kind.drop) return;
        _point = e;
      case FinishEvent():
        _point = null;
        _drop = null;
        _lap = null;
        _notTrackDue = false;
        _say(_finishText(e.targetTimeMs / 1000));
    }
  }

  void _sayVehicle() {
    if (!_vehicleDue) return;
    _vehicleDue = false;
    _say(_s.t('v_vehicle'), _Kind.alert);
  }

  /// Says the most important waiting line if the voice is free.
  @override
  void tick() {
    if (tracker.vehicle) {
      if (tracker.state == RunState.running && _vehicleDue && _maySay(_Kind.alert)) _sayVehicle();
      return;
    }
    if (tracker.state != RunState.running || tracker.remainingMeters < quietMeters) {
      _point = null; // old numbers after a pause
      _lap = null;
      if (tracker.state != RunState.paused) _drop = null;
      return;
    }
    _watchRunner();
    if (_point case final p? when tracker.elapsedMs - p.atMs > maxLateMs) _point = null;
    if (_lap case final l? when tracker.elapsedMs - l.atMs > maxLapLateMs) _lap = null;
    if (_unwell && !_safetySaid && _maySay(_Kind.alert)) {
      _safetySaid = true;
      return _say(_s.t('v_safety'), _Kind.alert);
    }
    if (_notTrackDue && _maySay(_Kind.lap)) {
      _notTrackDue = false;
      return _say(_s.t('v_not_track'), _Kind.lap);
    }
    if (_lap case final l? when _maySay(_Kind.lap)) {
      _lap = null;
      if (_sayLap(l)) return;
    }
    if (_busy) return;
    if (_dropText() case final text?) {
      _point = null;
      return _say(text, _Kind.drop);
    }
    if (_point case final p?) {
      _point = null;
      final sc = projectedScore(rule, p.projectedSec);
      final fast = _fullSaid && !_crawling && _verdict.kind == PaceVerdict.tooFast;
      if (fast) {
        _fastWarnings++;
        _fastAt = p.meters;
      }
      final text = pointText(rule, lang, p, full: !_fullSaid, push: !_crawling, verdict: target == null ? null : _verdict, ms: _ms);
      _fullSaid = true;
      _pointLevel = _level(sc);
      return _say(text, _Kind.point);
    }
    if (encourage && !_unwell) _cheer();
  }

  /// The lap and the 200 m line of the same place are one line; a pace drop is in its numbers. false = nothing said.
  bool _sayLap(LapEvent l) {
    var p = _point;
    if (p != null && (p.atMs - l.atMs).abs() > 1500) p = null;
    // as long as the laps are not recorded, the 200 m line of the same place keeps the coach at one voice
    if (_recordedVoice && lineMs!(lapText(rule, lang, l, null)) == null) return false;
    if (p != null) {
      _point = null;
      _drop = null;
      _fullSaid = true;
      _pointLevel = _level(projectedScore(rule, p.projectedSec));
    }
    final verdict = target == null ? null : _verdict;
    final text = lapText(rule, lang, l, p, push: !_crawling, verdict: verdict, ms: _ms);
    if (p != null && verdict?.kind == PaceVerdict.tooFast && text.contains(verdict!.line!)) {
      _fastWarnings++;
      _fastAt = p.meters;
    }
    _say(text, _Kind.lap);
    return true;
  }

  /// "चक्कर 2 पूरा, 1 मिनट 15 सेकंड। पूरी दौड़ 5 मिनट 2 सेकंड, 40 अंक।" [p] = the 200 m mark at the line; null = the lap alone. A clause
  /// only when there is something to change.
  static String lapText(EventRule rule, String lang, LapEvent lap, CheckpointEvent? p, {bool push = true, PointVerdict? verdict, int Function(String text)? ms}) {
    final s = PStrings(lang), sec = (lap.lapMs / 1000).round();
    final time = sec < 60 ? spokenSeconds(s, sec) : (sec % 60 == 0 && sec < 120 ? s.t('v_min_1') : (sec % 60 == 0 ? s.f('v_min_n', {'x': sec ~/ 60}) : spokenTime(s, sec)));
    final head = sec >= maxForecastSec ? s.f('v_lap_long', {'n': lap.index}) : s.f('v_lap', {'n': lap.index, 't': time});
    if (p == null) return head;
    final sc = projectedScore(rule, p.projectedSec);
    if (sc.value! >= maxForecastSec) return '$head ${s.t('v_far_late')}';
    final t = spokenTime(s, sc.value!);
    final status = '$head ${!sc.passed ? s.f('v_lap_late', {'t': t, 'x': _seconds(s, sc.tip!.delta)}) : (rule.scored ? s.f('v_lap_marks', {'t': t, 'm': sc.marks}) : s.f('v_lap_pass', {'t': t}))}';
    final clause = !push
        ? null
        : (verdict == null
            ? (sc.bandIndex == 0 ? null : _stepLine(rule, s, sc, rule.distanceMeters! - p.meters))
            : (verdict.kind == PaceVerdict.cut || verdict.kind == PaceVerdict.tooFast ? verdict.line : null));
    if (clause == null) return status;
    final text = '$status $clause';
    return (ms == null ? speechMs(text, lang) : ms(text)) <= maxLapMs(lang) ? text : status;
  }

  /// The voice plays recorded clips (it knows the length of the coach's plainest line).
  bool get _recordedVoice => lineMs?.call(_s.t('v_start')) != null;

  // ---- safety

  bool get _unwell => _crawling || _dropToFail;

  void _watchRunner() {
    final v = tracker.speedNowMps;
    if (v != null && v < crawlMps && tracker.distance >= 100) _crawling = true;
    if (v != null && v >= recoverMps) _crawling = false;
    if (_dropToFail) {
      // back when the finish is in time again, or at least the pace is the one that passes (the lost time may stay lost)
      final p = tracker.projectedFinishSec, now = tracker.currentSpeedMps;
      if (p != null && projectedScore(rule, p).passed || now != null && now * rule.passBand.limit >= tracker.targetMeters) _dropToFail = false;
    }
  }

  // ---- pace drop

  /// The waiting pace-drop line with the marks of this moment; null if there is none or the pace is back.
  String? _dropText() {
    final e = _drop;
    if (e == null) return null;
    _drop = null;
    final p = tracker.projectedFinishSec;
    final now = p == null ? e.level : _level(projectedScore(rule, p));
    if (now >= e.previousLevel) return null;
    // a seesaw crosses the same limit every 200 m; the rhythm line and the 200 m line say it
    if (now >= 0 && _unsteady) return null;
    return now < 0 ? _s.t('v_drop_fail') : _s.f('v_drop_marks', {'m': now});
  }

  // ---- pace and rhythm, measured at every 200 m mark

  void _measure(CheckpointEvent e) {
    final before = tracker.windowMs(everyMeters, at: e.meters - everyMeters);
    if (target case final g?) {
      final mayWarn = _fastWarnings < maxFastWarnings && e.meters - _fastAt >= fastEveryMeters;
      _verdict = verdictOf(rule, lang, g, e, beforeMs: before, mayWarn: mayWarn, name: name);
    }
    final four = [for (var i = 3; i >= 0; i--) ?tracker.windowMs(100, at: e.meters - i * 100)];
    _unsteady = isUnsteady(four);
    _steady = isSteady(four);
  }

  static double _spread(List<int> x) => (x.reduce(math.max) - x.reduce(math.min)) * x.length / x.fold(0, (a, b) => a + b);

  /// [four]: the last four 100 m times.
  static bool isSteady(List<int> four) => four.length == 4 && _spread(four) <= steadySpread;

  static bool isUnsteady(List<int> four) {
    if (four.length < 4 || _spread(four) <= unsteadySpread) return false;
    final min = swingShare * four.fold(0, (a, b) => a + b) / four.length;
    // swings: how often the pace really changed direction, small wobbles left out
    var swings = 0, way = 0, low = four.first, high = four.first;
    for (final x in four.skip(1)) {
      low = math.min(low, x);
      high = math.max(high, x);
      if (way != 1 && x - low >= min) {
        way = 1;
        swings++;
        high = x;
      } else if (way != -1 && high - x >= min) {
        way = -1;
        swings++;
        low = x;
      }
      if (way == 1) low = high;
      if (way == -1) high = low;
    }
    return swings >= 2;
  }

  bool _muchFaster(int? ms, double window) => ms != null && _isMuchFaster(target!, ms, window);
  static bool _isMuchFaster(RunTarget g, int ms, double window) => ms < g.coachSec(window) * 1000 * (1 - fastShare);

  /// The clause of the 200 m line of [e] for a runner with [target]. [beforeMs] = the 200 m before these.
  static PointVerdict verdictOf(EventRule rule, String lang, RunTarget target, CheckpointEvent e, {int? beforeMs, bool mayWarn = true, String? name}) {
    final s = PStrings(lang), k = everyMeters.round();
    const none = (kind: PaceVerdict.none, line: null);
    final sc = projectedScore(rule, e.projectedSec), left = target.meters - e.meters;
    final meets = sc.value! <= target.lastSecond;
    switch (target.zone(e.lastMs, everyMeters)) {
      case PaceZone.faster:
        // someone who is still making up lost time is not told off either
        final warn = mayWarn && meets && left >= fastMinLeft && beforeMs != null && _isMuchFaster(target, e.lastMs, everyMeters) && _isMuchFaster(target, beforeMs, everyMeters);
        if (!warn) return none;
        final line = s.f('v_v_fast', {'s': _seconds(s, target.coachSec(everyMeters).round())});
        return (kind: PaceVerdict.tooFast, line: _call(s, name, line));
      case PaceZone.inside:
        // The 2 % are for the error of one measurement. Twice in a row over the even pace is no error: without this a
        // steady 5:05 would hear "rhythm is fine" all the way and miss "under 5:00" by five seconds.
        final even = target.evenSec(everyMeters) * 1000;
        final over = e.lastMs > even && beforeMs != null && beforeMs > even;
        if (meets || (sc.passed && !over)) return (kind: PaceVerdict.onPlan, line: s.t('v_v_ok'));
      case PaceZone.slower:
        // seconds in hand from before still carry this pace to the target
        if (meets) return (kind: PaceVerdict.keep, line: s.t('v_keep'));
    }
    if (left < everyMeters) return none;
    final x = ((sc.value! - target.lastSecond) * everyMeters / left - 1e-9).ceil();
    if (x <= maxStepSec) {
      final step = {'k': k, 'x': _seconds(s, x)};
      final line = rule.scored
          ? s.f('v_p2_step_marks', {...step, 'm': target.marks!})
          : s.f(target.seconds == rule.passBand.limit ? 'v_p2_step_pass' : 'v_p2_step_goal', step);
      return (kind: PaceVerdict.cut, line: line);
    }
    // out of reach: the next level of the table, if that one is not
    final next = _stepLine(rule, s, sc, left);
    return next == null ? none : (kind: PaceVerdict.cut, line: next);
  }

  // ---- the 200 m line

  static String _seconds(PStrings s, num n) => n < 100 ? spokenSeconds(s, n) : spokenTime(s, n);

  /// Seconds to gain on every 200 m still to run to reach the next level; null = none, or too much to ask.
  static int? _stepSec(EventRule rule, EventScore sc, double remaining) {
    final tip = sc.tip;
    if (tip == null || tip.kind == TipKind.margin || remaining < everyMeters) return null;
    final x = (tip.delta * everyMeters / remaining - 1e-9).ceil();
    return x <= maxStepSec ? x : null;
  }

  static String? _stepLine(EventRule rule, PStrings s, EventScore sc, double remaining) {
    final x = _stepSec(rule, sc, remaining);
    if (x == null) return null;
    final step = {'k': everyMeters.round(), 'x': _seconds(s, x)};
    return sc.passed ? s.f('v_p2_step_marks', {...step, 'm': sc.marks + sc.tip!.gainMarks}) : s.f('v_p2_step_pass', step);
  }

  /// [full] = the first one of a run: it says what the numbers are measured from, and nothing else. [push] false = without
  /// the clause at the end. The clause is that of [verdict]; without one (no target) the step to the table's next level.
  /// [ms] = the length of a line; without it [speechMs].
  static String pointText(EventRule rule, String lang, CheckpointEvent e, {required bool full, bool push = true, PointVerdict? verdict, int Function(String text)? ms}) {
    final s = PStrings(lang), p = full ? 'v_p1' : 'v_p2', k = everyMeters.round();
    final sc = projectedScore(rule, e.projectedSec), last = (e.lastMs / 1000).round();
    if (sc.value! >= maxForecastSec || last >= maxForecastSec) return '${s.f('v_mark', {'d': e.meters.round()})} ${s.t('v_far_late')}';
    final args = {'d': e.meters.round(), 'k': k, 's': _seconds(s, last), 't': spokenTime(s, sc.value!)};
    final status = !sc.passed
        ? s.f('${p}_late', {...args, 'x': _seconds(s, sc.tip!.delta)})
        : (rule.scored ? s.f('${p}_marks', {...args, 'm': sc.marks}) : s.f('${p}_pass', args));
    // the first line only explains where the numbers come from; the step to the next level starts at the next mark
    if (!push || full) return status;
    if (verdict == null) {
      final step = sc.bandIndex == 0 ? s.t('v_keep') : _stepLine(rule, s, sc, rule.distanceMeters! - e.meters);
      return step == null ? status : '$status $step';
    }
    if (verdict.line == null) return status;
    final text = '$status ${verdict.line}';
    int length(String x) => ms == null ? speechMs(x, lang) : ms(x);
    if (sc.passed || length(text) <= maxPointMs(lang)) return text;
    // late by more than a minute at "1200 मीटर": the numbers alone; the advice comes again at the next marks
    final short = '${s.f('v_p2_late_short', {...args, 'x': _seconds(s, sc.tip!.delta)})} ${verdict.line}';
    return length(short) <= maxPointMs(lang) ? short : status;
  }

  /// "आवाज़ परखें": the 400 m line of an even run that ends exactly on the first limit that still counts ("5:20 तक").
  static String sample(EventRule rule, String lang) {
    final sec = rule.bands.firstWhere((b) => b.inclusive, orElse: () => rule.passBand).limit;
    final per = sec * 1000 * everyMeters / rule.distanceMeters!;
    final e = CheckpointEvent(meters: 2 * everyMeters, atMs: (2 * per).round(), lastMs: per.round(), projectedSec: sec);
    return PStrings(lang).f('v_test', {'line': pointText(rule, lang, e, full: false)});
  }

  // ---- encouragement

  void _cheer() {
    final d = tracker.distance, left = tracker.remainingMeters;
    if (left <= everyMeters) {
      // not much later than the 200 m to go that it speaks of
      if (left >= everyMeters / 2 && _used.add('v_c_final')) _say(_named(_s.f('v_c_final', {'k': everyMeters.round()})));
      return;
    }
    final slot = firstCheerMeters + cheerEveryMeters * ((d - firstCheerMeters) / cheerEveryMeters).floor();
    // the last 200 m have their own line
    if (slot < firstCheerMeters || slot <= _lastSlot || d - slot > 50 || rule.distanceMeters! - everyMeters <= slot) return;
    final (key, line) = _cheerLine(slot) ?? ('', '');
    if (key.isEmpty) return;
    // about every other one with the name; the praise for a steady rhythm always has it
    final text = _cheers.isOdd && key != _praise ? _named(line) : line;
    // only if it is over before the next 200 m line
    final v = tracker.currentSpeedMps;
    if (v == null || (slot + everyMeters / 2 - d) / v * 1000 < _gapMs(text)) return;
    _lastSlot = slot;
    if (key == _rhythm) {
      _rhythmAt = slot;
    } else if (key == _praise) {
      _praiseAt = slot;
    } else {
      _used.add(key);
    }
    _cheers++;
    _say(text, _Kind.cheer);
  }

  /// These two may come again in a long run, after their distance.
  static const _rhythm = 'v_c_unsteady', _praise = 'v_c_steady';

  (String, String)? _cheerLine(double slot) {
    final part = slot / rule.distanceMeters!, quarter = (part * 4).floor().clamp(0, 3);
    final p = tracker.projectAt(tracker.distance, everyMeters);
    final sc = p == null ? null : projectedScore(rule, p.projectedSec);
    if (_unsteady && slot - _rhythmAt >= rhythmEveryMeters) return (_rhythm, _s.t(_rhythm));
    if (part >= .25 && sc != null) {
      final best = bestMs;
      final ahead = best == null ? 0 : (best / 1000 - sc.value!).floor();
      if (ahead >= 1 && ahead < maxForecastSec && !_used.contains('v_c_record')) return ('v_c_record', _s.f('v_c_record', {'x': _seconds(_s, ahead)}));
    }
    // the last lap belongs to its own cues: extra power, no slowing down
    if (_steady && quarter < 3 && slot - _praiseAt >= praiseEveryMeters && (sc?.passed ?? false) && _keepsBand) {
      return (_praise, name == null ? _s.t(_praise) : _s.f('v_c_steady_name', {'n': name!}));
    }
    if (part >= .5 && sc != null) {
      final tip = sc.tip;
      if (sc.passed && tip != null && tip.kind == TipKind.nextBand && tip.delta <= 10 && _stepSec(rule, sc, tracker.remainingMeters) != null && !_used.contains('v_c_gain')) {
        return ('v_c_gain', _s.f('v_c_gain', {'x': _seconds(_s, tip.delta), 'g': tip.gainMarks}));
      }
    }
    final cues = quarterCues[quarter], turns = _turns[quarter];
    for (var i = 0; i < cues.length; i++) {
      final k = cues[i < turns ? (i + variant) % turns : i];
      // no praise that the clock contradicts
      if (_used.contains(k) || (k == 'v_c_good' && !(sc?.passed ?? false))) continue;
      return (k, _s.t(k));
    }
    return null;
  }

  /// "Keep exactly this" is said only for a pace that the coach would not correct in either direction.
  bool get _keepsBand {
    final g = target, lap = tracker.last400Ms;
    if (g == null || lap == null || _verdict.kind == PaceVerdict.cut) return false;
    return g.zone(lap, RunTarget.lapMeters) != PaceZone.slower && !_muchFaster(lap, RunTarget.lapMeters);
  }

  String _named(String line) => _call(_s, name, line);

  static String _call(PStrings s, String? name, String line) =>
      name == null ? line : s.f('v_named', {'n': name, 'line': s.en ? line[0].toLowerCase() + line.substring(1) : line});

  // ---- finish

  String _finishText(double sec) {
    final sc = PetEngine.scoreEvent(rule, sec);
    final t = spokenTime(_s, sec);
    final line = !sc.passed
        ? (sec.round() >= maxFinishSec ? _s.t('v_finish_long') : _s.f('v_finish_fail', {'t': t}))
        : (rule.scored ? _s.f('v_finish_marks', {'t': t, 'm': sc.marks}) : _s.f('v_finish_pass', {'t': t}));
    // the cool-down goes in the same utterance: a second line right after the finish would cut the result off
    return '${name == null ? line : _s.f('v_finish_name', {'n': name!, 'line': line})} ${_s.t('v_cool_now')}';
  }
}
