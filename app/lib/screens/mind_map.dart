// माइंड मैप: "NCERT बेस्ड माइंड मैप नोट्स", सातों विषय (assets/mindmap/www)। पाठ tools/mindmap/build_all.py बनाता है (data/<अध्याय>.js)।
// WebView में केवल स्थानीय असेट से खुलती है। खोल (shell) के नियम (पैकेज README):
//  • index.html?pro=1 (सब टॉपिक) / ?pro=0&free=<खुले टॉपिक> (सूची ऐप की: content/mind_map_access.dart) — ताला = ऐप का अपना प्रो-स्टेटस (Premium.active; Play में तंत्र बंद = सब खुला)
//  • बाहरी लिंक (WhatsApp/Telegram/वेबसाइट/ऑडियो) WebView में कभी नहीं — Android.openUrl शिम या नेविगेशन-रोक → url_launcher (बाहरी ऐप)
//  • back: पहले window.alfaBack(); true = माइंड मैप ने अंदर पीछे लिया, false = यह स्क्रीन बंद
//  • ?pro=0 में माइंड मैप का अपना कोड-पन्ना (#unl) नहीं — उसकी जगह OPrep का प्रीमियम-पन्ना (ensurePremium), सफल हो तो ?pro=1 से दोबारा
//  • MCQ अभ्यास: जिस टॉपिक के प्रश्न छात्र की परीक्षा में हैं, वहीं बटन (alfaPractice); छूने पर ऐप का अपना अभ्यास
//  • बाद के सुधार बिना नई APK: MindMapRepo (Hosting) → alfaUpdate/alfaPut; कुछ न मिले तो APK वाली प्रति
//  • पढ़ा/पसंदीदा के निशान WebView के localStorage में (OPrep के निशानों से अलग)
//  • मूल Java खोल (MainActivity) से बराबरी (खंड M): textZoom 100 (फ़ोन का बड़ा फ़ॉन्ट लेआउट न तोड़े), पन्ने का
//    pinch-ज़ूम बंद (मैप का अपना ज़ूम), overscroll नहीं, और Android.setBars → दिन/रात में ऊपर-नीचे की पट्टियों का रंग
import 'package:oprep_style/plain.dart';
import 'dart:async' show unawaited;
import 'dart:convert';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform, visibleForTesting;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart' show AndroidWebViewController;

import '../core/flavor.dart';
import '../content/mind_map_access.dart';
import '../content/mind_map_repo.dart';
import '../content/models.dart' show Manifest;
import '../core/plain_web.dart' show kPlainWebMap;
import '../master/master_models.dart' show ExamProfile, MasterTree;
import '../widgets/common.dart';
import '../widgets/gfx/game.dart' show G;
import '../widgets/player/page_title.dart';
import '../widgets/premium_gate.dart';
import 'ai_lesson_light.dart' show plainWebJs;
import 'launchers.dart' show Launch;
import 'qfilter_sheet.dart' show startFiltered;
import 'test_runner.dart' show TestSpec, startTest;

/// असेट-key (pubspec: assets/mindmap/www/, fonts/, img/)
const kMindMapAsset = 'assets/mindmap/www/index.html';

/// Android पर Flutter असेट APK के assets/flutter_assets/ में होते हैं; loadFlutterAsset query (?pro=) नहीं लेता,
/// इसलिए वही file:///android_asset/ URL सीधे (WebView असेट पढ़ते समय query अनदेखा करता है, पर JS को location.search मिलता है)
const _kAndroidBase = 'file:///android_asset/flutter_assets/assets/mindmap/www/';

/// JS → Flutter चैनल का नाम (पैकेज का `Android` नाम हम शिम से बनाते हैं; चैनल अलग नाम से ताकि टकराव न हो)
const kMindMapChannel = 'OPrepHost';

@visibleForTesting
String mindMapUrl({required bool pro, String lang = 'hi', Iterable<String> free = const []}) =>
    '${_kAndroidBase}index.html?pro=${pro ? 1 : 0}&lang=${lang == 'en' ? 'en' : 'hi'}${pro ? '' : '&free=${free.join(',')}'}';

/// यह URL WebView के अंदर खुल सकता है? केवल माइंड मैप का अपना स्थानीय फ़ोल्डर (और about:blank)
@visibleForTesting
bool mindMapUrlIsLocal(String url) {
  if (url == 'about:blank') return true;
  final u = Uri.tryParse(url);
  if (u == null || u.scheme != 'file') return false;
  // "../" से फ़ोल्डर से बाहर जाने की कोशिश भी बाहर मानी जाए
  final p = u.normalizePath().path;
  return p.startsWith('/android_asset/flutter_assets/assets/mindmap/www/');
}

