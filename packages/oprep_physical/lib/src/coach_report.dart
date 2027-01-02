// The coach report's own reasoning, the same as coach_report.py (the reference; test/coach_report_test.dart compares the
// two): from the last four runs and what troubles the runner to one strength, one thing to improve, the next goal and
// advice. All words and limits come from the host's table ([CoachBook.load]). No net, no AI; pure Dart.
import 'dart:convert';
import 'dart:math' as math;

import 'models.dart';

/// One finished run: [parts] = its four equal quarters in seconds, null = not known.
typedef ReportRun = ({double seconds, List<double>? parts, int daysAgo});

class ReportAnswers {
  const ReportAnswers({this.pains = const [], this.symptoms = const {}, this.easyRuns = 0, this.danger = false, this.flags = false});

  /// Keys of the table's `pain_care`.
  final List<String> pains;

  /// breath, heavy_legs, no_sprint, breathing, stitch, fast_start
  final Set<String> symptoms;
  final int easyRuns;
  final bool danger, flags;
}

class ReportProfile {
  const ReportProfile({required this.meters, this.exam, this.gender = 'm', this.targetSec, this.age, this.bmi, this.heightCm, this.minWeightKg, this.examInDays, this.level = 2});
  final double meters;
  final String? exam;
  final String gender;
  final int? targetSec, age, examInDays;
  final double? bmi, heightCm, minWeightKg;
  final int level;
}

class CoachFindings {
  final List<String> voice = ['open'], advice = [], pains = [], food = [], shapes = [];
  String? cause, plan, pattern, trend;
  int? nextGoal;
  bool symptomsOnly = false;
}

class CoachBook {
  CoachBook(this._d);
  final Map<String, dynamic> _d;

  /// The host's table; null = no advice (the page then shows the laps only).
  static CoachBook? instance;
  static void load(String json) => instance = CoachBook(jsonDecode(json) as Map<String, dynamic>);

  Map<String, dynamic> get _c => _d['config'] as Map<String, dynamic>;
  double _n(String k) => (_c[k] as num).toDouble();

  /// Seconds of one quarter in the runner's rhythm.
  double? _rhythm(ReportProfile p) {
    final t = p.targetSec?.toDouble();
    double? r;
    if (t != null && (_c['rhythm_lap_s'] as Map)['${p.exam}_${p.gender}'] is Map) {
      final k = [for (final e in ((_c['rhythm_lap_s'] as Map)['${p.exam}_${p.gender}'] as Map).entries) (double.parse('${e.key}'), (e.value as num).toDouble())]..sort((a, b) => a.$1.compareTo(b.$1));
      if (t <= k.first.$1) {
        r = k.first.$2;
      } else if (t >= k.last.$1) {
        r = k.last.$2;
      } else {
        for (var i = 0; i + 1 < k.length && r == null; i++) {
          final (x0, y0) = k[i];
          final (x1, y1) = k[i + 1];
          if (x0 <= t && t <= x1) r = y0 + (y1 - y0) * (t - x0) / (x1 - x0);
        }
      }
    }
    if (r == null && t != null && p.meters >= 1500 && p.meters <= 1700) r = (t - 20) / 4;
    return r == null ? null : r * p.meters / 1600;
  }

  double _cushion(ReportProfile p) {
    final k = _c['last_part_cushion_s'] as Map;
    if (p.exam == 'homeguard' && p.gender == 'f') return (k['homeguard_f'] as num).toDouble();
    var best = '800';
    for (final x in const ['1000', '1600', '2400']) {
      if ((int.parse(x) - p.meters).abs() < (int.parse(best) - p.meters).abs()) best = x;
    }
    return (k[best] as num).toDouble();
  }

