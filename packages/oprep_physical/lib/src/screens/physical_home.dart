import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import '../bmi.dart';
import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../physical_log.dart';
import '../practice_result.dart';
import '../report/report_data.dart' show ReportFormat;
import '../clip_voice.dart';
import '../run_settings.dart';
import '../run_target.dart';
import '../run_tracker.dart';
import '../services.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/mentor_card.dart';
import '../widgets/celebration.dart';
import '../widgets/game.dart';
import '../widgets/watch_ui.dart';
import 'bmi_screen.dart';
import 'exam_box.dart';
import 'pet_entry_screen.dart';
import 'home_widgets.dart';
import 'photo_strip.dart';
import 'ready_pad.dart';
import 'rules_screen.dart';
import 'run_history_screen.dart';
import 'run_watch_screen.dart';
import 'settings_sheet.dart';
import 'side_panel.dart';
import 'coach_report_screen.dart';
import 'level_panel.dart';
import 'pain_check_screen.dart';
import 'start_choices.dart';
import 'technique_screen.dart';
import 'warmup_screen.dart';
import 'practice_screen.dart';
import 'measure_screen.dart';
import 'test_board.dart';
import 'workouts_screen.dart';

/// The physical tab, made for one tap: exam, target, stopwatch, start. "मेरी प्रगति" opens below it with one box per
/// practised exam (total and one strip per event, each with its graph, marks table and practice list); everything else
/// (run history, rules, workouts, BMI, full test) is in the side panel.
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
    this.onMentor,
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
    this.examChosen = true,
    this.runSettings = const RunSettings(),
    this.playerName,
    this.onBuzz,
    this.board = false,
    this.onMenu,
    this.pro,
    this.onRunSettingsChanged,
    this.panel,
    this.locationSource,
    this.phone = const RunPhone(),
    this.voice,
    this.clock,
  });

  /// false = nobody has chosen an exam yet: the list is open and the run waits for the choice.
  final bool examChosen;

  /// Voice, encouragement, sunlight, track and watch style; the host stores what the callback hands back.
  final RunSettings runSettings;

  /// The student's name on the first page, like a player's; null = the page's own title.
  final String? playerName;

  /// After a run and after every entry: today's test of the exam, its card and the way to the next event.
  final bool board;

  /// The host's own menu behind the first page's menu button.
  final VoidCallback? onMenu;

  /// What is closed; null = everything is open.
  final ProGate? pro;

  /// See [RunWatchScreen.onBuzz].
  final VoidCallback? onBuzz;
  final ValueChanged<RunSettings>? onRunSettingsChanged;

  /// A host with its own menu shows the side panel's entries there (then this page has no menu button).
  final PhysicalPanel? panel;

  /// See [RunWatchScreen]; the page itself uses the source only to have GPS warm before the start.
  final RunLocationSource? locationSource;
  final RunPhone phone;
  final RunVoice? voice;
  @visibleForTesting
  final Duration Function()? clock;

  /// Opens WhatsApp or a call to the academy's trainer (see [MentorCard]); null = never offered.
  final OnMentor? onMentor;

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

class _PhysicalHomeState extends State<PhysicalHome> with WidgetsBindingObserver {
  late PStrings s;
  late PetExam _exam = widget.exam;
  late List<PetTestEntry> _pet;
  late List<RunSession> _runs;
  late List<WeightEntry> _weights;
  late BodyProfile _profile;

  /// Every exam's own log; the selected exam's is always there.
  late Map<PetExam, PhysicalLog> _logs;

  /// Boxes of "मेरी प्रगति" the student has open. Choosing an exam opens its box and closes the rest.
  late Set<PetExam> _open = {_exam};
  final _scroll = ScrollController();

