// The coach of ALFA PET कोच: few words, the director's rhythm, and a pull at the end.
//
// What is said where follows live_cues.py of the coach's own data (test/test_coach_test.dart runs both side by side).
// Two phases: rhythm first; then the pull (boys the last 400 m, girls the last 200 m). One line at a time; a line that
// comes too late is left out, it never waits in a queue.

import 'dart:math' as math;

import 'coach_words.g.dart';
import 'format.dart';
import 'models.dart';
import 'pet_engine.dart';
import 'pet_rules.dart';
import 'run_coach.dart';
import 'run_settings.dart';
import 'run_target.dart';
import 'run_tracker.dart';
import 'strings.dart';

/// A line that is due at [at] metres; [v] = the numbers in it.
typedef Cue = ({int at, String id, Map<String, int> v});

/// A run of one distance with its lap goal. All times in seconds.
class CuePlan {
  const CuePlan({
    required this.dist,
    required this.girl,
    required this.lap,
    required this.goal,
    required this.limit,
    this.homeGuard = false,
    this.solo = false,
    this.record = false,
    this.pain = false,
    this.shin = false,
    this.raceNo = 0,
    this.lineTimes = false,
    this.every = 200,
    this.marksAt = const [],
    this.planned,
  });

  /// Whole 200 m only: a mile counts as 1600 m.
  final int dist;
  final bool girl;

  /// The lap in rhythm.
  final double lap;
  final double goal, limit;

  /// The girls' 800 m before the jumps: only pass, keep the strength.
  final bool homeGuard;

  /// Alone on the track; [record] = there is an older run to beat.
  final bool solo, record;

  /// Pain was reported: nothing that pushes. [shin]: an open shin injury, no pushing off the toes.
  final bool pain, shin;
  final int raceNo;

  /// Times are taken at a line, not from GPS.
  final bool lineTimes;
  final int every;

  /// (last second that still gets them, marks), best first: only for the girls' 1000 m.
  final List<(int, int)> marksAt;

  /// The clock the plan shows at a distance. null = the rhythm all the way.
  final double Function(int m)? planned;

  double plan(int m) => planned?.call(m) ?? lap * m / 400;
  static int _r(double x) => (x + .5).floor();

  /// [s] = the first 200 m of this lap.
  (String, int)? slow(double s, {bool line = false}) {
    final p = lap / 2, pct = (s / p - 1) * 100;
    if (pct < (line ? 3 : 5)) return null;
    if (pct >= 20) return ('slow_far', 0);
    final next = [lap - s, .95 * p, .88 * s, s - 10].reduce(math.max), need = (s - next + .5).floor();
    if (need < 3) return null;
    return (s + next <= lap + 1 ? 'slow_fix' : 'slow_back', need);
  }

  Cue _status(int m, double t) {
    final d = ((t - plan(m)).abs() + .5).floor();
    return (at: m, id: d <= 1 ? 'on_time' : (t < plan(m) ? 'ahead' : 'behind'), v: {if (d > 1) 'd': d});
  }

  Cue _slowCue(int m, (String, int) x, double s) => (at: m, id: x.$1, v: x.$1 == 'slow_far' ? const {} : {'t': _r(s), 'p': _r(lap / 2), 'late': _r(2 * s - lap)});

  static const _takeOver = [160, 125, 90, 55, 25], _last = [200, 165, 130, 95, 60, 25];
  List<Cue> get _pullGirl => [for (final a in _takeOver) if (!(a == 55 && shin)) (at: dist - a, id: 'takeover:$a', v: const {})];

  Cue _takeOverFirst(double t) {
    if (dist == 1000) {
      for (final (last, marks) in marksAt) {
        final need = last - _r(t);
        if (need >= .95 * _r(t) / 4) return (at: dist - 200, id: 'takeover:marks', v: {'need': need, 'marks': marks});
      }
    }
    return (at: dist - 200, id: solo ? (record ? 'takeover:solo' : 'takeover:solo_first') : 'takeover:target', v: const {});
  }

