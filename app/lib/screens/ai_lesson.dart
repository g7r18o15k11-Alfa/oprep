// AI टीचर पाठ v2.5 (खंड V25_ai_lesson): निदेशक-मंज़ूर "प्रतिशत" पाठ — ai_tutor/v2.6/site (= v2.5 + अभ्यास पर "स्किप करें"/"आप समझाइए") की हूबहू प्रति (assets/ai_lesson/site)।
// पैकेज की कोई फ़ाइल नहीं बदली; खोल (shell) के सारे नियम Flutter की ओर से (माइंड मैप/खंड I+M जैसा):
//  • WebView में केवल स्थानीय असेट; बाहरी लिंक url_launcher से (Android.openUrl शिम या नेविगेशन-रोक)
//  • back: पहले window.alfaBack() (पैकेज में नहीं है → शिम का छोटा alfaBack: सवाल-शीट खुली हो तो बंद, वरना स्क्रीन बंद)
//  • mp3 बिना हर बार छुए बजें: setMediaPlaybackRequiresUserGesture(false); textZoom 100; पन्ने का pinch-ज़ूम बंद
//  • स्क्रीन छोड़ने / ऐप पीछे जाने पर आवाज़ रुके (⏸ + about:blank); खेल-संगीत बज रहा हो तो थमे
// डाउट (पैकेज का openSheet → sample/tts, जो केवल claude.ai में चलते हैं) — शिम से, बिना पैकेज बदले:
//  • app.js का `window.__ask(q, r)` (उसका अपना जाँच-हुक) r को `await` करता है → r = thenable जो रिले (AitApi /ask) से जवाब लाता है
//  • "भेजें" (#send) का click शिम capture में लेकर वही करता है जो पैकेज का send() करता (गिनती घटाना, शीट बंद) + __ask
//  • आवाज़: window.speechSynthesis की जगह शिम → फ़ोन TTS (Speaker, सर = पुरुष hi-IN; pitch/गति नहीं छेड़ते)
//  • डाउट-बैटरी: `window.__S.qLeft` = रिले की असली गिनती (मुफ़्त + रिचार्ज)। QMAX (=35) app.js में block-const है, window से
//    नहीं बदलता → शिम बैटरी/शीट के अंक-पाठ ("N/35") को असली कुल से दोबारा लिखता है (MutationObserver)।
import 'package:oprep_style/plain.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform, visibleForTesting;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart' show AndroidWebViewController;

import 'ai_lesson_light.dart';
import '../core/ai_teacher_api.dart';
import '../core/flavor.dart';
import '../core/premium.dart';
import '../core/tts.dart';
import '../widgets/ai_report.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart' show G;
import 'ai_teacher_recharge.dart';
import 'arcade.dart' show pauseGameMusicIfPlaying, resumeGameMusic;

/// असेट-key (pubspec: assets/ai_lesson/site/, audio/, real/)
const kAiLessonAsset = 'assets/ai_lesson/site/index.html';
const _kAndroidBase = 'file:///android_asset/flutter_assets/assets/ai_lesson/site/';

/// JS → Flutter चैनल
const kAiLessonChannel = 'OPrepLesson';

/// पाठ का पृष्ठ-रंग (index.html body: #07090F के आसपास)
const kAiLessonBg = Duo(0xFF0A0D1C, 0xFFF3ECDA, 0xFFF3F6FA);

@visibleForTesting
String aiLessonUrl() => '${_kAndroidBase}index.html';

/// WebView के अंदर खुल सकता है? केवल पाठ का अपना फ़ोल्डर (और about:blank)
@visibleForTesting
bool aiLessonUrlIsLocal(String url) {
  if (url == 'about:blank') return true;
  final u = Uri.tryParse(url);
  if (u == null || u.scheme != 'file') return false;
  return u.normalizePath().path.startsWith('/android_asset/flutter_assets/assets/ai_lesson/site/');
}

/// बाहरी ऐप में खोलने लायक URL? (माइंड मैप वाला नियम: http/https/WhatsApp/Telegram/फ़ोन/मेल)
@visibleForTesting
bool aiLessonUrlIsExternal(String url) {
  final u = Uri.tryParse(url);
  if (u == null) return false;
  return const {'http', 'https', 'whatsapp', 'tg', 'tel', 'mailto'}.contains(u.scheme.toLowerCase()) && (u.scheme.startsWith('http') ? u.host.isNotEmpty : true);
}

