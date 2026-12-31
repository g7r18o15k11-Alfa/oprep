// आवाज़ से मार्गदर्शन (निदेशक, 4 दिसंबर 2026): AI Awaaz की पहले से रिकॉर्ड की गई आवाज़ (Ananya, v3; हिंदी hi-IN,
// English en-IN) — हर स्क्रीन पहली बार खुलने पर एक बार बोलती है, 🔊 से फिर सुनें, सेटिंग से बंद।
//  • क्लिप ऐप के अंदर (assets/voice/<hi|en>/<id>.mp3) — न कुछ upload, न इंटरनेट, न कोई नई अनुमति।
//  • एक समय में एक ही क्लिप; नई स्क्रीन (PageRoute) / ऐप पीछे जाने / नई क्लिप पर पिछली बंद।
//  • रिकॉर्डिंग चल रही हो या फ़ोन silent/vibrate पर हो तो अपने-आप नहीं बोलती (और "सुना" भी नहीं मानती); 🔊 फिर भी चलता है।
//  • फ़ोन की आवाज़ (tts.dart "सुनें") और यह कभी साथ नहीं बोलते: एक शुरू होते ही दूसरी रुकती है।
//  • बजते समय खेल-संगीत रुकता है, क्लिप ख़त्म होते ही फिर चलता है।
//  • टेस्ट: [VoicePlayer] की जगह [FakeVoicePlayer]; flutter test में अपने-आप बोलना ([autoPlay]) बंद रहता है।
// क्लिप बनाने/बदलने का तरीक़ा: tools/voice/ (scripts.json, process.py, verify.py) और HANDOVER.md।
import 'safe_notifier.dart';
import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'app_state.dart';
import 'feedback.dart' show PhoneSound;
import 'flavor.dart';
import 'recorder.dart';
import 'tts.dart';

/// क्लिप बजाने वाला (असली: audioplayers; टेस्ट: [FakeVoicePlayer])
abstract class VoicePlayer {
  /// [asset] (जैसे 'voice/hi/today.mp3', assets/ के अंदर) बजाना शुरू करें। true = शुरू हुआ;
  /// पूरा होने या [stop] पर [onDone] एक बार बुलाया जाता है।
  Future<bool> start(String asset, {required VoidCallback onDone});
  Future<void> stop();
}

/// असली player — एक ही AudioPlayer; दूसरे ऐप की आवाज़ इस बीच धीमी (duck), रुकती नहीं
class AudioVoicePlayer implements VoicePlayer {
  AudioPlayer? _p;
  StreamSubscription<void>? _sub;
  VoidCallback? _onDone;

  @override
  Future<bool> start(String asset, {required VoidCallback onDone}) async {
    try {
      final p = _p ??= AudioPlayer(playerId: 'oprep_voice_guide');
      await stop();
      _onDone = onDone;
      await _sub?.cancel();
      _sub = p.onPlayerComplete.listen((_) => _finish());
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setAudioContext(AudioContext(
        android: AudioContextAndroid(contentType: AndroidContentType.speech, usageType: AndroidUsageType.media, audioFocus: AndroidAudioFocus.gainTransientMayDuck),
      ));
      await p.play(AssetSource(asset), volume: 1);
      return true;
    } catch (_) {
      _finish();
      return false;
    }
  }

  void _finish() {
    final d = _onDone;
    _onDone = null;
    d?.call();
  }

  @override
  Future<void> stop() async {
    try {
      await _p?.stop();
    } catch (_) {}
    _finish();
  }
}

/// कुछ नहीं बजाता (flutter test का default) — सिर्फ़ "शुरू हुआ" कहता है, कभी अपने-आप ख़त्म नहीं होता
class SilentVoicePlayer implements VoicePlayer {
  VoidCallback? _onDone;
  @override
  Future<bool> start(String asset, {required VoidCallback onDone}) async {
    _onDone = onDone;
    return true;
  }

  @override
  Future<void> stop() async {
    final d = _onDone;
    _onDone = null;
    d?.call();
  }
}

/// टेस्ट: क्या-क्या बजा, कितनी बार रुका; [complete] = क्लिप पूरी हुई; [fail] = बज ही न पाए
class FakeVoicePlayer implements VoicePlayer {
  final List<String> started = [];
  int stops = 0;
  bool fail = false;
  VoidCallback? _onDone;
  String? get playing => _onDone == null ? null : started.last;

  @override
  Future<bool> start(String asset, {required VoidCallback onDone}) async {
    if (fail) return false;
    started.add(asset);
    _onDone = onDone;
    return true;
  }

  /// क्लिप अपने-आप पूरी हुई
  void complete() {
    final d = _onDone;
    _onDone = null;
    d?.call();
  }

  @override
  Future<void> stop() async {
    stops++;
    complete();
  }
}

class VoiceGuide extends ChangeNotifier with SafeNotifier, WidgetsBindingObserver {
  VoiceGuide({VoicePlayer? player}) : player = player ?? defaultPlayer();

  /// पूरे ऐप का एक (टेस्ट में नया बनाकर बदलें)
  static VoiceGuide instance = VoiceGuide();

