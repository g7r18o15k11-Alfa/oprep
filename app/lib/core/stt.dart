// 🎙 बोलकर पूछना (खंड SB2_voice): फ़ोन का अपना बोली-पहचान (Android SpeechRecognizer, speech_to_text) — मुफ़्त, कोई
// ऑडियो-फ़ाइल/सर्वर हमारा नहीं। RECORD_AUDIO की अनुमति पहली बार माइक छूने पर ही (खेल-रिकॉर्डिंग वाली वही अनुमति)।
// टेस्ट में [SpeechInput.instance] को [FakeSpeechInput] से बदलें।
import 'dart:async';

import 'package:speech_to_text/speech_to_text.dart';

/// start का नतीजा: सुनना शुरू / अनुमति नहीं / फ़ोन में पहचान-सेवा नहीं / शुरू नहीं हो पाया
enum SttStart { ok, denied, unavailable, failed }

/// बीच में आई गड़बड़ी का छोटा नाम (शिम और संदेश इसी से): 'denied' 'lang' 'network' 'nomatch' 'busy' 'error'
String sttErrorCode(String raw) {
  final e = raw.toLowerCase();
  if (e.contains('permission')) return 'denied';
  if (e.contains('language')) return 'lang';
  if (e.contains('network') || e.contains('server')) return 'network';
  if (e.contains('no_match') || e.contains('speech_timeout')) return 'nomatch';
  if (e.contains('busy') || e.contains('too_many')) return 'busy';
  return 'error';
}

abstract class SpeechInput {
  /// पूरे ऐप का एक (एक समय में एक ही सुनना)
  static SpeechInput instance = PluginSpeechInput();

  /// सुनना शुरू। [onResult] (पाठ, अंतिम?) बार-बार; [onDone] ठीक एक बार (null = ठीक ख़त्म, वरना [sttErrorCode])।
  /// [SttStart.ok] न हो तो कोई callback नहीं आता।
  Future<SttStart> start({required String locale, required void Function(String text, bool isFinal) onResult, required void Function(String? error) onDone});

  /// छात्र ने रोका: जो सुना उसका अंतिम पाठ आता है, फिर [onDone]
  Future<void> stop();

  /// तुरंत बंद (स्क्रीन छोड़ी/ऐप पीछे गया): आगे कोई callback नहीं
  Future<void> cancel();

  bool get listening;
}

class PluginSpeechInput implements SpeechInput {
  final SpeechToText _s = SpeechToText();
  void Function(String, bool)? _onResult;
  void Function(String?)? _onDone;
  Timer? _guard;

  @override
  bool get listening => _onDone != null;

  void _finish(String? err) {
    _guard?.cancel();
    _guard = null;
    final d = _onDone;
    _onResult = null;
    _onDone = null;
    d?.call(err);
  }

  @override
  Future<SttStart> start({required String locale, required void Function(String text, bool isFinal) onResult, required void Function(String? error) onDone}) async {
    await cancel();
    bool ok;
    try {
      // noBluetooth: BLUETOOTH_CONNECT न माँगें (manifest में है भी नहीं) — केवल RECORD_AUDIO
      ok = await _s.initialize(
        onError: (e) => _finish(sttErrorCode(e.errorMsg)),
        onStatus: (s) {
          if (s == SpeechToText.doneStatus) _finish(null);
        },
        options: [SpeechToText.androidNoBluetooth],
      );
    } catch (_) {
      ok = false;
    }
    if (!ok) {
      var perm = false;
      try {
        perm = await _s.hasPermission;
      } catch (_) {}
      return perm ? SttStart.unavailable : SttStart.denied;
    }
    _onResult = onResult;
    _onDone = onDone;
    // सेवा चुप हो जाए तब भी माइक-बटन अटका न रहे (listenFor 30 s + पहचान का समय)
    _guard = Timer(const Duration(seconds: 40), () {
      _finish(null);
      _s.cancel().catchError((_) {});
    });
    try {
      await _s.listen(
        onResult: (r) => _onResult?.call(r.recognizedWords, r.finalResult),
        listenOptions: SpeechListenOptions(
          localeId: locale,
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 4),
        ),
      );
    } catch (_) {
      _guard?.cancel();
      _guard = null;
      _onResult = null;
      _onDone = null;
      return SttStart.failed;
    }
    return SttStart.ok;
  }

  @override
  Future<void> stop() async {
    if (!listening) return;
    // अंतिम पाठ/“done” न आए तो भी बटन अटका न रहे
    _guard?.cancel();
    _guard = Timer(const Duration(seconds: 4), () => _finish(null));
    try {
      await _s.stop();
    } catch (_) {
      _finish(null);
    }
  }

  @override
  Future<void> cancel() async {
    final was = listening;
    _guard?.cancel();
    _guard = null;
    _onResult = null;
    _onDone = null;
    if (!was && !_s.isListening) return;
    try {
      await _s.cancel();
    } catch (_) {}
  }
}

/// टेस्ट के लिए: शुरू/रोक गिनता है, नतीजे हाथ से भेजे जाते हैं ([partial] [finalText] [end] [error])
class FakeSpeechInput implements SpeechInput {
  FakeSpeechInput({this.result = SttStart.ok});
  SttStart result;
  final List<String> locales = [];
  int stops = 0, cancels = 0;
  void Function(String, bool)? _r;
  void Function(String?)? _d;

  /// start को रोके रखें (अनुमति-खिड़की खुली जैसी) — पूरा करने पर start लौटता है
  Completer<void>? hold;

  @override
  bool get listening => _d != null;

  @override
  Future<SttStart> start({required String locale, required void Function(String text, bool isFinal) onResult, required void Function(String? error) onDone}) async {
    locales.add(locale);
    if (hold != null) await hold!.future;
    if (result != SttStart.ok) return result;
    _r = onResult;
    _d = onDone;
    return SttStart.ok;
  }

  void partial(String t) => _r?.call(t, false);
  void finalText(String t) => _r?.call(t, true);
  void end([String? err]) {
    final d = _d;
    _r = null;
    _d = null;
    d?.call(err);
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> cancel() async {
    cancels++;
    _r = null;
    _d = null;
  }
}