/// window.alfaBack() का नतीजा (bool या "true") → पाठ ने अंदर पीछे लिया?
@visibleForTesting
bool aiLessonBackHandled(Object? r) => r == true || r?.toString().trim().toLowerCase() == 'true';

/// JS संदेश: url{u} · ask{id,q,d} · say{id,text} · hush · recharge · pause; ग़लत = null
@visibleForTesting
({String type, int id, String text, int depth})? parseAiLessonMessage(String raw) {
  try {
    final m = jsonDecode(raw);
    if (m is! Map) return null;
    final t = m['t'];
    int n(Object? v) => v is num ? v.toInt() : 0;
    switch (t) {
      case 'url':
        if (m['u'] is String) return (type: 'url', id: 0, text: m['u'] as String, depth: 0);
      case 'ask':
        final q = m['q'];
        if (q is String && q.trim().isNotEmpty && n(m['id']) > 0) return (type: 'ask', id: n(m['id']), text: q.trim(), depth: n(m['d']).clamp(1, 3));
      case 'say':
        if (m['text'] is String && n(m['id']) > 0) return (type: 'say', id: n(m['id']), text: m['text'] as String, depth: 0);
      case 'hush' || 'recharge':
        return (type: t as String, id: 0, text: '', depth: 0);
    }
  } catch (_) {}
  return null;
}

/// रिले का पाठ-स्तर (पाठ का S.depth: 1 तेज़ · 2 सामान्य · 3 बिल्कुल शुरू से)
@visibleForTesting
Map<String, String> aiLessonCtx(int depth) => {
  'subject': 'गणित',
  'topic': 'प्रतिशत — किसी संख्या का x%',
  'level': depth == 1 ? 'तेज़' : (depth == 3 ? 'कमज़ोर — हर कदम अंक-दर-अंक' : 'सामान्य'),
};

String _cut(String s, int max) {
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (s.length <= max) return s;
  // वाक्य की सीमा पर काटो (पैकेज 700 पर बीच से काट देता)
  final head = s.substring(0, max);
  final i = head.lastIndexOf(RegExp(r'[।?!.]'));
  return i > max * .4 ? head.substring(0, i + 1) : head;
}

/// रिले का उत्तर → पाठ (app.js ask()) का रूप {speak, board[≤4], mark[], offtopic}।
/// त्रुटि पर ok = null और code: 'rate_limited' (429) | 'quota' (402) | 'off' (रिले बंद) | 'error'।
@visibleForTesting
({Map<String, Object?>? ok, String code}) aiLessonAnswer(AitResult r) {
  if (!r.ok) {
    final code = r.off ? 'off' : (r.status == 429 ? 'rate_limited' : (r.status == 402 ? 'quota' : 'error'));
    return (ok: null, code: code);
  }
  final rep = AitReply(r.json);
  String speak;
  List<String> board;
  var off = false;
  switch (rep.kind) {
    case 'offtopic':
      final h = rep.hints;
      speak = h.isNotEmpty && h.first.say.trim().isNotEmpty ? h.first.say : 'यह पाठ प्रतिशत का है — प्रतिशत से जुड़ा सवाल पूछिए।';
      board = const [];
      off = true;
    case 'clarify':
      speak = rep.ask;
      board = [_cut(rep.ask, 40), if (rep.options.isNotEmpty) _cut(rep.options.join(' / '), 40)];
    case 'follow' || 'again':
      speak = rep.say.trim().isNotEmpty ? rep.say : rep.steps.map((s) => s.say).join(' ');
      board = rep.board.isNotEmpty ? rep.board : [for (final s in rep.steps) ...s.board];
    default:
      final steps = rep.steps.isNotEmpty ? rep.steps : rep.hints;
      speak = [for (final s in steps) s.say, rep.answerSay].where((e) => e.trim().isNotEmpty).join(' ');
      final lines = [for (final s in steps) ...s.board].where((e) => e.trim().isNotEmpty).toList();
      final ans = rep.answer.trim();
      // बोर्ड पर 4 पंक्ति: आख़िरी 3 कदम + "उत्तर = …" (पूरा हल आवाज़ में)
      board = [...(lines.length > (ans.isEmpty ? 4 : 3) ? lines.sublist(lines.length - (ans.isEmpty ? 4 : 3)) : lines), if (ans.isNotEmpty) 'उत्तर = $ans'];
  }
  if (speak.trim().isEmpty && board.isEmpty) return (ok: null, code: 'error');
  return (ok: {'speak': _cut(speak, 680), 'board': [for (final b in board.take(4)) _cut(b, 40)], 'mark': const <String>[], 'offtopic': off}, code: '');
}