  static bool get _inTest => Platform.environment.containsKey('FLUTTER_TEST');
  static VoicePlayer defaultPlayer() => _inTest ? SilentVoicePlayer() : AudioVoicePlayer();

  /// अपने-आप बोलना (playOnce, स्वागत) — flutter test में बंद, जब तक टेस्ट ख़ुद चालू न करे
  static bool autoPlay = !_inTest;

  /// स्क्रीन खुलने के कितनी देर बाद परिचय (पन्ना बदलने का animation पूरा हो जाए)
  static Duration introDelay = const Duration(milliseconds: 450);

  /// इसी फ़ोन में: {'off': true?, 'heard': [ids]}
  static const storeKey = 'oprep_voice_v1';

  /// नीचे के 6 टैब (HomeShell के index क्रम में) → क्लिप
  static const tabIds = ['today', 'study', 'room', 'community', 'progress', 'leaderboard'];

  /// बाकी स्क्रीनें (हर एक की क्लिप `assets/voice/<lang>/<id>.mp3`)
  static const screenIds = ['menu', 'notes', 'mcq', 'mock', 'run', 'loot', 'live', 'qa'];

  /// भाषा चुनते ही — इस ऐप-रूप (flavor) का स्वागत
  static String get welcomeId => Flavor.isConstable ? 'welcome_constable' : 'welcome_oprep';

  /// सारी क्लिप (दोनों भाषाओं में होनी चाहिए — टेस्ट जाँचता है)
  static const allIds = ['welcome_oprep', 'welcome_constable', ...tabIds, ...screenIds];

  VoicePlayer player;

  /// रिकॉर्डिंग चल रही/तैयार है? (main.dart इसमें "अगले खेल पर रिकॉर्डिंग" भी जोड़ता है)
  bool Function() recordingActive = () => RecordingController.instance.busy;

  /// फ़ोन silent/vibrate पर? (पहले ताज़ा करके; टेस्ट में PhoneSound.silent सीधे)
  Future<bool> Function() phoneSilent = () async {
    await PhoneSound.refresh();
    return PhoneSound.silent;
  };

  /// खेल-संगीत थामें; क्लिप के बाद हमेशा [resumeMusic]। main.dart जोड़ता है।
  /// ★ जड़-कारण (निदेशक, 28 दिसं 2026: "बटन ऑन दिख रहा है, फिर भी म्यूज़िक नहीं आ रहा"): पहले उस पल संगीत न बज रहा हो तो
  /// "थामा नहीं" मानकर [resumeMusic] बुलाया ही नहीं जाता था, जबकि संगीत पर 'voice' की रोक लग चुकी होती थी। वह रोक फिर ऐप बंद
  /// होने तक नहीं हटती थी: किसी भी पन्ने पर एक बार मार्गदर्शन बोला, और उसके बाद हर MCQ और खेल का संगीत चुप।
  VoidCallback pauseMusic = () {};
  VoidCallback resumeMusic = () {};

  AppState? _st;
  String? _lang;
  String? _current;
  String? _currentLang;
  bool _currentAuto = false;
  Completer<void>? _done;
  int _gen = 0;
  bool _musicPaused = false;
  final Set<String> _pending = {};
  RecordingController? _rc;

  /// अभी बजती क्लिप (null = चुप)
  String? get current => _current;
  bool isPlaying(String id) => _current == id;

  /// ऐप की स्थिति से जोड़ें (भाषा, सेटिंग, "सुना") — main.dart और टेस्ट
  void bind(AppState st) {
    if (!identical(_st, st)) {
      _st?.removeListener(_onState);
      _st = st..addListener(_onState);
      _lang = st.lang;
      WidgetsBinding.instance.removeObserver(this);
      WidgetsBinding.instance.addObserver(this);
    }
    if (!identical(_rc, RecordingController.instance)) {
      _rc?.removeListener(_onRec);
      _rc = RecordingController.instance..addListener(_onRec);
    }
    // फ़ोन की आवाज़ ("सुनें") शुरू हुई = यह रुके
    Speaker.onSpeak = () => unawaited(stop());
  }

  /// टेस्ट: पुराने AppState/observer से अलग करें
  @visibleForTesting
  void unbind() {
    _st?.removeListener(_onState);
    _st = null;
    _rc?.removeListener(_onRec);
    _rc = null;
    WidgetsBinding.instance.removeObserver(this);
    if (Speaker.onSpeak != null) Speaker.onSpeak = null;
  }

  /// भाषा बदली और क्लिप दूसरी भाषा में चल रही थी = बंद
  void _onState() {
    final l = _st?.lang;
    if (l == _lang) return;
    _lang = l;
    if (_current != null && _currentLang != l) unawaited(stop());
  }

