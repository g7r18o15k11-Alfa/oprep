import 'package:material_ui/material_ui.dart';

import '../bmi.dart';
import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import 'bmi_screen.dart';
import 'pet_entry_screen.dart';
import 'pet_widgets.dart';
import 'rules_screen.dart';
import 'run_watch_screen.dart';
import 'workouts_screen.dart';

/// The physical tab: latest PET score + tips, weekly trend, GPS running watch, weakest-event workouts,
/// BMI / height–weight, and the exam's PET rules.
///
/// The host owns storage: pass saved data in, persist what the callbacks hand back.
/// The widget also keeps its own copy so the UI updates even if the host does not rebuild it.
class PhysicalHome extends StatefulWidget {
  const PhysicalHome({
    super.key,
    required this.exam,
    required this.gender,
    required this.lang,
    this.region = PetRegion.general,
    this.petHistory = const [],
    this.runHistory = const [],
    this.weightLog = const [],
    this.profile = const BodyProfile(),
    this.petTestOpen = true,
    this.onPetTestSaved,
    this.onRunSaved,
    this.onWeightSaved,
    this.onProfileChanged,
    this.onCoins,
    this.onRecord,
    this.coinRules = const PhysicalCoinRules(),
    this.showAppBar = false,
    this.guideButton,
  });

  /// The host's voice-guide button for a screen's app bar (ids: 'run' = running watch). null = none.
  final Widget Function(String screenId)? guideButton;

  final PetExam exam;
  final PetGender gender;
  final PetRegion region;

  /// 'hi' or 'en'.
  final String lang;
  final List<PetTestEntry> petHistory;
  final List<RunSession> runHistory;
  final List<WeightEntry> weightLog;
  final BodyProfile profile;

  /// The host decides the test day (Monday in OPrep). When false the entry button is disabled.
  final bool petTestOpen;

  final ValueChanged<PetTestEntry>? onPetTestSaved;
  final ValueChanged<RunSession>? onRunSaved;
  final ValueChanged<WeightEntry>? onWeightSaved;
  final ValueChanged<BodyProfile>? onProfileChanged;

  /// Suggested coins with a reason: 'pet_test', 'run_finished', 'personal_best', 'weight_log'.
  final void Function(int coins, String reason)? onCoins;
  final ValueChanged<PhysicalRecord>? onRecord;
  final PhysicalCoinRules coinRules;

  /// Show an AppBar (when pushed as its own route). Off when used as a tab body.
  final bool showAppBar;

  @override
  State<PhysicalHome> createState() => _PhysicalHomeState();
}

class _PhysicalHomeState extends State<PhysicalHome> {
  late PStrings s;
  late List<PetTestEntry> _pet;
  late List<RunSession> _runs;
  late List<WeightEntry> _weights;
  late BodyProfile _profile;
  PetEvent? _metric;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(PhysicalHome old) {
    super.didUpdateWidget(old);
    if (old.petHistory != widget.petHistory ||
        old.runHistory != widget.runHistory ||
        old.weightLog != widget.weightLog ||
        old.profile != widget.profile ||
        old.lang != widget.lang ||
        old.exam != widget.exam ||
        old.gender != widget.gender) {
      _sync();
    }
  }

  void _sync() {
    s = PStrings(widget.lang);
    _pet = List.of(widget.petHistory);
    _runs = List.of(widget.runHistory);
    _weights = List.of(widget.weightLog);
    _profile = widget.profile;
  }

  ExamPetRules get _rules => PetEngine.rules(widget.exam, widget.gender, region: widget.region);

  /// This exam & gender's tests, oldest first.
  List<PetTestEntry> get _mine =>
      [for (final e in _pet) if (e.exam == widget.exam && e.gender == widget.gender && e.region == widget.region) e]
        ..sort((a, b) => a.date.compareTo(b.date));

  PetScore _score(PetTestEntry e) => PetEngine.score(e.exam, e.gender, e.results, region: e.region);

