// ALFA Study Bot 🤖 (खंड SB_studybot_slot): चैट — पैकेज assets/study_bot/site (v5, 25 दिसं 2026)।
// v5 (निदेशक, 25 दिसं: "English चुनी तो सब English; विषय/टॉपिक बदलने के बटन; पहले पूछो क्या चाहिए"):
//  • बॉट अब ऐप की अपनी जाँची हुई द्विभाषी सामग्री (assets/content/<परीक्षा>/…json.gz) से चलता है: लोकल सर्वर का
//    `__content/<परीक्षा>/<पथ>.json` → वही .json.gz असेट, `Content-Encoding: gzip` के साथ (फ़ोन पर खोलना WebView का काम)।
//  • ऐप की भाषा, परीक्षा और प्रो-ताला `window.OPREP` से पैकेज तक (studyBotConfigJs, हर लोड पर ताज़ा)।
//  • पैकेज → ऐप: {t:'open', k:'notes'|'pro', exam, topic} = उसी टॉपिक के नोट्स ऐप के पन्ने में (page() का ताला-द्वार वही) / प्रो-पन्ना।
// खोल (shell) के बाकी नियम Flutter की ओर से (माइंड मैप / AI पाठ जैसा):
//  • पैकेज Web Worker (`new Worker('engine.js')`) और worker के अंदर `fetch('data/*.json')` से ~16 MB बैंक लेता है। file:// पर दोनों
//    विफल (headless Chromium में परखा: file:// → "बैंक नहीं खुल पाया", http → "बैंक तैयार ✓")। इसलिए ऐप का अपना छोटा लोकल
//    सर्वर (dart:io, केवल 127.0.0.1, हर बार नया गुप्त token-पथ, केवल GET/HEAD, केवल इसी फ़ोल्डर की असेट-फ़ाइलें) — फ़ोन पर इंटरनेट
//    नहीं चाहिए। पोर्ट तय (kStudyBotPort) ताकि origin न बदले और पैकेज का localStorage (प्रोफ़ाइल, अंक, बुकमार्क, फ़ाइलें) बचा रहे;
//    पोर्ट घिरा हो तो कोई भी ख़ाली पोर्ट (उस बार पुराना localStorage नहीं दिखेगा)। Android: res/xml/network_security_config.xml
//    में केवल 127.0.0.1/localhost के लिए cleartext।
//  • WebView में केवल इसी सर्वर का token-पथ; बाहरी लिंक url_launcher से (Android.openUrl शिम या नेविगेशन-रोक)
//  • back: शिम का window.alfaBack — शीट खुली हो तो बंद, फिर रिकॉर्ड-पैनल, फिर सहेजी चैट का replay; वरना स्क्रीन बंद
//  • textZoom 100, पन्ने का pinch-ज़ूम बंद, overscroll नहीं; पैकेज केवल गहरे रंग का (कोई setBars नहीं) → पट्टियाँ स्थिर गहरी
//  • फ़ॉन्ट: पैकेज Google Fonts से Mukta माँगता है (ऑफ़लाइन में नहीं मिलेगा) → शिम ऐप के अपने Mukta (assets/fonts) से @font-face जोड़ता है
//  • सवाल-जवाब पूरी तरह ऑफ़लाइन बैंक से (engine.js); कोई AI/रिले/गिनती नहीं, कोई प्रो/मुफ़्त ताला नहीं (SPEC में नहीं)
//  • खंड SB2_voice: 🎙 बोलकर पूछना = पैकेज का window.OPrepSTT पुल → फ़ोन की अपनी बोली-पहचान (core/stt.dart, मुफ़्त);
//    "▶ सुनिए" = window.speechSynthesis का नक़ली → फ़ोन TTS (Speaker, पुरुष hi आवाज़)। दोनों पैकेज के app.js के चलने से
//    पहले चाहिए (initVoice/परिचय-बबल तभी देखते हैं), इसलिए लोकल सर्वर index.html परोसते समय <head> में शिम जोड़ता है
//    (डिस्क/असेट की फ़ाइल अपरिवर्तित)। माइक न चले (अनुमति नहीं/सेवा नहीं) तो OPrepSTT हटता है → पैकेज माइक छिपाता है,
//    टाइपिंग कभी नहीं रुकती। FLAG_SECURE (core/secure_screen.dart): इस पन्ने पर स्क्रीनशॉट/रिकॉर्ड बंद, छोड़ते ही हटे।
import 'package:oprep_style/plain.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data' show ByteData;

import 'package:flutter/services.dart' show SystemUiOverlayStyle, rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart' show AndroidWebViewController;

import '../content/models.dart' show Topic;
import '../core/app_state.dart' show allExams;
import '../core/plain_web.dart' show kPlainWebBot;
import '../core/premium.dart' show kFreeTopicsPerSubject;
import '../core/recorder.dart' show RecordingController;
import '../core/secure_screen.dart';
import '../core/stt.dart';
import '../core/tts.dart';
import '../widgets/common.dart';
import '../widgets/premium_gate.dart' show ProAccess, ensurePremium;
import 'arcade.dart' show pauseGameMusicIfPlaying, resumeGameMusic;
import '../widgets/gfx/game.dart' show G, SlantBorder, StripGo;
import '../widgets/player/page_title.dart';
import 'ai_lesson_light.dart' show plainWebJs;
import 'notes.dart' show NotesScreen;

