// 🔊 सुनें — फ़ोन की अपनी आवाज़ (flutter_tts), कोई फ़ाइल/इंटरनेट नहीं। हिंदी hi-IN, English en-IN।
// टेस्ट में [Speaker.instance] को नक़ली (FakeSpeaker) से बदलें।
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// नतीजा: बोला / इस भाषा की आवाज़ फ़ोन में नहीं / कोई और गड़बड़ी
enum SpeakResult { ok, noVoice, failed }

abstract class Speaker {
  /// पूरे ऐप का एक (एक समय में एक ही आवाज़)
  static Speaker instance = TtsSpeaker();

  /// बोलना शुरू होने से ठीक पहले (voice_guide.dart: रिकॉर्ड की गई मार्गदर्शक आवाज़ रुके — दोनों साथ न बोलें)
  static void Function()? onSpeak;

  /// [lang]: 'hi' या 'en'। पूरा बोलने के बाद Future पूरा होता है (या रुकने पर)।
  Future<SpeakResult> speak(String text, String lang);
  Future<void> stop();

  /// अभी कौन-सा पाठ बोल रहा है (null = चुप) — 🔊 बटन का "चालू" रूप
  String? get speaking;
}

String _locale(String lang) => lang == 'en' ? 'en-IN' : 'hi-IN';

/// बोलने लायक पाठ: "★ 2025", तीर, markdown हटाकर; बहुत लंबा हो तो काटकर
String speakable(String s) {
  var t = s.replaceAll(RegExp(r'★.*$'), '').replaceAll('**', '').replaceAll('→', ', ').replaceAll('—', ', ').replaceAll('·', ', ');
  t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length > 3900 ? t.substring(0, 3900) : t;
}

class TtsSpeaker implements Speaker {
  FlutterTts? _tts;
  String? _speaking;
  Completer<void>? _done;
  final Map<String, bool> _avail = {};

  @override
  String? get speaking => _speaking;

  Future<FlutterTts> _engine() async {
    final t = _tts ??= FlutterTts();
    await t.awaitSpeakCompletion(true);
    t.setCompletionHandler(_finish);
    t.setCancelHandler(_finish);
    t.setErrorHandler((_) => _finish());
    return t;
  }

  void _finish() {
    _speaking = null;
    if (_done != null && !_done!.isCompleted) _done!.complete();
  }

  @override
  Future<SpeakResult> speak(String text, String lang) async {
    Speaker.onSpeak?.call();
    try {
      final t = await _engine();
      await stop();
      final loc = _locale(lang);
      final ok = _avail[loc] ??= (await t.isLanguageAvailable(loc)) == true;
      if (!ok) return SpeakResult.noVoice;
      await t.setLanguage(loc);
      await t.setSpeechRate(.45);
      _speaking = text;
      _done = Completer<void>();
      final r = await t.speak(speakable(text));
      if (r != 1) {
        _finish();
        return SpeakResult.failed;
      }
      await _done!.future.timeout(const Duration(minutes: 2), onTimeout: () {});
      return SpeakResult.ok;
    } catch (_) {
      _finish();
      return SpeakResult.failed;
    }
  }

  @override
  Future<void> stop() async {
    // सिर्फ़ उसी बोल को ख़त्म मानें जो रोकते समय चल रहा था — बीच में कोई नया बोल शुरू हो गया हो तो उसे न काटें
    final d = _done;
    try {
      await _tts?.stop();
    } catch (_) {}
    if (identical(_done, d)) {
      _finish();
    } else if (d != null && !d.isCompleted) {
      d.complete();
    }
  }
}

/// v0.3.4 (निदेशक): स्क्रीन बदलते ही आवाज़ बंद। नई पूरी स्क्रीन (PageRoute) खुलने पर, और किसी भी स्क्रीन/शीट/पॉपअप
/// के बंद होने पर [Speaker.instance] रुकता है। शीट/पॉपअप खुलने पर नहीं — वहाँ का अपना 🔊 पिछला बोल ख़ुद रोकता है।
class SpeechStopObserver extends NavigatorObserver {
  void _hush() => unawaited(Speaker.instance.stop());
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute && previousRoute != null) _hush();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _hush();
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _hush();
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => _hush();
}

/// टेस्ट के लिए: बोले गए पाठ याद रखता है
class FakeSpeaker implements Speaker {
  FakeSpeaker({this.result = SpeakResult.ok});
  SpeakResult result;
  final List<(String, String)> said = [];
  int stops = 0;
  String? _speaking;
  @override
  String? get speaking => _speaking;
  @override
  Future<SpeakResult> speak(String text, String lang) async {
    Speaker.onSpeak?.call();
    said.add((text, lang));
    return result;
  }

  @override
  Future<void> stop() async {
    stops++;
    _speaking = null;
  }
}