  void _push(Widget w) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));

  // ------------------------------------------------------------ actions

  void _onTestSaved(PetTestEntry e) {
    final before = _mine;
    final sameDay = before.any((x) => x.date == e.date);
    setState(() => _pet = [..._pet.where((x) => !(x.exam == e.exam && x.gender == e.gender && x.date == e.date)), e]);
    widget.onPetTestSaved?.call(e);
    if (!sameDay) widget.onCoins?.call(widget.coinRules.petTest, 'pet_test');
    final recs = petRecords(before, e);
    for (final r in recs) {
      widget.onRecord?.call(r);
    }
    if (recs.isNotEmpty) widget.onCoins?.call(widget.coinRules.personalBest, 'personal_best');
    pToast(context, s.t('saved_test'));
  }

  void _openEntry() => _push(PetEntryScreen(
        exam: widget.exam,
        gender: widget.gender,
        region: widget.region,
        lang: widget.lang,
        onSave: _onTestSaved,
      ));

  void _openRun() => _push(RunWatchScreen(
        exam: widget.exam,
        gender: widget.gender,
        region: widget.region,
        lang: widget.lang,
        history: _runs,
        coinRules: widget.coinRules,
        onCoins: widget.onCoins,
        onRecord: widget.onRecord,
        guideAction: widget.guideButton?.call('run'),
        onSaved: (r) {
          setState(() => _runs = [..._runs, r]);
          widget.onRunSaved?.call(r);
        },
      ));

  void _openBmi() => _push(BmiScreen(
        exam: widget.exam,
        gender: widget.gender,
        lang: widget.lang,
        profile: _profile,
        weightLog: _weights,
        coinRules: widget.coinRules,
        onCoins: widget.onCoins,
        onProfileChanged: (p) {
          setState(() => _profile = p);
          widget.onProfileChanged?.call(p);
        },
        onWeightSaved: (w) {
          setState(() => _weights = [..._weights.where((x) => x.date != w.date), w]);
          widget.onWeightSaved?.call(w);
        },
      ));

  // ------------------------------------------------------------ UI

  @override
  Widget build(BuildContext context) {
    final r = _rules;
    final children = <Widget>[
      if (!widget.showAppBar) ...[Text(s.t('physical'), style: pH1), const SizedBox(height: 2)],
      Wrap(spacing: 8, runSpacing: 6, children: [
        PTag(examName(s, widget.exam), fg: PC.lime, bg: PC.limeDark),
        PTag(s.t('gender_${widget.gender.id}')),
        if (widget.exam == PetExam.sscgd) PTag(s.t('region_${widget.region.id}')),
      ]),
      const SizedBox(height: 14),
    ];
    if (!r.available) {
      children.addAll([
        PNote(s.t(r.unavailableKey!) + (r.secondary ? ' (${s.t('secondary_src')})' : '')),
        const SizedBox(height: 12),
        _bmiCard(),
      ]);
    } else {
      final mine = _mine;
      final last = mine.isEmpty ? null : mine.last;
      final lastScore = last == null ? null : _score(last);
      children.addAll([
        Text(s.t('pet_title'), style: pH2),
        const SizedBox(height: 8),
        if (lastScore == null)
          PNote(s.t('no_test_yet'))
        else
          PetScoreCard(score: lastScore, s: s, header: s.f('last_test', {'d': fmtDate(s, last!.date)})),
        const SizedBox(height: 10),
        // टेस्ट-दिवस नहीं: बड़ा धुँधला "बंद" बटन नहीं, बस एक छोटी ताले वाली पंक्ति
        if (widget.petTestOpen)
          PButton(label: s.t('log_test'), icon: Icons.edit_note, onPressed: _openEntry)
        else
          PNote(s.t('test_closed'), icon: Icons.lock_clock_outlined),
        const SizedBox(height: 14),
        if (mine.isNotEmpty) ...[_trendCard(mine), const SizedBox(height: 12)],
        if (r.run != null) ...[_runCard(r.run!), const SizedBox(height: 12)],
        _weakCard(lastScore),
        const SizedBox(height: 12),
        _bmiCard(),
        const SizedBox(height: 12),
        _linkCard(Icons.rule, s.t('rules_title'), null,
            () => _push(PetRulesScreen(exam: widget.exam, gender: widget.gender, region: widget.region, lang: widget.lang))),
      ]);
    }
    final list = ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: children);
    return themed(widget.showAppBar ? Scaffold(appBar: AppBar(title: Text(s.t('physical'))), body: list) : Material(color: PC.bg, child: list));
  }

  Widget _trendCard(List<PetTestEntry> mine) {
    final r = _rules;
    final metrics = <PetEvent?>[
      if (r.scored) null,
      for (final e in r.events)
        if (!e.boolean) e.event,
    ];
    final metric = metrics.contains(_metric) ? _metric : metrics.first;
    final recent = mine.length > 12 ? mine.sublist(mine.length - 12) : mine;
    final pts = <ChartPoint>[];
    for (final e in recent) {
      final raw = metric == null ? null : e.results.valueOf(metric);
      final double? y = metric == null
          ? _score(e).total.toDouble()
          : (raw == null ? null : PetEngine.normalize(r.rule(metric)!, raw).toDouble());
      if (y != null) pts.add(ChartPoint(fmtDate(s, e.date), y));
    }
    final rule = metric == null ? null : r.rule(metric);
    String yl(double v) => metric == null
        ? v.toStringAsFixed(0)
        : (metric == PetEvent.run
            ? fmtClock(v)
            : (metric == PetEvent.pullUps || metric == PetEvent.shotPut
                ? (metric == PetEvent.shotPut ? (v / 12).toStringAsFixed(0) : v.toStringAsFixed(0))
                : (s.en ? '${(v / 12).toStringAsFixed(1)}ft' : (v / 12).toStringAsFixed(1))));
    String? delta;
    var trend = 0;
    if (pts.length >= 2) {
      final d = pts.last.y - pts[pts.length - 2].y;
      final better = rule?.lowerIsBetter == true ? d < 0 : d > 0;
      final txt = metric == null
          ? '${d >= 0 ? '+' : ''}${d.toStringAsFixed(0)}'
          : (metric == PetEvent.run
              ? '${d >= 0 ? '+' : '−'}${d.abs().toStringAsFixed(0)} ${s.t('seconds')}'
              : (metric == PetEvent.pullUps
                  ? '${d >= 0 ? '+' : ''}${d.toStringAsFixed(0)}'
                  : '${d >= 0 ? '+' : '−'}${metric == PetEvent.shotPut ? fmtFeet(s, d.abs()) : fmtInchesOrFeet(s, d.abs())}'));
      trend = d == 0 ? 0 : (better ? 1 : -1);
      delta = s.f('vs_last', {'d': txt});
    }
    return PBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('trend_title'), style: pH2),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final m in metrics) ...[
              PChoice(label: m == null ? s.t('metric_total') : eventName(s, m), selected: m == metric, onTap: () => setState(() => _metric = m)),
              const SizedBox(width: 8),
            ],
          ]),
        ),
        const SizedBox(height: 10),
        if (pts.length < 2)
          Text(s.t('trend_need2'), style: pSmall)
        else ...[
          LineChartView(
            points: pts,
            yLabel: yl,
            lowerIsBetter: rule?.lowerIsBetter ?? false,
            bands: rule == null || rule.scored ? const [] : [rule.passBand.limit],
          ),
          if (delta != null)
            Row(children: [
              Icon(trend > 0 ? Icons.trending_up : (trend < 0 ? Icons.trending_down : Icons.trending_flat),
                  size: 18, color: trend > 0 ? PC.lime : (trend < 0 ? PC.orange : PC.muted)),
              const SizedBox(width: 6),
              Expanded(child: Text(delta, style: pSmall.copyWith(color: trend > 0 ? PC.lime : PC.muted))),
            ]),
        ],
      ]),
    );
  }

  Widget _runCard(EventRule run) {
    final best = bestExamTimeMs(_runs, widget.exam, widget.gender, run.distanceMeters!);
    return PBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.directions_run, color: PC.lime),
          const SizedBox(width: 8),
          Expanded(child: Text(s.t('run_watch'), style: pH2)),
        ]),
        const SizedBox(height: 4),
        Text(s.f('run_target', {'dist': s.t(run.implementKey!), 'time': fmtClock(run.passBand.limit)}), style: pBody.copyWith(fontSize: 15)),
        if (best != null) Text(s.f('best_time', {'t': fmtFinish(best / 1000)}), style: pSmall.copyWith(color: PC.lime)),
        const SizedBox(height: 10),
        PButton(label: s.t('start_run'), icon: Icons.play_arrow_rounded, onPressed: _openRun),
      ]),
    );
  }

  Widget _weakCard(PetScore? last) {
    final weakest = last?.weakest;
    final evs = [for (final e in _rules.events) e.event];
    final String title;
    if (last == null) {
      title = s.t('weak_none');
    } else if (weakest == null) {
      title = s.t('weak_all_top');
    } else {
      title = s.f('weak_title', {'event': eventName(s, weakest)});
    }
    return _linkCard(
      Icons.fitness_center,
      title,
      s.t('draft_banner'),
      () => _push(WorkoutsScreen(lang: widget.lang, focus: weakest, events: evs)),
    );
  }

  Widget _bmiCard() {
    String? sub;
    final h = _profile.heightCm;
    if (h != null && _weights.isNotEmpty) {
      final w = (List.of(_weights)..sort((a, b) => a.date.compareTo(b.date))).last.kg;
      final r = Bmi.classify(weightKg: w, heightCm: h, gender: widget.gender, ageMonths: _profile.totalMonths);
      sub = s.f('bmi_last', {'b': fmtNum(r.bmi), 'cat': s.t('cat_${r.category.name}')});
    }
    return _linkCard(Icons.monitor_weight_outlined, s.t('bmi_title'), sub, _openBmi);
  }

  Widget _linkCard(IconData icon, String title, String? sub, VoidCallback onTap) => PBox(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(children: [
            Icon(icon, color: PC.lime),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: pBody),
                if (sub != null) Text(sub, style: pSmall),
              ]),
            ),
            const Icon(Icons.chevron_right, color: PC.muted),
          ]),
        ),
      );
}

