import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show G;
import 'package:oprep_style/plain.dart';

import '../clip_voice.dart';
import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../practice_run.dart';
import '../run_coach.dart';
import '../test_coach.dart';
import '../run_cue.dart';
import '../run_settings.dart';
import '../run_sounds.dart';
import '../run_target.dart';
import '../run_track.dart';
import '../run_tracker.dart';
import '../services.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/mentor_card.dart';
import '../widgets/route_map.dart';
import '../widgets/watch_faces.dart';
import '../widgets/game.dart';
import '../widgets/watch_ui.dart';
import 'band_boxes.dart';
import 'home_widgets.dart' show PFit, RunShareButton, gradeColor;
import 'test_board.dart';
import 'ready_pad.dart';
import 'run_history_screen.dart' show VehicleLabel;
import 'run_live_view.dart';
import 'settings_sheet.dart';
import 'warmup_screen.dart' show CooldownView;

/// GPS running watch with the exam's distance, time limit and mark bands.
///
/// GPS only (no lap buttons). During a run a foreground-service notification keeps tracking alive
/// with the screen off (foreground location permission only). Auto-stops at the exam distance.
class RunWatchScreen extends StatefulWidget {
  const RunWatchScreen({
    super.key,
    required this.exam,
    required this.gender,
    required this.lang,
    this.region = PetRegion.general,
    this.history = const [],
    this.onSaved,
    this.onCoins,
    this.onRecord,
    this.coinRules = const PhysicalCoinRules(),
    this.locationSource,
    this.phone = const RunPhone(),
    this.voice,
    this.recordedCoach = true,
    this.clock,
    this.guideAction,
    this.coachName,
    this.onCoachNameChanged,
    this.runTargets = const {},
    this.onRunTargetChanged,
    this.onShareRun,
    this.onMentor,
    this.settings = const RunSettings(),
    this.onSettingsChanged,
    this.autoStart = false,
    this.onBuzz,
    this.pro,
    this.day,
    this.onEnterEvent,
    this.onShareDay,
    this.onProgress,
    this.firstFix,
    this.sounds,
    this.practice,
    this.pain = false,
    this.shin = false,
    this.friend,
  });

  /// A run of the runner's own instead of the exam's test: no marks, kept apart.
  final PracticeRun? practice;

  /// The runner wants the test in spite of a pain ([shin]: of the shin): no bounce, no shouting at the end.
  final bool pain, shin;

  /// A friend's trial run: their name on the result.
  final String? friend;

  /// 3-2-1, gun and finish. null = the real ones, or none when a test brings its own [voice].
  final RunSounds? sounds;

  /// Voice, encouragement, sunlight, track and watch style. Changes are handed back; the host stores them.
  final RunSettings settings;
  final ValueChanged<RunSettings>? onSettingsChanged;

  /// Opened by the start button of the first page: the countdown begins by itself as soon as GPS is ready, and the page
  /// closes when the result is done.
  final bool autoStart;

  /// What is closed; null = nothing.
  final ProGate? pro;

  /// The exam's test of today, for the board on the result; null = no board.
  final DayTest Function()? day;

  /// Enter an event of today's test by hand; returns when it is stored.
  final Future<void> Function(EventRule rule)? onEnterEvent;

  /// The card of the whole test, once every event is in.
  final VoidCallback? onShareDay;
  final VoidCallback? onProgress;

  /// Vibrates the phone with a line of the coach. Default: the platform's own short buzz.
  final VoidCallback? onBuzz;

  /// A GPS point the first page received a moment ago.
  final RunFix? firstFix;

  /// Share the picture of this run (the host builds it with buildRunCard); null = no share button.
  final ValueChanged<RunSession>? onShareRun;

  /// The academy's trainer, offered on the result when the last lap broke (see [MentorCard]); null = not offered.
  final OnMentor? onMentor;

  /// The chosen target finish time in seconds, by [RunTarget.keyOf]; a missing or unknown one = the exam's default.
  final Map<String, int> runTargets;

  /// The student chose another target; the host stores it under that key.
  final void Function(String key, int seconds)? onRunTargetChanged;

  /// What the spoken coach calls the student (shown and editable before the run). null or empty = no name.
  final String? coachName;

  /// The student changed the name (as typed, may be empty); the host stores it.
  final ValueChanged<String>? onCoachNameChanged;

  /// The host's voice-guide button (🔊) for the app bar; hidden while a run is live. null = none.
  final Widget? guideAction;

  final PetExam exam;
  final PetGender gender;
  final PetRegion region;
  final String lang;

  /// Previous runs (for bests and the history list).
  final List<RunSession> history;
  final ValueChanged<RunSession>? onSaved;
  final void Function(int coins, String reason)? onCoins;
  final ValueChanged<PhysicalRecord>? onRecord;
  final PhysicalCoinRules coinRules;

  /// Defaults to [GeolocatorRunSource]. Override in tests.
  final RunLocationSource? locationSource;
  final RunPhone phone;

  /// Defaults to [ClipRunVoice]. Override in tests.
  final RunVoice? voice;

  /// false = the coach always speaks with the phone's own voice.
  final bool recordedCoach;

  /// Monotonic clock override (tests only).
  @visibleForTesting
  final Duration Function()? clock;

  @override
  State<RunWatchScreen> createState() => RunWatchScreenState();
}

/// cool = over the line, 50 m of jogging before the result.
enum _Phase { checking, blocked, ready, count, live, cool, done }

