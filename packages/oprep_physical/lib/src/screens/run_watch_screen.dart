import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:flutter/services.dart' show HapticFeedback, LengthLimitingTextInputFormatter;
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show G;

import '../clip_voice.dart';
import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../run_coach.dart';
import '../run_target.dart';
import '../run_tracker.dart';
import '../services.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/route_map.dart';
import 'band_boxes.dart';
import 'home_widgets.dart' show EarphoneLine, PFit, PSlab, RunShareButton, gradeColor;
import 'run_history_screen.dart';
import 'run_live_view.dart';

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
    this.voice,
    this.recordedCoach = true,
    this.clock,
    this.guideAction,
    this.coachName,
    this.onCoachNameChanged,
    this.runTargets = const {},
    this.onRunTargetChanged,
    this.onShareRun,
  });

  /// Share the picture of this run (the host builds it with buildRunCard); null = no share button.
  final ValueChanged<RunSession>? onShareRun;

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

enum _Phase { checking, blocked, ready, live, done }

class RunWatchScreenState extends State<RunWatchScreen> {
  PStrings get s => PStrings(widget.lang);
  late final RunLocationSource _src = widget.locationSource ?? const GeolocatorRunSource();
  late final RunVoice _voice = widget.voice ?? ClipRunVoice(recorded: widget.recordedCoach);
  late final ExamPetRules _rules = PetEngine.rules(widget.exam, widget.gender, region: widget.region);
  EventRule? get _run => _rules.run;
  late RunTarget _target = RunTarget.pick(widget.exam, widget.gender, _run!, widget.runTargets[RunTarget.keyOf(widget.exam, widget.gender)]);

  _Phase _phase = _Phase.checking;
  LocationAccess _access = LocationAccess.denied;
  StreamSubscription<RunFix>? _sub;
  RunFix? _lastFix;
  RunTracker? _tracker;
  Timer? _ticker;
  Timer? _coolTimer;
  bool _voiceOn = true;

  /// What "आवाज़ परखें" last spoke (shown below the button).
  String? _tested;
  String _voiceLang = 'hi';
  DateTime? _startedAt;
  bool _saved = false;

  /// "कोच का हौसला". Like [_voiceOn] it is on again each time this page opens.
  bool _cheerOn = true;
  late String _coachName = (widget.coachName ?? '').trim().characters.take(_coachNameMax).toString();
  late final _nameField = TextEditingController(text: _coachName);
  static const _coachNameMax = 20;
  RunCoach? _coach;
  late List<RunSession> _history = List.of(widget.history);

  /// Exposed for tests.
  @visibleForTesting
  RunTracker? get tracker => _tracker;

  @override
  void initState() {
    super.initState();
    _voiceLang = widget.lang;
    if (_run != null) _check(prompt: false);
  }

  @override
  void dispose() {
    _coolTimer?.cancel();
    _ticker?.cancel();
    _sub?.cancel();
    _voice.stop();
    _nameField.dispose();
    super.dispose();
  }