/// डाउट-बैटरी का कुल: रोज़ 5 मुफ़्त + रिचार्ज में बचे (तब "आज पूछे" = 5 − मुफ़्त बचे)
@visibleForTesting
(int left, int total) aiLessonQuota(AitQuota? q) {
  if (q == null) return (AitQuota.freePerDay, AitQuota.freePerDay);
  final left = q.freeLeft + q.paidLeft;
  return (left, AitQuota.freePerDay + q.paidLeft);
}

/// पेज लोड होने पर डाला जाने वाला शिम (पैकेज की फ़ाइलें अपरिवर्तित)
@visibleForTesting
String aiLessonShimJs({required int left, required int total, required bool direct}) => '''
(function(){
  if (window.__oprepLesson) return; window.__oprepLesson = 1;
  var post = function(o){ try { $kAiLessonChannel.postMessage(JSON.stringify(o)); } catch (e) {} };
  var \$ = function(id){ return document.getElementById(id); };
  window.Android = window.Android || {};
  window.Android.openUrl = function(u){ post({t:'url', u:String(u)}); };
  if (typeof window.alfaBack !== 'function') window.alfaBack = function(){
    var sh = \$('sheet'); if (sh && sh.classList.contains('on')) { var c = \$('cancel'); if (c) c.click(); return true; } return false;
  };
  // --- डाउट-बैटरी: असली गिनती (पैकेज का डेमो-कुल 35 नहीं, रिले का कुल)
  var FREE = ${AitQuota.freePerDay}, Q = {left: $left, total: $total, direct: ${direct ? 'true' : 'false'}};
  var set = function(id, v, html){ var e = \$(id); if (!e) return; if (html) { if (e.innerHTML !== v) e.innerHTML = v; } else if (e.textContent !== v) e.textContent = v; };
  function fix(){
    var S = window.__S; if (!S) return;
    var n = Math.max(0, S.qLeft|0), t = Math.max(Q.total, n, 1), used = Math.max(0, t - n), pct = n / t * 100;
    set('lim', n ? ('आज ' + n + ' सवाल बाकी · रोज़ ' + FREE + ' मुफ़्त' + (t > FREE ? ' + रिचार्ज' : '') + '।')
                 : (Q.direct ? 'आज के सवाल पूरे — यहाँ छूकर रिचार्ज करें, या कल फिर ' + FREE + ' मुफ़्त।' : 'आज के मुफ़्त सवाल पूरे — कल फिर ' + FREE + ' मिलेंगे।'));
    set('askn', n + '/' + t);
    set('trkn', n + '<small>/' + t + ' बचे · ' + used + ' पूछे</small>', true);
    var k = \$('trk'), f = \$('trkfill');
    if (k) { k.title = t + ' डाउट उपलब्ध · ' + used + ' पूछे · ' + n + ' बचे';
      var col = pct >= 60 ? '#2ECC71' : pct >= 35 ? '#F5D000' : pct >= 15 ? '#FF9A1F' : '#F0403C';
      if (k.style.getPropertyValue('--tc') !== col) k.style.setProperty('--tc', col);
      if (k.classList.contains('low') !== (pct < 15)) k.classList.toggle('low', pct < 15); }
    if (f && f.style.width !== pct + '%') f.style.width = pct + '%';
  }
  window.__oprepQuota = function(l, t){ Q.left = l; Q.total = t; if (window.__S) window.__S.qLeft = l; try { window.__T.limUI(); } catch (e) {} fix(); };
  if (window.MutationObserver) {
    var mo = new MutationObserver(fix);
    ['lim', 'askn', 'trkn', 'trkfill', 'trk'].forEach(function(id){ var e = \$(id); if (e) mo.observe(e, {childList:true, characterData:true, subtree:true, attributes:true, attributeFilter:['style', 'class']}); });
  }
  var lim = \$('lim'); if (lim) lim.addEventListener('click', function(){ if (Q.direct && window.__S && !window.__S.qLeft) post({t:'recharge'}); });
  window.__oprepQuota(Q.left, Q.total);
  // --- आवाज़: फ़ोन TTS (Flutter Speaker, सर = पुरुष)
  var said = {}, sn = 0;
  function Utt(text){ this.text = String(text == null ? '' : text); this.lang = 'hi-IN'; this.voice = null; this.rate = 1; this.pitch = 1; this.volume = 1; this.onend = null; this.onerror = null; this.onstart = null; }
  var VOICES = [{lang:'hi-IN', name:'ALFA सर (फ़ोन की आवाज़)', voiceURI:'oprep-hi-m', localService:true, 'default':true}];
  var synth = {speaking:false, pending:false, paused:false,
    getVoices: function(){ return VOICES; },
    speak: function(u){ var id = ++sn; said[id] = u; synth.speaking = true; post({t:'say', id:id, text:String(u && u.text || '')}); },
    cancel: function(){ said = {}; synth.speaking = false; post({t:'hush'}); },
    pause: function(){}, resume: function(){}, addEventListener: function(){}, removeEventListener: function(){}};
  try { Object.defineProperty(window, 'speechSynthesis', {value: synth, configurable: true, writable: true}); } catch (e) {}
  try { Object.defineProperty(window, 'SpeechSynthesisUtterance', {value: Utt, configurable: true, writable: true}); } catch (e) {}
  window.__oprepSaid = function(id, ok){
    var u = said[id]; delete said[id]; synth.speaking = false; if (!u) return;
    if (!ok) { var v = \$('vsrc'); if (v) v.textContent = '🔇 फ़ोन में पुरुष हिंदी आवाज़ नहीं मिली — जवाब बोर्ड पर पढ़िए';
      setTimeout(function(){ if (u.onend) u.onend({}); }, Math.min(6000, 1200 + u.text.length * 40)); return; }
    if (u.onend) u.onend({});
  };
  // --- डाउट का जवाब: रिले से (thenable — app.js का __ask उसे await करता है)
  var pend = {}, an = 0;
  window.__oprepAns = function(id, r, code){ var p = pend[id]; if (!p) return; delete pend[id]; if (r) p.res(r); else p.rej({code: code || 'error'}); };
  function relay(q){ return {then: function(res, rej){ var id = ++an; pend[id] = {res: res, rej: rej}; post({t:'ask', id:id, q:q, d:(window.__S && window.__S.depth) || 2}); }}; }
  document.addEventListener('click', function(e){
    var b = e.target && e.target.closest ? e.target.closest('#send') : null;
    if (!b || typeof window.__ask !== 'function') return;
    e.stopImmediatePropagation(); e.preventDefault();
    var S = window.__S, qt = \$('qt'), q = qt ? qt.value.trim() : '';
    if (!q) { set('err', 'पहले अपना सवाल लिखो या बोलो।'); return; }
    if (!S || !S.qLeft) { try { window.__T.limUI(); } catch (x) {} fix(); return; }
    S.qLeft--; try { window.__T.limUI(); } catch (x) {}
    qt.value = ''; var sh = \$('sheet'); if (sh) sh.classList.remove('on'); var en = \$('end'); if (en) en.hidden = true;
    window.__ask(q, relay(q));
  }, true);
  // --- ऐप पीछे गया: पाठ रुके
  window.__oprepPause = function(){ var S = window.__S; if (S && S.playing) { var p = \$('pp'); if (p) p.click(); } try { synth.cancel(); } catch (e) {} };
  // --- इंटरनेट न हो तो Google फ़ॉन्ट नहीं आते: ऐप के अपने Kalam/Mukta (Flutter असेट) से
  setTimeout(function(){
    var ok = false; try { document.fonts.forEach(function(f){ if (/Kalam/.test(f.family) && f.status === 'loaded') ok = true; }); } catch (e) { ok = true; }
    if (ok) return;
    var A = 'file:///android_asset/flutter_assets/assets/fonts/', st = document.createElement('style');
    st.textContent = "@font-face{font-family:'Kalam';src:url(" + A + "Kalam-Regular.ttf)}"
      + "@font-face{font-family:'Mukta';font-weight:400 500;src:url(" + A + "Mukta-Regular.ttf)}"
      + "@font-face{font-family:'Mukta';font-weight:600;src:url(" + A + "Mukta-SemiBold.ttf)}"
      + "@font-face{font-family:'Mukta';font-weight:700 900;src:url(" + A + "Mukta-ExtraBold.ttf)}";
    document.head.appendChild(st);
  }, 2500);
})();
''';

