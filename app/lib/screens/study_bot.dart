// OPrep Study Bot 🤖 (खंड SB_studybot_slot): चैट ट्रायल — /mnt/project-files/study_bot/site की हूबहू प्रति (assets/study_bot/site)।
// पैकेज की कोई फ़ाइल नहीं बदली; खोल (shell) के सारे नियम Flutter की ओर से (माइंड मैप / AI पाठ जैसा):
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
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data' show ByteData;

import 'package:flutter/services.dart' show SystemUiOverlayStyle, rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart' show AndroidWebViewController;

import '../widgets/common.dart';
import '../widgets/gfx/game.dart' show G, SlantBorder, StripGo;
import '../widgets/player/page_title.dart';

/// असेट-फ़ोल्डर (pubspec: assets/study_bot/site/, data/) — अंतिम पैकेज आने पर केवल यही फ़ोल्डर बदलता है
const kStudyBotRoot = 'assets/study_bot/site/';
const kStudyBotAsset = '${kStudyBotRoot}index.html';

/// लोकल सर्वर का तय पोर्ट (origin स्थिर = पैकेज का localStorage बचा रहे)
const kStudyBotPort = 47391;

/// JS → Flutter चैनल
const kStudyBotChannel = 'OPrepStudyBot';

/// पैकेज का पृष्ठ-रंग (index.html --ink)
const kStudyBotBg = Color(0xFF0B0E14);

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
      res.headers.set(HttpHeaders.contentTypeHeader, r.mime);
      res.contentLength = data.lengthInBytes;
      if (q.method == 'GET') res.add(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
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

  @override
  State<StudyBotScreen> createState() => _StudyBotScreenState();
}

class _StudyBotScreenState extends State<StudyBotScreen> {
  WebViewController? _c;
  bool _loading = true;
  bool _failed = false;
  bool _held = false;

  @override
  void initState() {
    super.initState();
    if (StudyBotScreen.debugWebOverride == null) _open();
  }

  Future<void> _open() async {
    Uri url;
    try {
      _held = true;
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
      ..addJavaScriptChannel(kStudyBotChannel, onMessageReceived: (m) {
        final u = parseStudyBotUrlMessage(m.message);
        if (u != null) _openOutside(u);
      })
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (r) {
          if (StudyBotServer.instance.owns(r.url)) return NavigationDecision.navigate;
          if (studyBotUrlIsExternal(r.url)) _openOutside(r.url);
          return NavigationDecision.prevent;
        },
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

  void _openOutside(String url) {
    if (!mounted || !studyBotUrlIsExternal(url)) return;
    openLink(context, url);
  }

  Future<void> _back() async {
    var handled = false;
    try {
      handled = studyBotBackHandled(await _c?.runJavaScriptReturningResult('window.alfaBack ? window.alfaBack() : false'));
    } catch (_) {}
    if (!handled && mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    if (_held) StudyBotServer.instance.release();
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
        value: SystemUiOverlayStyle.light.copyWith(statusBarColor: const Color(0x00000000), systemNavigationBarColor: kStudyBotBg),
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

/// पढ़ाई टैब का कार्ड: "OPrep Study Bot 🤖" — तिरछी पट्टी (40–44dp), नीला-बैंगनी (विशेष) रंग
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
            constraints: const BoxConstraints(minHeight: 42, maxHeight: 44),
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 2),
            decoration: ShapeDecoration(
              shape: shape,
              gradient: LinearGradient(colors: [G.deep(G.cyan, .45), G.deep(G.special1, .4), G.s1], stops: const [0, .55, 1]),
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