class RunWatchScreenState extends State<RunWatchScreen> {
  PStrings get s => PStrings(widget.lang);
  late final RunLocationSource _src = widget.locationSource ?? const GeolocatorRunSource();
  late final RunVoice _voice = widget.voice ?? ClipRunVoice(recorded: widget.recordedCoach);
  late final RunSounds _sounds = widget.sounds ?? (widget.voice == null ? AssetRunSounds() : const SilentRunSounds());
  late final ExamPetRules _rules = PetEngine.rules(widget.exam, widget.gender, region: widget.region);
  late final EventRule? _run = widget.practice?.rule ?? _rules.run;
  late RunTarget _target = widget.practice?.target ?? RunTarget.pick(widget.exam, widget.gender, _run!, widget.runTargets[RunTarget.keyOf(widget.exam, widget.gender)]);
  late final List<RunTarget> _choices = widget.practice != null ? [_target] : RunTarget.choices(widget.exam, widget.gender, _run!);

  _Phase _phase = _Phase.checking;
  LocationAccess _access = LocationAccess.denied;
  StreamSubscription<RunFix>? _sub;
  RunFix? _lastFix;
  RunTracker? _tracker;
  RunSpeaker? _coach;

  /// The best time before this run.
  int? _bestBefore;
  late RunSettings _set = widget.settings;
  late String _coachName = coachNameField(widget.coachName);
  late List<RunSession> _history = List.of(widget.history);
  DateTime? _startedAt;
  bool _saved = false;

  /// What the coach speaks: the phone may have no Hindi voice.
  late String _voiceLang = widget.lang;
  bool _voiceReady = false, _autoDone = false;

  /// The voice and the start sounds are loaded: only then may the count begin, or its first seconds are silent.
  bool _loud = false;
  Timer? _waitTimer, _loadTimer;

  // ---- the watch on the screen
  final _now = ValueNotifier(const WatchNow());
  Timer? _countTimer, _coachTimer, _watchTimer, _coolTimer;
  AppLifecycleListener? _life;
  int _countMs = 0;
  double _meters = 0, _kmh = 0;
  RunReading _reading = const RunReading();
  CueKeeper _cue = CueKeeper();

  /// The coach's current line on the screen, and when it was said.
  String? _line;
  int _lineAt = 0;
  bool _gpsLost = false;
  int _fixAt = 0;
  static const _lineMs = 14000, _lostMs = 8000, _countFrom = 3;

  /// Exposed for tests.
  @visibleForTesting
  RunTracker? get tracker => _tracker;
  @visibleForTesting
  ValueNotifier<WatchNow> get watch => _now;
  @visibleForTesting
  RunCue get cue => _cue.shown;

  @override
  void initState() {
    super.initState();
    if (_run == null) return;
    _lastFix = widget.firstFix;
    // a phone where they never load still starts
    _loadTimer = Timer(const Duration(seconds: 5), _loaded);
    Future.wait([_sounds.prepare(), if (_set.voice) _initVoice()]).then((_) => _loaded(), onError: (_) => _loaded());
    _check(prompt: widget.autoStart);
  }

