// The spoken running coach: what is said during a run, and when. Pure logic on top of [RunTracker]; every line is read
// by the phone's own voice.

import 'dart:math' as math;

import 'format.dart';
import 'pet_engine.dart';
import 'pet_rules.dart';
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

enum _Kind { other, point, drop }

/// Decides what to say. Call [start] once, pass every [RunEvent] to [onEvent] and call [tick] after every GPS point and
/// at least once a second. When lines compete: finish > safety > pace drop > 200 m line > encouragement.
class RunCoach {
  RunCoach({
    required this.rule,
    required this.tracker,
    required this.lang,
    required this.speak,
    String? name,
    this.encourage = true,
    this.bestMs,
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
  final PStrings _s;

  /// A status line every this many metres.
  static const everyMeters = 200.0;

  /// Only the finish line is spoken this close to the finish: it would cut off anything else.
  static const quietMeters = 60.0;

  /// Two lines never start closer than this, however short the first one is.
  static const minGapMs = 8000;

  /// A 200 m line that cannot start this soon after its mark is skipped: the next one is only 200 m away.
  static const maxLateMs = 4000;

  /// The step to the next level is worth saying only up to this many seconds per 200 m.
  static const maxStepSec = 6;

  /// Encouragement falls midway between two 200 m lines: 300, 700, 1100 …
  static const firstCheerMeters = 300.0, cheerEveryMeters = 400.0;

  /// A runner slower than [crawlMps] gets the safety line and no push until faster than [recoverMps].
  static const crawlMps = 1.5, recoverMps = 2.0;

  static const _early = ['v_c_early1', 'v_c_early2', 'v_c_early3'];
  static const _middle = ['v_c_can', 'v_c_breath', 'v_c_arms', 'v_c_good', 'v_c_eyes', 'v_c_mouth', 'v_c_fists', 'v_c_steps', 'v_c_back'];

  static int gapMs(String text, String lang) => math.max(minGapMs, speechMs(text, lang));

  int _freeAtMs = 0;
  _Kind _lastKind = _Kind.other;
  bool _fullSaid = false;
  int? _pointLevel;
  CheckpointEvent? _point;
  PaceDropEvent? _drop;
  bool _crawling = false, _dropToFail = false, _safetySaid = false;
  final Set<String> _used = {};
  int _cheers = 0;
  double _lastSlot = 0;

  void start() => _say(name == null ? _s.t('v_start') : _s.f('v_start_name', {'n': name!}));

  void _say(String text, [_Kind kind = _Kind.other]) {
    _freeAtMs = tracker.elapsedMs + gapMs(text, lang);
    _lastKind = kind;
    speak(text);
  }

  bool get _busy => tracker.elapsedMs < _freeAtMs;

  int _level(EventScore sc) => !sc.passed ? -1 : (rule.scored ? sc.marks : 1);

  void onEvent(RunEvent e) {
    switch (e) {
      case SplitEvent():
        break; // the 200 m line speaks at every kilometre mark
      case PaceDropEvent():
        if (e.level < 0) _dropToFail = true;
        // the 200 m line being spoken right now already says so
        if (_busy && _lastKind == _Kind.point && _pointLevel == e.level) return;
        _drop = e;
      case CheckpointEvent():
        // a pace-drop line has just said the same thing
        if (_busy && _lastKind == _Kind.drop) return;
        _point = e;
      case FinishEvent():
        _point = null;
        _drop = null;
        _say(_finishText(e.targetTimeMs / 1000));
    }
  }

  /// Says the most important waiting line if the voice is free.
  void tick() {
    if (tracker.state != RunState.running || tracker.remainingMeters < quietMeters) {
      _point = null; // old numbers after a pause
      if (tracker.state != RunState.paused) _drop = null;
      return;
    }
    _watchRunner();
    if (_point case final p? when tracker.elapsedMs - p.atMs > maxLateMs) _point = null;
    if (_busy) return;
    if (_unwell && !_safetySaid) {
      _safetySaid = true;
      return _say(_s.t('v_safety'));
    }
    if (_dropText() case final text?) {
      _point = null;
      return _say(text, _Kind.drop);
    }
    if (_point case final p?) {
      _point = null;
      final sc = projectedScore(rule, p.projectedSec);
      final text = pointText(rule, lang, p, full: !_fullSaid, push: !_crawling);
      _fullSaid = true;
      _pointLevel = _level(sc);
      return _say(text, _Kind.point);
    }
    if (encourage && !_unwell) _cheer();
  }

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
    return now < 0 ? _s.t('v_drop_fail') : _s.f('v_drop_marks', {'m': now});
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

  /// [full] = the first one of a run: it says what the numbers are measured from, and nothing else. [push] false = without the step to the next level.
  static String pointText(EventRule rule, String lang, CheckpointEvent e, {required bool full, bool push = true}) {
    final s = PStrings(lang), p = full ? 'v_p1' : 'v_p2', k = everyMeters.round();
    final sc = projectedScore(rule, e.projectedSec), last = (e.lastMs / 1000).round();
    final args = {'d': e.meters.round(), 'k': k, 's': _seconds(s, last), 't': spokenTime(s, sc.value!)};
    final status = !sc.passed
        ? s.f('${p}_late', {...args, 'x': _seconds(s, sc.tip!.delta)})
        : (rule.scored ? s.f('${p}_marks', {...args, 'm': sc.marks}) : s.f('${p}_pass', args));
    // the first line only explains where the numbers come from; the step to the next level starts at the next mark
    if (!push || full) return status;
    if (sc.bandIndex == 0) return '$status ${s.t('v_keep')}';
    final x = _stepSec(rule, sc, rule.distanceMeters! - e.meters);
    if (x == null) return status;
    final step = {'k': k, 'x': _seconds(s, x)};
    return '$status ${sc.passed ? s.f('v_p2_step_marks', {...step, 'm': sc.marks + sc.tip!.gainMarks}) : s.f('v_p2_step_pass', step)}';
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
    // the last stretch has its own line
    if (slot < firstCheerMeters || slot <= _lastSlot || d - slot > 50 || rule.distanceMeters! - everyMeters - slot < 300) return;
    final (key, line) = _cheerLine(slot / rule.distanceMeters!) ?? ('', '');
    if (key.isEmpty) return;
    // about every other one with the name
    final text = _cheers.isOdd ? _named(line) : line;
    // only if it is over before the next 200 m line
    final v = tracker.currentSpeedMps;
    if (v == null || (slot + everyMeters / 2 - d) / v * 1000 < gapMs(text, lang)) return;
    _lastSlot = slot;
    _used.add(key);
    _cheers++;
    _say(text);
  }

  (String, String)? _cheerLine(double part) {
    final p = tracker.projectAt(tracker.distance, everyMeters);
    final sc = p == null ? null : projectedScore(rule, p.projectedSec);
    if (part >= .25 && sc != null) {
      final best = bestMs;
      final ahead = best == null ? 0 : (best / 1000 - sc.value!).floor();
      if (ahead >= 1 && !_used.contains('v_c_record')) return ('v_c_record', _s.f('v_c_record', {'x': _seconds(_s, ahead)}));
      final tip = sc.tip;
      if (part >= .5 && sc.passed && tip != null && tip.delta <= 10 && _stepSec(rule, sc, tracker.remainingMeters) != null && !_used.contains('v_c_gain')) {
        return ('v_c_gain', _s.f('v_c_gain', {'x': _seconds(_s, tip.delta), 'g': tip.gainMarks}));
      }
    }
    for (final k in part < .25 ? _early : _middle) {
      // no praise that the clock contradicts
      if (_used.contains(k) || (k == 'v_c_good' && !(sc?.passed ?? false))) continue;
      return (k, _s.t(k));
    }
    return null;
  }

  String _named(String line) {
    final n = name;
    if (n == null) return line;
    return _s.f('v_named', {'n': n, 'line': _s.en ? line[0].toLowerCase() + line.substring(1) : line});
  }

  // ---- finish

  String _finishText(double sec) {
    final sc = PetEngine.scoreEvent(rule, sec);
    final t = spokenTime(_s, sec);
    final line = !sc.passed
        ? _s.f('v_finish_fail', {'t': t})
        : (rule.scored ? _s.f('v_finish_marks', {'t': t, 'm': sc.marks}) : _s.f('v_finish_pass', {'t': t}));
    // the cool-down goes in the same utterance: a second line right after the finish would cut the result off
    return '${name == null ? line : _s.f('v_finish_name', {'n': name!, 'line': line})} ${_s.t('v_cool_now')}';
  }
}