  /// The lines that follow from the [clock] at [m] (a multiple of 200), as if the coach spoke every 200 m.
  List<Cue> _base(int m, Map<int, double> clock) {
    final t = clock[m]!, left = dist - m;
    Cue c(String id, [Map<String, int> v = const {}, int? at]) => (at: at ?? m, id: id, v: v);
    if (homeGuard) {
      final l = (limit - t).floor();
      if (m == 200) {
        final x = slow(t, line: lineTimes);
        return [t < 60 ? c('h_fast') : (x != null ? _slowCue(m, x, t) : _status(m, t))];
      }
      if (m == 400) {
        return [
          if (t < 120) c('h_fast') else if (t <= 135) c('h_400', {'lap': _r(t)}) else if (limit - t >= 90) c('h_400_late', {'left': l}) else c('slow_far'),
        ];
      }
      if (t <= 220) return [c('h_600', {'left': l})];
      if (pain) return [c('calm200')];
      return [l >= 45 ? c('takeover:late800', {'left': l}) : c('takeover:target'), ..._pullGirl];
    }
    if (left == 200) {
      if (pain) return [c('calm200')];
      if (girl) return [_takeOverFirst(t), ..._pullGirl];
      return [for (final a in _last) c('last200:$a', const {}, dist - a)];
    }
    if (m % 400 == 200) {
      final s = t - (clock[m - 200] ?? 0), x = slow(s, line: lineTimes || dist == 1000);
      if (x != null) return [_slowCue(m, x, s)];
      if (m == 200 && s < .95 * lap / 2) return [c('fast200')];
      if (dist == 1000) return [c(m == 200 ? 'half_1000' : 'six_1000', {'t': _r(s)})];
      if (left == 600) return [c('tired')];
      if (m == 600) {
        final form = raceNo.isEven || shin || pain ? 'form_arms' : 'form_feet';
        return [(t - plan(m)).abs() <= 1.5 ? c(form) : _status(m, t)];
      }
      return [_status(m, t)];
    }
    final last = t - (clock[m - 400] ?? 0), v = {'lap': _r(last)};
    if (left == 400 && dist != 1000) {
      final best = [for (var k = 400; k <= m; k += 400) clock[k]! - (clock[k - 400] ?? 0)].reduce(math.min);
      final late = pain || t - plan(m) < 3 ? null : _lastLap(t, best);
      return [
        if (late != null) c(late.$1, {'left': late.$2}) else c(pain ? 'lap_on' : (girl ? 'lap4_f' : 'lap4'), v),
        if (!girl && !pain) ...[c('pull_arms', const {}, dist - 320), if (!shin) c('pull_bound', const {}, dist - 255)],
      ];
    }
    if (left == 800 && !girl && !pain) return [c(solo ? (record ? 'lap3_solo' : 'lap3_solo_first') : 'lap3', v)];
    return [
      if (last <= lap - 4) c('lap_fast', {...v, 'next': _r(lap)}) else if (last <= lap * 1.02 + 1) c('lap_on', v) else c('lap_slow', {...v, 'next': _r(lap)}),
    ];
  }

  /// The last lap begins late: the seconds left for the target, or else for passing.
  (String, int)? _lastLap(double t, double best) {
    for (final (id, end) in [('lap4_goal', goal), ('lap4_pass', limit)]) {
      if ((end - t).floor() >= .95 * best) return (id, (end - t).floor());
    }
    return null;
  }

  static const _keep = ['lap3', 'lap4', 'pull_', 'last200', 'takeover', 'calm200', 'h_'];

  /// The lines that follow from the [clock] at [m], a multiple of 100. Times after [m] are not needed.
  List<Cue> at(int m, Map<int, double> clock) {
    if (m <= 0 || m >= dist) return const [];
    if (m % 200 != 0) return every == 100 && m < _statusEnd ? [_status(m, clock[m]!)] : const [];
    final all = _base(m, clock);
    if (every == 200) return all;
    if (every == 400) return [for (final x in all) if (x.at % 400 == 0 || (x.at >= dist - 200 && x.id != 'h_600') || x.id.startsWith('pull_')) x];
    final keep = [for (final x in all) if (_keep.any(x.id.startsWith)) x];
    return [if (!keep.any((x) => x.at == m) && m < _statusEnd) _status(m, clock[m]!), ...keep];
  }

  /// No numbers in the pull.
  int get _statusEnd => dist - (girl || pain ? 200 : 400);

