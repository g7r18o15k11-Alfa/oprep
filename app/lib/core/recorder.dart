// v0.3.4 स्क्रीन-रिकॉर्डिंग: खेल ("रिकॉर्ड करें") और पूरा ऐप ("वीडियो बनाएँ")। native: RecordService.kt (MediaCodec +
// MediaMuxer; खेल की आवाज़ + माइक; रोकें/फिर शुरू), MainActivity.kt ("oprep/recorder")। टेस्ट: FakeRecorderPort।
// • अनुमतियाँ सिर्फ़ बटन दबाने पर: पहले एक बार समझाने वाला पन्ना (+ सुरक्षा-सलाह), फिर कैमरा/माइक (वैकल्पिक),
//   फिर Android की अपनी स्क्रीन-रिकॉर्ड अनुमति (हर बार)।
// • अधिकतम: छोटा वीडियो 3 मिनट (2:45 पर चेतावनी), खेल और पूरे ऐप, दोनों का (27 दिसं 2026)। रुका समय नहीं गिनता।
// • ऐप पीछे जाए → रिकॉर्डिंग रुककर सहेजी जाती है (दूसरे ऐप/सूचनाएँ कभी रिकॉर्ड न हों)।
// • लंबा वीडियो (27 दिसं 2026, निदेशक): समय-सीमा नहीं; samples सीधे फ़ोन की फ़ाइल में, बंद करने पर MP4। ऐप पीछे जाए (फ़ोन आए)
//   तो रिकॉर्डिंग केवल रुकती है; ऐप बीच में बंद हो जाए तो अगली बार खुलते ही उतना वीडियो गैलरी में मिलता है।
// • वीडियो सिर्फ़ फ़ोन की गैलरी (Movies/OPrep) में; ऐप कभी upload नहीं करता।
import 'safe_notifier.dart';
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'record_prefs.dart';
import 'secure_screen.dart' show KeepAwake;

/// खेल की अधिकतम लंबाई (v0.3.3 से)
const recordMaxSeconds = 180;

/// ऐप-वीडियो / promo की अधिकतम लंबाई (निदेशक)
const appRecordMaxSeconds = recordMaxSeconds;

int maxSecondsFor(RecMode m) => m == RecMode.game ? recordMaxSeconds : appRecordMaxSeconds;

/// चेतावनी: अंत से 15 s पहले (2:45)
int warnSecondsFor(RecMode m) => m == RecMode.game ? recordMaxSeconds - 15 : appRecordMaxSeconds - 15;

/// रिकॉर्डिंग रुकने का नतीजा
class RecordResult {
  const RecordResult({required this.ok, this.path, this.gallery, this.seconds = 0, this.reason = 'user', this.error, this.audio = 'none', this.audioLostMs = 0});
  final bool ok;

  /// ऐप के cache की प्रति और गैलरी का पता (content://… ; null = गैलरी में नहीं रख सके)
  final String? path, gallery;
  final int seconds;

  /// धीमे फ़ोन पर बीच-बीच में छूटी आवाज़
  final int audioLostMs;
  final String reason; // user | max | space | system | background | error | destroy
  final String? error;

  /// none | mic | game | both
  final String audio;
  bool get inGallery => gallery != null && gallery!.isNotEmpty;

  static RecordResult from(Object? m) {
    if (m is! Map) return const RecordResult(ok: false, error: 'bad');
    return RecordResult(
      ok: m['ok'] == true,
      path: m['path'] as String?,
      gallery: m['gallery'] as String?,
      seconds: (m['seconds'] as num? ?? 0).toInt(),
      audioLostMs: (m['audioLostMs'] as num? ?? 0).toInt(),
      reason: '${m['reason'] ?? 'user'}',
      error: m['error'] as String?,
      audio: '${m['audio'] ?? 'none'}',
    );
  }
}

/// शुरू होने का नतीजा
class StartResult {
  const StartResult(this.ok, {this.error, this.audio = 'none'});
  final bool ok;
  final String? error;
  final String audio;
}

/// native से बात (असली = MethodChannel)
abstract class RecorderPort {
  Future<int> sdk();

  /// names: camera | mic | storage → मिली या नहीं
  Future<Map<String, bool>> permissions(List<String> names);