/// बाहरी ऐप में खोलने लायक URL? (http/https/WhatsApp/Telegram/फ़ोन/मेल) — बाकी (javascript:, intent:, file: आदि) अनदेखे
@visibleForTesting
bool mindMapUrlIsExternal(String url) {
  final u = Uri.tryParse(url);
  if (u == null) return false;
  return const {'http', 'https', 'whatsapp', 'tg', 'tel', 'mailto'}.contains(u.scheme.toLowerCase()) && (u.scheme.startsWith('http') ? u.host.isNotEmpty : true);
}

/// window.alfaBack() का नतीजा (bool या "true" स्ट्रिंग — प्लेटफ़ॉर्म के हिसाब से) → माइंड मैप ने अंदर पीछे लिया?
@visibleForTesting
bool mindMapBackHandled(Object? r) => r == true || r?.toString().trim().toLowerCase() == 'true';

/// माइंड मैप के दो रंग (app.js setTheme: रात #040A1C, दिन #FFFDF6)
const kMindMapNight = Duo(0xFF040A1C, 0xFF040A1C, 0xFFFFFFFF);
const kMindMapDay = Duo(0xFFFFFDF6, 0xFFFFFDF6, 0xFFFFFFFF);

/// अध्याय का JSON टुकड़ों में पन्ने को: एक साथ बहुत बड़ा evaluateJavascript हल्के फ़ोन पर अटकता है
@visibleForTesting
List<String> mindMapChapterJs(String id, String json, {int size = 200000}) {
  final n = (json.length / size).ceil();
  return [for (var i = 0; i < n; i++) 'window.alfaPut(${jsonEncode(id)},$i,$n,${jsonEncode(json.substring(i * size, i == n - 1 ? json.length : (i + 1) * size))})'];
}

/// JS चैनल संदेश: {"t":"url","u":"…"}, {"t":"chap","u":"<अध्याय>"}, {"t":"mcq","u":"<टॉपिक>"}, {"t":"unlock"} या {"t":"bars","l":true|false}; ग़लत संदेश = null
@visibleForTesting
({String type, String? url, bool light})? parseMindMapMessage(String raw) {
  try {
    final m = jsonDecode(raw);
    if (m is! Map) return null;
    final t = m['t'];
    if (t == 'url' && m['u'] is String) return (type: 'url', url: m['u'] as String, light: false);
    if (t == 'chap' && m['u'] is String && RegExp(r'^[a-z]{3}-[a-z]{3}$').hasMatch(m['u'] as String)) return (type: 'chap', url: m['u'] as String, light: false);
    if (t == 'mcq' && m['u'] is String && RegExp(r'^[A-Z]{3}-[A-Z]{3}-\d{2}$').hasMatch(m['u'] as String)) return (type: 'mcq', url: m['u'] as String, light: false);
    if (t == 'unlock') return (type: 'unlock', url: null, light: false);
    if (t == 'bars') return (type: 'bars', url: null, light: m['l'] == true);
  } catch (_) {}
  return null;
}

/// पेज लोड होने पर डाला जाने वाला शिम (पैकेज की फ़ाइलें अपरिवर्तित रहती हैं)
@visibleForTesting
String mindMapShimJs({required bool pro, bool light = false, bool? shop}) => '''
(function(){
  if (window.__oprepShell) return; window.__oprepShell = 1;
  var post = function(o){ try { $kMindMapChannel.postMessage(JSON.stringify(o)); } catch (e) {} };
  // "OPrep जल्द आ रहा है" इसी ऐप के भीतर बेमानी है; Play में न ख़रीद है न ताला, तो "प्रीमियम चालू" भी नहीं
  var css = document.createElement('style');
  css.textContent = '.ab-r.dim{display:none!important}${(shop ?? Flavor.isDirect) ? '' : '.prem-ok,.dr-i[data-act="unlock"]{display:none!important}'}';
  document.head.appendChild(css);
  window.Android = window.Android || {};
  window.Android.openUrl = function(u){ post({t:'url', u:String(u)}); };
  window.Android.getChap = function(id){ post({t:'chap', u:String(id)}); };
  window.Android.practice = function(k){ post({t:'mcq', u:String(k)}); };
  window.Android.setBars = function(c, l){ post({t:'bars', l:!!l}); };
  // ऐप की थीम (डार्क/लाइट) जब बदले, तब माइंड मैप भी एक बार उसी में; उसके बाद छात्र का अपना दिन/रात चुनाव चलता है
  try {
    var want = ${light ? "'light'" : "'dark'"};
    if ((localStorage.getItem('oprep_app_look') || 'dark') !== want) {
      localStorage.setItem('oprep_app_look', want);
      if (document.body.classList.contains('light') !== (want === 'light')) {
        var b = document.createElement('button'); b.setAttribute('data-act', 'theme'); b.style.display = 'none';
        document.body.appendChild(b); b.click(); b.remove();
      }
    }
  } catch (e) {}
  post({t:'bars', l:document.body.classList.contains('light')});
  ${light && Plain.on ? plainWebJs(kPlainWebMap, true) : ''}
  ${pro ? '' : '''var unl = document.getElementById('unl');
  if (unl && window.MutationObserver) new MutationObserver(function(){
    if (unl.classList.contains('on')) { unl.classList.remove('on'); post({t:'unlock'}); }
  }).observe(unl, {attributes:true, attributeFilter:['class']});'''}
})();
''';