/// Personal bests set by [entry] compared with [previous] tests (same exam & gender).
List<PhysicalRecord> petRecords(List<PetTestEntry> previous, PetTestEntry entry) {
  final out = <PhysicalRecord>[];
  if (previous.isEmpty) return out;
  final score = PetEngine.score(entry.exam, entry.gender, entry.results, region: entry.region);
  if (score.scored && score.complete) {
    final prevTotals = [
      for (final p in previous)
        if (PetEngine.score(p.exam, p.gender, p.results, region: p.region) case final ps when ps.complete) ps.total
    ];
    if (prevTotals.isNotEmpty) {
      final best = prevTotals.reduce((a, b) => a > b ? a : b);
      if (score.total > best) {
        out.add(PhysicalRecord(kind: 'pet_total', exam: entry.exam, value: score.total, previous: best, date: entry.date));
      }
    }
  }
  const kinds = {
    PetEvent.run: 'run_time',
    PetEvent.highJump: 'high_jump',
    PetEvent.longJump: 'long_jump',
    PetEvent.shotPut: 'shot_put',
    PetEvent.pullUps: 'pull_ups',
  };
  // shot put compared in whole feet (17'6" is not a record over 17'0")
  num? val(PetTestEntry t, PetEvent ev) {
    final v = t.results.valueOf(ev);
    return v != null && ev == PetEvent.shotPut ? (v / 12).floor() * 12 : v;
  }

  for (final ev in kinds.keys) {
    final v = val(entry, ev);
    if (v == null) continue;
    final prev = [for (final p in previous) ?val(p, ev)];
    if (prev.isEmpty) continue;
    final lower = ev == PetEvent.run;
    final best = prev.reduce((a, b) => lower ? (a < b ? a : b) : (a > b ? a : b));
    if (lower ? v < best : v > best) {
      out.add(PhysicalRecord(kind: kinds[ev]!, exam: entry.exam, value: v, previous: best, date: entry.date));
    }
  }
  return out;
}
