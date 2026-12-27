import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show DropArrow, G;

import '../bmi.dart';
import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../physical_log.dart';
import '../strings.dart';
import '../theme.dart';
import 'bmi_screen.dart';
import 'pet_entry_screen.dart';
import 'home_widgets.dart';
import 'rules_screen.dart';
import 'run_history_screen.dart';
import 'run_watch_screen.dart';
import 'workouts_screen.dart';

/// The physical tab: exam switch, run hero, one tile per event, current total, progress graph, and links
/// (rules, workouts, BMI, run history, full test).
///
/// Measurements are stored once; marks always come from the exam selected here ([PhysicalLog]).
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
    this.exams,
    this.onExamChanged,
    this.now,
  });

  /// Exams offered in the selector. Default: every exam with a PET for this gender.
  final List<PetExam>? exams;

  /// The student picked another physical exam here (persist it; the app's study exam is not affected).
  final ValueChanged<PetExam>? onExamChanged;

  /// The host's clock ("today" for entries and the last-week range). Default: DateTime.now().
  final DateTime? now;

  /// The host's voice-guide button for a screen's app bar (ids: 'run' = running watch). null = none.
  final Widget Function(String screenId)? guideButton;

  /// The exam selected at first (and whenever the host changes it).
  final PetExam exam;
  final PetGender gender;
  final PetRegion region;

  /// 'hi' or 'en'.
  final String lang;
  final List<PetTestEntry> petHistory;
  final List<RunSession> runHistory;
  final List<WeightEntry> weightLog;
  final BodyProfile profile;

  /// The host decides the test day (Monday in OPrep). Entry is open on every day; this only decides
  /// whether the day's first entry earns the 'pet_test' coins.
  final bool petTestOpen;

  /// The day's complete entry (already merged): replace the stored one with the same date, exam, gender and region.
  /// Called once more for a same-day entry of another exam when it held an older value of the same event.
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
  late PetExam _exam = widget.exam;
  late List<PetTestEntry> _pet;
  late List<RunSession> _runs;
  late List<WeightEntry> _weights;
  late BodyProfile _profile;
  late PhysicalLog _log;

  /// Graph: null = total marks.
  PetEvent? _metric;
  bool _week = false;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(PhysicalHome old) {
    super.didUpdateWidget(old);
    if (old.exam != widget.exam) _exam = widget.exam;
    if (old.petHistory != widget.petHistory ||
        old.runHistory != widget.runHistory ||
        old.weightLog != widget.weightLog ||
        old.profile != widget.profile ||
        old.lang != widget.lang ||
        old.exam != widget.exam ||
        old.gender != widget.gender ||
        old.region != widget.region) {
      _sync();
    }
  }

  void _sync() {
    s = PStrings(widget.lang);
    _pet = List.of(widget.petHistory);
    _runs = List.of(widget.runHistory);
    _weights = List.of(widget.weightLog);
    _profile = widget.profile;
    _rebuildLog();
  }

  void _rebuildLog() => _log = PhysicalLog(exam: _exam, gender: widget.gender, region: widget.region, entries: _pet, runs: _runs);

  ExamPetRules get _rules => _log.rules;
  DateTime get _now => widget.now ?? DateTime.now();
  DateTime get _today => DateTime(_now.year, _now.month, _now.day);

  List<PetExam> get _exams =>
      widget.exams ?? [for (final e in PetExam.values) if (PetEngine.rules(e, widget.gender, region: widget.region).available) e];

  void _push(Widget w) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));

  // ------------------------------------------------------------ actions

  void _setExam(PetExam e) {
    if (e == _exam) return;
    setState(() {
      _exam = e;
      _rebuildLog();
    });
    widget.onExamChanged?.call(e);
  }

  void _onTestSaved(PetTestEntry raw) {
    final e = raw.results.runSeconds != null && raw.runAt == null ? raw.withResults(raw.results, runAt: _now) : raw;
    final before = [for (final x in _pet) if (x.gender == e.gender) x];
    final today = [for (final x in before) if (DateUtils.isSameDay(x.date, e.date)) x];
    final m = mergePetEntry(_pet, e);
    setState(() {
      _pet = m.entries;
      _rebuildLog();
    });
    for (final x in m.changed) {
      widget.onPetTestSaved?.call(x);
    }
    if (widget.petTestOpen && today.isEmpty) widget.onCoins?.call(widget.coinRules.petTest, 'pet_test');

    // Records compare with every exam's measurements (runs only at the same distance).
    final dist = _rules.run?.distanceMeters;
    final recs = petRecords([
      for (final x in before)
        PetTestEntry(
          date: x.date,
          exam: e.exam,
          gender: e.gender,
          region: e.region,
          results: sameRunDistance(PetEngine.rules(x.exam, x.gender, region: x.region).run?.distanceMeters, dist) ? x.results : x.results.withoutRun(),
        ),
    ], m.changed.first);
    for (final r in recs) {
      widget.onRecord?.call(r);
    }
    // Correcting a value already entered today can still set a record, but earns no second coin.
    final fresh = PetEvent.values.any((ev) => e.results.valueOf(ev) != null && today.every((x) => x.results.valueOf(ev) == null));
    if (recs.isNotEmpty && fresh) widget.onCoins?.call(widget.coinRules.personalBest, 'personal_best');
    pToast(context, s.t('saved_test'));
  }

  void _openEntry() => _push(PetEntryScreen(
        exam: _exam,
        gender: widget.gender,
        region: widget.region,
        lang: widget.lang,
        date: _today,
        onSave: _onTestSaved,
      ));

  Future<void> _quickEntry(EventRule rule) async {
    final v = await showPSheet<num>(context, (_) => QuickEntrySheet(rule: rule, s: s, previous: _log.latest(rule.event)));
    if (v == null || !mounted) return;
    _onTestSaved(PetTestEntry(
        date: _today, exam: _exam, gender: widget.gender, region: widget.region, results: PetResults.fromValues({rule.event: v})));
  }

  Future<void> _pickExam() async {
    final e = await showPSheet<PetExam>(
      context,
      (c) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('choose_exam'), style: pH2),
        const SizedBox(height: 6),
        for (final x in _exams)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: PSlab(label: examName(s, x), selected: x == _exam, expand: true, onTap: () => Navigator.of(c).pop(x)),
          ),
      ]),
    );
    if (e != null && mounted) _setExam(e);
  }

  void _openRun() => _push(RunWatchScreen(
        exam: _exam,
        gender: widget.gender,
        region: widget.region,
        lang: widget.lang,
        history: _runs,
        coinRules: widget.coinRules,
        onCoins: widget.onCoins,
        onRecord: widget.onRecord,
        guideAction: widget.guideButton?.call('run'),
        onSaved: (r) {
          setState(() {
            _runs = [..._runs, r];
            _rebuildLog();
          });
          widget.onRunSaved?.call(r);
        },
      ));

  void _openHistory() =>
      _push(RunHistoryScreen(runs: _runs, exam: _exam, gender: widget.gender, region: widget.region, lang: widget.lang));

  void _openBmi() => _push(BmiScreen(
        exam: _exam,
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
    const gap = SizedBox(height: 10);
    final tiles = [for (final e in _log.standing.events) if (!e.rule.boolean && e.event != PetEvent.run) e];
    final children = <Widget>[
      _examStrip(),
      gap,
      if (!r.available) ...[
        PNote(s.t(r.unavailableKey!) + (r.secondary ? ' (${s.t('secondary_src')})' : '')),
        gap,
        _bmiCard(),
      ] else ...[
        if (r.run != null) ...[_runHero(r.run!), gap],
        for (var i = 0; i < tiles.length; i += 2) ...[
          _pair(_tile(tiles[i]), i + 1 < tiles.length ? _tile(tiles[i + 1]) : null),
          const SizedBox(height: 8),
        ],
        _totalStrip(),
        gap,
        ProgressGraph(
          log: _log,
          s: s,
          today: _today,
          metric: _metric,
          week: _week,
          onMetric: (m) => setState(() => _metric = m),
          onWeek: (w) => setState(() => _week = w),
        ),
        gap,
        _links(),
        gap,
        Text(s.t('health_line'), style: pSmall, textAlign: TextAlign.center),
      ],
    ];
    final list = ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 24), children: children);
    return themed(widget.showAppBar ? Scaffold(appBar: AppBar(title: Text(s.t('physical'))), body: list) : Material(color: PC.bg, child: list));
  }

  /// Both halves have the same fixed line heights, so they line up without measuring.
  static Widget _pair(Widget a, Widget? b) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: a),
        if (b != null) ...[const SizedBox(width: 8), Expanded(child: b)],
      ]);

  Widget _examStrip() {
    final many = _exams.any((e) => e != _exam);
    return Semantics(
      button: many,
      child: PBox(
        key: const ValueKey('ph_exam'),
        border: G.gold2,
        padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
        onTap: many ? _pickExam : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Row(children: [
            Expanded(child: PFit(Text(examName(s, _exam), style: pH2.copyWith(color: PC.lime)))),
            const SizedBox(width: 8),
            Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
              PTag(s.t('gender_${widget.gender.id}')),
              if (_exam == PetExam.sscgd) ...[const SizedBox(height: 3), PTag(s.t('region_short_${widget.region.id}'))],
            ]),
            if (many) ...[const SizedBox(width: 6), DropArrow(color: PC.lime, animate: !MediaQuery.disableAnimationsOf(context))],
          ]),
        ),
      ),
    );
  }

  Widget _runHero(EventRule run) {
    final best = _log.bestRun;
    final sc = best == null ? null : PetEngine.scoreEvent(run, best);
    final target = [
      s.f('h_pass', {'t': bandText(s, run, run.passBand)}),
      if (run.scored) s.f('h_full', {'t': bandText(s, run, run.bands.first)}),
    ].join(' · ');
    return PBox(
      border: G.gold2,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.directions_run_rounded, color: PC.lime, size: 24),
          const SizedBox(width: 6),
          Expanded(
            child: PFit(Text([eventName(s, PetEvent.run), if (run.implementKey != null) s.t(run.implementKey!)].join(' · '), style: pH2)),
          ),
        ]),
        const SizedBox(height: 2),
        if (best == null)
          Text(s.t('h_no_run'), style: pSmall)
        else
          PFit(Row(mainAxisSize: MainAxisSize.min, children: [
            Text(s.t('h_best'), style: pSmall),
            const SizedBox(width: 8),
            Text(fmtRun(best), style: numStyle(30)),
            const SizedBox(width: 10),
            Text(verdictText(s, sc!), style: pH2.copyWith(color: gradeColor(sc))),
          ])),
        PFit(Text(target, style: pBody.copyWith(fontSize: 14.5))),
        const SizedBox(height: 4),
        PButton(label: s.t('start_run'), icon: Icons.play_arrow_rounded, onPressed: _openRun),
      ]),
    );
  }

  Widget _tile(EventScore e) => EventTile(key: ValueKey('ph_tile_${e.event.id}'), score: e, s: s, onTap: () => _quickEntry(e.rule));

  Widget _totalStrip() {
    final sc = _log.standing;
    final failed = sc.failed, missing = _log.missing;
    String need(EventScore e) => e.tip == null || e.rule.boolean
        ? eventName(s, e.event)
        : s.f('h_need', {'event': eventName(s, e.event), 'd': fmtDelta(s, e.event, e.tip!.delta)});

    final Color color;
    final Widget? headline;
    if (missing.isNotEmpty) {
      color = failed.isNotEmpty ? PC.redText : PC.yellowText;
      headline = null;
    } else if (sc.scored) {
      final f = sc.total / sc.maxTotal;
      color = failed.isNotEmpty ? PC.redText : (f >= 1 ? G.cyan : (f >= .6 ? PC.greenText : PC.yellowText));
      headline = PFit(Row(mainAxisSize: MainAxisSize.min, children: [
        Text(s.f('h_total', {'n': sc.total, 'max': sc.maxTotal}), style: numStyle(26, color: color)),
        Text(' · ${s.t('h_estimate')}', style: pBody.copyWith(color: PC.muted)),
      ]));
    } else {
      color = failed.isEmpty ? PC.greenText : PC.redText;
      headline = PFit(Row(mainAxisSize: MainAxisSize.min, children: [
        Text(s.t(failed.isEmpty ? 'pass' : 'h_fail'), style: pH1.copyWith(color: color)),
        Text(' · ${s.t('h_estimate')}', style: pBody.copyWith(color: PC.muted)),
      ]));
    }
    return PBox(
      key: const ValueKey('ph_total'),
      border: color,
      padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
      onTap: missing.isEmpty ? null : _openEntry,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ?headline,
        if (missing.isNotEmpty) Text(s.f('h_missing', {'events': missing.map((e) => eventName(s, e)).join(', ')}), style: pH2.copyWith(color: PC.yellowText)),
        if (failed.isNotEmpty) Text(s.f('h_failing', {'events': failed.map(need).join(', ')}), style: pBody.copyWith(fontSize: 14.5, color: PC.redText)),
      ]),
    );
  }

  Widget _links() {
    PSlab link(IconData i, String key, VoidCallback f) => PSlab(icon: i, label: s.t(key), expand: true, onTap: f);
    return Column(children: [
      _pair(
        link(Icons.rule_rounded, 'l_rules', () => _push(PetRulesScreen(exam: _exam, gender: widget.gender, region: widget.region, lang: widget.lang))),
        link(Icons.fitness_center_rounded, 'l_workout',
            () => _push(WorkoutsScreen(lang: widget.lang, focus: _log.standing.weakest, events: [for (final e in _rules.events) e.event]))),
      ),
      _pair(
        link(Icons.monitor_weight_outlined, 'l_bmi', _openBmi),
        link(Icons.history_rounded, 'l_history', _openHistory),
      ),
      link(Icons.edit_note_rounded, 'l_full_test', _openEntry),
    ]);
  }

  Widget _bmiCard() {
    String? sub;
    final h = _profile.heightCm;
    if (h != null && _weights.isNotEmpty) {
      final w = (List.of(_weights)..sort((a, b) => a.date.compareTo(b.date))).last.kg;
      final r = Bmi.classify(weightKg: w, heightCm: h, gender: widget.gender, ageMonths: _profile.totalMonths);
      sub = s.f('bmi_last', {'b': fmtNum(r.bmi), 'cat': s.t('cat_${r.category.name}')});
    }
    return PBox(
      onTap: _openBmi,
      padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
      child: Row(children: [
        const Icon(Icons.monitor_weight_outlined, color: PC.lime),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(s.t('bmi_title'), style: pBody),
            if (sub != null) Text(sub, style: pSmall),
          ]),
        ),
        const Icon(Icons.chevron_right, color: PC.muted),
      ]),
    );
  }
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