  static const first = (at: 30, id: 'start', v: <String, int>{});

  /// The clock at [m] for a goal [goal] with the rhythm [lap]: the rhythm, then the rest over the last lap (the last
  /// 200 m of 1000 m), a little more of it in its second half.
  static double planAt(int m, {required int dist, required double lap, required double goal}) {
    final tail = dist % 400 == 200 ? 200 : 400, from = dist - tail, base = lap * from / 400;
    if (m <= from) return lap * m / 400;
    final rest = goal - base;
    if (tail == 200) return base + rest * (m - from) / 200;
    return m <= from + 200 ? base + rest * .475 * (m - from) / 200 : base + rest * (.475 + .525 * (m - from - 200) / 200);
  }
}

class TestCoach implements RunSpeaker {
  TestCoach({
    required this.rule,
    required this.exam,
    required this.gender,
    required this.tracker,
    required this.target,
    required this.lang,
    required this.speak,
    this.mode = TalkMode.coach,
    String? name,
    this.every = 200,
    this.encourage = true,
    bool record = false,
    bool solo = false,
    bool pain = false,
    bool shin = false,
    bool lineTimes = false,
    this.raceNo = 0,
    this.lineMs,
  })  : name = coachNameOf(name),
        _s = PStrings(lang) {
    final dist = (target.meters / 200).round() * 200, goal = math.max(target.seconds - 4, 1).toDouble(), girl = gender != PetGender.male;
    final homeGuard = girl && exam == PetExam.homeguard, lap = target.coachLapSec.toDouble();
    plan = CuePlan(
      dist: dist,
      girl: girl,
      lap: lap,
      goal: goal,
      limit: rule.passBand.limit.toDouble(),
      homeGuard: homeGuard,
      solo: solo,
      record: record,
      pain: pain,
      shin: shin,
      raceNo: raceNo,
      lineTimes: lineTimes,
      every: every,
      marksAt: [if (rule.scored) for (final b in rule.bands) ((b.inclusive ? b.limit : b.limit - 1).round(), b.marks)],
      planned: homeGuard ? null : (m) => CuePlan.planAt(m, dist: dist, lap: lap, goal: goal),
    );
  }

  final EventRule rule;
  final PetExam exam;
  final PetGender gender;
  final RunTracker tracker;
  final RunTarget target;
  final String lang;
  final void Function(String text) speak;
  final TalkMode mode;
  final String? name;
  final int every, raceNo;

  /// false: only the numbers and the turns of the run, no cheering words in the last 200 m.
  final bool encourage;
  final int? Function(String text)? lineMs;
  final PStrings _s;
  late final CuePlan plan;

  final Map<int, double> _clock = {};
  final List<Cue> _due = [CuePlan.first];
  int _next = 100, _silentAtMs = 0, _lastAtMs = -99999;
  bool _vehicleDue = false, _notTrackDue = false, _safetySaid = false;

  /// A line that could not start this soon after its place is left out.
  static const maxLateMs = 3000;

  /// The line of [id] as one text; null = there is no such line. "रोहन" stands between commas.
  static String? line(String id, {required TalkMode mode, required String lang, bool girl = false, String? name, Map<String, int> v = const {}}) {
    final x = coachWords[id], k = '${mode == TalkMode.friend ? 'f' : 'c'}_${lang == 'en' ? 'en' : 'hi'}';
    final p = x == null ? null : (girl ? x['${k}_g'] : null) ?? x[k];
    if (p == null) return null;
    final parts = [for (final t in p) if (t != '{name}') t else if (name != null) name];
    var out = parts.first;
    for (final t in parts.skip(1)) {
      // no comma after a sentence that has already ended
      out += '।!?.,'.contains(out[out.length - 1]) ? ' $t' : ', $t';
    }
    for (final MapEntry(:key, :value) in v.entries) {
      out = out.replaceAll('{$key}', '$value');
    }
    return out;
  }

  String? _line(String id, [Map<String, int> v = const {}, String? next]) {
    // the set of the last 200 m: a friend has two, taking turns
    if (id.startsWith('last200:')) id = 'last200:${mode == TalkMode.friend && raceNo.isOdd ? 'B' : 'A'}:${id.split(':').last}';
    return line(id, mode: mode, lang: lang, girl: gender != PetGender.male, name: name, v: v)?.replaceAll('{next}', next ?? '');
  }