/// असेट-फ़ोल्डर (pubspec: assets/study_bot/site/, data/) — अंतिम पैकेज आने पर केवल यही फ़ोल्डर बदलता है
const kStudyBotRoot = 'assets/study_bot/site/';
const kStudyBotAsset = '${kStudyBotRoot}index.html';

/// ऐप की सामग्री (परीक्षा-पैक): सर्वर-पथ `__content/<परीक्षा>/<पथ>.json` → असेट `assets/content/<परीक्षा>/<पथ>.json.gz`
const kStudyBotContentRoot = 'assets/content/';
const kStudyBotContentPath = '__content';

/// लोकल सर्वर का तय पोर्ट (origin स्थिर = पैकेज का localStorage बचा रहे)
const kStudyBotPort = 47391;

/// JS → Flutter चैनल
const kStudyBotChannel = 'OPrepStudyBot';

/// पैकेज का पृष्ठ-रंग (index.html --ink)
const kStudyBotBg = Duo(0xFF0B0E14, 0xFFF3ECDA, 0xFFF3F6FA);

/// ऐप के Mukta (pubspec fonts: में घोषित → bundle में इन्हीं key से) — शिम इन्हें `__oprep/fonts/` पथ से देता है
const kStudyBotFonts = {
  'Mukta-Regular.ttf': 'assets/fonts/Mukta-Regular.ttf',
  'Mukta-SemiBold.ttf': 'assets/fonts/Mukta-SemiBold.ttf',
  'Mukta-ExtraBold.ttf': 'assets/fonts/Mukta-ExtraBold.ttf',
};

const _kMime = {
  'html': 'text/html; charset=utf-8',
  'js': 'text/javascript; charset=utf-8',
  'json': 'application/json; charset=utf-8',
  'css': 'text/css; charset=utf-8',
  'svg': 'image/svg+xml',
  'png': 'image/png',
  'webp': 'image/webp',
  'jpg': 'image/jpeg',
  'mp3': 'audio/mpeg',
  'ttf': 'font/ttf',
  'woff2': 'font/woff2',
  'txt': 'text/plain; charset=utf-8',
};

@visibleForTesting
String studyBotUrl({required int port, required String token}) => 'http://127.0.0.1:$port/$token/index.html';

/// सर्वर-पथ → (असेट-key, MIME)। केवल `/<token>/…` के भीतर, बिना `..`/छिपी फ़ाइल/ख़ाली खंड; अनजान प्रकार = null (404)
@visibleForTesting
({String asset, String mime})? studyBotResolve(String path, String token) {
  final Uri u;
  try {
    u = Uri.parse(path);
  } catch (_) {
    return null;
  }
  if (u.hasScheme || u.hasAuthority) return null;
  final seg = u.pathSegments.toList();
  if (seg.isEmpty || seg.first != token) return null;
  final rest = seg.sublist(1);
  if (rest.isEmpty || (rest.length == 1 && rest.first.isEmpty)) return (asset: kStudyBotAsset, mime: _kMime['html']!);
  for (final s in rest) {
    if (s.isEmpty || s.startsWith('.') || s.contains('\\') || s.contains('\u0000')) return null;
  }
  final name = rest.last;
  final dot = name.lastIndexOf('.');
  final mime = dot > 0 ? _kMime[name.substring(dot + 1).toLowerCase()] : null;
  if (mime == null) return null;
  if (rest.length == 3 && rest[0] == '__oprep' && rest[1] == 'fonts') {
    final f = kStudyBotFonts[name];
    return f == null ? null : (asset: f, mime: mime);
  }
  if (rest.first == '__oprep') return null;
  if (rest.first == kStudyBotContentPath) {
    // केवल <परीक्षा>/…​.json, सादे नाम (a-z, 0-9, _ -); असेट gzip में है
    if (rest.length < 3 || !name.endsWith('.json')) return null;
    final ok = RegExp(r'^[a-z0-9][a-z0-9_\-]*(\.json)?$');
    for (final x in rest.sublist(1)) {
      if (!ok.hasMatch(x)) return null;
    }
    if (rest.sublist(1, rest.length - 1).any((x) => x.endsWith('.json'))) return null;
    return (asset: '$kStudyBotContentRoot${rest.sublist(1).join('/')}.gz', mime: mime);
  }
  return (asset: '$kStudyBotRoot${rest.join('/')}', mime: mime);
}

/// ऐप का लोकल सर्वर (केवल 127.0.0.1)। स्क्रीन खुलने पर acquire, बंद होने पर release; आख़िरी release पर सर्वर बंद।
class StudyBotServer {
  StudyBotServer._();
  static final instance = StudyBotServer._();

  HttpServer? _s;
  Future<HttpServer>? _starting;
  String _token = '';
  int _refs = 0;

  /// परीक्षण के लिए असेट-स्रोत बदला जा सकता है (डिफ़ॉल्ट rootBundle)
  @visibleForTesting
  Future<ByteData> Function(String key) load = rootBundle.load;

  /// index.html के `<head>` में सबसे पहले चलने वाला शिम (स्क्रीन देती है; null = जस का तस)
  String Function()? headScript;

  bool get running => _s != null;
  int? get port => _s?.port;