  /// fast, kick, 2, 3, 4 (the quarter where the pace breaks), steady, plan, mixed
  String shape(List<double> l, double? target, double cushion) {
    final m = l.fold(0.0, (a, b) => a + b) / 4, dev = [for (final x in l) (x / m - 1) * 100];
    final fade = ((l[2] + l[3]) / 2 / l[0] - 1) * 100, jump = [for (final i in const [1, 2, 3]) (l[i] / l[i - 1] - 1) * 100], avg2 = (l[0] + l[1]) / 2;
    final steady = _n('steady_pct'), cut3 = _n('sub5_lap3_cushion_s');
    final sub5 = target != null && target <= _n('sub5_rhythm_max_s') && avg2 <= target * (1 + steady / 100);
    final inHand = l[3] - avg2 <= cushion;
    if (inHand) jump[2] = math.min(jump[2], 0);
    if (sub5 && l[2] - avg2 <= cut3) jump[1] = math.min(jump[1], 0);
    var j = 0;
    for (var i = 1; i < 3; i++) {
      if (jump[i] > jump[j]) j = i;
    }
    final m3 = (l[0] + l[1] + l[2]) / 3;
    final early = target != null && target != 0 ? l[0] <= target * (1 - _n('fast_vs_target_pct') / 100) : jump[0] >= _n('break_pct');
    if (early && fade >= _n('fade_pct')) return 'fast';
    if (dev[3] <= -_n('kick_pct')) return 'kick';
    if (jump[j] >= _n('break_pct')) return '${j + 2}';
    if (dev.every((x) => x.abs() <= steady)) return 'steady';
    final last = l[3] > avg2 && inHand;
    if (l.take(3).every((x) => ((x / m3 - 1) * 100).abs() <= steady) && last) return 'plan';
    if (sub5 && jump[0].abs() <= steady && l[2] - avg2 <= cut3 && last) return 'plan';
    return 'mixed';
  }

  int? nextGoal(List<ReportRun> runs, double meters) {
    if (runs.isEmpty || meters < 800 || meters > 1700) return null;
    final n = _d['next_goal'] as Map, t = _round(runs.last.seconds);
    return t - math.min((n['max_s'] as num).toInt(), math.max((n['min_s'] as num).toInt(), _round(t * (n['pct'] as num) / 100)));
  }

  CoachFindings report(List<ReportRun> all, ReportAnswers a, ReportProfile p) {
    final fresh = [for (final r in all) if (r.daysAgo <= _n('max_run_age_days')) r], runs = fresh.length > 4 ? fresh.sublist(fresh.length - 4) : fresh;
    final o = CoachFindings(), v = o.voice, adv = o.advice, adult = p.age != null && p.age! >= _n('adult_age');
    if (a.danger) return o..cause = 'danger'..plan = 'stop'..voice.add('stop_danger');
    if (a.pains.isNotEmpty && a.flags) return o..cause = 'injury_flag'..plan = 'stop'..voice.add('stop_flag');
    if (runs.length >= _n('min_runs_report')) {
      final n = runs.length ~/ 2;
      double mean(Iterable<ReportRun> x) => x.fold(0.0, (s, r) => s + r.seconds) / n;
      final x = mean(runs.take(n)), pct = (x - mean(runs.skip(runs.length - n))) / x * 100, t = _n('trend_pct');
      o.trend = pct >= t ? 'up' : (pct <= -t ? 'down' : 'level');
    }
    o.shapes.addAll([for (final r in runs) if (r.parts case final l?) shape(l, _rhythm(p), _cushion(p))]);
    if (o.shapes.length >= _n('min_runs_pattern')) {
      final need = _n('repeat_needed');
      int count(String k) => o.shapes.where((x) => x == k).length;
      o.pattern = o.shapes.toSet().where((k) => count(k) >= need).firstOrNull ?? (count('plan') + count('steady') >= need ? 'plan' : 'mixed');
    }
    final pat = o.pattern, breaks = const ['2', '3', '4'].contains(pat), even = pat == 'steady' || pat == 'plan';
    // what is truly good comes first
    final good = o.trend == 'up' ? 'g_up' : switch (pat) { 'fast' => 'g_speed', 'kick' => 'g_finish', '3' || '4' => 'g_early', 'steady' || 'plan' => null, _ => 'g_show' };
    if (good != null) v.add(good);
    if (o.trend == 'level' || o.trend == 'down') v.add('t_${o.trend}');
    if (runs.length < _n('min_runs_pattern')) v.add('few');
    if (pat != null) v.add(breaks ? 'b_${(p.meters / 4 - 400).abs() <= 5 ? 'lap' : 'part'}$pat' : 'b_$pat');
    if (a.pains.isNotEmpty) {
      o.cause = o.plan = 'pain';
      o.pains.addAll(a.pains);
      v.add('pain_mild');
      adv.add('pain_rule');
    } else {
      final ex = p.examInDays, sy = a.symptoms;
      var c = ex != null && ex >= 0 && ex <= _n('taper_days')
          ? 'taper'
          : pat == 'fast'
              ? 'pacing'
              : breaks
                  ? (a.easyRuns <= 1 ? 'base' : 'hold')
                  : pat == 'kick'
                      ? 'kick'
                      : pat == 'mixed'
                          ? 'rhythm'
                          : even
                              ? (o.trend == 'up' ? 'keep' : 'speed')
                              : null;
      if (c == null && sy.isNotEmpty) {
        c = sy.contains('fast_start') ? 'pacing' : (sy.contains('breath') ? 'base' : (sy.contains('heavy_legs') ? 'hold' : null));
        o.symptomsOnly = c != null;
      }
      o.cause = c;
      if (c != 'taper') {
        if (sy.contains('breath')) v.add(c == 'pacing' ? 'w_breath_fast' : 'w_breath');
        if (sy.contains('heavy_legs')) v.add(c == 'pacing' ? 'w_heavy_fast' : 'w_heavy');
        if (sy.contains('no_sprint') && c != 'pacing') v.add('w_no_sprint');
      }
      if (sy.contains('breathing')) adv.add('w_breathing');
      if (sy.contains('stitch')) adv.add('w_stitch');
      if (c != null) {
        final pl = o.plan = p.level == 1 && const ['hold', 'speed', 'kick', 'rhythm'].contains(c) ? 'base' : c;
        v.add('c_$c');
        adv.add('p_$pl');
      }
    }
    adv.add('food');
    o.food.add('always');
    final b = p.bmi;
    if (b != null && adult && b < _n('bmi_low')) {
      adv.add('w_low');
      o.food.add('weight_low');
    }
    if (b != null && adult && b >= _n('bmi_high') && a.pains.isEmpty && o.cause != 'taper') {
      final h = (p.heightCm ?? 0) / 100;
      if (b * h * h > math.max(_n('bmi_low') * h * h, p.minWeightKg ?? 0)) {
        adv.add('w_high');
        o.food.add('weight_high');
      }
    }
    if (a.pains.isEmpty && o.cause != 'taper') o.nextGoal = nextGoal(runs, p.meters);
    if (o.nextGoal case final g?) v.add('goal_${_round(runs.last.seconds) - g}');
    v.add('ask');
    adv.add('close');
    return o;
  }