  /// Android की स्क्रीन-रिकॉर्ड अनुमति + शुरू। error: denied | busy | intent | service | start:* | fgs:*
  Future<StartResult> start({required bool mic, required bool game, int maxSec = recordMaxSeconds, bool promo = false, bool long = false});

  /// फ़ोन की ख़ाली जगह में कितने मिनट का लंबा वीडियो आएगा (पता न हो = null)
  Future<int?> longMinutes();

  /// पिछली बार ऐप बीच में बंद हुआ था? बची लंबी रिकॉर्डिंग से बना वीडियो (नहीं = null)
  Future<RecordResult?> recover();
  Future<bool> stop();
  Future<bool> pause();
  Future<bool> resume();

  /// शेयर: "ok" | "missing" (वह ऐप नहीं) | "nouri"
  Future<String> share(String uri, {String? pkg, String text = ''});
  Future<bool> view(String uri);
  Future<Uint8List?> thumb(String path);

  set onStopped(void Function(RecordResult r)? f);

  /// लंबा वीडियो सहेजते समय 0..100
  set onSaving(void Function(int percent)? f);
}

class ChannelRecorderPort implements RecorderPort {
  ChannelRecorderPort() {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'stopped') _onStopped?.call(RecordResult.from(call.arguments));
      if (call.method == 'saving') _onSaving?.call((call.arguments as num?)?.toInt() ?? 0);
      return null;
    });
  }
  static const _ch = MethodChannel('oprep/recorder');
  void Function(RecordResult r)? _onStopped;
  @override
  set onStopped(void Function(RecordResult r)? f) => _onStopped = f;
  void Function(int percent)? _onSaving;
  @override
  set onSaving(void Function(int percent)? f) => _onSaving = f;
  @override
  Future<int?> longMinutes() => _call<int>('longMinutes');
  @override
  Future<RecordResult?> recover() async {
    final m = await _call<Map<Object?, Object?>>('recover');
    return m == null ? null : RecordResult.from(m);
  }

  Future<T?> _call<T>(String m, [Object? args]) async {
    try {
      return await _ch.invokeMethod<T>(m, args);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<int> sdk() async => await _call<int>('sdk') ?? 0;

  @override
  Future<Map<String, bool>> permissions(List<String> names) async {
    final m = await _call<Map<Object?, Object?>>('permissions', {'names': names});
    if (m == null) return {for (final n in names) n: false};
    return {for (final e in m.entries) '${e.key}': e.value == true};
  }

  @override
  Future<StartResult> start({required bool mic, required bool game, int maxSec = recordMaxSeconds, bool promo = false, bool long = false}) async {
    final m = await _call<Map<Object?, Object?>>('start', {'mic': mic, 'game': game, 'maxSec': maxSec, 'promo': promo, if (long) 'long': true});
    if (m == null) return const StartResult(false, error: 'channel');
    return StartResult(m['ok'] == true, error: m['error'] as String?, audio: '${m['audio'] ?? 'none'}');
  }

  @override
  Future<bool> stop() async => await _call<bool>('stop') ?? false;
  @override
  Future<bool> pause() async => await _call<bool>('pause') ?? false;
  @override
  Future<bool> resume() async => await _call<bool>('resume') ?? false;
  @override
  Future<String> share(String uri, {String? pkg, String text = ''}) async => await _call<String>('share', {'uri': uri, 'pkg': pkg, 'text': text}) ?? 'missing';
  @override
  Future<bool> view(String uri) async => await _call<bool>('view', {'uri': uri}) ?? false;
  @override
  Future<Uint8List?> thumb(String path) async => _call<Uint8List>('thumb', {'path': path});
}

/// टेस्ट: कोई native नहीं
class FakeRecorderPort implements RecorderPort {
  int sdkInt = 34;
  Map<String, bool> grant = {'camera': true, 'mic': true, 'storage': true};
  StartResult startResult = const StartResult(true, audio: 'both');
  RecordResult stopResult =
      const RecordResult(ok: true, path: '/cache/rec/OPrep_1.mp4', gallery: 'content://media/external/video/media/1', seconds: 12, audio: 'both');
  Set<String> installedApps = {'com.whatsapp'};
  final List<String> calls = [];
  void Function(RecordResult r)? cb;
  @override
  set onStopped(void Function(RecordResult r)? f) => cb = f;
  @override
  set onSaving(void Function(int percent)? f) {}
  int? minutes = 120;
  RecordResult? left;
  @override
  Future<int?> longMinutes() async => minutes;
  @override
  Future<RecordResult?> recover() async => left;
  @override
  Future<int> sdk() async => sdkInt;
  @override
  Future<Map<String, bool>> permissions(List<String> names) async {
    calls.add('perm:${names.join(',')}');
    return {for (final n in names) n: grant[n] ?? false};
  }

  @override
  Future<StartResult> start({required bool mic, required bool game, int maxSec = recordMaxSeconds, bool promo = false, bool long = false}) async {
    calls.add('start:mic=$mic:game=$game:$maxSec${promo ? ':promo' : ''}${long ? ':long' : ''}');
    return startResult;
  }

  @override
  Future<bool> stop() async {
    calls.add('stop');
    scheduleMicrotask(() => cb?.call(stopResult));
    return true;
  }

  @override
  Future<bool> pause() async {
    calls.add('pause');
    return true;
  }

  @override
  Future<bool> resume() async {
    calls.add('resume');
    return true;
  }

  @override
  Future<String> share(String uri, {String? pkg, String text = ''}) async {
    calls.add('share:${pkg ?? 'sheet'}');
    if (pkg != null && !installedApps.contains(pkg)) return 'missing';
    return 'ok';
  }

  @override
  Future<bool> view(String uri) async {
    calls.add('view');
    return true;
  }

  @override
  Future<Uint8List?> thumb(String path) async => null;

  /// सिस्टम/अधिकतम-समय से अपने-आप रुकी
  void autoStop(RecordResult r) => cb?.call(r);
}

enum RecState { idle, starting, recording, saving, saved, failed }

/// रिकॉर्डिंग के अंदर का दृश्य: intro (2 s) · खेल/ऐप · outro (3–4 s)
enum RecPhase { none, intro, live, outro }

/// पूरे ऐप का एक (RecordLayer, Sensitive और खेल इसे सुनते हैं)
class RecordingController extends ChangeNotifier with SafeNotifier {
  RecordingController({RecorderPort? port, DateTime Function()? now}) : _now = now ?? DateTime.now {
    this.port = port ?? ChannelRecorderPort();
  }
  static RecordingController instance = RecordingController();

  /// v0.3.4 (Pro papers बाद में): true = रिकॉर्डिंग शुरू ही नहीं होती (paper_access.recordingBlocked)
  static bool blocked = false;

  late RecorderPort _port;
  RecorderPort get port => _port;
  set port(RecorderPort p) {
    _port = p;
    p.onStopped = _stopped;
    p.onSaving = (v) {
      savingPercent = v;
      notifyListeners();
    };
  }

  final DateTime Function() _now;

  RecState state = RecState.idle;
  RecPhase phase = RecPhase.none;
  RecMode mode = RecMode.game;
  RecordPrefs prefs = RecordPrefs();

  /// लंबा वीडियो (समय-सीमा नहीं)
  bool long = false;

  /// लंबा वीडियो सहेजने की प्रगति (null = पता नहीं)
  int? savingPercent;

  /// लंबा वीडियो चल रहा है: MCQ में अगला प्रश्न केवल छूने पर; मान = घड़ी चालू या बंद। null = सामान्य
  final ValueNotifier<bool?> tutor = ValueNotifier(null);

  /// रिकॉर्डिंग बंद होते ही (बटन, 3:00, जगह कम, सिस्टम) एक बढ़त: खेल उसी क्षण रुके, छात्र के "आगे खेलें" तक
  final ValueNotifier<int> freeze = ValueNotifier(0);

  /// लाइव मैच / मॉक चल रहा है: शेयर-पन्ना ऊपर न खुले, बाद में मिले
  int _holdShare = 0;
  bool get shareHeld => _holdShare > 0;
  void holdShare() => _holdShare++;
  void releaseShare() {
    if (_holdShare > 0) _holdShare--;
    if (_holdShare == 0 && state == RecState.saved) scheduleMicrotask(notifyListeners);
  }

  /// चेहरे का गोला / अपनी आवाज़ (छात्र का चुनाव; अनुमति न मिले तो बंद)
  bool cameraOn = true, micOn = true;

  /// चेहरे के खाने की जगह (स्क्रीन के अंश में, 0…1)। null = ऊपर की पट्टी में (कुछ नहीं ढकता); खिसकाते ही स्वतंत्र
  Offset? bubble;
  DateTime? startedAt;
  RecordResult? last;

  /// native ने किस ऑडियो के साथ शुरू किया (none | mic | game | both)
  String audio = 'none';

  /// आख़िरी गड़बड़ी (l10n key)
  String? error;

  // ---- रोकें / फिर शुरू
  bool paused = false;
  DateTime? _pausedAt;
  Duration _pausedTotal = Duration.zero;

  /// खेल इसे सुनता है: true = रिकॉर्डर-पट्टी ने रोका (खेल भी रुके), false = फिर शुरू
  final ValueNotifier<bool> pauseRequests = ValueNotifier(false);

  /// चेतावनी एक बार (2:45)
  bool warned = false;

  /// खेल-स्क्रीन खुली है?
  final ValueNotifier<int> gameDepth = ValueNotifier(0);
  bool get inGame => gameDepth.value > 0;
  void enterGame() => gameDepth.value++;
  void exitGame() {
    if (gameDepth.value > 0) gameDepth.value--;
    if (gameDepth.value == 0 && mode == RecMode.game && recording && !long) unawaited(stop(reason: 'leave'));
  }

  Timer? _tick;

  /// सक्रिय सेकंड (रुका समय छोड़कर)
  int get elapsed {
    if (startedAt == null) return 0;
    var p = _pausedTotal;
    if (_pausedAt != null) p += _now().difference(_pausedAt!);
    return (_now().difference(startedAt!) - p).inSeconds.clamp(0, long ? 1 << 30 : maxSeconds);
  }

  int get maxSeconds => maxSecondsFor(mode);
  bool get recording => state == RecState.recording;
  bool get busy => state == RecState.starting || state == RecState.recording || state == RecState.saving;

  /// Sensitive (नाम/ईमेल/जन्मतिथि छिपाना): अनुमति-खिड़की से लेकर सहेजे जाने तक
  bool get masking => busy;

  /// कैमरा/माइक पूछें (छात्र ने जो चालू रखा उतना ही)। खेल की आवाज़ (Android 10+) के लिए भी माइक-अनुमति चाहिए
  /// (Android का नियम — माइक फिर भी बंद रहता है)। Android 9 या पुराने पर गैलरी के लिए storage भी।
  Future<void> askPermissions({bool gameAudio = false}) async {
    final sdk = await port.sdk();
    final needMic = micOn || (gameAudio && sdk >= 29);
    final names = [if (cameraOn) 'camera', if (needMic) 'mic', if (sdk <= 28 && sdk > 0) 'storage'];
    if (names.isEmpty) return;
    final g = await port.permissions(names);
    if (cameraOn && g['camera'] != true) cameraOn = false;
    if (needMic && g['mic'] != true) micOn = false;
    notifyListeners();
  }

  /// शुरू: Android की अनुमति-खिड़की → रिकॉर्डिंग। false = नहीं हुई ([error] में कारण)
  Future<bool> start({RecMode mode = RecMode.game, bool gameAudio = false, bool long = false}) async {
    if (busy) return false;
    if (blocked) {
      error = 'rec_err_blocked';
      notifyListeners();
      return false;
    }
    this.mode = mode;
    this.long = long;
    savingPercent = null;
    state = RecState.starting;
    error = null;
    notifyListeners();
    final r = await port.start(mic: micOn, game: gameAudio, maxSec: maxSecondsFor(mode), promo: mode == RecMode.promo, long: long);
    if (!r.ok) {
      state = RecState.idle;
      error = r.error == 'denied' ? 'rec_err_denied' : (r.error == 'busy' ? 'rec_err_busy' : 'rec_err_start');
      notifyListeners();
      return false;
    }
    audio = r.audio;
    state = RecState.recording;
    phase = RecPhase.live;
    startedAt = _now();
    paused = false;
    _pausedAt = null;
    _pausedTotal = Duration.zero;
    warned = false;
    pauseRequests.value = false;
    tutor.value = long ? prefs.longClock : null;
    KeepAwake.set(true);
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    notifyListeners();
    return true;
  }

  /// हर सेकंड: चेतावनी, अधिकतम-समय (native भी रोकता है; यह सुरक्षा)
  @visibleForTesting
  void tick() {
    if (!recording) return;
    if (!long && !warned && elapsed >= warnSecondsFor(mode)) warned = true;
    notifyListeners();
    if (!long && elapsed >= maxSeconds && !paused) unawaited(stop(reason: 'max'));
  }

  /// रोकें (पट्टी से): वीडियो रुके, खेल भी रुके
  Future<void> pause() async {
    if (!recording || paused || phase == RecPhase.intro || phase == RecPhase.outro) return;
    await port.pause();
    paused = true;
    _pausedAt = _now();
    pauseRequests.value = true;
    notifyListeners();
  }

  /// फिर शुरू (पट्टी से): दोनों साथ
  Future<void> resume() async {
    if (!recording || !paused) return;
    await port.resume();
    paused = false;
    if (_pausedAt != null) _pausedTotal += _now().difference(_pausedAt!);
    _pausedAt = null;
    pauseRequests.value = false;
    notifyListeners();
  }

  /// खेल ने ख़ुद ⏸ / ▶ किया → रिकॉर्डर भी
  void onGamePause(bool p) => unawaited(p ? pause() : resume());

  Future<void> stop({String reason = 'user'}) async {
    if (state != RecState.recording) return;
    freeze.value++;
    if (paused) await resume();
    state = RecState.saving;
    phase = RecPhase.none;
    _tick?.cancel();
    notifyListeners();
    final ok = await port.stop();
    if (!ok) _stopped(RecordResult(ok: false, reason: reason, error: 'stop'));
  }

  void setPhase(RecPhase p) {
    if (phase == p) return;
    phase = p;
    notifyListeners();
  }

  void _stopped(RecordResult r) {
    _tick?.cancel();
    if (state == RecState.recording) freeze.value++; // 3:00, जगह कम या सिस्टम ने रोका
    tutor.value = null;
    savingPercent = null;
    KeepAwake.set(false);
    last = r;
    startedAt = null;
    phase = RecPhase.none;
    paused = false;
    pauseRequests.value = false;
    if (r.ok) {
      state = RecState.saved;
      error = r.inGallery ? null : 'rec_err_gallery';
    } else {
      state = RecState.failed;
      error = r.error == 'later' ? 'rec_err_later' : 'rec_err_empty';
    }
    notifyListeners();
  }

  /// शेयर-स्क्रीन / "ठीक है" के बाद
  void dismiss() {
    if (busy) return;
    state = RecState.idle;
    notifyListeners();
  }

  /// ऐप पीछे गया → रोकें (दूसरे ऐप/सूचनाएँ रिकॉर्ड न हों)
  void onAppPaused() {
    if (!recording) return;
    // लंबे वीडियो में फ़ोन आ जाए तो पूरा पाठ ख़त्म न हो: केवल रुके, लौटकर "फिर शुरू करें"
    if (long && phase == RecPhase.live) {
      unawaited(pause());
    } else {
      unawaited(stop(reason: 'background'));
    }
  }

  /// खाना खिसकाया / आकार बदला (null = ऊपर की पट्टी में वापस); पसंद अगली बार के लिए याद
  void moveBubble(Offset? frac) {
    bubble = frac == null ? null : Offset(frac.dx.clamp(.05, .95), frac.dy.clamp(.05, .95));
    prefs.facePos = bubble == null ? null : (bubble!.dx, bubble!.dy);
    notifyListeners();
  }

  void nextShape() {
    prefs.faceShape = FaceShape.values[(prefs.faceShape.index + 1) % FaceShape.values.length];
    notifyListeners();
  }

  void scaleFace(double v) {
    prefs.faceScale = v.clamp(faceScaleMin, faceScaleMax);
    notifyListeners();
  }

  /// कैमरा रिकॉर्डिंग के बीच बंद/चालू (रिकॉर्डिंग चलती रहे)
  void setCamera(bool on) {
    if (cameraOn == on) return;
    cameraOn = on;
    notifyListeners();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

/// समय "1:05"
String mmss(int s) => s < 3600
    ? '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}'
    : '${s ~/ 3600}:${(s % 3600 ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