  static String _newToken() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  /// सर्वर चालू करो (या चालू वाला लो) → पैकेज का URL
  Future<Uri> acquire() async {
    _refs++;
    final s = _s ?? await (_starting ??= _start());
    return Uri.parse(studyBotUrl(port: s.port, token: _token));
  }

  Future<HttpServer> _start() async {
    HttpServer s;
    try {
      s = await HttpServer.bind(InternetAddress.loopbackIPv4, kStudyBotPort);
    } on SocketException {
      s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    }
    _token = _newToken();
    s.listen(_handle, onError: (_) {});
    _s = s;
    _starting = null;
    return s;
  }

  Future<void> release() async {
    if (_refs > 0) _refs--;
    if (_refs > 0) return;
    final s = _s ?? await _starting;
    _s = null;
    _starting = null;
    _token = '';
    await s?.close(force: true);
  }

  /// मौजूदा token के भीतर का URL? (WebView-नेविगेशन जाँच)
  bool owns(String url) {
    final s = _s;
    return s != null && studyBotUrlIsLocal(url, port: s.port, token: _token);
  }

  Future<void> _handle(HttpRequest q) async {
    final res = q.response;
    try {
      res.headers.set('X-Content-Type-Options', 'nosniff');
      res.headers.set('Cache-Control', 'no-cache');
      if (q.method != 'GET' && q.method != 'HEAD') {
        res.statusCode = HttpStatus.methodNotAllowed;
        return;
      }
      final r = _token.isEmpty ? null : studyBotResolve(q.uri.path, _token);
      ByteData? data;
      if (r != null) {
        try {
          data = await load(r.asset);
        } catch (_) {}
      }
      if (r == null || data == null) {
        res.statusCode = HttpStatus.notFound;
        return;
      }
      var bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      final head = headScript;
      if (head != null && r.asset == kStudyBotAsset) {
        bytes = utf8.encode(studyBotInjectHead(utf8.decode(bytes, allowMalformed: true), head()));
      }
      res.headers.set(HttpHeaders.contentTypeHeader, r.mime);
      // परीक्षा-पैक की फ़ाइलें असेट में gzip हैं: जस की तस भेजो, खोलना WebView का काम
      if (r.asset.startsWith(kStudyBotContentRoot) && r.asset.endsWith('.gz')) res.headers.set(HttpHeaders.contentEncodingHeader, 'gzip');
      res.contentLength = bytes.length;
      if (q.method == 'GET') res.add(bytes);
    } catch (_) {
      try {
        res.statusCode = HttpStatus.internalServerError;
      } catch (_) {}
    } finally {
      try {
        await res.close();
      } catch (_) {}
    }
  }
}

/// WebView के अंदर खुल सकता है? केवल इस सर्वर का अपना token-पथ (और about:blank)
@visibleForTesting
bool studyBotUrlIsLocal(String url, {required int port, required String token}) {
  if (url == 'about:blank') return true;
  final u = Uri.tryParse(url);
  if (u == null || u.scheme != 'http' || u.host != '127.0.0.1' || u.port != port || token.isEmpty) return false;
  final seg = u.normalizePath().pathSegments;
  return seg.length >= 2 && seg.first == token && !seg.contains('..') && !seg.contains('__oprep');
}

/// बाहरी ऐप में खोलने लायक URL? (माइंड मैप वाला नियम: http/https/WhatsApp/Telegram/फ़ोन/मेल; फ़ोन का अपना localhost नहीं)
@visibleForTesting
bool studyBotUrlIsExternal(String url) {
  final u = Uri.tryParse(url);
  if (u == null) return false;
  final sc = u.scheme.toLowerCase();
  if (!const {'http', 'https', 'whatsapp', 'tg', 'tel', 'mailto'}.contains(sc)) return false;
  if (sc.startsWith('http')) {
    final h = u.host.toLowerCase();
    if (h.isEmpty || h == 'localhost' || h == '127.0.0.1' || h == '[::1]' || h == '::1' || h == '0.0.0.0') return false;
  }
  return true;
}

/// window.alfaBack() का नतीजा (bool या "true") → पैकेज ने अंदर पीछे लिया?
@visibleForTesting
bool studyBotBackHandled(Object? r) => r == true || r?.toString().trim().toLowerCase() == 'true';

/// JS संदेश: {"t":"url","u":"…"}; ग़लत = null
@visibleForTesting
String? parseStudyBotUrlMessage(String raw) {
  try {
    final m = jsonDecode(raw);
    if (m is Map && m['t'] == 'url' && m['u'] is String) return m['u'] as String;
  } catch (_) {}
  return null;
}

/// index.html के `<head>` के ठीक बाद inline `<script>` (app.js से पहले चले); `<head>` न मिले तो सबसे आगे
@visibleForTesting
String studyBotInjectHead(String html, String js) {
  final tag = '<script>${js.replaceAll('</', '<\\/')}</script>';
  final m = RegExp(r'<head(\s[^>]*)?>', caseSensitive: false).firstMatch(html);
  if (m == null) return '$tag$html';
  return html.replaceRange(m.end, m.end, tag);
}

/// JS → Flutter संदेश (बोलना/सुनना/लिंक)। t: url | stt_start | stt_stop | say | hush
typedef StudyBotMsg = ({String t, int id, String text, String lang});