class MindMapScreen extends StatefulWidget {
  const MindMapScreen({super.key});

  /// टेस्ट में WebView (प्लेटफ़ॉर्म-view) की जगह यह (widget-test में WebView प्लेटफ़ॉर्म नहीं होता)
  @visibleForTesting
  static Widget Function(String url)? debugWebOverride;

  @override
  State<MindMapScreen> createState() => _MindMapScreenState();
}

class _MindMapScreenState extends State<MindMapScreen> {
  WebViewController? _c;
  late bool _pro;
  late final String _lang = AppScope.read(context).lang; // ऐप की भाषा; मैप में छात्र अपनी बदल भी सकता है
  bool _loading = true;
  Set<String> _free = const {}; // ताला लगा हो तब खुले टॉपिक (ऐप की सूची)
  late final Future<({MasterTree tree, Manifest? manifest, ExamProfile? profile})?> _links = loadMindMapLinks(AppScope.read(context));
  late bool _light = Duo.light; // माइंड मैप का दिन-मोड (Android.setBars से)

  @override
  void initState() {
    super.initState();
    _pro = ProAccess.unlocked; // खंड H: वही एक स्विच (kDirectProLocks)
    AppScope.read(context).guru.touchFeature('mindmap');
    if (MindMapScreen.debugWebOverride == null) _c = _make();
    _open();
  }

  /// ताला हो तो पहले ऐप की मुफ़्त-सूची, फिर पन्ना (पन्ना बिना सूची के खुले तो खुला टॉपिक भी बंद दिखता)
  Future<void> _open() async {
    if (!_pro) {
      final l = await _links;
      if (!mounted) return;
      if (l != null) setState(() => _free = mindMapFreeCodes(l.tree, exam: AppScope.read(context).exam, manifest: l.manifest));
    }
    final c = _c;
    if (c != null) _load(c);
  }

