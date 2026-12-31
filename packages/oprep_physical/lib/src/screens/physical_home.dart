import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/plain.dart';
import 'package:oprep_style/oprep_style.dart' show DropArrow, G;

import '../bmi.dart';
import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../physical_log.dart';
import '../practice_result.dart';
import '../report/report_data.dart' show ReportFormat;
import '../strings.dart';
import '../theme.dart';
import '../widgets/celebration.dart';
import 'bmi_screen.dart';
import 'exam_box.dart';
import 'pet_entry_screen.dart';
import 'home_widgets.dart';
import 'photo_strip.dart';
import 'rules_screen.dart';
import 'run_history_screen.dart';
import 'run_watch_screen.dart';
import 'workouts_screen.dart';

/// The physical tab: exam switch, run hero, one collapsible box per practised exam (total and one strip per event,
/// each with its graph, marks table and practice list), and links (rules, workouts, BMI, run history, full test).
///
/// Every exam's practice is separate: an entry or GPS run belongs to the exam it was recorded for ([PhysicalLog]).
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
    this.onPetTestDeleted,
    this.onRunDeleted,
    this.onAnnounce,
    this.onShareReport,
    this.photos = const [],
    this.onAddPhoto,
    this.onDeletePhoto,
    this.onSharePhoto,
    this.photoBuilder,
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
    this.coachName,
    this.recordedCoach = true,
    this.onCoachNameChanged,
    this.runTargets = const {},
    this.onRunTargetChanged,
    this.onShareRun,
  });

  /// Share the picture of one run (see [buildRunCard]); null = no share button on the result and saved-run pages.
  final ValueChanged<RunSession>? onShareRun;

  /// Chosen target finish times for the running watch, by exam and gender (see [RunWatchScreen.runTargets]).
  final Map<String, int> runTargets;

  /// The student chose another target there; the host stores it.
  final void Function(String key, int seconds)? onRunTargetChanged;

  /// What the spoken running coach calls the student; null or empty = no name.
  final String? coachName;

  /// false = the running coach always speaks with the phone's own voice (see [RunWatchScreen.recordedCoach]).
  final bool recordedCoach;

  /// The student changed it on the running watch (may be empty); the host stores it.
  final ValueChanged<String>? onCoachNameChanged;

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
  /// Also called after a correction of an older day (the entry keeps its date).
  final ValueChanged<PetTestEntry>? onPetTestSaved;

  /// Remove the stored entry with the same date, exam, gender and region. When one event of a day is deleted, this is
  /// called first and [onPetTestSaved] right after it with the day's other events (if any). null = no delete button.
  final ValueChanged<PetTestEntry>? onPetTestDeleted;

  /// Remove the stored GPS run with the same start time. null = no delete button on GPS runs.
  final ValueChanged<RunSession>? onRunDeleted;

  /// A one-sentence result after a saved practice (also shown as the toast). The host decides whether to speak it.
  final ValueChanged<String>? onAnnounce;

  /// "Share" in an exam's box, after the student picked picture or PDF. null = no button.
  final void Function(PetExam exam, ReportFormat format)? onShareReport;

  /// The student's own jump/throw photos (absolute paths). The host stores them; pass a new list after every change.
  final List<PhotoRef> photos;

  /// "Add photo" for an event of an exam; the host picks, stores and passes the new [photos]. null = no photo section.
  final void Function(PetExam exam, PetEvent event)? onAddPhoto;

  /// Remove a photo and its file (already confirmed). null = no delete button.
  final ValueChanged<PhotoRef>? onDeletePhoto;

  /// Hand the photo to the phone's share sheet (Drive is one of the choices there). null = no button.
  final ValueChanged<PhotoRef>? onSharePhoto;

  /// How a photo is drawn. Default: Image.file.
  final PhotoBuilder? photoBuilder;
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

  /// Every exam's own log; the selected exam's is always there.
  late Map<PetExam, PhysicalLog> _logs;

  /// Boxes the student has open. Choosing an exam opens its box and closes the rest.
  late Set<PetExam> _open = {_exam};
  final _scroll = ScrollController();

  /// Changed on the running watch since this page opened (so it also holds when the host does not store it).
  String? _coachName;
  final Map<String, int> _runTargets = {};

  PhysicalLog get _log => _logs[_exam]!;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(PhysicalHome old) {
    super.didUpdateWidget(old);
    if (old.exam != widget.exam && widget.exam != _exam) {
      _exam = widget.exam;
      _open = {_exam};
    }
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

  void _rebuildLog() => _logs = {
        for (final e in PetExam.values) e: PhysicalLog(exam: e, gender: widget.gender, region: widget.region, entries: _pet, runs: _runs),
      };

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
      _open = {e};
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    widget.onExamChanged?.call(e);
  }

  void _onTestSaved(PetTestEntry raw) {
    final e = raw.results.runSeconds != null && raw.runAt == null ? raw.withResults(raw.results, runAt: _now) : raw;
    final log = _logs[e.exam]!;
    // The day's coin is one for all exams, so practising for a second exam does not pay twice.
    final today = [for (final x in _pet) if (x.gender == e.gender && DateUtils.isSameDay(x.date, e.date)) x];
    final m = mergePetEntry(_pet, e);
    setState(() {
      _pet = m.entries;
      _rebuildLog();
    });
    widget.onPetTestSaved?.call(m.merged);
    if (widget.petTestOpen && today.isEmpty) widget.onCoins?.call(widget.coinRules.petTest, 'pet_test');

    final recs = petRecords(log.entries, m.merged);
    for (final r in recs) {
      widget.onRecord?.call(r);
    }
    // Correcting a value already entered today can still set a record, but earns no second coin.
    final fresh = PetEvent.values.any((ev) => e.results.valueOf(ev) != null && today.every((x) => x.results.valueOf(ev) == null));
    if (recs.isNotEmpty && fresh) widget.onCoins?.call(widget.coinRules.personalBest, 'personal_best');
    _announce(log, _logs[e.exam]!, {for (final ev in PetEvent.values) ev: ?e.results.valueOf(ev)});
  }

  /// The result sentence, and the burst when something was really achieved.
  void _announce(PhysicalLog before, PhysicalLog after, Map<PetEvent, num> entered) {
    final line = practiceLine(s, after, entered);
    pToast(context, line);
    widget.onAnnounce?.call(line);
    final why = celebrationsFor(before, after, entered);
    if (why.isEmpty) return;
    showCelebration(context,
        title: s.t('c_${why.first.name}'),
        sub: entered.length == 1 && why.first.index > Celebration.testPass.index ? eventName(s, entered.keys.first) : examName(s, after.exam));
  }

  /// The stored entry of [e]'s day; old data may hold several for one day.
  PetTestEntry _dayOf(PetTestEntry e) => _pet.where((x) => samePetEntry(x, e)).reduce((a, b) => a.mergedWith(b));

  /// Sets ([v]) or clears (null) one event of [day]; the day's other events stay.
  /// No coins, records or burst: nothing new was achieved.
  void _change(PetTestEntry day, PetEvent ev, num? v) {
    final results = PetResults.fromValues({
      for (final x in PetEvent.values) x: ?(x == ev ? v : day.results.valueOf(x)),
    });
    final empty = PetEvent.values.every((x) => results.valueOf(x) == null);
    final next = day.withResults(results), rest = removePetEntry(_pet, day);
    _pet = empty ? rest : mergePetEntry(rest, next).entries;
    if (v == null) widget.onPetTestDeleted?.call(day);
    if (!empty) widget.onPetTestSaved?.call(next);
  }

  Future<void> _edit(PetTestEntry e, EventRule rule) async {
    final day = _dayOf(e);
    final v = await showPSheet<num>(context,
        (_) => QuickEntrySheet(rule: rule, s: s, initial: day.results.valueOf(rule.event), title: '${examName(s, day.exam)} · ${fmtDate(s, day.date)}'));
    if (v == null || !mounted) return;
    setState(() {
      _change(day, rule.event, v);
      _rebuildLog();
    });
    pToast(context, s.t('pl_edited'));
  }

  Future<void> _confirmDelete(DateTime day, String what, VoidCallback delete) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => themed(Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(key: const ValueKey('ph_delete'), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(s.f('pl_delete_q', {'d': fmtDate(s, day)}), style: pH2.copyWith(color: Plain.title(PC.text, bad: true))),
            const SizedBox(height: 4),
            Text(what, style: pBody.copyWith(fontSize: 15, color: PC.muted)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: PButton(label: s.t('pl_keep'), outline: true, onPressed: () => Navigator.of(c).pop(false))),
              const SizedBox(width: 10),
              Expanded(child: PButton(label: s.t('pl_delete'), outline: true, danger: true, onPressed: () => Navigator.of(c).pop(true))),
            ]),
          ]),
        ),
      )),
    );
    if (yes != true || !mounted) return;
    setState(() {
      delete();
      _rebuildLog();
    });
    pToast(context, s.t('pl_deleted'));
  }

  /// Only this event of that day; the same day's other events stay.
  void _deleteEntry(PetTestEntry e, EventRule rule) {
    final day = _dayOf(e), ev = rule.event;
    _confirmDelete(
      day.date,
      '${examName(s, day.exam)} · ${eventName(s, ev)} ${fmtEventValue(s, ev, day.results.valueOf(ev), wholeFeet: rule.wholeFeet)}',
      () => _change(day, ev, null),
    );
  }

  void _deleteRun(RunSession r) => _confirmDelete(
        r.startedAt,
        '${examName(s, r.exam)} · ${s.t('pl_gps')} ${fmtFinish(r.targetTimeMs! / 1000)}',
        () {
          _runs = [for (final x in _runs) if (x.startedAt != r.startedAt) x];
          widget.onRunDeleted?.call(r);
        },
      );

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

  void _onBool(EventRule rule, bool passed) {
    final v = passed ? 1 : 0;
    final had = _log.samples(rule.event);
    if (had.isNotEmpty && had.last.value == v && had.last.day == _today) return;
    _onTestSaved(PetTestEntry(
        date: _today, exam: _exam, gender: widget.gender, region: widget.region, results: PetResults.fromValues({rule.event: v})));
  }

  Future<void> _pickExam() async {
    final e = await showPSheet<PetExam>(
      context,
      (c) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('choose_exam'), style: pH2.copyWith(color: Plain.title(PC.text))),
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

  /// चित्र या PDF? फिर host बनाकर भेजता है।
  Future<void> _share(PetExam e) async {
    final f = await showPSheet<ReportFormat>(
      context,
      (c) => Column(key: const ValueKey('ph_share_sheet'), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('rp_sheet'), style: pH2.copyWith(color: Plain.title(PC.text))),
        Text(examName(s, e), style: pSmall),
        const SizedBox(height: 10),
        for (final (f, icon, key) in const [
          (ReportFormat.png, Icons.image_rounded, 'rp_png'),
          (ReportFormat.pdf, Icons.picture_as_pdf_rounded, 'rp_pdf'),
        ]) ...[
          PButton(label: s.t(key), icon: icon, outline: f != ReportFormat.png, onPressed: () => Navigator.of(c).pop(f)),
          Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 10), child: Text(s.t('${key}_sub'), textAlign: TextAlign.center, style: pSmall)),
        ],
      ]),
    );
    if (f != null && mounted) widget.onShareReport?.call(e, f);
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
        coachName: _coachName ?? widget.coachName,
        recordedCoach: widget.recordedCoach,
        onCoachNameChanged: (n) {
          _coachName = n;
          widget.onCoachNameChanged?.call(n);
        },
        onShareRun: widget.onShareRun,
        runTargets: {...widget.runTargets, ..._runTargets},
        onRunTargetChanged: (key, seconds) {
          _runTargets[key] = seconds;
          widget.onRunTargetChanged?.call(key, seconds);
        },
        onSaved: (r) {
          final before = _logs[r.exam]!;
          setState(() {
            _runs = [..._runs, r];
            _rebuildLog();
          });
          widget.onRunSaved?.call(r);
          if (!r.reachedTarget) return;
          // after the watch's own "saved" toast, so the result line is the one that stays
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _announce(before, _logs[r.exam]!, {PetEvent.run: r.targetTimeMs! / 1000});
          });
        },
      ));

  void _openHistory() =>
      _push(RunHistoryScreen(runs: _runs, exam: _exam, gender: widget.gender, region: widget.region, lang: widget.lang, onShareRun: widget.onShareRun));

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
    final gap = SizedBox(height: Plain.on ? 6 : 10);
    // the selected exam first, then every other exam with practice, newest practice first
    final others = [for (final l in _logs.values) if (l.exam != _exam && l.hasData) l]..sort((a, b) => b.lastDay!.compareTo(a.lastDay!));
    final boxes = [if (r.available) _exam, for (final l in others) l.exam];
    final children = <Widget>[
      _examStrip(),
      gap,
      if (!r.available) ...[
        PNote(s.t(r.unavailableKey!) + (r.secondary ? ' (${s.t('secondary_src')})' : '')),
        gap,
        _bmiCard(),
        gap,
      ] else ...[
        if (r.run != null) ...[_runHero(r.run!), gap],
      ],
      for (final e in boxes) ...[_box(e), gap],
      if (r.available) ...[
        _links(),
        gap,
        Text(s.t('health_line'), style: pSmall.copyWith(color: PC.muted.pg), textAlign: TextAlign.center),
      ],
    ];
    final list = ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(12, 10, 12, 24), children: children);
    return themed(widget.showAppBar ? Scaffold(appBar: AppBar(title: Text(s.t('physical'))), body: list) : Material(color: Duo.golden ? Colors.transparent : PC.page, child: list));
  }

  Widget _box(PetExam e) {
    final log = _logs[e]!, selected = e == _exam;
    return ExamBox(
      key: ValueKey('ph_exambox_${e.id}'),
      log: log,
      s: s,
      today: _today,
      open: _open.contains(e),
      onToggle: () => setState(() => _open.contains(e) ? _open.remove(e) : _open.add(e)),
      selected: selected,
      onChoose: selected || !_exams.contains(e) ? null : () => _setExam(e),
      onRun: _openRun,
      onEvent: _quickEntry,
      onBool: _onBool,
      onEdit: _edit,
      onDelete: widget.onPetTestDeleted == null ? null : _deleteEntry,
      onDeleteRun: widget.onRunDeleted == null ? null : _deleteRun,
      onOpenRun: (r) => _push(RunDetailScreen(run: r, lang: widget.lang, onShareRun: widget.onShareRun)),
      onShare: widget.onShareReport == null ? null : () => _share(e),
      photos: PhotoActions(
        photos: widget.photos,
        onAdd: widget.onAddPhoto,
        onDelete: widget.onDeletePhoto,
        onShare: widget.onSharePhoto,
        builder: widget.photoBuilder,
      ),
    );
  }

  Widget _examStrip() {
    final many = _exams.any((e) => e != _exam);
    return Semantics(
      button: many,
      child: PBox(
        key: const ValueKey('ph_exam'),
        border: G.gold2,
        padding: Plain.on ? const EdgeInsets.fromLTRB(12, 2, 10, 2) : const EdgeInsets.fromLTRB(12, 6, 10, 6),
        onTap: many ? _pickExam : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Row(children: [
            Expanded(child: PFit(Text(examName(s, _exam), style: pH2.copyWith(color: Plain.title(PC.lime))))),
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
      padding: Plain.on ? const EdgeInsets.fromLTRB(10, 6, 10, 6) : const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.directions_run_rounded, color: Plain.title(PC.lime), size: 24),
          const SizedBox(width: 6),
          Expanded(
            child: PFit(Text([eventName(s, PetEvent.run), if (run.implementKey != null) s.t(run.implementKey!)].join(' · '), style: pH2.copyWith(color: Plain.title(PC.text)))),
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
        // सफ़ेद में ▶ वाला बटन हरा होता है; यहाँ शीर्षक हरा है, इसलिए दौड़ता आदमी (नीला बटन)
        PButton(label: s.t('start_run'), icon: Plain.on ? Icons.directions_run_rounded : Icons.play_arrow_rounded, onPressed: _openRun),
        const SizedBox(height: 4),
        Text(s.t('rw_live_fb'), textAlign: TextAlign.center, style: pSmall.copyWith(color: PC.text, fontSize: 13.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        EarphoneLine(s, center: true),
      ]),
    );
  }

  Widget _links() {
    PSlab link(IconData i, String key, Color tone, VoidCallback f) => PSlab(icon: i, tone: tone, label: s.t(key), expand: true, onTap: f);
    return Column(children: [
      pPair(
        link(Icons.rule_rounded, 'l_rules', G.blue, () => _push(PetRulesScreen(exam: _exam, gender: widget.gender, region: widget.region, lang: widget.lang))),
        link(Icons.fitness_center_rounded, 'l_workout', G.orange,
            () => _push(WorkoutsScreen(lang: widget.lang, focus: _log.standing.weakest, events: [for (final e in _rules.events) e.event]))),
      ),
      pPair(
        link(Icons.monitor_weight_outlined, 'l_bmi', G.cyan, _openBmi),
        link(Icons.history_rounded, 'l_history', G.violet, _openHistory),
      ),
      link(Icons.edit_note_rounded, 'l_full_test', G.green, _openEntry),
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
  // shot put compared in whole feet where the exam counts them so (17'6" is not a record over 17'0")
  num? val(PetTestEntry t, PetEvent ev) {
    final v = t.results.valueOf(ev);
    final rule = score.rules.rule(ev);
    return v == null || rule == null ? v : PetEngine.normalize(rule, v);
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