  /// What is read out: one strength, one thing, the goal (never more), then one piece of advice.
  (List<String>, List<String>) spoken(CoachFindings o) {
    final v = o.voice;
    if (o.cause == 'danger' || o.cause == 'injury_flag') return (v, const []);
    String? pick(List<String> pre) => v.where((x) => pre.any(x.startsWith)).firstOrNull;
    final main = [
      pick(['g_']) ?? pick(['b_steady', 'b_plan', 't_']),
      pick(['pain_mild']) ?? pick(['b_', 'few']) ?? pick(['c_']),
      pick(['goal_']),
      'ask',
    ];
    return ([...{for (final x in main) ?x}], [...o.advice.where((x) => x.startsWith(o.cause == 'pain' ? 'pain_rule' : 'p_')).take(1)]);
  }

  String _t(Object? x, String lang) => ((x as Map?)?[lang == 'en' ? 'en' : 'hi'] as String?) ?? '';
  String say(String id, String lang) => _t((_d['voice'] as Map)[id], lang);
  String painCare(String id, String lang) => _t((_d['pain_care'] as Map)[id], lang);
  String planTitle(String id, String lang) => _t(((_d['plans'] as Map)[id] as Map?)?['title'], lang);
  String food(String id, String lang) => [for (final x in ((_d['food'] as Map)[id] as List? ?? const [])) _t(x, lang)].join(lang == 'en' ? '. ' : '। ');
}

/// Halves go to the even number, as in the reference.
int _round(num x) => x - x.floor() == .5 ? (x.floor().isEven ? x.floor() : x.ceil()) : x.round();

/// The four equal quarters of a finished run, in seconds.
List<double>? quartersOf(RunSession r) {
  final end = r.targetTimeMs;
  if (end == null || !r.reachedTarget) return null;
  var at = r.partsMs;
  // runs saved before the quarters were kept: the 400 m laps are near enough to a quarter of a mile
  if (at.length != 3) {
    if ((r.targetMeters / 4 - 400).abs() > 5 || r.lapsMs.length < 3) return null;
    final k = r.targetMeters / 1600;
    at = [for (final x in r.lapsMs.take(3)) (x * k).round()];
  }
  final t = [0, ...at, end], out = [for (var i = 1; i < 5; i++) (t[i] - t[i - 1]) / 1000];
  return out.every((x) => x > 0) ? out : null;
}