class AiLessonScreen extends StatefulWidget {
  const AiLessonScreen({super.key, this.http, this.appId});

  /// टेस्ट: नक़ली रिले
  final AitHttp? http;
  final String? appId;

  /// टेस्ट में WebView की जगह यह (widget-test में प्लेटफ़ॉर्म-view नहीं)
  @visibleForTesting
  static Widget Function(String url)? debugWebOverride;

  /// टेस्ट: WebView न हो तो runJavaScript के पाठ यहाँ
  @visibleForTesting
  static void Function(String js)? debugJs;

  @override
  State<AiLessonScreen> createState() => AiLessonScreenState();
}

class AiLessonScreenState extends State<AiLessonScreen> with WidgetsBindingObserver {
  WebViewController? _c;
  bool _loading = true;
  bool _inited = false;
  bool _heldMusic = false;
  late AitApi _api;
  AitQuota? _quota;
  bool _pageReady = false;

  /// पाठ में पूछे डाउट का ताज़ा AI जवाब (नीचे शिकायत की पंक्ति इसी पर)
  ({String ask, String answer})? _said;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // खेल-संगीत (केवल खेल में बजता है) बज रहा हो तो पाठ के दौरान थमे
    _heldMusic = pauseGameMusicIfPlaying();
    if (AiLessonScreen.debugWebOverride == null) _c = _make();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_inited) return;
    _inited = true;
    _api = AitApi(prefs: AppScope.read(context).store.prefs, appId: widget.appId ?? Premium.instance.appId, http: widget.http);
    unawaited(_refreshQuota());
  }

  Future<void> _refreshQuota() async {
    final r = await _api.quota();
    if (!mounted || !r.ok) return;
    _quota = AitQuota.from(r.json) ?? _quota;
    _pushQuota();
  }

  void _pushQuota() {
    if (!_pageReady) return;
    final (l, t) = aiLessonQuota(_quota);
    _js('window.__oprepQuota && window.__oprepQuota($l, $t)');
  }

  WebViewController _make() {
    final c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(kAiLessonBg)
      ..enableZoom(false)
      ..setOverScrollMode(WebViewOverScrollMode.never)
      ..addJavaScriptChannel(kAiLessonChannel, onMessageReceived: (m) => handleMessage(m.message))
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (r) {
          if (aiLessonUrlIsLocal(r.url)) return NavigationDecision.navigate;
          if (aiLessonUrlIsExternal(r.url)) _openOutside(r.url);
          return NavigationDecision.prevent;
        },
        onPageStarted: (_) => _pageReady = false,
        onPageFinished: (url) => _onPage(url),
      ));
    final p = c.platform;
    if (p is AndroidWebViewController) {
      p.setTextZoom(100);
      // पाठ की आवाज़ हर कदम पर au.play() से (छूने के बिना) — WebView का डिफ़ॉल्ट "हर बार छुओ" बंद
      p.setMediaPlaybackRequiresUserGesture(false);
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      c.loadRequest(Uri.parse(aiLessonUrl()));
    } else {
      c.loadFlutterAsset(kAiLessonAsset);
    }
    return c;
  }

  /// पेज (या "फिर से पढ़ें" का reload) पूरा — शिम डालो
  Future<void> _onPage(String url) async {
    if (url == 'about:blank' || !mounted) return;
    final (l, t) = aiLessonQuota(_quota);
    try {
      await _js(aiLessonShimJs(left: l, total: t, direct: Flavor.isDirect));
      if (Duo.light) await _js(aiLessonLookJs(true));
    } catch (_) {}
    _pageReady = true;
    if (mounted) setState(() => _loading = false);
  }

  /// test: WebView के बिना पेज-लोड जैसा (शिम debugJs में जाता है)
  @visibleForTesting
  Future<void> debugPageFinished() => _onPage(aiLessonUrl());

  Future<void> _js(String code) async {
    final c = _c;
    if (c == null) {
      AiLessonScreen.debugJs?.call(code);
      return;
    }
    try {
      await c.runJavaScript(code);
    } catch (_) {}
  }

  void _openOutside(String url) {
    if (!mounted || !aiLessonUrlIsExternal(url)) return;
    openLink(context, url);
  }

  @visibleForTesting
  Future<void> handleMessage(String raw) async {
    final m = parseAiLessonMessage(raw);
    if (m == null || !mounted) return;
    switch (m.type) {
      case 'url':
        _openOutside(m.text);
      case 'say':
        final r = await Speaker.instance.speak(m.text, 'hi', voice: 'm');
        if (mounted) await _js('window.__oprepSaid && window.__oprepSaid(${m.id}, ${r == SpeakResult.noVoice ? 'false' : 'true'})');
      case 'hush':
        await Speaker.instance.stop();
      case 'recharge':
        await _recharge();
      case 'ask':
        await _ask(m.id, m.text, m.depth);
    }
  }

  Future<void> _ask(int id, String q, int depth) async {
    final r = await _api.ask(q: q, mode: depth == 1 ? 'fast' : 'slow', teacher: 'r', ctx: aiLessonCtx(depth), lang: 'hi');
    if (!mounted) return;
    final a = aiLessonAnswer(r);
    final quota = AitQuota.from(r.json['quota']);
    if (a.ok != null) {
      setState(() => _said = (ask: q, answer: jsonEncode(a.ok)));
      await _js('window.__oprepAns && window.__oprepAns($id, ${jsonEncode(a.ok)})');
    } else {
      await _js('window.__oprepAns && window.__oprepAns($id, null, ${jsonEncode(a.code)})');
    }
    if (quota != null) {
      _quota = quota;
      _pushQuota();
    } else if (!r.ok) {
      // पैकेज विफलता पर गिनती लौटाता है (QMAX तक) — असली गिनती रिले से
      unawaited(_refreshQuota());
    }
    if (a.code == 'quota') await _recharge();
  }

  /// 402 / बैटरी 0 पर पट्टी छूना: Direct में रिचार्ज पन्ना; Play में (भुगतान-नीति) केवल पाठ ("कल फिर 5")
  Future<void> _recharge() async {
    if (!Flavor.isDirect || !mounted) return;
    unawaited(_js('window.__oprepPause && window.__oprepPause()'));
    final added = await Navigator.push<int>(context, page(AitRechargeScreen(api: _api, appId: _api.appId)));
    if (mounted && added != null && added > 0) await _refreshQuota();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      unawaited(_js('window.__oprepPause && window.__oprepPause()'));
    }
  }

  Future<void> _back() async {
    var handled = false;
    try {
      handled = aiLessonBackHandled(await _c?.runJavaScriptReturningResult('window.alfaBack ? window.alfaBack() : false'));
    } catch (_) {}
    if (!handled && mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final c = _c;
    if (c != null) {
      // आवाज़/वीडियो तुरंत बंद: पहले ⏸, फिर ख़ाली पन्ना
      unawaited(c.runJavaScript('window.__oprepPause && window.__oprepPause()').catchError((_) {}).whenComplete(() => c.loadRequest(Uri.parse('about:blank')).catchError((_) {})));
    }
    unawaited(Speaker.instance.stop());
    if (_heldMusic) resumeGameMusic();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final over = AiLessonScreen.debugWebOverride;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: (Duo.light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light).copyWith(statusBarColor: const Color(0x00000000), systemNavigationBarColor: kAiLessonBg),
        child: Scaffold(
          key: const ValueKey('ai_lesson_screen'),
          backgroundColor: kAiLessonBg,
          // पाठ जस का तस पूरे पन्ने पर (अपना शीर्ष/पट्टियाँ पाठ के अंदर हैं)
          body: SafeArea(
            child: Column(children: [
              Expanded(
                child: Stack(children: [
                  Positioned.fill(child: over != null ? over(aiLessonUrl()) : WebViewWidget(controller: _c!)),
                  if (_loading && over == null) const Positioned(left: 0, right: 0, top: 0, child: LinearProgressIndicator(minHeight: 3, color: G.gold2, backgroundColor: Colors.transparent)),
                ]),
              ),
              if (_said case final x?) aiReportLink(context, () => reportAiAnswer(context, ask: x.ask, answer: x.answer)),
            ]),
          ),
        ),
      ),
    );
  }
}