  void _say(String text) {
    _silentAtMs = tracker.elapsedMs + (lineMs?.call(text) ?? speechMs(text, lang));
    _lastAtMs = tracker.elapsedMs;
    speak(text);
  }

  /// The gun was the start signal; the first words come after 30 m.
  @override
  void start({bool countedDown = false}) {}

  @override
  void onEvent(RunEvent e) {
    switch (e) {
      case VehicleEvent():
        _due.clear();
        _vehicleDue = true;
      case NotTrackEvent():
        _notTrackDue = true;
      case FinishEvent():
        _due.clear();
        if (tracker.vehicle) {
          if (_vehicleDue) _say(_s.t('v_vehicle'));
          _vehicleDue = false;
          return;
        }
        if (_line(plan.homeGuard && !plan.pain && e.targetTimeMs <= plan.limit * 1000 ? 'h_finish' : 'finish') case final x?) _say(x);
      case _:
        break;
    }
  }

  /// After the 50 m of jogging: walk, the time with its marks, and how it compares with [bestMs], the best before.
  /// [next] = the next test's time.
  String resultText(int ms, {int? bestMs, required int next}) {
    final sec = ms / 1000, sc = PetEngine.scoreEvent(rule, sec), t = spokenTime(_s, sc.passed ? sec.floor() : sec.ceil()); // never "5:00" for a 4:59 that counts as under 5:00
    final time = !sc.passed
        ? (sec.round() >= RunCoach.maxFinishSec ? _s.t('v_finish_long') : _s.f('v_finish_fail', {'t': t}))
        : (rule.scored ? _s.f('v_finish_marks', {'t': t, 'm': sc.marks}) : _s.f('v_finish_pass', {'t': t}));
    final gain = bestMs == null ? null : bestMs ~/ 1000 - sec.ceil(), left = sec.ceil() - target.lastSecond;
    final more = switch (gain) {
      null => null,
      _ when gain >= 1 && left <= 0 => _line('hit', {'gain': gain}, spokenTime(_s, next)),
      _ when gain >= 1 => _line('near', {'gain': gain, 'left': left}),
      _ when left > 0 => _line('same'),
      _ => null,
    };
    return [_line('after50')!, time, ?more].join(' ');
  }

  bool get _crawling => switch (tracker.speedNowMps) { final v? => v < RunCoach.crawlMps && tracker.distance >= 100, _ => false };

  @override
  void tick() {
    if (tracker.state != RunState.running) return;
    final now = tracker.elapsedMs, free = now >= _silentAtMs;
    if (tracker.vehicle) {
      if (_vehicleDue && free) {
        _vehicleDue = false;
        _say(_s.t('v_vehicle'));
      }
      return;
    }
    while (tracker.distance >= _next && _next < plan.dist) {
      final ms = tracker.msAt(_next.toDouble());
      if (ms == null) break;
      _clock[_next] = ms / 1000;
      _due.addAll(plan.at(_next, _clock));
      _next += 100;
    }
    if (!free) return;
    if (_crawling) {
      if (!_safetySaid) {
        _safetySaid = true;
        _say(_s.t('v_safety'));
      }
      return;
    }
    if (_notTrackDue) {
      _notTrackDue = false;
      return _say(_s.t('v_not_track'));
    }
    _due.sort((a, b) => a.at.compareTo(b.at));
    while (_due.isNotEmpty && tracker.distance >= _due.first.at) {
      final c = _due.removeAt(0), at = tracker.msAt(c.at.toDouble());
      if (at != null && now - at > maxLateMs) continue;
      // one thing at a time: in the rhythm phase the voice rests between two lines
      final pull = c.at >= plan.dist - (plan.girl ? 200 : 400);
      if (!pull && every == 200 && c.id != 'start' && now - _lastAtMs < 12000) continue;
      if (!encourage && RegExp(r'^(last200|takeover):\d+$').hasMatch(c.id) && !c.id.endsWith(':200')) continue;
      if (_line(c.id, c.v) case final x?) return _say(x);
    }
  }
}