  /// रिकॉर्डिंग शुरू हुई = अपने-आप वाली क्लिप बंद (वीडियो में न आए)
  void _onRec() {
    if (_current != null && _currentAuto && recordingActive()) unawaited(stop());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden || state == AppLifecycleState.detached) unawaited(stop());
  }

  Map<String, dynamic> _m() => _st?.store.read(storeKey) ?? const {};
  void _write(Map<String, dynamic> m) => _st?.store.write(storeKey, m);

  /// सेटिंग "आवाज़ से मार्गदर्शन" (पहले से चालू)
  bool get enabled => _m()['off'] != true;
  void setEnabled(bool v) {
    _write({..._m(), 'off': !v});
    if (!v) unawaited(stop());
    _notify();
  }

  Set<String> get heard => {for (final x in (_m()['heard'] as List? ?? const [])) '$x'};
  bool heardOf(String id) => heard.contains(id);
  void _markHeard(String id) => _write({..._m(), 'heard': {...heard, id}.toList()});

  /// "मार्गदर्शन फिर से दिखाएँ": हर स्क्रीन फिर एक बार बोलेगी (चालू/बंद सेटिंग वही रहती है)
  void resetHeard() {
    final m = Map<String, dynamic>.from(_m())..remove('heard');
    _write(m);
    _notify();
  }

  /// asset का रास्ता (assets/ के अंदर)
  static String assetFor(String id, String lang) => 'voice/${lang == 'en' ? 'en' : 'hi'}/$id.mp3';

  /// [id] बजाएँ (पिछली क्लिप और फ़ोन की आवाज़ रोककर)। [auto] = अपने-आप वाला: सेटिंग बंद, रिकॉर्डिंग या silent
  /// फ़ोन पर नहीं बजता। लौटाता है: बजना शुरू हुआ?
  Future<bool> play(String id, {bool auto = false}) async {
    final st = _st;
    if (st == null) return false;
    final gen = ++_gen;
    if (auto) {
      if (!autoPlay || !enabled || recordingActive()) return false;
      if (await phoneSilent()) return false;
      if (gen != _gen) return false; // इस बीच कुछ और शुरू/बंद हुआ
    }
    final lang = st.lang;
    // पिछली क्लिप: रुकें, उसका इंतज़ार करने वाले आगे बढ़ें
    final old = _done;
    _done = null;
    if (_current != null) await player.stop();
    if (old != null && !old.isCompleted) old.complete();
    if (gen != _gen) return false;
    unawaited(Speaker.instance.stop());
    if (!_musicPaused) {
      _musicPaused = true;
      pauseMusic();
    }
    _current = id;
    _currentLang = lang;
    _currentAuto = auto;
    final done = _done = Completer<void>();
    _notify();
    final ok = await player.start(assetFor(id, lang), onDone: () => _finish(gen, done));
    if (!ok) _finish(gen, done);
    return ok && gen == _gen;
  }

  void _finish(int gen, Completer<void> done) {
    if (!done.isCompleted) done.complete();
    if (gen != _gen || !identical(_done, done)) return;
    _done = null;
    _current = null;
    _currentAuto = false;
    _resumeMusic();
    _notify();
  }

  void _resumeMusic() {
    if (!_musicPaused) return;
    _musicPaused = false;
    resumeMusic();
  }

  /// बटन फिर बनें — पर अगर पेड़ अभी बन/हट रहा है (जैसे किसी widget के dispose में) तो frame के बाद
  void _notify() {
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => notifyListeners());
    } else {
      notifyListeners();
    }
  }

  /// चल रही क्लिप बंद (और इंतज़ार में रखा अपने-आप वाला परिचय भी रद्द)
  Future<void> stop() async {
    _gen++;
    final done = _done;
    final was = _current;
    _done = null;
    _current = null;
    _currentAuto = false;
    if (done != null && !done.isCompleted) done.complete();
    _resumeMusic();
    if (was == null) return;
    _notify();
    await player.stop();
  }

  /// 🔊: बज रही हो तो रोकें, नहीं तो (फिर से) सुनाएँ
  Future<void> toggle(String id) => _current == id ? stop() : play(id);

  /// स्क्रीन का परिचय — इस फ़ोन पर पहली बार ही। [stillWanted] = बजने से ठीक पहले स्क्रीन अब भी दिख रही है?
  /// [waitForCurrent] = चल रही क्लिप (जैसे स्वागत) पूरी होने दें, उसके ऊपर नहीं; वरना उसे रोककर।
  Future<bool> playOnce(String id, {bool Function()? stillWanted, bool waitForCurrent = false}) async {
    if (_st == null || !autoPlay || !enabled || heardOf(id) || _pending.contains(id)) return false;
    _pending.add(id);
    try {
      while (waitForCurrent && _done != null && _current != id) {
        await _done!.future;
      }
      if (heardOf(id) || (stillWanted != null && !stillWanted())) return false;
      final ok = await play(id, auto: true);
      if (ok) _markHeard(id);
      return ok;
    } finally {
      _pending.remove(id);
    }
  }
}

/// नई पूरी स्क्रीन खुलने/बंद होने पर क्लिप बंद (शीट/पॉपअप पर नहीं)
class VoiceStopObserver extends NavigatorObserver {
  void _hush(Route<dynamic>? r) {
    if (r is PageRoute) unawaited(VoiceGuide.instance.stop());
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) _hush(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _hush(route);
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _hush(route);
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => _hush(newRoute ?? oldRoute);
}
