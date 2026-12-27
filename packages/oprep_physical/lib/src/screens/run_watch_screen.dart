import 'package:oprep_style/plain.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show G;

import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../run_tracker.dart';
import '../services.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import 'band_boxes.dart';
import 'home_widgets.dart' show EarphoneLine, PFit, PSlab;
import 'run_history_screen.dart';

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
    this.clock,
    this.guideAction,
  });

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

  /// Defaults to [TtsRunVoice]. Override in tests.
  final RunVoice? voice;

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
  late final RunVoice _voice = widget.voice ?? TtsRunVoice();
  late final ExamPetRules _rules = PetEngine.rules(widget.exam, widget.gender, region: widget.region);
  EventRule? get _run => _rules.run;

  _Phase _phase = _Phase.checking;
  LocationAccess _access = LocationAccess.denied;
  StreamSubscription<RunFix>? _sub;
  RunFix? _lastFix;
  RunTracker? _tracker;
  Timer? _ticker;
  bool _voiceOn = true;
  final ScrollController _liveScroll = ScrollController();

  /// What "आवाज़ परखें" last spoke (shown below the button).
  String? _tested;
  String _voiceLang = 'hi';
  DateTime? _startedAt;
  bool _saved = false;

  /// Two announcements start at least this far apart (the phone's voice cuts off a line that is still being spoken).
  static const _voiceGapMs = 8000;
  static const _voiceEveryMeters = 400.0;

  /// No 400 m announcement this close to the finish: the finish line would cut it off (1 mile = 1609 m).
  static const _voiceQuietMeters = 60.0;
  int _lastSaidMs = 0;
  final List<String> _sayLater = [];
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
    _ticker?.cancel();
    _sub?.cancel();
    _voice.stop();
    _liveScroll.dispose();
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
    _sayWaiting();
    if (mounted) setState(() {});
  }

  /// Score of a projected finish time. Whole seconds, rounded up, so the time shown, the marks and the lit box
  /// always agree (5:40.4 shows as 5:41, which is past "5:40 तक").
  EventScore _projScore(double seconds) => PetEngine.scoreEvent(_run!, (seconds - 1e-6).ceil());

  int _grade(double seconds) {
    final r = _run!;
    final e = _projScore(seconds);
    if (!e.passed) return -1;
    return r.scored ? e.marks : 1;
  }

  Future<void> _start() async {
    final r = _run!;
    _voiceLang = _voiceOn ? await _voice.init(widget.lang) : widget.lang;
    final t = RunTracker(
      targetMeters: r.distanceMeters!,
      checkpointMeters: _voiceEveryMeters,
      grade: _grade,
      onEvent: _onRunEvent,
      clock: widget.clock,
    );
    setState(() {
      _tracker = t;
      _startedAt = DateTime.now();
      _phase = _Phase.live;
      _saved = false;
      _sayLater.clear();
    });
    t.start();
    if (_lastFix != null) t.addFix(_lastFix!);
    _listen(foreground: true);
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      _sayWaiting();
      if (mounted) setState(() {});
    });
    _say(PStrings(_voiceLang).t('v_start'));
  }

  void _say(String text) {
    _lastSaidMs = _tracker?.elapsedMs ?? 0;
    if (_voiceOn) _voice.speak(text);
  }

  /// A sample of what is spoken during the run: the first band whose limit time itself still counts ("5:20 तक").
  String _sampleText(PStrings vs) {
    final r = _run!;
    final sec = r.bands.firstWhere((b) => b.inclusive, orElse: () => r.passBand).limit;
    final args = {'t': spokenTime(vs, sec), 'm': PetEngine.scoreEvent(r, sec).marks};
    return vs.f(r.scored ? 'v_test_marks' : 'v_test_pass', args);
  }

  Future<void> _testVoice() async {
    var lang = widget.lang;
    try {
      // a phone without a working speech engine may never answer
      lang = await _voice.init(widget.lang).timeout(const Duration(seconds: 3), onTimeout: () => widget.lang);
    } catch (_) {}
    if (!mounted || !_voiceOn || _phase != _Phase.ready) return;
    final text = _sampleText(PStrings(lang));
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

  Widget _voiceCard() => PBox(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.record_voice_over, color: PC.muted),
            const SizedBox(width: 10),
            Expanded(child: Text(s.t('voice'), style: pBody.copyWith(fontSize: 15))),
            Switch(value: _voiceOn, onChanged: _setVoice),
          ]),
          const SizedBox(height: 4),
          EarphoneLine(s),
          Text(s.t('rw_one_ear'), style: pSmall),
          const SizedBox(height: 2),
          PSlab(key: const ValueKey('rw_voice_test'), label: s.t('rw_voice_test'), icon: Icons.volume_up_rounded, expand: true, onTap: _voiceOn ? _testVoice : null),
          if (_tested case final x?) Text(x, key: const ValueKey('rw_voice_said'), style: pBody.copyWith(fontSize: 14.5)),
        ]),
      );

  bool get _voiceBusy => _tracker!.elapsedMs - _lastSaidMs < _voiceGapMs;

  /// Speaks now, or waits until the previous line has had its [_voiceGapMs].
  void _sayInTurn(String text) => _voiceBusy || _sayLater.isNotEmpty ? _sayLater.add(text) : _say(text);

  void _sayWaiting() {
    if (_phase == _Phase.live && _sayLater.isNotEmpty && _tracker!.state == RunState.running && !_voiceBusy) _say(_sayLater.removeAt(0));
  }

  String _checkpointText(PStrings vs, CheckpointEvent e) {
    final sc = _projScore(e.projectedSec);
    final args = {'d': e.meters.round(), 't': spokenTime(vs, sc.value!)};
    if (!sc.passed) return vs.f('v_proj_late', {...args, 'x': sc.tip!.delta});
    return _run!.scored ? vs.f('v_proj_marks', {...args, 'm': sc.marks}) : vs.f('v_proj_pass', args);
  }

  void _onRunEvent(RunEvent e) {
    final vs = PStrings(_voiceLang);
    switch (e) {
      case SplitEvent():
        _sayInTurn(vs.f('v_split', {'n': (e.index * (_tracker?.splitMeters ?? 1000) / 1000).round(), 't': spokenTime(vs, e.cumulativeMs / 1000)}));
      case PaceDropEvent():
        _sayInTurn(e.level < 0 || !_run!.scored ? vs.t('v_drop_fail') : vs.f('v_drop_marks', {'m': e.level}));
      case CheckpointEvent():
        // skipped, not delayed: the next one is only 400 m away
        if (_voiceBusy || _sayLater.isNotEmpty || _tracker!.remainingMeters < _voiceQuietMeters) return;
        _say(_checkpointText(vs, e));
      case FinishEvent():
        _sayLater.clear();
        final sec = e.targetTimeMs / 1000;
        final sc = PetEngine.scoreEvent(_run!, sec);
        final t = spokenTime(vs, sec);
        _say(!sc.passed
            ? vs.f('v_finish_fail', {'t': t})
            : (_run!.scored ? vs.f('v_finish_marks', {'t': t, 'm': sc.marks}) : vs.f('v_finish_pass', {'t': t})));
        // let the tracker finish notifying first
        scheduleMicrotask(_finish);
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
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => themed(AlertDialog(
          title: Text(s.t('stop_q'), style: pH2),
          content: Text(s.t('stop_body'), style: const TextStyle(fontFamily: 'Mukta', fontSize: 16, color: PC.muted)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(s.t('cancel'), style: const TextStyle(color: PC.muted))),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: PC.red, foregroundColor: Plain.on ? Plain.white : G.hi),
                onPressed: () => Navigator.pop(c, true),
                child: Text(s.t('stop'))),
          ],
        )),
      );
      if (ok != true) return;
    }
    t.stop();
    _finish();
  }

  RunSession _session() {
    final t = _tracker!;
    int? marks;
    bool? passed;
    if (t.targetTimeMs != null) {
      final sc = PetEngine.scoreEvent(_run!, t.targetTimeMs! / 1000);
      passed = sc.passed;
      if (_run!.scored) marks = sc.marks;
    }
    return t.toSession(startedAt: _startedAt!, exam: widget.exam, gender: widget.gender, marks: marks, passed: passed);
  }

  void _save() {
    if (_saved) return;
    final run = _session();
    final prevBest = bestExamTimeMs(_history, widget.exam, widget.gender, run.targetMeters);
    widget.onSaved?.call(run);
    if (run.reachedTarget) {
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
    pToast(context, s.t('run_saved'));
  }

  void _reset() {
    setState(() {
      _tracker = null;
      _phase = _Phase.ready;
      _saved = false;
    });
    _listen(foreground: false);
  }

  void _openHistory() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => RunHistoryScreen(runs: _history, exam: widget.exam, gender: widget.gender, region: widget.region, lang: widget.lang),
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
    return themed(PopScope(
      canPop: _phase != _Phase.live,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t('rw_title')),
          automaticallyImplyLeading: _phase != _Phase.live,
          actions: [
            if (widget.guideAction != null && _phase != _Phase.live) widget.guideAction!,
            if (_phase == _Phase.ready || _phase == _Phase.live) Padding(padding: const EdgeInsets.only(right: 12), child: _gpsChip()),
          ],
        ),
        body: SafeArea(top: false, child: body),
      ),
    ));
  }

  Widget _noRun() {
    final key = _rules.unavailableKey ?? 'no_run_exam';
    return Padding(padding: const EdgeInsets.all(16), child: PNote(s.t(key)));
  }

  Widget _gpsChip() {
    final f = _lastFix;
    if (f == null) return PTag(s.t('gps_searching').split('…').first, fg: PC.yellowText, bg: PC.yellowBg);
    final good = f.accuracy <= 25;
    return PTag('GPS ±${f.accuracy.round()} ${s.t('m')}', fg: good ? PC.greenText : PC.yellowText, bg: good ? PC.greenBg : PC.yellowBg);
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
    return ListView(padding: const EdgeInsets.all(16), children: [
      _targetCard(),
      const SizedBox(height: 16),
      PBox(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Icon(Icons.location_off, size: 40, color: PC.orange),
          const SizedBox(height: 8),
          Text(msg, style: pBody, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(s.t('perm_why'), style: pSmall, textAlign: TextAlign.center),
          for (final a in actions) ...[const SizedBox(height: 10), a],
        ]),
      ),
      const SizedBox(height: 16),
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
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${examName(s, widget.exam)} · ${s.t('gender_${widget.gender.id}')}', style: pSmall),
        PFit(Text(s.f('rw_goal', {'d': s.t(r.implementKey!)}), style: numStyle(23, color: PC.lime).copyWith(height: 1.3))),
        PFit(Text(goal, style: pH2)),
      ]),
    );
  }

  /// The exam's time bands as boxes, with what they mean.
  List<Widget> _bandSection() {
    final r = _run!;
    return [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.graphic_eq_rounded, size: 20, color: G.gold2),
        const SizedBox(width: 6),
        Expanded(child: Text(s.t('rw_live_fb'), style: pBody.copyWith(fontSize: 15, height: 1.25))),
      ]),
      const SizedBox(height: 8),
      RunBandBoxes(s: s, rule: r),
      const SizedBox(height: 6),
      Text(s.t(r.scored ? 'rw_est_marks' : 'rw_est_pass'), style: pSmall),
      if (r.noteKey != null) Text(s.t(r.noteKey!), style: pSmall.copyWith(color: PC.yellowText)),
    ];
  }

  Widget _ready() {
    final f = _lastFix;
    final ready = f != null && f.accuracy <= 25;
    final best = bestExamTimeMs(_history, widget.exam, widget.gender, _run!.distanceMeters!);
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
          _targetCard(),
          const SizedBox(height: 10),
          ..._bandSection(),
          const SizedBox(height: 12),
          PBox(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(ready ? Icons.gps_fixed : Icons.gps_not_fixed, color: ready ? PC.green : PC.yellow),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    f == null
                        ? s.t('gps_searching')
                        : (ready ? s.f('gps_ready', {'m': f.accuracy.round()}) : s.f('gps_weak', {'m': f.accuracy.round()})),
                    style: pBody,
                  ),
                ),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          _voiceCard(),
          const SizedBox(height: 12),
          PNote(s.t('screen_off_note'), icon: Icons.screen_lock_portrait),
          const SizedBox(height: 12),
          PBox(
            onTap: _openHistory,
            child: Row(children: [
              const Icon(Icons.history, color: PC.lime),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('run_history'), style: pBody),
                  if (best != null) Text(s.f('best_time', {'t': fmtFinish(best / 1000)}), style: pSmall),
                ]),
              ),
              const Icon(Icons.chevron_right, color: PC.muted),
            ]),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: PButton(
          label: ready ? s.t('start_run') : s.t('gps_searching').split('…').first,
          icon: Icons.play_arrow_rounded,
          onPressed: ready ? _start : null,
        ),
      ),
    ]);
  }

  Widget _stat(String label, String value, {Color color = PC.text, double size = 26}) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: pSmall),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: numStyle(size, color: color))),
        ]),
      );

  /// "9 सेकंड तेज़ = 40 अंक"; pass/fail runs: "12 सेकंड बचे" / "8 सेकंड देर". Null in the top band.
  String? _gapText(EventScore sc) {
    final tip = sc.tip;
    if (tip == null) return null;
    if (_run!.scored) return s.f('rw_gap_next', {'d': tip.delta, 'm': sc.marks + tip.gainMarks});
    return s.f(sc.passed ? 'rw_gap_left' : 'rw_gap_late', {'d': tip.delta});
  }

  /// The main live line: projected finish time and its marks, big, then the gap to the next band.
  Widget _projCard(EventScore? sc) {
    final base = pBody.copyWith(fontSize: 17);
    if (sc == null) {
      return PBox(padding: const EdgeInsets.fromLTRB(14, 8, 14, 8), child: Text(s.t('rw_proj_wait'), style: base, textAlign: TextAlign.center));
    }
    final color = sc.passed ? PC.lime : PC.redText;
    final res = !sc.passed ? s.t('h_fail') : (_run!.scored ? s.f('marks_n', {'n': sc.marks}) : s.t('pass'));
    final gap = _gapText(sc);
    return PBox(
      color: sc.passed ? PC.card : PC.redBg,
      border: sc.passed ? G.gold2 : PC.red,
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
      child: Column(children: [
        PFit(Text.rich(templateSpan(s.t('rw_proj'), {'t': TextSpan(text: fmtClock(sc.value!), style: numStyle(34, color: color))}),
            key: const ValueKey('rw_proj'), style: base)),
        PFit(Text.rich(templateSpan(s.t('rw_proj_res'), {'r': TextSpan(text: res, style: numStyle(30, color: color))}),
            key: const ValueKey('rw_proj_res'), style: base)),
        if (gap != null) PFit(Text(gap, key: const ValueKey('rw_gap'), style: pH2.copyWith(fontSize: 19))),
      ]),
    );
  }

  Widget _live() {
    final t = _tracker!;
    final r = _run!;
    final elapsed = t.elapsedMs / 1000;
    final limit = r.passBand.limit;
    final left = limit - elapsed;
    final proj = t.projectedFinishSec;
    final sc = proj == null ? null : _projScore(proj);
    final paused = t.state == RunState.paused;
    return Column(children: [
      // घड़ी और अनुमान हमेशा ऊपर स्थिर: नीचे की सूची स्क्रोल हो तो भी दौड़ते समय ये कभी न छिपें
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: PFit(Text(fmtClock(elapsed), style: numStyle(64, color: paused ? PC.muted : PC.text)))),
          if (paused) Center(child: PTag(s.t('paused'), fg: PC.yellowText, bg: PC.yellowBg)),
          const SizedBox(height: 6),
          _projCard(sc),
        ]),
      ),
      Expanded(
        // अपना controller: तैयारी वाले पन्ने का स्क्रोल यहाँ न आए, दौड़ हमेशा ऊपर से शुरू दिखे
        child: ListView(controller: _liveScroll, padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), children: [
          RunBandBoxes(s: s, rule: r, strip: true, lit: sc == null ? null : runBandIndex(sc)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: opRadius(99), // oval-ok: प्रगति-पट्टी
            child: LinearProgressIndicator(value: t.progress, minHeight: 10, backgroundColor: PC.line, color: PC.lime),
          ),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _stat(s.t('distance'), fmtDistance(s, t.distance), color: PC.lime, size: 22),
            const SizedBox(width: 8),
            _stat(s.t('remaining'), fmtDistance(s, t.remainingMeters), size: 22),
            const SizedBox(width: 8),
            _stat(s.t('time_left'), left >= 0 ? fmtClock(left) : s.t('over_limit'), color: left >= 0 ? PC.text : PC.redText, size: 22),
          ]),
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _stat(s.t('pace_now'), fmtPace(s, t.currentPaceSecPerKm), size: 20),
            _stat(s.t('pace_avg'), fmtPace(s, t.avgPaceSecPerKm), size: 20),
          ]),
          const SizedBox(height: 12),
          _splitsCard(t.splitsMs, t.splitMeters, partial: (t.distance, t.elapsedMs)),
          const SizedBox(height: 12),
          RouteView(route: t.route, height: 150, scaleLabel: (m) => fmtDistance(s, m)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Row(children: [
          Expanded(
            child: PButton(
              label: paused ? s.t('resume') : s.t('pause'),
              icon: paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              outline: !paused,
              onPressed: () => setState(() => paused ? t.resume() : t.pause()),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: PButton(label: s.t('stop'), icon: Icons.stop_rounded, outline: true, danger: true, onPressed: _confirmStop)),
        ]),
      ),
    ]);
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
        Text(s.t('splits'), style: pSmall),
        const SizedBox(height: 4),
        ...rows,
      ]),
    );
  }

  Widget _splitRow(String a, String b, String c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(a, style: pBody.copyWith(fontSize: 15))),
          SizedBox(width: 70, child: Text(b, style: numStyle(16), textAlign: TextAlign.end)),
          SizedBox(width: 110, child: Text(c, style: numStyle(14, color: PC.muted), textAlign: TextAlign.end)),
        ]),
      );

  Widget _done() {
    final t = _tracker!;
    final r = _run!;
    final reached = t.targetTimeMs != null;
    final sc = reached ? PetEngine.scoreEvent(r, t.targetTimeMs! / 1000) : null;
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), children: [
          PBox(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(reached ? s.t('finished') : s.t('not_reached'), style: pH2.copyWith(color: reached ? PC.lime : PC.yellowText)),
              const SizedBox(height: 6),
              if (reached) ...[
                Text(s.f('finish_time', {'dist': s.t(r.implementKey!)}), style: pSmall),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(child: Align(alignment: Alignment.centerLeft, child: PFit(Text(fmtFinish(t.targetTimeMs! / 1000), style: numStyle(48))))),
                  const SizedBox(width: 8),
                  if (!sc!.passed)
                    PTag(s.t('fail'), fg: PC.redText, bg: PC.redBg)
                  else if (r.scored)
                    PTag(s.f('marks_n', {'n': sc.marks}), fg: PC.bg, bg: PC.lime)
                  else
                    PTag(s.t('pass'), fg: PC.greenText, bg: PC.greenBg),
                ]),
                const SizedBox(height: 6),
                RunBandBoxes(s: s, rule: r, strip: true, lit: runBandIndex(sc)),
                const SizedBox(height: 4),
                if (sc.tip != null && sc.tip!.kind != TipKind.margin) Text(tipText(s, sc.tip!), style: pBody.copyWith(fontSize: 15)),
              ] else
                Row(children: [
                  _stat(s.t('distance'), fmtDistance(s, t.distance), color: PC.lime),
                  _stat(s.t('time'), fmtClock(t.elapsedMs / 1000)),
                ]),
              const SizedBox(height: 6),
              Text('${s.t('pace_avg')}: ${fmtPace(s, t.avgPaceSecPerKm)}', style: pSmall),
            ]),
          ),
          const SizedBox(height: 12),
          _splitsCard(t.splitsMs, t.splitMeters, partial: (t.distance, t.elapsedMs)),
          const SizedBox(height: 12),
          Text(s.t('route'), style: pSmall),
          const SizedBox(height: 6),
          RouteView(route: t.route, height: 220, scaleLabel: (m) => fmtDistance(s, m)),
          const SizedBox(height: 8),
          Text(s.t('gps_note'), style: pSmall),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: _saved
            ? PButton(label: s.t('done'), onPressed: _reset)
            : Row(children: [
                Expanded(child: PButton(label: s.t('discard'), outline: true, onPressed: _reset)),
                const SizedBox(width: 12),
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
    if (r.exam != exam || r.gender != gender || !r.reachedTarget || r.targetTimeMs == null) continue;
    if ((r.targetMeters - targetMeters).abs() > 1) continue;
    if (best == null || r.targetTimeMs! < best) best = r.targetTimeMs;
  }
  return best;
}