  @override
  void dispose() {
    for (final t in [_countTimer, _coachTimer, _watchTimer, _coolTimer, _jogTimer, _waitTimer, _loadTimer]) {
      t?.cancel();
    }
    _life?.dispose();
    if (_phase == _Phase.live) _standDown();
    _sub?.cancel();
    _voice.stop().ignore();
    _sounds.dispose().ignore();
    _now.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- voice

  Future<void> _initVoice() async {
    if (_voiceReady) return;
    _voiceReady = true;
    try {
      // a phone without a working speech engine may never answer
      _voiceLang = await _voice.init(widget.lang).timeout(const Duration(seconds: 3), onTimeout: () => widget.lang);
    } catch (_) {}
  }

  bool get _locked => widget.pro?.locked ?? false;

  void _speak(String text) {
    if (_set.voice && !(_locked && _phase == _Phase.live)) _voice.speak(text).ignore();
  }

  /// The voice button silences these too.
  void _sound(RunSound x) {
    if (_set.voice) _sounds.play(x).ignore();
  }

  void _setSettings(RunSettings x) {
    if (x == _set) return;
    final was = _set;
    setState(() => _set = x);
    if (was.voice && !x.voice) _voice.stop().ignore();
    if (x.voice) _initVoice();
    widget.onSettingsChanged?.call(x);
  }

  void _setVoice(bool on) => _setSettings(_set.copyWith(voice: on));

  Future<void> _openSettings() => showRunSettings(
        context,
        s: s,
        exam: widget.exam,
        gender: widget.gender,
        rule: _run!,
        target: _target,
        settings: _set,
        onChanged: _setSettings,
        name: _coachName,
        onName: (n) {
          _coachName = n;
          widget.onCoachNameChanged?.call(n);
        },
        voice: _voice,
      );

  // ---------------------------------------------------------------- GPS

  Future<void> _check({required bool prompt}) async {
    final a = prompt ? await _src.request() : await _src.check();
    if (!mounted) return;
    setState(() {
      _access = a;
      _phase = a == LocationAccess.granted ? _Phase.ready : _Phase.blocked;
    });
    if (a != LocationAccess.granted) return;
    _listen(foreground: false);
    _autoStart();
    _sayWait();
  }

  void _loaded() {
    _loadTimer?.cancel();
    if (!mounted || _loud) return;
    _loud = true;
    _autoStart();
    _sayWait();
  }

  /// Start was pressed but there is no GPS yet: say so once, or the page seems dead.
  void _sayWait() {
    if (!widget.autoStart || _autoDone || !_loud || _phase != _Phase.ready || _waitTimer != null) return;
    _waitTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted && !_autoDone && _phase == _Phase.ready) _speak(PStrings(_voiceLang).t('rd_gps_wait'));
    });
  }

  bool get _fixReady => _lastFix != null && _lastFix!.accuracy <= goodFix;

  void _autoStart() {
    if (!widget.autoStart || _autoDone || !_loud || _phase != _Phase.ready || !_fixReady) return;
    _autoDone = true;
    _begin();
  }

  void _listen({required bool foreground}) {
    _sub?.cancel();
    _sub = _src
        .fixes(
          foreground: foreground,
          notificationTitle: s.t('notif_title'),
          notificationText: s.t('notif_text'),
          channelName: s.t('notif_channel'),
        )
        .listen(_onFix, onError: (Object e) {
      if (!mounted) return;
      // Location switched off / permission revoked mid-way.
      _src.check().then((a) {
        if (!mounted || a == LocationAccess.granted) return;
        _countTimer?.cancel();
        if (_phase == _Phase.cool) return _cooled();
        if (_phase == _Phase.live) {
          _lost = true;
          _tracker?.stop();
          _finish();
        }
        setState(() {
          _access = a;
          if (_phase != _Phase.done) _phase = _Phase.blocked;
        });
      });
    });
  }

  void _onFix(RunFix f) {
    _lastFix = f;
    final t = _tracker;
    if (_phase == _Phase.cool) return _jog(f);
    if (t != null) {
      if (f.accuracy <= goodFix) _fixAt = t.elapsedMs;
      t.addFix(f);
      _coach?.tick();
      _read();
    }
    if (!mounted) return;
    setState(() {});
    _autoStart();
  }

  // ---------------------------------------------------------------- countdown and run

  int _grade(double seconds) {
    final r = _run!, e = projectedScore(r, seconds);
    if (!e.passed) return -1;
    return r.scored ? e.marks : 1;
  }

  /// Three, two, one. Any touch starts at once.
  void _begin() {
    HapticFeedback.mediumImpact();
    _listen(foreground: true);
    _countMs = 0;
    _countTimer?.cancel();
    final step = _still ? 1000 : 50;
    void show() {
      final n = _countFrom - _countMs ~/ 1000;
      _now.value = WatchNow(count: n, part: _still ? 1 : 1 - (_countMs % 1000) / 1000);
      if (_countMs % 1000 == 0) {
        _sound(RunSound.beep);
        _speak(PStrings(_voiceLang).t('cd_$n'));
      }
    }

    setState(() => _phase = _Phase.count);
    show();
    _countTimer = Timer.periodic(Duration(milliseconds: step), (_) {
      _countMs += step;
      _countMs >= _countFrom * 1000 ? _go() : show();
    });
  }

  void _cancelCount() {
    _countTimer?.cancel();
    _now.value = const WatchNow();
    _voice.stop().ignore();
    if (widget.autoStart) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _phase = _Phase.ready);
    _listen(foreground: false);
  }

  /// "दौड़ो!": the clock starts at zero here.
  void _go() {
    if (_phase != _Phase.count) return;
    _countTimer?.cancel();
    final r = _run!;
    final t = newRunTracker(rule: r, track: _set.track && r.distanceMeters! % 400 == 0, grade: _grade, onEvent: _onRunEvent, clock: widget.clock);
    final best = _bestBefore = widget.practice != null ? null : bestExamTimeMs(_history, widget.exam, widget.gender, r.distanceMeters!), before = _history.where((x) => x.exam == widget.exam && x.kind == RunKind.test).length;
    final lineMs = switch (_voice) { TimedRunVoice v => v.lineMs, _ => null };
    void say(String text) {
        // the same words on the screen, also when the voice is off
        _line = text;
        _lineAt = t.elapsedMs;
        if (_set.buzz && !_locked) (widget.onBuzz ?? HapticFeedback.vibrate)();
        _speak(text);
    }

    final RunSpeaker coach = widget.practice != null
        ? PracticeCoach(run: widget.practice!, tracker: t, mode: _set.talk, lang: _voiceLang, girl: widget.gender != PetGender.male, name: _coachName, every: _set.every, speak: say, beep: _locked ? null : () => _sound(RunSound.beep))
        : widget.day == null
        ? RunCoach(rule: r, tracker: t, lang: _voiceLang, name: _coachName, encourage: _set.cheer, bestMs: best, target: _target, variant: before, lineMs: lineMs, speak: say)
        : TestCoach(
            rule: r,
            exam: widget.exam,
            gender: widget.gender,
            tracker: t,
            target: _target,
            lang: _voiceLang,
            name: _coachName,
            mode: _set.talk,
            every: _set.every,
            encourage: _set.cheer,
            solo: _set.alone,
            record: best != null,
            lineTimes: _set.track,
            raceNo: before,
            pain: widget.pain,
            shin: widget.shin,
            lineMs: lineMs,
            speak: say,
          );
    _cue = CueKeeper();
    _reading = const RunReading();
    _meters = _kmh = 0;
    _fixAt = 0;
    _gpsLost = _lost = _forgotten = false;
    setState(() {
      _tracker = t;
      _coach = coach;
      _startedAt = DateTime.now();
      _phase = _Phase.live;
      _saved = false;
    });
    HapticFeedback.heavyImpact();
    _sound(RunSound.gun);
    t.start();
    if (_lastFix != null) t.addFix(_lastFix!);
    _coachTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      coach.tick();
      _read();
      if (_coachApp) _watchOver(t);
      final lost = t.state == RunState.running && t.elapsedMs - _fixAt > _lostMs;
      if (_still || lost != _gpsLost) _show();
      if (mounted && (_still || lost != _gpsLost)) setState(() => _gpsLost = lost);
    });
    coach.start();
    // the hands move only while somebody can see them
    _life = AppLifecycleListener(onHide: _stopHands, onShow: _runHands);
    _runHands();
  }

  /// The test board or a practice run: the page of the PET coach.
  bool get _coachApp => widget.day != null || widget.practice != null;

  // ---- a run in the pocket: the volume button, a copy on the disk, and an end for a forgotten one

  bool _armed = false;
  int _beats = 0, _idle = 0;
  double _idleAt = 0;

  /// Half-seconds without 15 m of progress after which nobody is running any more: 5 minutes, 10 in a pause.
  static const _idleRun = 600, _idlePause = 1200, _keepEvery = 20;

  /// Twice a second while the run is on.
  void _watchOver(RunTracker t) {
    if (!_armed && t.handReady) {
      _armed = true;
      widget.phone.armFinish(t.finishByHand);
    }
    if (++_beats % _keepEvery == 0 && t.distance >= 100) widget.phone.keep(_session());
    if ((t.distance - _idleAt).abs() >= 15) {
      _idleAt = t.distance;
      _idle = 0;
    } else if (++_idle >= (t.state == RunState.paused ? _idlePause : _idleRun)) {
      _forgotten = true;
      t.stop();
      _finish();
    }
  }

  /// This run was closed by the app.
  bool _forgotten = false;

  void _standDown() {
    _armed = false;
    _beats = _idle = 0;
    _idleAt = 0;
    widget.phone.armFinish(null);
    widget.phone.keep(null);
  }

  bool get _still => MediaQuery.disableAnimationsOf(context);

  void _stopHands() => _watchTimer?.cancel();

  /// 20 steps a second for the sweeping hand and the runner, 10 for digits.
  void _runHands() {
    _stopHands();
    _show();
    if (_still || _phase != _Phase.live) return;
    final fine = _set.look == WatchLook.classic || _set.look == WatchLook.track;
    _watchTimer = Timer.periodic(Duration(milliseconds: fine ? 50 : 100), (_) => _show());
  }

  /// Puts the tracker's state on the watch.
  void _show() {
    final t = _tracker;
    if (t == null || !mounted) return;
    // GPS moves in jumps of a second; the runner and the needle glide after it
    _meters = _still ? t.distance : _meters + (t.distance - _meters) * .12;
    final last = t.windowMs(RunCoach.everyMeters) ?? t.last100Ms, window = t.windowMs(RunCoach.everyMeters) == null ? 100 : RunCoach.everyMeters;
    final kmh = last == null ? (t.currentSpeedMps ?? 0) * 3.6 : window * 3600 / last;
    _kmh = _still ? kmh : _kmh + (kmh - _kmh) * .12;
    final ms = t.elapsedMs;
    _now.value = WatchNow(sec: ms / 1000, meters: _meters, kmh: _kmh, cue: _cue.shown, count: !_still && ms < 900 ? 0 : null);
  }

  void _read() {
    final t = _tracker!;
    _reading = readRun(t, _run!, _target);
    _cue.show(_reading.cue, t.elapsedMs);
    if (_line != null && t.elapsedMs - _lineAt > _lineMs) _line = null;
    if (_still) _show();
  }

  void _pauseResume() {
    final t = _tracker!;
    setState(() {
      if (t.state == RunState.paused) {
        t.resume();
        _fixAt = t.elapsedMs;
      } else {
        t.pause();
        _gpsLost = false;
      }
      _coach!.tick();
      _read();
    });
    _show();
  }

  void _onRunEvent(RunEvent e) {
    if (e is FinishEvent && !_tracker!.vehicle) _sound(RunSound.finish);
    _coach!.onEvent(e);
    // let the tracker finish notifying first
    if (e is FinishEvent) {
      scheduleMicrotask(_finish);
      if (_tracker!.vehicle) return; // no stretching after a ride
      // GPS has stopped at the line; after a walk of a minute and a half the coach reminds once to stretch
      _coolTimer?.cancel();
      _coolTimer = Timer(const Duration(seconds: 90), () {
        if (mounted && _phase == _Phase.done) _speak(PStrings(_voiceLang).t('v_cool_stretch'));
      });
    }
  }

  void _finish() {
    _standDown();
    _coachTimer?.cancel();
    _stopHands();
    _life?.dispose();
    _life = null;
    final jog = mounted && _coachApp && _tracker!.targetTimeMs != null && !_tracker!.vehicle && !_lost;
    if (!jog) {
      _sub?.cancel(); // stops the foreground service
      _sub = null;
    }
    if (mounted) setState(() => _phase = jog ? _Phase.cool : _Phase.done);
    if (!jog) return;
    _jogged = 0;
    _jogFrom = _lastFix;
    _jogTimer = Timer(_jogMax, _cooled);
    // a finished run is kept without a question
    _save(quiet: true);
  }

  // ---- over the line: 50 m more at an easy jog, which count for nothing

  static const _jogMeters = 50, _jogMax = Duration(seconds: 60);
  double _jogged = 0;
  RunFix? _jogFrom;
  Timer? _jogTimer;

  /// Location was switched off in the run: nothing left to measure the jog with.
  bool _lost = false;

  void _jog(RunFix f) {
    if (f.accuracy > 25) return;
    final from = _jogFrom ??= f, d = haversineMeters(from.lat, from.lon, f.lat, f.lon);
    if (d < 3) return; // standing still trembles too
    _jogFrom = f;
    setState(() => _jogged += math.min(d, 15));
    if (_jogged >= _jogMeters) _cooled();
  }

  /// The jog is done, or a minute has passed: the result, and it is read out.
  void _cooled() {
    _jogTimer?.cancel();
    if (!mounted || _phase != _Phase.cool) return;
    _sub?.cancel();
    _sub = null;
    setState(() => _phase = _Phase.done);
    final t = _tracker!;
    if (_coach case final PracticeCoach c when !_locked) _speak(c.resultText(t.targetTimeMs!));
    if (_coach case final TestCoach c when !_locked) _speak(c.resultText(t.targetTimeMs!, bestMs: _bestBefore, next: nextTestGoal(_run!, t.targetTimeMs! / 1000)));
  }

  Future<void> _confirmStop() async {
    final t = _tracker!;
    final reached = t.targetTimeMs != null;
    if (!reached) {
      final ok = await pConfirm(context,
          key: const ValueKey('rw_stop_ask'), title: s.t('stop_q'), body: s.t('stop_body'), no: s.t('cancel'), yes: s.t('stop'), icon: Icons.stop_rounded);
      if (!ok || !mounted || t.state == RunState.finished) return; // the line may have been crossed while asking
    }
    HapticFeedback.mediumImpact();
    t.stop();
    _finish();
  }

  /// Throws this run away and stands at the start again.
  Future<void> _askReset() async {
    final ok = await pConfirm(context,
        key: const ValueKey('rw_reset_ask'), title: s.t('rn_reset_q'), body: s.t('rn_reset_body'), no: s.t('cancel'), yes: s.t('rn_reset'), icon: Icons.restart_alt_rounded);
    if (!ok || !mounted || _phase != _Phase.live) return; // the line may have been crossed while asking
    _voice.stop().ignore();
    _standDown();
    _coachTimer?.cancel();
    _stopHands();
    _life?.dispose();
    _life = null;
    _now.value = const WatchNow();
    setState(() {
      _tracker = null;
      _coach = null;
      _line = null;
      _phase = _Phase.ready;
    });
    _listen(foreground: false);
  }

  RunSession _session() {
    final t = _tracker!;
    int? marks;
    bool? passed;
    if (t.targetTimeMs != null && !t.vehicle && widget.practice == null) {
      final sc = PetEngine.scoreEvent(_run!, t.targetTimeMs! / 1000);
      passed = sc.passed;
      if (_run.scored) marks = sc.marks;
    }
    return t.toSession(startedAt: _startedAt!, exam: widget.exam, gender: widget.gender, targetSec: _target.seconds, marks: marks, passed: passed, kind: widget.practice?.kind ?? RunKind.test);
  }

  void _save({bool quiet = false}) {
    if (_saved) return;
    final run = _session();
    final prevBest = bestExamTimeMs(_history, widget.exam, widget.gender, run.targetMeters);
    widget.onSaved?.call(run);
    if (run.reachedTarget && run.counts) {
      widget.onCoins?.call(widget.coinRules.runFinished, 'run_finished');
      if (prevBest != null && run.targetTimeMs! < prevBest) {
        widget.onRecord?.call(PhysicalRecord(
            kind: 'gps_run_time', exam: widget.exam, value: run.targetTimeMs! / 1000, previous: prevBest / 1000, date: run.startedAt));
        widget.onCoins?.call(widget.coinRules.personalBest, 'personal_best');
      }
    }
    setState(() {
      _saved = true;
      _history = [..._history, run];
    });
    HapticFeedback.lightImpact();
    if (!quiet) pToast(context, s.t('run_saved'), lift: 56);
  }

  /// Back to the start: the first page if it opened this one.
  void _reset() {
    _coolTimer?.cancel();
    if (widget.autoStart) {
      Navigator.of(context).pop();
      return;
    }
    _now.value = const WatchNow();
    setState(() {
      _tracker = null;
      _coach = null;
      _line = null;
      _phase = _Phase.ready;
      _saved = false;
    });
    _listen(foreground: false);
  }

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final live = _phase == _Phase.live, head = !live && _phase != _Phase.cool && _phase != _Phase.count;
    final body = _run == null
        ? _noRun()
        : switch (_phase) { _Phase.live => _live(), _Phase.cool => CooldownView(s: s, ms: _tracker!.targetTimeMs!, left: math.max(0, (_jogMeters - _jogged).ceil()), onResult: _cooled), _Phase.done => _done(), _ => _ready() };
    return themed(PopScope<dynamic>(
      canPop: !live && _phase != _Phase.count && _phase != _Phase.cool,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _phase == _Phase.count) _cancelCount();
        if (!popped && _phase == _Phase.cool) _cooled();
      },
      child: Scaffold(
        appBar: !head
            ? null
            : pAppBar(
                context,
                _phase == _Phase.done || _run == null ? s.t(!_coachApp || _phase != _Phase.done ? 'rw_title' : 'tb_result') : _name,
                actions: [
                  ?widget.guideAction,
                  if (_phase != _Phase.done && _run != null) ...[
                    const SizedBox(width: 6),
                    VoiceBtn(key: const ValueKey('rd_voice'), s: s, on: _set.voice, onChanged: _setVoice),
                    const SizedBox(width: 6),
                    if (widget.practice == null) SquareBtn(key: const ValueKey('rd_gear'), icon: Icons.settings_rounded, label: s.t('rd_settings'), onTap: _openSettings),
                  ],
                  const SizedBox(width: 8),
                ],
              ),
        body: live || _phase == _Phase.cool ? body : PageBack(stadium: true, child: SafeArea(top: !head, child: body)),
      ),
    ));
  }

  Widget _noRun() {
    final key = _rules.unavailableKey ?? 'no_run_exam';
    return Padding(padding: PS.page, child: PNote(s.t(key)));
  }

  /// "बिहार पुलिस सिपाही · 1 मील": on the result, so that a shared screenshot says what was run for.
  String get _runTitle => '$_name · ${runName(s, _run!)}';

  /// The exam, or what the practice run is.
  String get _name => widget.practice?.title(s) ?? examName(s, widget.exam);

  void _setTarget(RunTarget t) {
    if (t.seconds == _target.seconds) return;
    setState(() => _target = t);
    widget.onRunTargetChanged?.call(RunTarget.keyOf(widget.exam, widget.gender), t.seconds);
  }

  GpsNow get _gps => gpsNow(allowed: _access == LocationAccess.granted, fix: switch (_lastFix) { final f? => (accuracy: f.accuracy), _ => null });

  Widget _blocked() {
    PButton again() => PButton(label: s.t('retry'), outline: true, onPressed: () => _check(prompt: false));
    final (msg, actions) = switch (_access) {
      LocationAccess.serviceOff => (s.t('gps_off'), [PButton(label: s.t('open_settings'), onPressed: _src.openLocationSettings), again()]),
      LocationAccess.deniedForever => (s.t('perm_forever'), [PButton(label: s.t('open_settings'), onPressed: _src.openAppSettings), again()]),
      LocationAccess.unsupported => (s.t('gps_unsupported'), <Widget>[]),
      _ => (s.t('perm_denied'), [PButton(label: s.t('allow_location'), icon: Icons.my_location, onPressed: () => _check(prompt: true))]),
    };
    return PopCard(key: const ValueKey('rw_blocked'), icon: Icons.location_off_rounded, text: msg, sub: s.t('perm_why'), actions: actions);
  }

  Widget _ready() {
    final gps = _gps, counting = _phase == _Phase.count;
    final wait = gps.state == GpsState.weak ? s.f('gps_weak', {'m': gps.m!}) : s.t('gps_searching').replaceFirst('…', ':');
    final pad = ReadyPad(
      s: s,
      exam: widget.exam,
      practice: widget.practice?.title(s),
      gender: widget.gender,
      rule: _run!,
      target: _target,
      onTarget: _setTarget,
      look: _set.look,
      onLook: (x) => _setSettings(_set.copyWith(look: x)),
      gps: gps,
      onStart: _phase == _Phase.ready && _fixReady ? _begin : null,
      startLabel: _phase == _Phase.ready && !_fixReady ? s.t('gps_searching').split('…').first : null,
      pop: switch (_phase) {
        _Phase.blocked => _blocked(),
        _Phase.ready when widget.autoStart && !_autoDone => PopCard(key: const ValueKey('rw_waiting'), icon: Icons.gps_not_fixed_rounded, color: PC.yellowText, text: wait, sub: s.t('rd_gps_wait')),
        _Phase.count => SizedBox(height: 52, child: Center(child: PFit(Text(s.t('rd_skip'), style: wRow.copyWith(color: PC.text.pg))))),
        _ => null,
      },
      now: _now,
      counting: counting,
      track: _set.track,
      onTrack: widget.day == null ? null : (x) => _setSettings(_set.copyWith(track: x)),
    );
    final page = CustomScrollView(slivers: [
      SliverPadding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), sliver: SliverFillRemaining(hasScrollBody: false, child: pad)),
    ]);
    if (!counting) return page;
    return Semantics(
      button: true,
      label: s.t('rd_skip'),
      child: GestureDetector(key: const ValueKey('rw_count'), behavior: HitTestBehavior.opaque, onTap: _go, child: AbsorbPointer(child: page)),
    );
  }

  Widget _stat(String label, String value, {Color color = PC.text, double size = 26}) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: pSmall),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: numStyle(size, color: color))),
        ]),
      );

  Widget _live() => RunLiveView(
        s: s,
        exam: _name,
        rule: _run!,
        choices: _choices,
        target: _target,
        tracker: _tracker!,
        now: _now,
        reading: _reading,
        cue: _cue.shown,
        look: _set.look,
        paper: _set.sun || Plain.on,
        line: _line,
        gps: _gps,
        gpsLost: _gpsLost,
        voiceOn: _set.voice,
        onVoice: _setVoice,
        onPauseResume: _pauseResume,
        onStop: _confirmStop,
        onReset: _askReset,
        locked: _locked,
        onFinish: widget.day == null ? null : _tracker!.finishByHand,
        volume: widget.phone.volumeFinish,
      );

  Widget _splitsCard(List<int> splits, double splitMeters, {(double, int)? partial}) {
    final durs = splitDurations(splits);
    final rows = <Widget>[];
    for (var i = 0; i < durs.length; i++) {
      rows.add(_splitRow(s.f('split_n', {'n': i + 1}), fmtClock(durs[i] / 1000), fmtPace(s, paceSecPerKm(splitMeters, durs[i] / 1000))));
    }
    if (partial != null) {
      final doneM = splits.length * splitMeters;
      final extra = partial.$1 - doneM;
      if (extra > 20) {
        final ms = partial.$2 - (splits.isEmpty ? 0 : splits.last);
        rows.add(_splitRow('+${fmtDistance(s, extra)}', fmtClock(ms / 1000), fmtPace(s, paceSecPerKm(extra, ms / 1000))));
      }
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return PBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('splits'), style: pH3.copyWith(color: Plain.title(PC.text))),
        const SizedBox(height: 2),
        ...rows,
      ]),
    );
  }

  /// Every full 400 m lap against the target's lap band, and what is left of the distance.
  Widget _lapsCard(RunTracker t) {
    final laps = t.lapsMs, done = laps.length * RunTarget.lapMeters, rest = t.distance - done;
    if (laps.isEmpty) return const SizedBox.shrink();
    return PBox(
      key: const ValueKey('rw_laps'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('rw_laps'), style: pH3.copyWith(color: Plain.title(PC.text))),
        Text(runTargetLine(s, _target), style: pSmall),
        const SizedBox(height: 2),
        for (final (i, ms) in laps.indexed)
          switch (_target.zone(ms, RunTarget.lapMeters)) {
            final z => _splitRow(s.f('rw_lap_n', {'n': i + 1}), fmtClock(ms / 1000), s.t(_zoneWord(z)), color: z == PaceZone.slower ? WC.title : paceZoneColor(z)),
          },
        if (rest > 20) _splitRow('+${fmtDistance(s, rest)}', fmtClock(t.lapElapsedMs / 1000), ''),
      ]),
    );
  }

  static String _zoneWord(PaceZone z) => switch (z) { PaceZone.inside => 'rw_lap_in', PaceZone.faster => 'rw_lap_fast', PaceZone.slower => 'rw_lap_slow' };

  Widget _splitRow(String a, String b, String c, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(a, style: pBody)),
          SizedBox(width: 70, child: PFit(Text(b, style: numStyle(nRow, color: color ?? PC.text)), alignment: Alignment.centerRight)),
          SizedBox(width: 104, child: c.isEmpty ? null : PFit(Text(c, style: pSmall.copyWith(fontWeight: FontWeight.w800, color: color ?? PC.muted)), alignment: Alignment.centerRight)),
        ]),
      );

  Widget _done() {
    final t = _tracker!;
    final r = _run!;
    final reached = t.targetTimeMs != null;
    final ride = t.vehicle;
    final sc = reached && !ride ? PetEngine.scoreEvent(r, t.targetTimeMs! / 1000) : null;
    if (reached && !ride && widget.practice != null) return _practiceResult(t);
    if (sc != null && widget.day != null) return _result(t, r, _byGps ? PetEngine.scoreEvent(r, t.gpsTimeMs! / 1000) : sc);
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(PS.edge, 10, PS.edge, 10), children: [
          PBox(
            border: G.gold2,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (ride)
                VehicleLabel(s, key: const ValueKey('rw_done_vehicle'), style: pH2)
              else
                Text(reached ? s.t('finished') : s.t(_forgotten ? 'rn_forgotten' : 'not_reached'), style: pH2.copyWith(color: reached ? PC.greenText : PC.yellowText)),
              Text(_runTitle, key: const ValueKey('rw_done_title'), style: pBody),
              const SizedBox(height: 4),
              if (sc != null) ...[
                Text(s.f('finish_time', {'dist': s.t(r.implementKey!)}), style: pSmall),
                // समय सबसे बड़ा, उसके सामने नतीजा उसी के रंग में
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(flex: 7, child: PFit(Text(fmtClockMs(t.targetTimeMs!), style: numStyle(46)))),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      PFit(Text(!sc.passed ? s.t('fail') : (r.scored ? s.f('marks_n', {'n': sc.marks}) : s.t('pass')), style: numStyle(26, color: gradeColor(sc))),
                          alignment: Alignment.centerRight),
                      PFit(Text(s.t('est_tag'), style: pSmall), alignment: Alignment.centerRight),
                    ]),
                  ),
                ]),
                const SizedBox(height: 6),
                RunBandBoxes(s: s, rule: r, strip: true, lit: runBandIndex(sc)),
                const SizedBox(height: 4),
                if (sc.tip != null && sc.tip!.kind != TipKind.margin) Text(tipText(s, sc.tip!), style: pBody),
              ] else
                Row(children: [
                  _stat(s.t('distance'), fmtDistance(s, t.distance), color: PC.lime),
                  _stat(s.t('time'), fmtClockMs(t.elapsedMs)),
                ]),
              const SizedBox(height: 6),
              Text('${s.t('pace_avg')}: ${fmtPace(s, t.avgPaceSecPerKm)}', style: pSmall),
              if (!ride)
                if (widget.onShareRun case final share?) ...[const SizedBox(height: 2), RunShareButton(s: s, onTap: () => share(_session()))],
            ]),
          ),
          if (reached && !ride) ...[
            SizedBox(height: PS.gap),
            PBox(
              key: const ValueKey('rw_cool'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(s.t('cool_title'), style: pH3.copyWith(color: Plain.title(PC.text))),
                Text(s.t('cool_walk'), style: pBody),
                const SizedBox(height: 4),
                Text(s.t('cool_then'), style: pSmall),
                for (var i = 1; i <= 5; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('$i. ', style: pBody.copyWith(color: PC.green)),
                      Expanded(child: Text(s.t('cool_$i'), style: pBody)),
                    ]),
                  ),
                const SizedBox(height: 4),
                Text(s.t('cool_water'), style: pSmall),
              ]),
            ),
          ],
          // ख़ाली कार्ड अपने साथ ख़ाली जगह न छोड़े
          for (final card in [if (!ride) _lapsCard(t), _splitsCard(t.splitsMs, t.splitMeters, partial: (t.distance, t.elapsedMs))])
            if (card is! SizedBox) ...[SizedBox(height: PS.gap), card],
          SizedBox(height: PS.gap),
          Text(s.t('route'), style: pH3.copyWith(color: Plain.title(PC.text.pg))),
          const SizedBox(height: 4),
          SizedBox(height: 320, child: RouteMap(route: t.route, meters: t.routeMeters, s: s, emptyText: s.t('rm_none'))),
          const SizedBox(height: 4),
          Text(s.t('gps_note'), style: pSmall.copyWith(color: PC.muted.pg)),
        ]),
      ),
      Padding(
        padding: PS.foot,
        child: _saved
            ? PButton(label: s.t('done'), onPressed: _reset)
            : Row(children: [
                Expanded(child: PButton(label: s.t('discard'), outline: true, onPressed: _reset)),
                const SizedBox(width: 10),
                Expanded(child: PButton(label: s.t('save'), icon: Icons.check, onPressed: _save)),
              ]),
      ),
    ]);
  }

  /// After a finish by hand: the result by GPS instead of the runner's own line.
  bool _byGps = false;

  Future<void> _enter(EventRule e) async {
    await widget.onEnterEvent?.call(e);
    if (mounted) setState(() {});
  }

  /// At most one card: why the end was slower, and the trainer who can help with it.
  List<Widget> _why(RunTracker t, EventScore sc) {
    final open = belowAverage(sc) ? widget.onMentor : null, rhythm = _target.coachLapSec;
    final card = switch (fadeOf(t.lapsMs, rhythm)) {
      Fade.fastStart => FastStartCard(s: s, lapsMs: t.lapsMs, rhythmSec: rhythm),
      Fade.base when open != null => MentorCard(s: s, onOpen: open, lapsMs: t.lapsMs),
      Fade.small when open != null => MentorCard(s: s, onOpen: open),
      _ => null,
    };
    return [if (card != null) ...[card, const SizedBox(height: 12)]];
  }

  /// A finished practice run: the time against the wanted one, and the laps.
  Widget _practiceResult(RunTracker t) {
    final ms = _byGps ? t.gpsTimeMs! : t.targetTimeMs!, over = (ms / 1000).round() - _target.seconds, easy = widget.practice!.kind == RunKind.easy;
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 10), children: [
          GoldHead(_runTitle, key: const ValueKey('rw_done_title'), size: 22),
          const SizedBox(height: 8),
          if (t.byHand && t.gpsTimeMs != null) ...[
            FinishPick(s: s, handMs: t.elapsedMs, gpsMs: t.gpsTimeMs!, gap: (t.distance - t.targetMeters).round(), gps: _byGps, onPick: (x) => setState(() => _byGps = x)),
            const SizedBox(height: 10),
          ],
          ResultLcd(s: s, ms: ms, score: null),
          const SizedBox(height: 10),
          if (!easy && !_locked)
            Text(over <= 0 ? s.f('pr_hit', {'t': fmtClock(_target.seconds)}) : s.f('pr_over', {'t': fmtClock(_target.seconds), 'n': over}),
                key: const ValueKey('rw_practice_vs'), textAlign: TextAlign.center, style: wRow.copyWith(fontSize: 18, fontWeight: FontWeight.w700, color: over <= 0 ? PC.greenText.pg : WC.title.pg)),
          const SizedBox(height: 12),
          if (!_locked) ...[
            if (_lapsCard(t) case final c when c is! SizedBox) ...[c, SizedBox(height: PS.gap)],
            SizedBox(height: 300, child: RouteMap(route: t.route, meters: t.routeMeters, s: s, emptyText: s.t('rm_none'))),
            const SizedBox(height: 4),
            Text(s.t('gps_note'), style: pSmall.copyWith(color: PC.muted.pg)),
            const SizedBox(height: 10),
          ],
          Text('${s.t('cool_title')}: ${s.t('cool_walk')}', key: const ValueKey('rw_cool'), style: wSmall.copyWith(color: PC.text.pg)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: ActionBtn(key: const ValueKey('rw_practice_ok'), label: s.t('done'), icon: Icons.check_rounded, tone: ActTone.green, onTap: _reset),
      ),
    ]);
  }

  /// A finished run: the time and its marks first, then today's test, then the two ways on. The details lie below.
  Widget _result(RunTracker t, EventRule r, EventScore sc) {
    final day = widget.day!(), run = _session();
    final share = day.complete ? widget.onShareDay : (widget.onShareRun == null ? null : () => widget.onShareRun!(run));
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 10), children: [
          if (widget.friend case final n?) ...[Center(child: PlayerTag(s.f('fr_tag', {'n': n}))), const SizedBox(height: 8)],
          GoldHead(_runTitle, key: const ValueKey('rw_done_title'), size: 22),
          const SizedBox(height: 8),
          if (t.byHand && t.gpsTimeMs != null) ...[
            FinishPick(s: s, handMs: t.elapsedMs, gpsMs: t.gpsTimeMs!, gap: (t.distance - t.targetMeters).round(), gps: _byGps, onPick: (x) => setState(() => _byGps = x)),
            const SizedBox(height: 10),
          ],
          ResultLcd(s: s, ms: _byGps ? t.gpsTimeMs! : t.targetTimeMs!, score: _locked ? null : sc),
          if (!_locked) ...[
            const SizedBox(height: 10),
            RunBandBoxes(s: s, rule: r, strip: true, lit: runBandIndex(sc)),
            if (sc.tip != null && sc.tip!.kind != TipKind.margin)
              Padding(padding: const EdgeInsets.only(top: 6), child: Text(tipText(s, sc.tip!), textAlign: TextAlign.center, style: wRow.copyWith(color: PC.text.pg))),
          ],
          if (!_locked) ...[const SizedBox(height: 10), NextGoal(s: s, now: (_byGps ? t.gpsTimeMs! : t.targetTimeMs!) / 1000, rule: r)],
          const SizedBox(height: 12),
          TestBoard(s: s, day: day, onEnter: _enter, locked: _locked, onLocked: widget.pro?.onPro),
          if (widget.onProgress != null)
            LineRow(
                key: const ValueKey('rw_progress'),
                icon: _locked ? Icons.lock_rounded : Icons.insights_rounded,
                color: WC.blue,
                label: s.t('see_progress'),
                height: 44,
                line: true,
                end: LineRow.next,
                onTap: widget.onProgress),
          const SizedBox(height: 12),
          if (!_locked) ...[
            if (_lapsCard(t) case final c when c is! SizedBox) ...[c, SizedBox(height: PS.gap)],
            if (widget.day != null) ..._why(t, sc),
            if (_splitsCard(t.splitsMs, t.splitMeters, partial: (t.distance, t.elapsedMs)) case final c when c is! SizedBox) ...[c, SizedBox(height: PS.gap)],
            Text(s.t('route'), style: pH3.copyWith(color: Plain.title(PC.text.pg))),
            const SizedBox(height: 4),
            SizedBox(height: 300, child: RouteMap(route: t.route, meters: t.routeMeters, s: s, emptyText: s.t('rm_none'))),
            const SizedBox(height: 4),
            Text(s.t('gps_note'), style: pSmall.copyWith(color: PC.muted.pg)),
            const SizedBox(height: 10),
          ],
          Text('${s.t('cool_title')}: ${s.t('cool_walk')}', key: const ValueKey('rw_cool'), style: wSmall.copyWith(color: PC.text.pg)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: ResultActions(s: s, onShare: share, next: _locked ? null : day.next, onEnter: _enter),
      ),
    ]);
  }
}

/// Best (lowest) time in ms at [targetMeters] (±1 m) among saved runs, or null.
/// Only runs started for [exam] count: every exam's practice is separate.
int? bestExamTimeMs(List<RunSession> runs, PetExam exam, PetGender gender, double targetMeters) {
  int? best;
  for (final r in runs) {
    if (r.vehicle || r.exam != exam || r.gender != gender || !r.reachedTarget || r.targetTimeMs == null) continue;
    if ((r.targetMeters - targetMeters).abs() > 1) continue;
    if (best == null || r.targetTimeMs! < best) best = r.targetTimeMs;
  }
  return best;
}