@visibleForTesting
StudyBotMsg? parseStudyBotMessage(String raw) {
  try {
    final m = jsonDecode(raw);
    if (m is! Map || m['t'] is! String) return null;
    final t = m['t'] as String;
    if (!const {'url', 'stt_start', 'stt_stop', 'say', 'hush'}.contains(t)) return null;
    final id = m['id'] is num ? (m['id'] as num).toInt() : 0;
    final text = '${m['u'] ?? m['text'] ?? ''}';
    final lang = '${m['lang'] ?? 'hi-IN'}';
    if (t == 'url' && m['u'] is! String) return null;
    if ((t == 'stt_start' || t == 'stt_stop' || t == 'say') && id <= 0) return null;
    return (t: t, id: id, text: text, lang: lang);
  } catch (_) {}
  return null;
}

/// पैकेज → ऐप: {t:'open', k:'notes'|'pro', exam, topic}। ग़लत/अनजान = null
typedef StudyBotOpen = ({String k, String exam, String topic});

@visibleForTesting
StudyBotOpen? parseStudyBotOpen(String raw) {
  try {
    final m = jsonDecode(raw);
    if (m is! Map || m['t'] != 'open') return null;
    final k = m['k'];
    if (k != 'notes' && k != 'pro') return null;
    final exam = '${m['exam'] ?? ''}', topic = '${m['topic'] ?? ''}';
    final id = RegExp(r'^[a-z0-9][a-z0-9_\-]{0,63}$');
    if (!allExams.contains(exam)) return null;
    if (topic.isNotEmpty && !id.hasMatch(topic)) return null;
    if (k == 'notes' && topic.isEmpty) return null;
    return (k: k as String, exam: exam, topic: topic);
  } catch (_) {}
  return null;
}

/// ऐप की भाषा, परीक्षा और प्रो-ताला पैकेज तक: `window.OPREP` (app.js / guide.js से पहले, `<head>` में)।
/// [pro] true = कोई ताला नहीं (Play build, ताले बंद, या प्रो ख़रीदा); false = हर विषय के पहले [free] टॉपिक के बाद 🔒
@visibleForTesting
String studyBotConfigJs({required String lang, required String exam, required bool pro, int free = kFreeTopicsPerSubject, List<String> exams = allExams}) {
  final cfg = {
    'v': 1,
    'lang': lang == 'en' ? 'en' : 'hi',
    'exam': allExams.contains(exam) ? exam : allExams.first,
    'pro': pro,
    'free': free,
    'exams': exams,
    'content': '$kStudyBotContentPath/',
  };
  return 'window.OPREP = ${jsonEncode(cfg)};\n';
}

/// गुरुजी के लिए Study Bot का सार: शिम localStorage से केवल संख्याएँ भेजता है
/// ({t:'sb_state', n:{streak, today, wrong, bookmarks, queue, chat, files}}) — चैट का पाठ कभी नहीं।
@visibleForTesting
Map<String, int>? parseStudyBotState(String raw) {
  try {
    final m = jsonDecode(raw);
    if (m is! Map || m['t'] != 'sb_state' || m['n'] is! Map) return null;
    const allowed = {'streak', 'today', 'wrong', 'bookmarks', 'queue', 'chat', 'files'};
    final out = <String, int>{};
    (m['n'] as Map).forEach((k, v) {
      if (allowed.contains(k) && v is num && v.isFinite) out['$k'] = v.toInt().clamp(0, 1000000);
    });
    return out.isEmpty ? null : out;
  } catch (_) {}
  return null;
}

/// "hi-IN"/"en-US" → Speaker की भाषा ('hi'/'en')
@visibleForTesting
String studyBotSpeakLang(String lang) => lang.toLowerCase().startsWith('en') ? 'en' : 'hi';

/// बोली-पहचान की भाषा: पैकेज 'hi-IN' भेजता है; कुछ और/ख़ाली = hi-IN
@visibleForTesting
String studyBotSttLocale(String lang) {
  final l = lang.trim().replaceAll('_', '-');
  return RegExp(r'^[a-zA-Z]{2,3}(-[a-zA-Z]{2})?$').hasMatch(l) ? l : 'hi-IN';
}

/// गड़बड़ी → छात्र को दिखने वाला संदेश (string key); null = चुप (जैसे छात्र ने ख़ुद रोका)
@visibleForTesting
String? studyBotSttMessageKey(String code) => switch (code) {
      'denied' => 'sb_mic_denied',
      'unavailable' => 'sb_mic_none',
      'lang' => 'sb_mic_lang',
      'network' => 'sb_mic_net',
      'nomatch' => 'sb_mic_nomatch',
      'rec' => 'sb_mic_rec',
      'busy' || 'error' => 'sb_mic_err',
      _ => null,
    };

