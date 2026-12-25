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

  /// स्क्रीन/शीट/पॉपअप बदलने से आवाज़ कितनी बार रोकी गई ([SpeechStopObserver]) — लंबी सूची सुनाने वाला पन्ना इससे
  /// जानता है कि पंक्ति पूरी हुई या बीच में कटी
  static int hushes = 0;

  /// [lang]: 'hi' या 'en'। पूरा बोलने के बाद Future पूरा होता है (या रुकने पर)।
  /// [voice]: AI टीचर — 'm' (सर) / 'f' (मैम): फ़ोन की उस लिंग वाली hi-IN आवाज़। न मिले तो डिफ़ॉल्ट आवाज़ **नहीं**
  /// (वह अक्सर दूसरे लिंग की होती है) — कुछ नहीं बोला जाता और [SpeakResult.noVoice] लौटता है (निदेशक का नियम)।
  /// तब गति फ़ोन की सामान्य (0.5) रहती है, pitch कभी नहीं छेड़ते।
  ///
  /// [speed]: छात्र की चुनी बोलने की गति (1 = सामान्य; केवल गति, pitch नहीं)।
  Future<SpeakResult> speak(String text, String lang, {String? voice, double speed = 1});
  Future<void> stop();

  /// AI टीचर: फ़ोन में [lang] की [gender] ('m'/'f') वाली आवाज़ है? (न हो तो टीचर की आवाज़ बंद रहती है)
  Future<bool> hasVoice(String lang, String gender);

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
  final Map<String, Map<String, String>?> _voices = {};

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
  Future<SpeakResult> speak(String text, String lang, {String? voice, double speed = 1}) async {
    Speaker.onSpeak?.call();
    try {
      final t = await _engine();
      await stop();
      final loc = _locale(lang);
      final ok = _avail[loc] ??= (await t.isLanguageAvailable(loc)) == true;
      if (!ok) return SpeakResult.noVoice;
      await t.setLanguage(loc);
      if (voice == null) {
        await t.setSpeechRate(.45 * speed);
      } else {
        // AI टीचर: फ़ोन की सामान्य गति (flutter_tts में 0.5 = सामान्य), pitch नहीं छेड़ते
        await t.setSpeechRate((.5 * speed).clamp(.1, 1.0));
        final v = await _voiceFor(t, loc, voice);
        // उस लिंग की आवाज़ नहीं — डिफ़ॉल्ट (शायद दूसरे लिंग की) से नहीं बोलते
        if (v == null) return SpeakResult.noVoice;
        await t.setVoice(v);
      }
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

  /// मिली आवाज़ याद रहती है; न मिली तो हर बार फिर देखते हैं (छात्र बीच में आवाज़ डाउनलोड कर सकता है)
  Future<Map<String, String>?> _voiceFor(FlutterTts t, String loc, String gender) async {
    final key = '$loc|$gender';
    final known = _voices[key];
    if (known != null) return known;
    try {
      return _voices[key] = pickVoice(await t.getVoices, loc, gender);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> hasVoice(String lang, String gender) async {
    try {
      final t = await _engine();
      final loc = _locale(lang);
      final ok = _avail[loc] ??= (await t.isLanguageAvailable(loc)) == true;
      return ok && await _voiceFor(t, loc, gender) != null;
    } catch (_) {
      return false;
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

/// फ़ोन की आवाज़ों में से [locale] की [gender] ('m'/'f') वाली — नाम/लिंग के संकेत से; न मिले तो null (तब टीचर चुप)।
/// Google: hi-in-x-hia/hic = महिला, hid/hie = पुरुष; Samsung: SMTf / SMTm; iOS: Lekha (महिला)।
Map<String, String>? pickVoice(Object? voices, String locale, String gender) {
  if (voices is! List) return null;
  final lang = locale.toLowerCase().split(RegExp('[-_]')).first;
  String? g(Map v) {
    final gg = '${v['gender'] ?? ''}'.toLowerCase();
    if (gg.startsWith('f')) return 'f';
    if (gg.startsWith('m')) return 'm';
    final n = '${v['name'] ?? ''}'.toLowerCase();
    if (n.contains('female') || n.contains('woman')) return 'f';
    if (RegExp(r'(^|[^a-z])male').hasMatch(n)) return 'm';
    final gm = RegExp(r'x-hi([a-z])').firstMatch(n);
    if (gm != null) {
      final c = gm.group(1)!;
      if (c == 'a' || c == 'c') return 'f';
      if (c == 'd' || c == 'e') return 'm';
    }
    final sm = RegExp(r'smt([fm])').firstMatch(n);
    if (sm != null) return sm.group(1);
    if (RegExp('lekha|kiyara|swara|ananya|aditi|kajal|heera|kalpana').hasMatch(n)) return 'f';
    if (RegExp('rishi|madhur|hemant|prabhat|aarav|ravi').hasMatch(n)) return 'm';
    return null;
  }

  Map<String, String>? best;
  var bestScore = -1;
  for (final v in voices) {
    if (v is! Map) continue;
    final loc = '${v['locale'] ?? ''}'.toLowerCase();
    if (!loc.startsWith(lang)) continue;
    if (g(v) != gender) continue;
    final n = '${v['name'] ?? ''}'.toLowerCase();
    // फ़ोन में ही (बिना इंटरनेट) वाली आवाज़ पहले; फिर ठीक वही locale
    var score = 0;
    if ('${v['network_required'] ?? ''}' == '0' || n.contains('local')) score += 2;
    if (loc.replaceAll('_', '-') == locale.toLowerCase()) score += 1;
    if (score > bestScore) {
      bestScore = score;
      best = {'name': '${v['name']}', 'locale': '${v['locale']}'};
    }
  }
  return best;
}

/// v0.3.4 (निदेशक): स्क्रीन बदलते ही आवाज़ बंद। नई पूरी स्क्रीन (PageRoute) खुलने पर, और किसी भी स्क्रीन/शीट/पॉपअप
/// के बंद होने पर [Speaker.instance] रुकता है। शीट/पॉपअप खुलने पर नहीं — वहाँ का अपना 🔊 पिछला बोल ख़ुद रोकता है।
class SpeechStopObserver extends NavigatorObserver {
  void _hush() {
    Speaker.hushes++;
    unawaited(Speaker.instance.stop());
  }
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

  /// हर बोल की आवाज़ (null = सामान्य; AI टीचर में 'm'/'f')
  final List<String?> voices = [];

  /// हर बोल की गति
  final List<double> speeds = [];

  /// इन लिंगों ('m'/'f') की आवाज़ "फ़ोन में नहीं" — तब उस आवाज़ में बोल [SpeakResult.noVoice] लौटाता है, कुछ नहीं बोलता
  final Set<String> missing = {};
  int stops = 0;
  String? _speaking;
  @override
  String? get speaking => _speaking;
  @override
  Future<SpeakResult> speak(String text, String lang, {String? voice, double speed = 1}) async {
    if (voice != null && missing.contains(voice)) return SpeakResult.noVoice;
    Speaker.onSpeak?.call();
    said.add((text, lang));
    voices.add(voice);
    speeds.add(speed);
    return result;
  }

  @override
  Future<bool> hasVoice(String lang, String gender) async => !missing.contains(gender);

  @override
  Future<void> stop() async {
    stops++;
    _speaking = null;
  }
}