  /// "मेरी प्रगति" is a page of its own; it follows this state.
  final _tick = ValueNotifier(0);

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _pages();
  }

  void _pages() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tick.value++;
      });

  /// An event strip to open there (from the side panel).
  ({PetEvent event})? _show;

  /// The exam list is open.
  bool _picking = false;

  /// Changed since this page opened (so it also holds when the host does not store it).
  String? _coachName;
  final Map<String, int> _runTargets = {};
  late RunSettings _set = widget.runSettings;

  late final RunLocationSource _src = widget.locationSource ?? const GeolocatorRunSource();
  RunVoice? _ownVoice;

  /// Only for "आवाज़ परखें" in the settings; the run has its own.
  RunVoice get _voice => _ownVoice ??= widget.voice ?? ClipRunVoice(recorded: widget.recordedCoach);

  PhysicalLog get _log => _logs[_exam]!;

  @override
  void dispose() {
    widget.panel?._home = null;
    WidgetsBinding.instance.removeObserver(this);
    _gpsOff();
    _ownVoice?.stop().ignore();
    _scroll.dispose();
    _tick.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _sync();
    widget.panel?._home = this;
    WidgetsBinding.instance.addObserver(this);
  }

  // ---- GPS while this page is in front: warm for the start, off after two minutes, and it never asks for anything

  StreamSubscription<RunFix>? _gps;
  Timer? _gpsLimit;
  RunFix? _fix;
  DateTime _fixAt = DateTime(0);
  LocationAccess? _access;
  bool _visible = false, _away = false;

  bool get _wantsGps => _visible && !_away && (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) == AppLifecycleState.resumed;

  void _gpsOff() {
    _gps?.cancel();
    _gps = null;
    _gpsLimit?.cancel();
  }

  Future<void> _gpsOn() async {
    if (_gps != null || !_wantsGps || _rules.run == null) return;
    final a = await _src.check();
    if (!mounted) return;
    setState(() => _access = a);
    if (a != LocationAccess.granted || _gps != null || !_wantsGps) return;
    _gps = _src
        .fixes(foreground: false, notificationTitle: s.t('notif_title'), notificationText: s.t('notif_text'), channelName: s.t('notif_channel'))
        .listen((f) {
      final before = _gpsState;
      _fix = f;
      _fixAt = DateTime.now();
      if (mounted && _gpsState != before) setState(() {});
    }, onError: (_) {
      _gpsOff();
      if (mounted) setState(() => _access = LocationAccess.serviceOff);
    });
    _gpsLimit = Timer(const Duration(minutes: 2), () {
      _gpsOff();
      if (mounted) setState(() => _fix = null);
    });
  }

  GpsNow get _gpsState => gpsNow(allowed: _access == LocationAccess.granted, fix: switch (_fix) { final f? => (accuracy: f.accuracy), _ => null });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // a host keeps hidden tabs alive with their tickers off; a page on top of this one does the same
    _visible = TickerMode.valuesOf(context).enabled;
    _visible ? _gpsOn() : _gpsOff();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _wantsGps ? _gpsOn() : _gpsOff();

  @override
  void didUpdateWidget(PhysicalHome old) {
    super.didUpdateWidget(old);
    _pages();
    if (old.panel != widget.panel) widget.panel?._home = this;
    if (old.runSettings != widget.runSettings) _set = widget.runSettings;
    if (!old.examChosen && widget.examChosen) _picking = false;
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
    final tell = !widget.examChosen || e != _exam;
    setState(() {
      _picking = false;
      if (e == _exam) return;
      _exam = e;
      _open = {e};
      _show = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (tell) widget.onExamChanged?.call(e);
    _gpsOn();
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
  void _announce(PhysicalLog before, PhysicalLog after, Map<PetEvent, num> entered, {double lift = 0}) {
    final line = practiceLine(s, after, entered);
    if (!widget.board) pToast(context, line, lift: lift); // the board says it all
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
    HapticFeedback.lightImpact();
    pToast(context, s.t('pl_edited'));
  }

  Future<void> _confirmDelete(DateTime day, String what, VoidCallback delete) async {
    final yes = await pConfirm(context,
        key: const ValueKey('ph_delete'), title: s.f('pl_delete_q', {'d': fmtDate(s, day)}), body: what, no: s.t('pl_keep'), yes: s.t('pl_delete'), icon: Icons.delete_outline_rounded);
    if (!yes || !mounted) return;
    HapticFeedback.mediumImpact();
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

  void _openEntry() => _closed() ? null : _push(PetEntryScreen(
        exam: _exam,
        gender: widget.gender,
        region: widget.region,
        lang: widget.lang,
        date: _today,
        onSave: (e) {
          _onTestSaved(e);
          // the entry page closes itself right after this
          if (widget.board) WidgetsBinding.instance.addPostFrameCallback((_) => _openBoard());
        },
      ));

  /// The chosen exam's test of today.
  DayTest _day() => DayTest(exam: _exam, rules: _rules, values: {
        for (final e in _rules.events)
          if (_log.samples(e.event).lastOrNull case final x? when DateUtils.isSameDay(x.day, _today)) e.event: x.value,
      });

  bool get _locked => widget.pro?.locked ?? false;

  /// An entry that needs PRO opens the PRO page instead.
  bool _closed() {
    if (_locked) widget.pro!.onPro();
    return _locked;
  }

  void _openBoard() {
    if (!mounted) return;
    _push(TestBoardScreen(
      s: s,
      day: _day,
      tick: _tick,
      playerName: widget.playerName,
      onEnter: _enterEvent,
      onShare: widget.onShareReport == null ? null : () => widget.onShareReport!(_exam, ReportFormat.png),
    ));
  }

  Future<void> _quickEntry(EventRule rule) async {
    if (_closed()) return;
    if (await _enterEvent(rule) && widget.board) _openBoard();
  }

  Future<bool> _enterEvent(EventRule rule) async {
    final v = await showPSheet<num>(context, (_) => QuickEntrySheet(rule: rule, s: s, previous: _log.latest(rule.event)));
    if (v == null || !mounted) return false;
    _onTestSaved(PetTestEntry(
        date: _today, exam: _exam, gender: widget.gender, region: widget.region, results: PetResults.fromValues({rule.event: v})));
    return true;
  }

  void _onBool(EventRule rule, bool passed) {
    final v = passed ? 1 : 0;
    final had = _log.samples(rule.event);
    if (had.isNotEmpty && had.last.value == v && had.last.day == _today) return;
    _onTestSaved(PetTestEntry(
        date: _today, exam: _exam, gender: widget.gender, region: widget.region, results: PetResults.fromValues({rule.event: v})));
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
          Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: Text(s.t('${key}_sub'), textAlign: TextAlign.center, style: pSmall)),
        ],
      ]),
    );
    if (f != null && mounted) widget.onShareReport?.call(e, f);
  }

  // ------------------------------------------------------------ the run

  String get _targetKey => RunTarget.keyOf(_exam, widget.gender);
  RunTarget get _target => RunTarget.pick(_exam, widget.gender, _rules.run!, _runTargets[_targetKey] ?? widget.runTargets[_targetKey]);

  void _setTarget(String key, int seconds) {
    setState(() => _runTargets[key] = seconds);
    widget.onRunTargetChanged?.call(key, seconds);
  }

  void _setSettings(RunSettings x) {
    if (x == _set) return;
    if (_set.voice && !x.voice) _ownVoice?.stop().ignore();
    setState(() => _set = x);
    widget.onRunSettingsChanged?.call(x);
  }

  void _setName(String n) {
    _coachName = n;
    widget.onCoachNameChanged?.call(n);
  }

  Future<void> _openSettings() => showRunSettings(
        context,
        board: widget.board,
        s: s,
        exam: _exam,
        gender: widget.gender,
        rule: _rules.run!,
        target: _target,
        settings: _set,
        onChanged: _setSettings,
        name: coachNameField(_coachName ?? widget.coachName),
        onName: _setName,
        voice: _voice,
      );

  /// One tap: the countdown starts on the next page as soon as GPS is good, at once if it already is.
  Future<void> _openRun() async {
    if (widget.board && !await widget.phone.batteryFree()) {
      if (!mounted) return;
      final yes = await pAsk(context, key: const ValueKey('rn_battery'), icon: Icons.battery_charging_full_rounded, title: s.t('bt_title'), body: s.t('bt_body'), no: s.t('bt_no'), yes: s.t('bt_yes'));
      if (yes) await widget.phone.askBattery();
    }
    if (!mounted) return;
    _away = true;
    _gpsOff();
    _ownVoice?.stop().ignore();
    final fresh = _fix != null && DateTime.now().difference(_fixAt).inSeconds < 10;
    await Navigator.of(context).push(_NoSlide<void>(
      builder: (_) => RunWatchScreen(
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
        onCoachNameChanged: _setName,
        onShareRun: widget.onShareRun,
        onMentor: widget.board ? widget.onMentor : null,
        runTargets: {...widget.runTargets, ..._runTargets},
        onRunTargetChanged: _setTarget,
        settings: _set,
        onSettingsChanged: _setSettings,
        autoStart: true,
        onBuzz: widget.onBuzz,
        pro: widget.pro,
        day: widget.board ? _day : null,
        onEnterEvent: _enterEvent,
        onShareDay: widget.onShareReport == null ? null : () => widget.onShareReport!(_exam, ReportFormat.png),
        onProgress: widget.board ? () => _openProgress(null) : null,
        firstFix: fresh ? _fix : null,
        locationSource: widget.locationSource,
        phone: widget.phone,
        voice: widget.voice,
        clock: widget.clock,
        onSaved: (r) {
          final before = _logs[r.exam]!;
          setState(() {
            _runs = [..._runs, r];
            _rebuildLog();
          });
          widget.onRunSaved?.call(r);
          if (!r.reachedTarget || r.vehicle || _locked) return;
          // after the watch's own "saved" toast, so the result line is the one that stays
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _announce(before, _logs[r.exam]!, {PetEvent.run: r.targetTimeMs! / 1000}, lift: 56); // above the button of the result page
          });
        },
      ),
    ));
    if (!mounted) return;
    _away = false;
    _fix = null;
    _gpsOn();
  }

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
    final r = _rules, run = r.run;
    final top = widget.showAppBar;
    // on the picker nothing else can be pressed; the watch waits in the dark
    final under = run != null
        ? ReadyPad(
            s: s,
            exam: _exam,
            gender: widget.gender,
            rule: run,
            target: _target,
            onTarget: (t) => _setTarget(_targetKey, t.seconds),
            look: _set.look,
            onLook: (x) => _setSettings(_set.copyWith(look: x)),
            gps: _gpsState,
            onStart: _picking ? null : _openRun,
            tools: top ? null : _tools(menuLast: true),
            last: _lastRun,
            pro: widget.pro,
            onLast: () => _openProgress(null),
            track: _set.track,
            startLabel: widget.board ? s.t('start_test') : null,
            onPain: widget.board ? _openPain : null,
            onFriend: widget.board ? _openFriend : null,
            friend: _trial != null,
            onTrack: widget.board ? (x) => _setSettings(_set.copyWith(track: x)) : null,
          )
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!top) Align(alignment: Alignment.centerRight, child: _tools(menuLast: true)),
            if (!r.available) ...[
              const SizedBox(height: 8),
              PNote(s.t(r.unavailableKey!) + (r.secondary ? ' (${s.t('secondary_src')})' : '')),
              SizedBox(height: PS.gap),
              _bmiCard(),
            ],
          ]);
    final first = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (top) _head(),
      GoldHead(s.t('rd_today'), key: const ValueKey('rd_today'), size: 16),
      _examStrip(),
      const SizedBox(height: 4),
      Expanded(
        child: !_picking
            ? under
            : Stack(fit: StackFit.expand, children: [
                IgnorePointer(child: ExcludeSemantics(child: Opacity(opacity: .22, child: under))),
                Align(alignment: Alignment.topCenter, child: _examList()),
              ]),
      ),
    ]);
    final page = CustomScrollView(controller: _scroll, slivers: [
      SliverPadding(padding: EdgeInsets.fromLTRB(16, top ? 8 : 10, 16, 10), sliver: SliverFillRemaining(hasScrollBody: false, child: first)),
    ]);
    if (!top) return themed(Material(color: Colors.transparent, child: Duo.golden ? page : PageBack(child: page)));
    return themed(Scaffold(body: PageBack(stadium: true, child: SafeArea(bottom: false, child: page))));
  }

  /// The selected exam first, then every other exam with practice, newest practice first.
  List<PetExam> get _boxes {
    final others = [for (final l in _logs.values) if (l.exam != _exam && l.hasData) l]..sort((a, b) => b.lastDay!.compareTo(a.lastDay!));
    return [if (_rules.available) _exam, for (final l in others) l.exam];
  }

  Widget _head() {
    final back = Navigator.of(context).canPop();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        back
            ? SquareBtn(key: const ValueKey('rd_back'), icon: Icons.arrow_back_rounded, label: MaterialLocalizations.of(context).backButtonTooltip, onTap: () => Navigator.of(context).maybePop())
            : _menuBtn(),
        const SizedBox(width: 10),
        Expanded(
          child: switch (_trial == null ? widget.playerName?.trim() : s.f('fr_tag', {'n': _trial!.name.isEmpty ? s.t('fr_friend') : _trial!.name})) {
            final n? when n.isNotEmpty => Align(alignment: Alignment.centerLeft, child: PlayerTag(n)),
            _ => PFit(Text(s.t('physical'), style: wTitle.copyWith(fontSize: 22, color: PC.text.pg))),
          },
        ),
        const SizedBox(width: 8),
        _tools(menuLast: back),
      ]),
    );
  }

  Widget _menuBtn() => SquareBtn(key: const ValueKey('rd_menu'), icon: Icons.menu_rounded, label: s.t('rd_menu'), gold: true, onTap: widget.onMenu ?? _openPanel);

  /// Voice, settings and (where the host has no place for it) the side panel.
  Widget _tools({required bool menuLast}) => Row(mainAxisSize: MainAxisSize.min, children: [
        if (_rules.run != null) ...[
          VoiceBtn(key: const ValueKey('rd_voice'), s: s, on: _set.voice, onChanged: (on) => _setSettings(_set.copyWith(voice: on))),
          const SizedBox(width: 8),
          SquareBtn(key: const ValueKey('rd_gear'), icon: Icons.settings_rounded, label: s.t('rd_settings'), onTap: _openSettings),
        ],
        if (menuLast && widget.panel == null) ...[
          const SizedBox(width: 8),
          SquareBtn(key: const ValueKey('rd_menu'), icon: Icons.apps_rounded, label: s.t('rd_menu'), onTap: _openPanel),
        ],
      ]);

  // ---- side panel

  List<PanelItem> _panelItems() {
    final events = [for (final e in _rules.events) if (e.event != PetEvent.run) e.event];
    final names = [for (final e in events) eventName(s, e)];
    return [
      (id: 'progress', icon: Icons.insights_rounded, color: WC.blue, label: s.t('pn_progress'), open: () => _openProgress(null)),
      if (_rules.available) (id: 'full_test', icon: Icons.edit_note_rounded, color: WC.green, label: s.t('pn_full'), open: _openEntry),
      if (events.isNotEmpty)
        (
          id: 'events',
          icon: Icons.height_rounded,
          color: WC.orange,
          label: names.length == 1 ? names.single : '${names.take(names.length - 1).join(', ')}${s.t('rd_and')}${names.last}',
          open: () => _openProgress(events.first),
        ),
      (id: 'history', icon: Icons.history_rounded, color: WC.tealBadge, label: s.t('l_history'), open: _openHistory),
      (id: 'rules', icon: Icons.menu_book_rounded, color: WC.violet, label: s.t('pn_rules'), open: () => _push(AllRulesScreen(exam: _exam, exams: _exams, gender: widget.gender, region: widget.region, lang: widget.lang))),
      (id: 'bmi', icon: Icons.monitor_weight_rounded, color: WC.green, label: s.t('pn_bmi'), open: _openBmi),
      if (_rules.available)
        (
          id: 'workout',
          icon: Icons.fitness_center_rounded,
          color: WC.red,
          label: s.t('l_workout'),
          open: () => _push(WorkoutsScreen(lang: widget.lang, focus: _log.standing.weakest, events: [for (final e in _rules.events) e.event])),
        ),
      // practice stands behind the test
      if (widget.board && !_locked) ...[
        (id: 'technique', icon: Icons.directions_run_rounded, color: WC.green, label: s.t('tq_title'), open: () => _push(TechniqueScreen(s: s, girl: widget.gender == PetGender.female, saveLegs: _exam == PetExam.homeguard && widget.gender == PetGender.female, onMentor: widget.onMentor))),
        (id: 'warmup', icon: Icons.self_improvement_rounded, color: WC.orange, label: s.t('wu_title'), open: () => _push(WarmupScreen(s: s, onReady: () => Navigator.of(context).pop()))),
        (id: 'practice', icon: Icons.timer_rounded, color: WC.red, label: s.t('pc_run'), open: () => _push(PracticeScreen(s: s, exam: _exam, rule: _rules.run, target: _rules.run == null ? null : _target, onMentor: widget.onMentor))),
        (id: 'measure', icon: Icons.straighten_rounded, color: WC.tealBadge, label: s.t('mt_title'), open: () => _push(MeasureScreen(s: s))),
      ],
      if (_rules.run != null) (id: 'settings', icon: Icons.settings_rounded, color: WC.slate, label: s.t('rd_settings'), open: _openSettings),
    ];
  }

  void _openPanel() => showSidePanel(context, title: s.t('physical'), close: s.t('rd_close'), items: _panelItems());

  /// The last finished run of the chosen exam.
  RunSession? get _lastRun {
    RunSession? x;
    for (final r in _runs) {
      if (r.exam != _exam || r.gender != widget.gender || r.vehicle || !r.reachedTarget) continue;
      if (x == null || r.startedAt.isAfter(x.startedAt)) x = r;
    }
    return x;
  }

  /// "मेरी प्रगति": every exam's box on its own page, with the strip of [event] open.
  void _openProgress(PetEvent? event) {
    setState(() {
      _picking = false;
      _open = {..._open, _exam};
      _show = event == null ? null : (event: event);
    });
    _push(ListenableBuilder(listenable: _tick, builder: (context, _) => mounted ? _progressPage(context) : const SizedBox.shrink()));
  }

  Widget _progressPage(BuildContext context) => themed(Scaffold(
        key: const ValueKey('rd_progress_page'),
        appBar: pAppBar(context, s.t('pn_progress')),
        body: PageBack(
          stadium: true,
          child: SafeArea(
            top: false,
            child: CustomScrollView(slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(PS.edge, 10, PS.edge, 24),
                sliver: SliverToBoxAdapter(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (!_log.hasData) ...[PNote(s.t(_rules.unavailableKey ?? 'pr_empty')), SizedBox(height: PS.gap)],
                  if (_locked)
                    LockedView(s: s, onPro: widget.pro!.onPro, child: _progress())
                  else
                    _progress(),
                  if (_rules.available) Text(s.t('health_line'), style: pSmall.copyWith(color: PC.muted.pg), textAlign: TextAlign.center),
                ])),
              ),
            ]),
          ),
        ),
      ));

  // the advice table is still to come; until then the page shows the laps only
  void _openReport() => _push(CoachReportScreen(
      s: s, runs: [for (final r in _runs) if (r.exam == _exam && r.gender == widget.gender && r.reachedTarget && !r.vehicle) r]..sort((a, b) => a.startedAt.compareTo(b.startedAt)), advise: (_) => const [], onMentor: widget.onMentor));

  /// A friend's trial run; null = the owner runs.
  TrialRun? _trial;

  void _openFriend() {
    if (_trial != null) {
      setState(() => _trial = null);
      return;
    }
    _push(FriendScreen(
        s: s,
        exam: _exam,
        onStart: (x) {
          Navigator.of(context).pop();
          setState(() => _trial = x);
        }));
  }

  void _openPain() => _push(PainCheckScreen(
      s: s,
      onGo: (_, _) => Navigator.of(context).pop()));

  Widget _progress() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_log.hasData && _rules.run != null) ...[
          LevelPanel(key: const ValueKey('pr_level'), log: _log, s: s, today: _today, run: _rules.run!, target: _target, runs: math.max(_runs.where((r) => r.exam == _exam && r.reachedTarget).length, _log.samples(PetEvent.run).length)),
          SizedBox(height: PS.gap),
          LineRow(key: const ValueKey('pr_report'), icon: Icons.record_voice_over_rounded, color: WC.red, label: s.t('cr_title'), height: 46, end: LineRow.next, onTap: _openReport),
          SizedBox(height: PS.gap),
        ],
        for (final e in _boxes) ...[_box(e), SizedBox(height: PS.gap)],
      ]);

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
      show: selected ? _show : null,
    );
  }

  Widget _examStrip() {
    final many = _exams.any((e) => e != _exam);
    return Tap(
      key: const ValueKey('ph_exam'),
      onTap: many ? () => setState(() => _picking = !_picking) : null,
      child: Container(
        height: 40,
        padding: const EdgeInsets.fromLTRB(16, 0, 10, 0),
        decoration: ShapeDecoration(
          gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Duo(0xFF27346F, 0xFFFFFFFF), Duo(0xFF151C40, 0xFFFFF3CF, 0xFFFFFFFF)]),
          shape: SlantBorder(slant: 10, side: BorderSide(color: Duo.golden ? G.goldB : G.gold2, width: 1.5)),
        ),
        child: Row(children: [
          Expanded(child: PFit(Text(examName(s, _exam), style: wTitle.copyWith(color: WC.title)))),
          const SizedBox(width: 8),
          // the exam's name keeps at least half of the strip
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .4),
            child: PFit(Row(mainAxisSize: MainAxisSize.min, children: [
              if (_rules.run case final r?) ...[PTag(runName(s, r), bg: const Duo(0xFF157A3C, 0xFF157A3C, 0xFF157A3C), fg: Colors.white), const SizedBox(width: 4)],
              PTag(s.t('gender_${widget.gender.id}'), bg: const Duo(0xFF1D4ED8, 0xFF1D4ED8, 0xFF1457B8), fg: Colors.white),
              if (_exam == PetExam.sscgd) ...[const SizedBox(width: 4), PTag(s.t('region_short_${widget.region.id}'))],
            ])),
          ),
          if (many) ...[const SizedBox(width: 6), DropArrow(color: G.gold1, size: 28, open: _picking, animate: !MediaQuery.disableAnimationsOf(context) && !_picking)],
        ]),
      ),
    );
  }

  static IconData _examIcon(PetExam e) => switch (e) {
        PetExam.sipahi => Icons.local_police_rounded,
        PetExam.daroga => Icons.military_tech_rounded,
        PetExam.sscgd => Icons.shield_rounded,
        PetExam.agniveer => Icons.flag_rounded,
        PetExam.homeguard => Icons.security_rounded,
        PetExam.ntpc => Icons.train_rounded,
        _ => Icons.local_police_rounded,
      };

  /// Every exam with its real distance and limit.
  Widget _examList() => Container(
        key: const ValueKey('rd_exams'),
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
        decoration: ShapeDecoration(
            color: const Duo(0xFF10162E, 0xFFF4EBD3, 0xFFFFFFFF), shape: ChamferShape(cut: 10, side: BorderSide(color: Duo.golden ? G.goldB : G.gold2, width: 1.5))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, e) in _exams.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: LineRow(
                key: ValueKey('rd_exam_${e.id}'),
                icon: _examIcon(e),
                color: WC.badges[i % WC.badges.length],
                label: examName(s, e),
                height: 46,
                onTap: () => _setExam(e),
                end: switch (PetEngine.rules(e, widget.gender, region: widget.region).run) {
                  null => null,
                  final r => ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 104),
                      child: PFit(
                        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(runName(s, r), style: wSmall.copyWith(fontWeight: FontWeight.w600, color: WC.title)),
                          Text(bandText(s, r, r.passBand), style: wTiny.copyWith(fontSize: 15, fontWeight: FontWeight.w400)),
                        ]),
                        alignment: Alignment.centerRight,
                      ),
                    ),
                },
              ),
            ),
        ]),
      );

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
      padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
      child: Row(children: [
        const Icon(Icons.monitor_weight_outlined, color: PC.lime),
        const SizedBox(width: 8),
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

/// The run opens in place, without sliding: it is the same page going on.
class _NoSlide<T> extends MaterialPageRoute<T> {
  _NoSlide({required super.builder});
  @override
  Duration get transitionDuration => const Duration(milliseconds: 120);
  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) => FadeTransition(opacity: animation, child: child);
}

/// The side panel's entries for a host that shows them in its own menu.
class PhysicalPanel {
  _PhysicalHomeState? _home;

  /// Empty while no page is attached.
  List<PanelItem> get items => switch (_home) { final h? when h.mounted => h._panelItems(), _ => const [] };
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