/// आवाज़ का शिम — index.html के `<head>` में (app.js से पहले)। [stt] false = OPrepSTT नहीं → पैकेज माइक छिपाता है।
/// WebView की अपनी (webkit)SpeechRecognition फ़ोन पर नहीं चलती — उसे हमेशा हटाते हैं ताकि टूटा माइक न दिखे।
@visibleForTesting
String studyBotVoiceShimJs({required bool stt}) => """
(function(){
  if (window.__oprepVoice) return; window.__oprepVoice = 1;
  var post = function(o){ try { $kStudyBotChannel.postMessage(JSON.stringify(o)); } catch (e) {} };
  var kill = function(n){ try { delete window[n]; } catch (e) {} try { Object.defineProperty(window, n, {value: undefined, configurable: true, writable: true}); } catch (e) {} };
  kill('SpeechRecognition'); kill('webkitSpeechRecognition');
  // --- 🎙 window.OPrepSTT → Flutter (callbacks यहीं; नतीजे window.__oprepSttEvt से लौटते हैं)
  var cur = null, sn = 0;
  var off = function(){ kill('OPrepSTT'); var m = document.getElementById('mic'); if (m) m.style.display = 'none'; };
  if (${stt ? 'true' : 'false'}) window.OPrepSTT = {
    start: function(o){ o = o || {}; if (cur) post({t:'stt_stop', id:cur.id}); var id = ++sn; cur = {id:id, o:o}; post({t:'stt_start', id:id, lang:String(o.lang || 'hi-IN')}); },
    stop: function(){ if (cur) post({t:'stt_stop', id:cur.id}); }
  };
  window.__oprepSttEvt = function(id, k, t){
    if (!cur || cur.id !== id) return; var o = cur.o;
    try {
      if (k === 'partial') { if (o.onPartial) o.onPartial(String(t == null ? '' : t)); }
      else if (k === 'final') { if (o.onFinal) o.onFinal(String(t == null ? '' : t)); }
      else if (k === 'error') { if (o.onError) o.onError(String(t)); if (t === 'denied' || t === 'unavailable') { cur = null; off(); if (o.onEnd) o.onEnd(); } }
      else if (k === 'end') { cur = null; if (o.onEnd) o.onEnd(); }
    } catch (e) {}
  };
  window.__oprepSttOff = off;
  // --- ▶ सुनिए: speechSynthesis → फ़ोन TTS (Flutter Speaker, पुरुष आवाज़; pitch/गति फ़ोन की)
  var said = {}, un = 0;
  function Utt(text){ this.text = String(text == null ? '' : text); this.lang = 'hi-IN'; this.voice = null; this.rate = 1; this.pitch = 1; this.volume = 1; this.onstart = null; this.onend = null; this.onerror = null; }
  var VOICES = [{lang:'hi-IN', name:'ALFA (फ़ोन की आवाज़)', voiceURI:'oprep-hi-m', localService:true, 'default':true},
                {lang:'en-IN', name:'ALFA English (phone voice)', voiceURI:'oprep-en-m', localService:true, 'default':false}];
  var busy = function(){ for (var k in said) return true; return false; };
  var synth = {speaking:false, pending:false, paused:false, onvoiceschanged:null,
    getVoices: function(){ return VOICES.slice(); },
    speak: function(u){ if (!u) return; var id = ++un; said[id] = u; synth.speaking = true;
      post({t:'say', id:id, text:String(u.text || ''), lang:String(u.lang || (u.voice && u.voice.lang) || 'hi-IN')});
      setTimeout(function(){ if (said[id] && u.onstart) try { u.onstart({}); } catch (e) {} }, 0); },
    cancel: function(){ var had = busy(); said = {}; synth.speaking = false; if (had) post({t:'hush'}); },
    pause: function(){}, resume: function(){}, addEventListener: function(){}, removeEventListener: function(){}};
  try { Object.defineProperty(window, 'speechSynthesis', {value: synth, configurable: true, writable: true}); } catch (e) { window.speechSynthesis = synth; }
  try { Object.defineProperty(window, 'SpeechSynthesisUtterance', {value: Utt, configurable: true, writable: true}); } catch (e) { window.SpeechSynthesisUtterance = Utt; }
  window.__oprepSaid = function(id, ok){
    var u = said[id]; if (!u) return; delete said[id]; synth.speaking = busy();
    try { if (!ok && u.onerror) u.onerror({error:'voice-unavailable'}); if (u.onend) u.onend({}); } catch (e) {}
  };
  window.__oprepHush = function(){ synth.cancel(); };
})();
""";