  Future<void> _check({required bool prompt}) async {
    final a = prompt ? await _src.request() : await _src.check();
    if (!mounted) return;
    setState(() {
      _access = a;
      _phase = a == LocationAccess.granted ? _Phase.ready : _Phase.blocked;
    });
    if (a == LocationAccess.granted) _listen(foreground: false);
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
        if (_phase == _Phase.live) {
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
    _tracker?.addFix(f);
    _coach?.tick();
    if (mounted) setState(() {});
  }

  EventScore _projScore(double seconds) => projectedScore(_run!, seconds);

  int _grade(double seconds) {
    final r = _run!;
    final e = _projScore(seconds);
    if (!e.passed) return -1;
    return r.scored ? e.marks : 1;
  }

  Future<void> _start() async {
    final r = _run!;
    _commitName();
    _voiceLang = _voiceOn ? await _voice.init(widget.lang) : widget.lang;
    final t = RunTracker(
      targetMeters: r.distanceMeters!,
      checkpointMeters: RunCoach.everyMeters,
      grade: _grade,
      onEvent: _onRunEvent,
      clock: widget.clock,
    );
    final coach = RunCoach(
      rule: r,
      tracker: t,
      lang: _voiceLang,
      name: _coachName,
      encourage: _cheerOn,
      bestMs: bestExamTimeMs(_history, widget.exam, widget.gender, r.distanceMeters!),
      target: _target,
      variant: _history.where((x) => x.exam == widget.exam).length,
      lineMs: switch (_voice) { TimedRunVoice v => v.lineMs, _ => null },
      speak: (text) {
        if (_voiceOn) _voice.speak(text);
      },
    );
    setState(() {
      _tracker = t;
      _coach = coach;
      _startedAt = DateTime.now();
      _phase = _Phase.live;
      _saved = false;
    });
    HapticFeedback.mediumImpact();
    t.start();
    if (_lastFix != null) t.addFix(_lastFix!);
    _listen(foreground: true);
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      coach.tick();
      if (mounted) setState(() {});
    });
    coach.start();
  }

  Future<void> _testVoice() async {
    var lang = widget.lang;
    try {
      // a phone without a working speech engine may never answer
      lang = await _voice.init(widget.lang).timeout(const Duration(seconds: 3), onTimeout: () => widget.lang);
    } catch (_) {}
    if (!mounted || !_voiceOn || _phase != _Phase.ready) return;
    final text = RunCoach.sample(_run!, lang);
    setState(() => _tested = text);
    try {
      await _voice.speak(text);
    } catch (_) {}
  }

  void _setVoice(bool on) {
    setState(() {
      _voiceOn = on;
      _tested = null;
    });
    if (!on) _voice.stop().ignore();
  }

  void _commitName() {
    final name = _nameField.text.trim();
    if (name == _coachName) return;
    _coachName = name;
    widget.onCoachNameChanged?.call(name);
  }

  Widget _voiceCard() => PBox(
        padding: PS.card,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.record_voice_over_rounded, size: 20, color: _voiceOn ? PC.lime : PC.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('voice'), style: pBody),
                Text(s.t('voice_sub'), style: pSmall.copyWith(height: 1.2)),
              ]),
            ),
            const SizedBox(width: 8),
            PSwitch(key: const ValueKey('rw_voice_switch'), label: s.t('voice'), value: _voiceOn, onChanged: _setVoice),
          ]),
          Row(children: [
            Icon(Icons.campaign_rounded, size: 20, color: _voiceOn ? PC.lime : PC.faint),
            const SizedBox(width: 8),
            Expanded(child: Text(s.t('rw_cheer'), style: pBody.copyWith(color: _voiceOn ? null : PC.faint))),
            const SizedBox(width: 8),
            PSwitch(key: const ValueKey('rw_cheer_switch'), label: s.t('rw_cheer'), value: _voiceOn && _cheerOn, onChanged: _voiceOn ? (on) => setState(() => _cheerOn = on) : null),
          ]),
          const SizedBox(height: 4),
          Text(s.t('rw_coach_name'), style: pBody.copyWith(color: _voiceOn ? null : PC.faint)),
          const SizedBox(height: 4),
          TextField(
            key: const ValueKey('rw_coach_name'),
            controller: _nameField,
            enabled: _voiceOn,
            style: pBody.copyWith(color: _voiceOn ? null : PC.faint),
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.words,
            inputFormatters: [LengthLimitingTextInputFormatter(_coachNameMax)],
            decoration: InputDecoration(hintText: s.t('rw_coach_name_hint')),
            onEditingComplete: () {
              _commitName();
              FocusScope.of(context).unfocus();
            },
            onTapOutside: (_) {
              _commitName();
              FocusScope.of(context).unfocus();
            },
          ),
          const SizedBox(height: 8),
          EarphoneLine(s),
          Text(s.t('rw_one_ear'), style: pSmall),
          const SizedBox(height: 2),
          PSlab(key: const ValueKey('rw_voice_test'), label: s.t('rw_voice_test'), icon: Icons.volume_up_rounded, expand: true, onTap: _voiceOn ? _testVoice : null),
          if (_tested case final x?) Text(x, key: const ValueKey('rw_voice_said'), style: pBody),
        ]),
      );

  void _onRunEvent(RunEvent e) {
    _coach!.onEvent(e);
    // let the tracker finish notifying first
    if (e is FinishEvent) {
      scheduleMicrotask(_finish);
      if (_tracker!.vehicle) return; // no stretching after a ride
      // GPS has stopped at the line; after a walk of a minute and a half the coach reminds once to stretch
      _coolTimer?.cancel();
      _coolTimer = Timer(const Duration(seconds: 90), () {
        if (mounted && _phase == _Phase.done && _voiceOn) _voice.speak(PStrings(_voiceLang).t('v_cool_stretch'));
      });
    }
  }

  void _finish() {
    _ticker?.cancel();
    _ticker = null;
    _sub?.cancel(); // stops the foreground service
    _sub = null;
    if (mounted) setState(() => _phase = _Phase.done);
  }

  Future<void> _confirmStop() async {
    final t = _tracker!;
    final reached = t.targetTimeMs != null;
    if (!reached) {
      final ok = await pConfirm(context,
          key: const ValueKey('rw_stop_ask'), title: s.t('stop_q'), body: s.t('stop_body'), no: s.t('cancel'), yes: s.t('stop'), icon: Icons.stop_rounded);
      if (!ok) return;
    }
    HapticFeedback.mediumImpact();
    t.stop();
    _finish();
  }

  RunSession _session() {
    final t = _tracker!;
    int? marks;
    bool? passed;
    if (t.targetTimeMs != null && !t.vehicle) {
      final sc = PetEngine.scoreEvent(_run!, t.targetTimeMs! / 1000);
      passed = sc.passed;
      if (_run!.scored) marks = sc.marks;
    }
    return t.toSession(startedAt: _startedAt!, exam: widget.exam, gender: widget.gender, targetSec: _target.seconds, marks: marks, passed: passed);
  }

  void _save() {
    if (_saved) return;
    final run = _session();
    final prevBest = bestExamTimeMs(_history, widget.exam, widget.gender, run.targetMeters);
    widget.onSaved?.call(run);
    if (run.reachedTarget && !run.vehicle) {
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
    pToast(context, s.t('run_saved'), lift: 56);
  }

  void _reset() {
    _coolTimer?.cancel();
    setState(() {
      _tracker = null;
      _coach = null;
      _phase = _Phase.ready;
      _saved = false;
    });
    _listen(foreground: false);
  }

  void _openHistory() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => RunHistoryScreen(runs: _history, exam: widget.exam, gender: widget.gender, region: widget.region, lang: widget.lang, onShareRun: widget.onShareRun),
    ));
  }

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final body = switch (_phase) {
      _ when _run == null => _noRun(),
      _Phase.checking => const Center(child: CircularProgressIndicator()),
      _Phase.blocked => _blocked(),
      _Phase.ready => _ready(),
      _Phase.live => _live(),
      _Phase.done => _done(),
    };
    return themed(PopScope<dynamic>(
      canPop: _phase != _Phase.live,
      onPopInvokedWithResult: (popped, _) {
        if (popped) _commitName();
      },
      child: Scaffold(
        appBar: pAppBar(
          context,
          s.t('rw_title'),
          back: _phase != _Phase.live,
          actions: [
            if (widget.guideAction != null && _phase != _Phase.live) widget.guideAction!,
          ],
        ),
        body: SafeArea(top: false, child: body),
      ),
    ));
  }

  Widget _noRun() {
    final key = _rules.unavailableKey ?? 'no_run_exam';
    return Padding(padding: PS.page, child: PNote(s.t(key)));
  }

  /// GPS का हाल, ठीक शुरू वाले बटन के ऊपर: हमेशा दिखे, और बताए कि बटन क्यों बंद है। दौड़ते समय यह नक़्शे पर है।
  Widget _gpsLine() {
    final f = _lastFix, ready = f != null && f.accuracy <= 25;
    return Row(key: const ValueKey('rw_gps_line'), mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(ready ? Icons.gps_fixed_rounded : Icons.gps_not_fixed_rounded, size: 17, color: (ready ? PC.greenText : PC.yellowText).pg),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          f == null ? s.t('gps_searching').replaceFirst('…', ':') : s.f(ready ? 'gps_ready' : 'gps_weak', {'m': f.accuracy.round()}),
          style: pSmall.copyWith(fontWeight: FontWeight.w800, color: (ready ? PC.greenText : PC.yellowText).pg),
        ),
      ),
    ]);
  }

  Widget _blocked() {
    final (msg, actions) = switch (_access) {
      LocationAccess.serviceOff => (s.t('gps_off'), [
          PButton(label: s.t('open_settings'), icon: Icons.settings, onPressed: _src.openLocationSettings),
          PButton(label: s.t('retry'), outline: true, onPressed: () => _check(prompt: false)),
        ]),
      LocationAccess.deniedForever => (s.t('perm_forever'), [
          PButton(label: s.t('open_settings'), icon: Icons.settings, onPressed: _src.openAppSettings),
          PButton(label: s.t('retry'), outline: true, onPressed: () => _check(prompt: false)),
        ]),
      LocationAccess.unsupported => (s.t('gps_unsupported'), <Widget>[]),
      _ => (s.t('perm_denied'), [
          PButton(label: s.t('allow_location'), icon: Icons.my_location, onPressed: () => _check(prompt: true)),
        ]),
    };
    return ListView(padding: PS.page, children: [
      // पहले वही जो अभी करना है
      PBox(
        border: PC.orange,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.location_off_rounded, size: 24, color: PC.orange),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(msg, style: pH3),
                Text(s.t('perm_why'), style: pSmall),
              ]),
            ),
          ]),
          if (actions.isNotEmpty) const SizedBox(height: 4),
          ...actions,
        ]),
      ),
      SizedBox(height: PS.gap),
      _targetCard(),
      SizedBox(height: PS.gap),
      ..._bandSection(),
    ]);
  }

  Widget _targetCard() {
    final r = _run!;
    final goal = [
      s.f('rw_goal_pass', {'t': bandText(s, r, r.passBand)}),
      if (r.scored) s.f('rw_goal_full', {'t': bandText(s, r, r.bands.first), 'm': r.bands.first.marks}),
    ].join(' · ');
    return PBox(
      padding: PS.card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${examName(s, widget.exam)} · ${s.t('gender_${widget.gender.id}')}', style: pSmall),
        PFit(Text(s.f('rw_goal', {'d': s.t(r.implementKey!)}), style: numStyle(22, color: Plain.title(PC.lime)).copyWith(height: 1.3))),
        PFit(Text(goal, style: pBody)),
      ]),
    );
  }

  /// "बिहार पुलिस सिपाही · 1 मील": on the live window and the result, so that a shared screenshot says what was run for.
  String get _runTitle => '${examName(s, widget.exam)} · ${s.t(_run!.implementKey!).split(' (').first}';

  void _setTarget(RunTarget t) {
    if (t.seconds == _target.seconds) return;
    setState(() => _target = t);
    widget.onRunTargetChanged?.call(RunTarget.keyOf(widget.exam, widget.gender), t.seconds);
  }

  Widget _targetChoice() {
    final all = RunTarget.choices(widget.exam, widget.gender, _run!), per = _run!.scored ? 2 : 3;
    String band(String key, double window) =>
        s.f(key, {'a': _target.coachSec(window).round(), 'b': _target.evenSec(window).round()});
    return PBox(
      padding: PS.card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('rw_target'), style: pBody),
        for (var i = 0; i < all.length; i += per)
          Row(children: [
            for (final (j, t) in all.skip(i).take(per).indexed) ...[
              if (j > 0) const SizedBox(width: 6),
              Expanded(
                child: PSlab(
                  key: ValueKey('rw_target_${t.seconds}'),
                  label: [fmtClock(t.seconds), if (t.marks case final n?) s.f('marks_n', {'n': n})].join(' · '),
                  expand: true,
                  selected: t.seconds == _target.seconds,
                  onTap: () => _setTarget(t),
                ),
              ),
            ],
          ]),
        const SizedBox(height: 2),
        Text(band('rw_target_band', 400), key: const ValueKey('rw_target_band'), style: pBody),
        Text(band('rw_target_200', 200), key: const ValueKey('rw_target_200'), style: pSmall),
      ]),
    );
  }

  /// The exam's time bands as boxes, with what they mean.
  List<Widget> _bandSection() {
    final r = _run!;
    return [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.graphic_eq_rounded, size: 18, color: G.gold2.pg),
        const SizedBox(width: 6),
        Expanded(child: Text(s.t('rw_live_fb'), style: pBody.copyWith(height: 1.25, color: PC.text.pg))),
      ]),
      const SizedBox(height: 4),
      RunBandBoxes(s: s, rule: r),
      const SizedBox(height: 4),
      Text(s.t(r.scored ? 'rw_est_marks' : 'rw_est_pass'), style: pSmall.copyWith(color: PC.muted.pg)),
      if (r.noteKey != null) Text(s.t(r.noteKey!), style: pSmall.copyWith(color: PC.yellowText.pg)),
    ];
  }

  Widget _ready() {
    final f = _lastFix;
    final ready = f != null && f.accuracy <= 25;
    final best = bestExamTimeMs(_history, widget.exam, widget.gender, _run!.distanceMeters!);
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(PS.edge, 10, PS.edge, 10), children: [
          _targetCard(),
          SizedBox(height: PS.gap),
          _targetChoice(),
          SizedBox(height: PS.gap),
          ..._bandSection(),
          SizedBox(height: PS.gap),
          _voiceCard(),
          SizedBox(height: PS.gap),
          PBox(
            onTap: _openHistory,
            padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
            child: Row(children: [
              const Icon(Icons.history_rounded, size: 20, color: PC.lime),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('run_history'), style: pH3),
                  if (best != null) Text(s.f('best_time', {'t': fmtClockMs(best.round())}), style: pSmall),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: PC.muted),
            ]),
          ),
          SizedBox(height: PS.gap),
          Text(s.t('screen_off_note'), textAlign: TextAlign.center, style: pSmall.copyWith(color: PC.muted.pg)),
        ]),
      ),
      Padding(
        padding: PS.foot,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _gpsLine(),
          PButton(
          label: ready ? s.t('start_run') : s.t('gps_searching').split('…').first,
          icon: Icons.play_arrow_rounded,
          onPressed: ready ? _start : null,
          ),
        ]),
      ),
    ]);
  }

  Widget _stat(String label, String value, {Color color = PC.text, double size = 26}) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: pSmall),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: numStyle(size, color: color))),
        ]),
      );

  Widget _live() {
    final t = _tracker!;
    final proj = t.projectedFinishSec;
    return RunLiveView(
      s: s,
      rule: _run!,
      title: _runTitle,
      target: _target,
      tracker: t,
      score: proj == null || t.vehicle ? null : _projScore(proj),
      accuracy: _lastFix?.accuracy,
      onPauseResume: () => setState(() {
        t.state == RunState.paused ? t.resume() : t.pause();
        _coach!.tick();
      }),
      onStop: _confirmStop,
    );
  }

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
            final z => _splitRow(s.f('rw_lap_n', {'n': i + 1}), fmtClock(ms / 1000), s.t(_zoneWord(z)), color: paceZoneColor(z)),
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
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(PS.edge, 10, PS.edge, 10), children: [
          PBox(
            border: G.gold2,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (ride)
                VehicleLabel(s, key: const ValueKey('rw_done_vehicle'), style: pH2)
              else
                Text(reached ? s.t('finished') : s.t('not_reached'), style: pH2.copyWith(color: reached ? PC.greenText : PC.yellowText)),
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