  WebViewController _make() {
    final c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(_light ? kMindMapDay : kMindMapNight)
      ..enableZoom(false) // मूल खोल: builtInZoomControls बंद — पन्ना pinch से नहीं बढ़ता, मैप का अपना ज़ूम
      ..setOverScrollMode(WebViewOverScrollMode.never)
      ..addJavaScriptChannel(kMindMapChannel, onMessageReceived: (m) => _onMessage(m.message))
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (r) {
          if (mindMapUrlIsLocal(r.url)) return NavigationDecision.navigate;
          if (mindMapUrlIsExternal(r.url)) _openOutside(r.url);
          return NavigationDecision.prevent;
        },
        onPageFinished: (_) async {
          try {
            await _c?.runJavaScript(mindMapShimJs(pro: _pro, light: Duo.light));
          } catch (_) {}
          if (mounted) setState(() => _loading = false);
          await _applyUpdate();
          await _sendPractice();
        },
      ));
    final p = c.platform;
    if (p is AndroidWebViewController) p.setTextZoom(100); // मूल खोल: setTextZoom(100)
    return c;
  }

  /// फ़ोन में पूरा उतरा सुधार लगाओ, फिर पीछे से नया देखो (वह अगली बार खोलने पर लगेगा)
  Future<void> _applyUpdate() async {
    final u = await MindMapRepo.instance.ready();
    if (u != null && mounted) {
      try {
        await _c?.runJavaScript('window.alfaUpdate(${u.catalog},${jsonEncode(u.ids)})');
      } catch (_) {}
    }
    unawaited(MindMapRepo.instance.refresh());
  }

  Future<void> _sendPractice() async {
    final l = await _links;
    if (l == null || !mounted) return;
    try {
      await _c?.runJavaScript('window.alfaPractice(${jsonEncode(mindMapPractice(l.tree, manifest: l.manifest, profile: l.profile))})');
    } catch (_) {}
  }

  /// मैप के टॉपिक का MCQ अभ्यास: परीक्षा के पैक में वही टॉपिक हो तो उसका पन्ना, नहीं तो मास्टर बैंक के प्रश्न
  Future<void> _practice(String code) async {
    final l = await _links;
    final t = l?.tree.topicByCode[code];
    if (l == null || t == null || !mounted) return;
    final st = AppScope.read(context);
    if (!ProAccess.unlocked && !_free.contains(code) && !await ensurePremium(context, what: (x) => t.name(x))) return;
    if (!mounted) return;
    final own = mindMapPackTopic(l.manifest, code);
    if (own != null) {
      return startFiltered(context, exam: st.exam, counts: Future.value(own.qtc), kind: 'topic', title: own.name(st.lang), topics: [own.id], ref: own.id);
    }
    final p = l.profile, m = st.s;
    if (p == null) return;
    await startTest(
      context,
      () async => TestSpec(
        kind: 'master_practice',
        exam: st.exam,
        title: t.name(st.lang),
        subtitle: t.chapter.subject.name(st.lang),
        questions: [
          for (final q in mindMapQuestions(t, await st.master.topic(t), p, max: Launch.practicePool))
            q.toQuestion(p.id, shiftWord: m.t('mb_shift'), otherExam: m.t('mb_other_exam')),
        ],
        track: false,
      ),
    );
  }

  Future<void> _sendChapter(String id) async {
    try {
      for (final js in mindMapChapterJs(id, await MindMapRepo.instance.chapter(id))) {
        if (!mounted) return;
        await _c?.runJavaScript(js);
      }
    } catch (_) {
      try {
        await _c?.runJavaScript('window.alfaFail(${jsonEncode(id)})');
      } catch (_) {}
    }
  }

  void _load(WebViewController c) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      c.loadRequest(Uri.parse(mindMapUrl(pro: _pro, lang: _lang, free: _free)));
    } else {
      // Android के अलावा (iOS आदि) query नहीं जाती — तब माइंड मैप अपना मुफ़्त-रूप दिखाता है
      c.loadFlutterAsset(kMindMapAsset);
    }
  }

  void _openOutside(String url) {
    if (!mounted || !mindMapUrlIsExternal(url)) return;
    openLink(context, url);
  }

  Future<void> _onMessage(String raw) async {
    final m = parseMindMapMessage(raw);
    if (m == null || !mounted) return;
    if (m.type == 'url') {
      _openOutside(m.url!);
    } else if (m.type == 'chap') {
      await _sendChapter(m.url!);
    } else if (m.type == 'mcq') {
      await _practice(m.url!);
    } else if (m.type == 'bars') {
      if (m.light != _light) setState(() => _light = m.light);
      _c?.setBackgroundColor(m.light ? kMindMapDay : kMindMapNight);
    } else if (m.type == 'unlock') {
      if (!await ensurePremium(context) || !mounted) return;
      final pro = ProAccess.unlocked;
      if (pro && !_pro && _c != null) {
        setState(() {
          _pro = true;
          _loading = true;
        });
        _load(_c!);
      }
    }
  }

  Future<void> _back() async {
    var handled = false;
    try {
      handled = mindMapBackHandled(await _c?.runJavaScriptReturningResult('window.alfaBack ? window.alfaBack() : false'));
    } catch (_) {}
    if (!handled && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final over = MindMapScreen.debugWebOverride;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _light
            ? SystemUiOverlayStyle.dark.copyWith(statusBarColor: const Color(0x00000000), systemNavigationBarColor: kMindMapDay)
            : SystemUiOverlayStyle.light.copyWith(statusBarColor: const Color(0x00000000), systemNavigationBarColor: kMindMapNight),
        child: Scaffold(
          backgroundColor: _light ? kMindMapDay : kMindMapNight,
          body: SafeArea(
            child: Column(children: [
              // निदेशक (20 दिसं): माइंड मैप के हर पन्ने के ऊपर शीर्षक "NCERT बेस्ड माइंड मैप्स" — Flutter की ओर से, पैकेज अपरिवर्तित
              Padding(padding: const EdgeInsets.only(top: 6, bottom: 6), child: PageTitle(AppScope.of(context).s.t('mm_title'), subtitle: AppScope.of(context).s.t('mm_now'), key: const ValueKey('mm_title'))),
              Expanded(
                child: Stack(children: [
                  Positioned.fill(child: over != null ? over(mindMapUrl(pro: _pro, lang: _lang, free: _free)) : WebViewWidget(controller: _c!)),
                  if (_loading && over == null) const Positioned(left: 0, right: 0, top: 0, child: LinearProgressIndicator(minHeight: 3, color: G.gold2, backgroundColor: Colors.transparent)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