/// पेज लोड होने पर डाला जाने वाला शिम (पैकेज की फ़ाइलें अपरिवर्तित)
@visibleForTesting
String studyBotShimJs() => '''
(function(){
  if (window.__oprepStudyBot) return; window.__oprepStudyBot = 1;
  var post = function(o){ try { $kStudyBotChannel.postMessage(JSON.stringify(o)); } catch (e) {} };
  var \$ = function(id){ return document.getElementById(id); };
  window.Android = window.Android || {};
  window.Android.openUrl = function(u){ post({t:'url', u:String(u)}); };
  // back: पहले शीट (नाम/पक्का?), फिर ☰ रिकॉर्ड-पैनल, फिर सहेजी चैट का replay; कुछ खुला नहीं = false (स्क्रीन बंद)
  window.alfaBack = function(){
    var app = \$('app'), sh = \$('sheet');
    if (sh && sh.classList.contains('on')) { if (typeof closeSheet === 'function') closeSheet(); else sh.classList.remove('on'); return true; }
    if (app && app.classList.contains('dopen')) { if (typeof closeDrawer === 'function') closeDrawer(); else { var c = \$('drawerClose'); if (c) c.click(); } return true; }
    if (app && app.classList.contains('replay')) { if (typeof closeReplay === 'function') closeReplay(); else { var b = \$('replayBack'); if (b) b.click(); } return true; }
    return false;
  };
  // गुरुजी: प्रगति का सार (केवल संख्याएँ) ऐप को — शुरू में, हर saveState के 3 सेकंड बाद, और पन्ना छिपते समय
  var sumT = null;
  var sum = function(){
    try {
      var g = function(k, d){ try { var v = JSON.parse(localStorage.getItem(k)); return v == null ? d : v; } catch (e) { return d; } };
      var s = g('sb_state', {}), len = function(a){ return Array.isArray(a) ? a.length : 0; };
      post({t:'sb_state', n:{ streak: +s.streak || 0, today: +s.dayCount || 0, wrong: len(s.wrong),
        bookmarks: len(g('sb_bookmarks', [])), queue: len(g('sb_extra_queue', [])), chat: len(g('sb_chat', [])), files: len(g('sb_files', [])) }});
    } catch (e) {}
  };
  var again = function(){ clearTimeout(sumT); sumT = setTimeout(sum, 3000); };
  if (typeof window.saveState === 'function') {
    var _ss = window.saveState;
    window.saveState = function(){ var r = _ss.apply(this, arguments); again(); return r; };
  }
  document.addEventListener('visibilitychange', function(){ if (document.hidden) sum(); });
  setTimeout(sum, 1500);
  // Mukta ऐप से (Google Fonts ऑफ़लाइन में नहीं मिलता)
  if (!\$('oprepFonts')) {
    var st = document.createElement('style'); st.id = 'oprepFonts';
    var f = function(w, file){ return "@font-face{font-family:'Mukta';font-style:normal;font-weight:" + w + ";font-display:swap;src:url('__oprep/fonts/" + file + "') format('truetype')}"; };
    st.textContent = f('400 500', 'Mukta-Regular.ttf') + f('600 700', 'Mukta-SemiBold.ttf') + f('800 900', 'Mukta-ExtraBold.ttf');
    (document.head || document.documentElement).appendChild(st);
  }
})();
''';

class StudyBotScreen extends StatefulWidget {
  const StudyBotScreen({super.key});

  /// टेस्ट में WebView (प्लेटफ़ॉर्म-view) और असली सर्वर की जगह यह
  @visibleForTesting
  static Widget Function(String url)? debugWebOverride;

  /// टेस्ट: WebView न हो तो runJavaScript के पाठ यहाँ
  @visibleForTesting
  static void Function(String js)? debugJs;

  /// इस ऐप-सत्र में फ़ोन में बोली-पहचान सेवा नहीं मिली → आगे के पन्नों में माइक शुरू से छिपा (टाइपिंग चलती रहे)
  static bool sttUnavailable = false;

  @override
  State<StudyBotScreen> createState() => StudyBotScreenState();
}

@visibleForTesting
class StudyBotScreenState extends State<StudyBotScreen> with WidgetsBindingObserver {
  WebViewController? _c;
  bool _loading = true;
  bool _failed = false;
  bool _held = false;

  /// अभी चल रहा सुनना (पैकेज का id); null = चुप
  int? _sttId;

  /// अनुमति नहीं मिली — इस पन्ने पर माइक नहीं (पन्ना दोबारा खोलने पर फिर पूछ सकते हैं)
  bool _sttDenied = false;
  bool _heldMusic = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // इस पन्ने पर स्क्रीनशॉट/स्क्रीन-रिकॉर्ड बंद (Android FLAG_SECURE), dispose पर हटे
    SecureScreen.acquire();
    if (StudyBotScreen.debugWebOverride == null) _open();
  }

  bool get _sttAllowed => !StudyBotScreen.sttUnavailable && !_sttDenied;

  /// ऐप की भाषा/परीक्षा/ताला (initState के बाद context से; टेस्ट में AppScope न हो तो ख़ाली)
  String _config() {
    try {
      final app = AppScope.read(context);
      return studyBotConfigJs(lang: app.lang, exam: app.exam, pro: ProAccess.unlocked);
    } catch (_) {
      return '';
    }
  }

  /// index.html के `<head>` में डाला जाने वाला शिम: ऐप की सेटिंग (window.OPREP) + आवाज़ (सर्वर हर लोड पर पूछता है)
  @visibleForTesting
  String headScript() => '${_config()}${studyBotVoiceShimJs(stt: _sttAllowed)}'
      '${Plain.on ? "document.addEventListener('DOMContentLoaded',function(){${plainWebJs(kPlainWebBot, true)}});" : ''}';

  Future<void> _open() async {
    Uri url;
    try {
      _held = true;
      StudyBotServer.instance.headScript = headScript;
      url = await StudyBotServer.instance.acquire();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (!mounted) return;
    final c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(kStudyBotBg)
      ..enableZoom(false)
      ..setOverScrollMode(WebViewOverScrollMode.never)
      ..addJavaScriptChannel(kStudyBotChannel, onMessageReceived: (m) => handleMessage(m.message))
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (r) {
          if (StudyBotServer.instance.owns(r.url)) return NavigationDecision.navigate;
          if (studyBotUrlIsExternal(r.url)) _openOutside(r.url);
          return NavigationDecision.prevent;
        },
        onPageStarted: (_) => _sttCancel(notify: false),
        onPageFinished: (_) async {
          try {
            await _c?.runJavaScript(studyBotShimJs());
          } catch (_) {}
          if (mounted) setState(() => _loading = false);
        },
      ));
    final p = c.platform;
    if (p is AndroidWebViewController) p.setTextZoom(100);
    c.loadRequest(url);
    setState(() => _c = c);
  }

  Future<void> _js(String code) async {
    final c = _c;
    if (c == null) {
      StudyBotScreen.debugJs?.call(code);
      return;
    }
    try {
      await c.runJavaScript(code);
    } catch (_) {}
  }

  /// नतीजा पैकेज के callback तक: window.__oprepSttEvt(id, 'partial'|'final'|'error'|'end', पाठ)
  Future<void> _evt(int id, String kind, [String? text]) =>
      _js('window.__oprepSttEvt && window.__oprepSttEvt($id, ${jsonEncode(kind)}, ${jsonEncode(text)})');

  void _say(String key) {
    if (mounted) toast(context, AppScope.of(context).s.t(key));
  }

  @visibleForTesting
  Future<void> handleMessage(String raw) async {
    final sb = parseStudyBotState(raw);
    if (sb != null) {
      if (mounted) AppScope.read(context).guru.setStudyBot(sb);
      return;
    }
    final o = parseStudyBotOpen(raw);
    if (o != null) {
      if (mounted) await _openInApp(o);
      return;
    }
    final m = parseStudyBotMessage(raw);
    if (m == null || !mounted) return;
    switch (m.t) {
      case 'url':
        _openOutside(m.text);
      case 'stt_start':
        await _sttStart(m.id, m.lang);
      case 'stt_stop':
        if (_sttId == m.id) await SpeechInput.instance.stop();
      case 'say':
        // बोलते समय माइक सुन रहा हो तो पहले वह रुके (अपनी ही आवाज़ न लिखे)
        await _sttCancel();
        final r = await Speaker.instance.speak(m.text, studyBotSpeakLang(m.lang), voice: 'm');
        if (!mounted) return;
        if (r == SpeakResult.noVoice) _say('sb_tts_none');
        await _js('window.__oprepSaid && window.__oprepSaid(${m.id}, ${r == SpeakResult.ok ? 'true' : 'false'})');
      case 'hush':
        await Speaker.instance.stop();
    }
  }

  Future<void> _sttStart(int id, String lang) async {
    // पिछला सुनना (अगर कोई) चुपचाप बंद
    if (_sttId != null) await _sttCancel();
    if (!_sttAllowed) {
      await _evt(id, 'error', StudyBotScreen.sttUnavailable ? 'unavailable' : 'denied');
      return;
    }
    // खेल-रिकॉर्डिंग (अपनी आवाज़ वाला माइक) चल रही हो तो टकराव नहीं — साफ़ संदेश, टाइपिंग चलती रहे
    if (RecordingController.instance.busy) {
      await _evt(id, 'error', 'rec');
      await _evt(id, 'end');
      _say('sb_mic_rec');
      return;
    }
    _sttId = id;
    // ऐप की अपनी आवाज़ें माइक में न जाएँ: फ़ोन-TTS रुके, खेल-संगीत (अगर बजता हो) थमे
    unawaited(Speaker.instance.stop());
    unawaited(_js('window.__oprepHush && window.__oprepHush()'));
    if (!_heldMusic) _heldMusic = pauseGameMusicIfPlaying();
    final r = await SpeechInput.instance.start(
      locale: studyBotSttLocale(lang),
      onResult: (t, fin) {
        if (mounted && _sttId == id) unawaited(_evt(id, fin ? 'final' : 'partial', t));
      },
      onDone: (err) {
        if (_sttId != id) return;
        _sttId = null;
        _releaseMusic();
        if (!mounted) return;
        if (err != null) {
          unawaited(_evt(id, 'error', err));
          final k = studyBotSttMessageKey(err);
          if (k != null) _say(k);
        }
        unawaited(_evt(id, 'end'));
      },
    );
    if (!mounted) {
      if (r == SttStart.ok) await SpeechInput.instance.cancel();
      return;
    }
    if (_sttId != id) {
      // अनुमति-खिड़की के बीच छात्र ने रोका / पन्ना पीछे गया
      if (r == SttStart.ok) await SpeechInput.instance.cancel();
      return;
    }
    if (r == SttStart.ok) return;
    _sttId = null;
    _releaseMusic();
    final code = switch (r) {
      SttStart.denied => 'denied',
      SttStart.unavailable => 'unavailable',
      _ => 'error',
    };
    if (r == SttStart.denied) _sttDenied = true;
    if (r == SttStart.unavailable) StudyBotScreen.sttUnavailable = true;
    await _evt(id, 'error', code);
    await _evt(id, 'end');
    final k = studyBotSttMessageKey(code);
    if (k != null) _say(k);
  }

  /// सुनना तुरंत बंद (स्क्रीन बंद/back/ऐप पीछे): पैकेज को 'end' ताकि माइक-बटन सामान्य हो
  Future<void> _sttCancel({bool notify = true}) async {
    final id = _sttId;
    if (id == null) return;
    _sttId = null;
    _releaseMusic();
    await SpeechInput.instance.cancel();
    if (notify && mounted) await _evt(id, 'end');
  }

  void _releaseMusic() {
    if (_heldMusic) {
      _heldMusic = false;
      resumeGameMusic();
    }
  }

  /// टेस्ट: अभी सुन रहा है?
  @visibleForTesting
  bool get sttActive => _sttId != null;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // inactive नहीं (अनुमति-खिड़की पर भी inactive होता है) — केवल सच में पीछे जाने पर
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden || state == AppLifecycleState.detached) {
      unawaited(_sttCancel());
      unawaited(Speaker.instance.stop());
      unawaited(_js('window.__oprepHush && window.__oprepHush()'));
    }
  }

  /// पैकेज ने कहा: इस टॉपिक के नोट्स ऐप में खोलो / प्रो-पन्ना दिखाओ। बोलना-सुनना पहले रुके।
  Future<void> _openInApp(StudyBotOpen o) async {
    await _sttCancel();
    unawaited(Speaker.instance.stop());
    if (!mounted) return;
    final app = AppScope.read(context);
    if (o.k == 'pro') {
      Topic? t;
      try {
        t = o.topic.isEmpty ? null : (await app.repo.manifest(o.exam)).topicById[o.topic];
      } catch (_) {}
      if (!mounted) return;
      final ok = await ensurePremium(context, what: t?.name);
      // प्रो खुला → पैकेज के ताले तुरंत हटें (पन्ना दोबारा लोड किए बिना)
      if (ok && mounted) await _js('window.__oprepPro && window.__oprepPro(true)');
      return;
    }
    try {
      final t = (await app.repo.manifest(o.exam)).topicById[o.topic];
      if (t == null || !mounted) return;
      // page() का ताला-द्वार (proPageGuard) यहाँ भी वही: बंद टॉपिक पर नोट्स की जगह ताले-पन्ना
      await Navigator.of(context).push(page(NotesScreen(exam: o.exam, topic: t)));
      if (mounted) await _js('window.__oprepPro && window.__oprepPro(${ProAccess.unlocked ? 'true' : 'false'})');
    } catch (_) {}
  }

  void _openOutside(String url) {
    if (!mounted || !studyBotUrlIsExternal(url)) return;
    openLink(context, url);
  }

  Future<void> _back() async {
    var handled = false;
    try {
      handled = studyBotBackHandled(await _c?.runJavaScriptReturningResult('window.alfaBack ? window.alfaBack() : false'));
    } catch (_) {}
    if (!handled && mounted) {
      await _sttCancel();
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_sttId != null) {
      _sttId = null;
      unawaited(SpeechInput.instance.cancel());
    }
    _releaseMusic();
    unawaited(Speaker.instance.stop());
    SecureScreen.release();
    if (_held) {
      if (StudyBotServer.instance.headScript == headScript) StudyBotServer.instance.headScript = null;
      StudyBotServer.instance.release();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final over = StudyBotScreen.debugWebOverride;
    final Widget web;
    if (over != null) {
      web = over(studyBotUrl(port: kStudyBotPort, token: 'debug'));
    } else if (_failed) {
      web = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(s.t('sb_fail'), key: const ValueKey('sb_fail'), textAlign: TextAlign.center, style: ts(14.5, w: FontWeight.w700, c: G.muted)),
        ),
      );
    } else {
      web = _c == null ? const SizedBox.expand() : WebViewWidget(controller: _c!);
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: (Duo.light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light).copyWith(statusBarColor: const Color(0x00000000), systemNavigationBarColor: kStudyBotBg),
        child: Scaffold(
          backgroundColor: kStudyBotBg,
          body: SafeArea(
            child: Column(children: [
              // माइंड मैप जैसा: ऊपर PageTitle (Flutter की ओर से, पैकेज अपरिवर्तित)
              Padding(padding: const EdgeInsets.only(top: 6, bottom: 6), child: PageTitle(s.t('sb_title'), key: const ValueKey('sb_title'))),
              Expanded(
                child: Stack(children: [
                  Positioned.fill(child: web),
                  if (_loading && over == null && !_failed)
                    const Positioned(left: 0, right: 0, top: 0, child: LinearProgressIndicator(minHeight: 3, color: G.gold2, backgroundColor: Colors.transparent)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// पढ़ाई टैब का कार्ड: "ALFA Study Bot 🤖" — तिरछी पट्टी (40–44dp), नीला-बैंगनी (विशेष) रंग
class StudyBotStrip extends StatelessWidget {
  const StudyBotStrip({super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    const shape = SlantBorder(slant: 8, both: false, side: BorderSide(color: G.cyan, width: 1.2));
    return Semantics(
      button: true,
      label: s.t('sb_title'),
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const ValueKey('study_bot_strip'),
          customBorder: shape,
          onTap: () => Navigator.of(context).push(page(const StudyBotScreen())),
          child: Container(
            constraints: BoxConstraints(minHeight: Plain.h(42), maxHeight: 44),
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 2),
            decoration: ShapeDecoration(
              shape: shape,
              gradient: OpLinear(colors: [G.deep(G.cyan, .45), G.deep(G.special1, .4), G.s1], stops: const [0, .55, 1]),
            ),
            child: Row(children: [
              const Icon(Icons.smart_toy_rounded, size: 22, color: G.cyan),
              const SizedBox(width: 8),
              // UI नियम: पट्टी पर केवल शीर्षक (विवरण अगले पन्ने पर)
              Expanded(
                child: Text(s.t('sb_title'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Mukta', fontWeight: FontWeight.w800, fontSize: 15, color: G.text, height: 1.15)),
              ),
              const SizedBox(width: 6),
              StripGo(color: G.cyan, label: s.t('sb_go')),
            ]),
          ),
        ),
      ),
    );
  }
}
