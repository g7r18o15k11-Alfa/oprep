// खंड V25_ai_lesson: AI टीचर पाठ v2.5 (WebView) — खोल के नियम, शिम-संदेश, रिले/आवाज़ जोड़, असेट-मिलान, AI टीचर पन्ने की पट्टी
// चलाएँ: flutter test test/v25_lesson_test.dart  (चित्र: --update-goldens → test/goldens/v25_lesson/)
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/screens/ai_lesson.dart';
import 'package:oprep/screens/ai_teacher.dart';
import 'package:oprep/screens/ai_teacher_recharge.dart';

import 'screens_test.dart' show seeded, app, teardown, loadImages;
import 'support/test_fonts.dart';

const _base = 'https://relay.test/ait/v1';

/// नक़ली रिले (Drive + /quota + /ask)
class _Relay {
  Map<String, Object?> quota = {'free_left': 5, 'paid_left': 0, 'paid_expires': null};
  final List<(int, Map<String, Object?>)> asks = [];
  final List<Map> askBodies = [];
  Future<AitResp> call(String method, Uri uri, Map<String, String> headers, String? body, Duration timeout) async {
    if (uri.host == 'drive.google.com') return AitResp(200, jsonEncode({'base': _base}));
    if (uri.path.endsWith('/quota')) return AitResp(200, jsonEncode(quota));
    if (uri.path.endsWith('/ask')) {
      askBodies.add(jsonDecode(body!) as Map);
      final (c, j) = asks.isEmpty ? (500, <String, Object?>{}) : asks.removeAt(0);
      return AitResp(c, jsonEncode(j));
    }
    return const AitResp(404, '{}');
  }
}

Map<String, Object?> _answer({int free = 4, int paid = 0}) => {
  'doubt_id': 'd_1',
  'kind': 'answer',
  'hints': [
    {
      'say': 'पंद्रह को दस और पाँच में तोड़ो।',
      'board': ['15% = 10% + 5%'],
    },
  ],
  'steps': [
    {
      'say': 'पहले दस प्रतिशत, यानी चौबीस।',
      'board': ['240 का 10% = 24'],
    },
    {
      'say': 'पाँच प्रतिशत उसका आधा, बारह।',
      'board': ['5% = 24 ÷ 2 = 12'],
    },
    {
      'say': 'दोनों जोड़ो।',
      'board': ['15% = 24 + 12 = 36'],
    },
    {
      'say': 'यही उत्तर।',
      'board': ['= 36'],
    },
  ],
  'answer': '36',
  'answer_say': 'उत्तर है छत्तीस।',
  'quota': {'free_left': free, 'paid_left': paid, 'paid_expires': null},
};

void _phone(WidgetTester t, {double w = 360, double h = 640}) {
  addTearDown(t.view.reset);
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _pump(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 60));
  }
}

Finder _k(String k) => find.byKey(ValueKey(k));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeSpeaker speaker;
  final js = <String>[];
  setUpAll(() async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), (call) async => false);
    await loadAppFonts();
  });
  setUp(() {
    speaker = FakeSpeaker();
    Speaker.instance = speaker;
    js.clear();
    AiLessonScreen.debugJs = js.add;
    AiLessonScreen.debugWebOverride = (url) => const ColoredBox(key: ValueKey('ail_web_stub'), color: kAiLessonBg);
  });
  tearDown(() {
    AiLessonScreen.debugWebOverride = null;
    AiLessonScreen.debugJs = null;
    Flavor.debugOverride = null;
  });

  test('गेट चालू (निदेशक 20 दिसं): kAitGateEnabled डिफ़ॉल्ट true', () => expect(kAitGateEnabled, isTrue));

  group('खोल के नियम', () {
    test('URL: केवल पाठ का स्थानीय फ़ोल्डर', () {
      expect(aiLessonUrl(), 'file:///android_asset/flutter_assets/assets/ai_lesson/site/index.html');
      expect(aiLessonUrlIsLocal(aiLessonUrl()), isTrue);
      expect(aiLessonUrlIsLocal('file:///android_asset/flutter_assets/assets/ai_lesson/site/audio/i1.mp3'), isTrue);
      expect(aiLessonUrlIsLocal('about:blank'), isTrue);
      for (final u in [
        'https://fonts.googleapis.com/css2?family=Kalam',
        'https://claude.ai/x',
        'file:///android_asset/flutter_assets/assets/mindmap/www/index.html',
        'file:///android_asset/flutter_assets/assets/ai_lesson/site/../../content/x.json',
        'file:///data/data/in.oprep.app/shared_prefs/x.xml',
        'javascript:alert(1)',
        'intent://x#Intent;end',
      ]) {
        expect(aiLessonUrlIsLocal(u), isFalse, reason: u);
      }
      expect(aiLessonUrlIsExternal('https://wa.me/91'), isTrue);
      expect(aiLessonUrlIsExternal('javascript:alert(1)'), isFalse);
      expect(aiLessonUrlIsExternal('file:///sdcard/a.html'), isFalse);
    });

    test('back: alfaBack का true (bool/"true") = अंदर संभाला; बाकी = स्क्रीन बंद', () {
      expect(aiLessonBackHandled(true), isTrue);
      expect(aiLessonBackHandled('true'), isTrue);
      for (final v in [false, 'false', null, 'null']) {
        expect(aiLessonBackHandled(v), isFalse);
      }
    });

    test('JS संदेश', () {
      expect(parseAiLessonMessage('{"t":"ask","id":3,"q":" 240 का 15%? ","d":3}'), (type: 'ask', id: 3, text: '240 का 15%?', depth: 3));
      expect(parseAiLessonMessage('{"t":"ask","id":1,"q":"x","d":9}')!.depth, 3);
      expect(parseAiLessonMessage('{"t":"say","id":2,"text":"नमस्ते।"}'), (type: 'say', id: 2, text: 'नमस्ते।', depth: 0));
      expect(parseAiLessonMessage('{"t":"hush"}')!.type, 'hush');
      expect(parseAiLessonMessage('{"t":"recharge"}')!.type, 'recharge');
      expect(parseAiLessonMessage('{"t":"url","u":"https://t.me/x"}')!.text, 'https://t.me/x');
      for (final bad in ['{"t":"ask","id":0,"q":"x"}', '{"t":"ask","id":1,"q":"  "}', '{"t":"say","text":"x"}', '{"t":"zzz"}', 'nope', '[1]']) {
        expect(parseAiLessonMessage(bad), isNull, reason: bad);
      }
    });

    test('शिम: पैकेज के अपने हुक (__ask, __S, speechSynthesis) से — QMAX नहीं छूता, पैकेज-फ़ाइल नहीं', () {
      final j = aiLessonShimJs(left: 4, total: 5, direct: true);
      expect(j, contains('$kAiLessonChannel.postMessage'));
      expect(j, contains("window.__ask(q, relay(q))"));
      expect(j, contains("closest('#send')"));
      expect(j, contains('e.stopImmediatePropagation()'));
      expect(j, contains("Object.defineProperty(window, 'speechSynthesis'"));
      expect(j, contains("typeof window.alfaBack !== 'function'"));
      expect(j, contains('left: 4, total: 5, direct: true'));
      expect(j, contains('window.__oprepPause'));
      expect(j, isNot(contains('QMAX')));
      expect(aiLessonShimJs(left: 0, total: 5, direct: false), contains('direct: false'));
    });

    test('रिले-उत्तर → पाठ का रूप {speak, board ≤4, mark, offtopic}', () {
      final a = aiLessonAnswer(AitResult(200, _answer()));
      expect(a.code, '');
      final ok = a.ok!;
      expect(ok['board'], ['5% = 24 ÷ 2 = 12', '15% = 24 + 12 = 36', '= 36', 'उत्तर = 36']);
      expect(ok['speak'], 'पहले दस प्रतिशत, यानी चौबीस। पाँच प्रतिशत उसका आधा, बारह। दोनों जोड़ो। यही उत्तर। उत्तर है छत्तीस।');
      expect(ok['mark'], isEmpty);
      expect(ok['offtopic'], isFalse);
      final off = aiLessonAnswer(const AitResult(200, {
        'kind': 'offtopic',
        'hints': [
          {'say': 'यह प्रतिशत का पाठ है।'},
        ],
      })).ok!;
      expect(off['offtopic'], isTrue);
      expect(off['speak'], 'यह प्रतिशत का पाठ है।');
      final cl = aiLessonAnswer(const AitResult(200, {
        'kind': 'clarify',
        'ask': 'किस विषय का सवाल है?',
        'options': ['गणित', 'तर्क'],
      })).ok!;
      expect(cl['board'], ['किस विषय का सवाल है?', 'गणित / तर्क']);
      // लंबा जवाब वाक्य की सीमा पर कटे
      final long = aiLessonAnswer(AitResult(200, {
        'kind': 'answer',
        'steps': [
          for (var i = 0; i < 30; i++) {'say': 'यह कदम नंबर $i का लंबा वाक्य है।', 'board': ['x']},
        ],
      })).ok!;
      expect((long['speak'] as String).length, lessThanOrEqualTo(680));
      expect(long['speak'] as String, endsWith('।'));
      expect(aiLessonAnswer(const AitResult(429)).code, 'rate_limited');
      expect(aiLessonAnswer(const AitResult(402, {'need': 'refill'})).code, 'quota');
      expect(aiLessonAnswer(const AitResult(-1)).code, 'off');
      expect(aiLessonAnswer(const AitResult(0)).code, 'error');
      expect(aiLessonAnswer(const AitResult(200, {'kind': 'answer'})).code, 'error');
    });

    test('डाउट-बैटरी: रोज़ 5 मुफ़्त + रिचार्ज', () {
      expect(aiLessonQuota(null), (5, 5));
      expect(aiLessonQuota(const AitQuota(freeLeft: 3)), (3, 5));
      expect(aiLessonQuota(const AitQuota(freeLeft: 0, paidLeft: 25)), (25, 30));
    });

    test('स्तर → रिले ctx', () {
      expect(aiLessonCtx(1)['level'], 'तेज़');
      expect(aiLessonCtx(2)['topic'], contains('प्रतिशत'));
      expect(aiLessonCtx(3)['level'], startsWith('कमज़ोर'));
    });
  });

  group('असेट (पैकेज अपरिवर्तित)', () {
    test('pubspec में तीनों फ़ोल्डर', () {
      final y = File('pubspec.yaml').readAsStringSync();
      for (final d in ['assets/ai_lesson/site/', 'assets/ai_lesson/site/audio/', 'assets/ai_lesson/site/real/']) {
        expect(y, contains('    - $d\n'), reason: d);
      }
    });

    test('हर असेट-फ़ाइल bundle में (55 mp3 सहित), FLOW की हर आवाज़-क्लिप मौजूद, app.js में शिम के हुक', () async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final listed = manifest.listAssets().where((a) => a.startsWith('assets/ai_lesson/')).toSet();
      final onDisk = Directory('assets/ai_lesson/site').listSync(recursive: true).whereType<File>().map((f) => f.path.replaceAll('\\', '/')).toSet();
      expect(listed, onDisk, reason: 'हर उप-फ़ोल्डर pubspec में हो');
      expect(listed.where((a) => a.endsWith('.mp3')).length, 55);
      for (final f in onDisk) {
        expect((await rootBundle.load(f)).lengthInBytes, File(f).lengthSync(), reason: f);
      }
      final html = await rootBundle.loadString(kAiLessonAsset);
      expect(html, contains('src="app.js"'));
      expect(html, contains('real/wave_loop.mp4'));
      final flow = RegExp(r'<script type="application/json" id="FLOW">(.*?)</script>', dotAll: true).firstMatch(html)!.group(1)!;
      final durs = (jsonDecode(flow) as Map)['durs'] as Map;
      for (final k in durs.keys) {
        expect(listed, contains('assets/ai_lesson/site/audio/$k.mp3'), reason: k);
      }
      // शिम इन्हीं पर टिका है — पैकेज बदले तो यह टेस्ट बताए
      final app = await rootBundle.loadString('assets/ai_lesson/site/app.js');
      for (final hook in [
        'window.__ask = (q, r) => { sample = {json: async () => r};',
        'window.__S = S;',
        'trkUI, limUI}',
        r"$('send').onclick = send;",
        'speechSynthesis.getVoices()',
        'new SpeechSynthesisUtterance(',
        'const QMAX = 35;',
        r"$('pp').onclick = toggle;",
      ]) {
        expect(app, contains(hook), reason: hook);
      }
      expect(app, isNot(contains('alfaBack')), reason: 'पैकेज में alfaBack नहीं — शिम का छोटा alfaBack');
    });

    test('मूल पैकेज से बाइट-दर-बाइट मिलान (मूल फ़ोल्डर उपलब्ध हो तब)', () {
      final orig = Directory('/mnt/project-files/ai_tutor/v2.6/site');
      if (!orig.existsSync()) return;
      final a = orig.listSync(recursive: true).whereType<File>().map((f) => f.path.substring(orig.path.length)).toSet();
      final b = Directory('assets/ai_lesson/site').listSync(recursive: true).whereType<File>().map((f) => f.path.substring('assets/ai_lesson/site'.length)).toSet();
      expect(b, a);
      for (final p in a) {
        expect(File('assets/ai_lesson/site$p').readAsBytesSync(), File('${orig.path}$p').readAsBytesSync(), reason: p);
      }
    });
  });

  group('AI टीचर पन्ने से प्रवेश + डाउट-जोड़', () {
    for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
      testWidgets('$lang $w: "पाठ सुनो" पट्टी → पाठ-स्क्रीन (स्थानीय URL), back पर वापस', (t) async {
        _phone(t, w: w);
        final r = _Relay();
        final st = await seeded(t, lang: lang, onboarded: false);
        await t.runAsync(() => st.store.prefs.setString(AitKeys.mode, 'fast'));
        String? opened;
        AiLessonScreen.debugWebOverride = (url) {
          opened = url;
          return const ColoredBox(key: ValueKey('ail_web_stub'), color: kAiLessonBg);
        };
        await t.pumpWidget(app(st, AiTeacherScreen(http: r.call, appId: 'ABCD2345')));
        await _pump(t);
        expect(_k('ait_lesson'), findsOneWidget);
        expect(find.text(st.s.t('ail_strip')), findsOneWidget);
        expect(find.text(st.s.t('ail_strip_s')), findsOneWidget);
        expect(t.getSize(_k('ait_lesson')).height, greaterThanOrEqualTo(48));
        expect(t.takeException(), isNull);
        await loadImages(t);
        await _pump(t, 2);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/v25_lesson/entry_${lang}_${w.toInt()}.png'));
        await t.tap(_k('ait_lesson'));
        await _pump(t, 10);
        expect(find.byType(AiLessonScreen), findsOneWidget);
        expect(_k('ail_web_stub'), findsOneWidget);
        expect(opened, aiLessonUrl());
        // back (WebView नहीं → alfaBack नहीं चला → स्क्रीन बंद), AI टीचर पन्ना वापस
        await t.binding.handlePopRoute();
        await _pump(t, 10);
        expect(find.byType(AiLessonScreen), findsNothing);
        expect(_k('ait_lesson'), findsOneWidget);
        await teardown(t);
      });
    }

    Future<(AiLessonScreenState, _Relay)> openLesson(WidgetTester t, {_Relay? relay}) async {
      _phone(t);
      final r = relay ?? _Relay();
      final st = await seeded(t, lang: 'hi', onboarded: false);
      await t.pumpWidget(app(st, AiLessonScreen(http: r.call, appId: 'ABCD2345')));
      await _pump(t);
      final s = t.state<AiLessonScreenState>(find.byType(AiLessonScreen));
      await t.runAsync(s.debugPageFinished);
      await _pump(t);
      return (s, r);
    }

    testWidgets('पेज लोड → शिम; /quota → असली गिनती; डाउट → रिले → __oprepAns + __oprepQuota', (t) async {
      final r = _Relay()
        ..quota = {'free_left': 3, 'paid_left': 0, 'paid_expires': null}
        ..asks.add((200, _answer(free: 2)));
      final (s, _) = await openLesson(t, relay: r);
      expect(js.where((j) => j.contains('__oprepLesson')).length, 1, reason: 'शिम एक बार');
      // /quota शिम से पहले या बाद — दोनों में असली गिनती पहुँचे
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.runAsync(s.debugPageFinished);
      expect(js.any((j) => j.contains('left: 3, total: 5') || j.contains('__oprepQuota(3, 5)')), isTrue);
      js.clear();
      await t.runAsync(() => s.handleMessage('{"t":"ask","id":7,"q":"240 का 15% कैसे?","d":3}'));
      final body = r.askBodies.single;
      expect(body['q'], '240 का 15% कैसे?');
      expect(body['mode'], 'slow');
      expect(body['teacher'], 'r');
      expect(body['lang'], 'hi');
      expect((body['ctx'] as Map)['topic'], contains('प्रतिशत'));
      final ans = js.firstWhere((j) => j.contains('__oprepAns(7,'));
      expect(ans, contains('"speak":"पहले दस प्रतिशत'));
      expect(ans, contains('"उत्तर = 36"'));
      expect(js, contains('window.__oprepQuota && window.__oprepQuota(2, 5)'));
      await teardown(t);
    });

    testWidgets('विफलता: 429 → rate_limited; 402 (direct) → रिचार्ज पन्ना; 402 (Play) → केवल कोड', (t) async {
      Flavor.debugOverride = Flavor.direct;
      final r = _Relay()
        ..asks.add((429, {}))
        ..asks.add((402, {
          'need': 'refill',
          'quota': {'free_left': 0, 'paid_left': 0},
        }));
      final (s, _) = await openLesson(t, relay: r);
      js.clear();
      await t.runAsync(() => s.handleMessage('{"t":"ask","id":1,"q":"क","d":2}'));
      expect(js, contains('window.__oprepAns && window.__oprepAns(1, null, "rate_limited")'));
      // 402: रिचार्ज पन्ना push होता है (Future पन्ना बंद होने तक चलता है) — नक़ली रिले में असली IO नहीं, pump काफ़ी
      unawaited(s.handleMessage('{"t":"ask","id":2,"q":"ख","d":2}'));
      await _pump(t, 12);
      expect(js, contains('window.__oprepAns && window.__oprepAns(2, null, "quota")'));
      expect(js, contains('window.__oprepQuota && window.__oprepQuota(0, 5)'));
      expect(find.byType(AitRechargeScreen), findsOneWidget);
      await t.binding.handlePopRoute();
      await _pump(t, 10);
      expect(find.byType(AiLessonScreen), findsOneWidget);
      // Play: रिचार्ज पन्ना नहीं
      Flavor.debugOverride = Flavor.oprep;
      await s.handleMessage('{"t":"recharge"}');
      await _pump(t);
      expect(find.byType(AitRechargeScreen), findsNothing);
      await teardown(t);
    });

    testWidgets('आवाज़: say → फ़ोन TTS पुरुष (सर), पूरा होने पर __oprepSaid; पुरुष आवाज़ न हो तो false; hush → stop', (t) async {
      final (s, _) = await openLesson(t);
      js.clear();
      await t.runAsync(() => s.handleMessage('{"t":"say","id":4,"text":"पहले दस प्रतिशत।"}'));
      expect(speaker.said.single, ('पहले दस प्रतिशत।', 'hi'));
      expect(speaker.voices.single, 'm');
      expect(js, contains('window.__oprepSaid && window.__oprepSaid(4, true)'));
      speaker.missing.add('m');
      await t.runAsync(() => s.handleMessage('{"t":"say","id":5,"text":"दूसरा।"}'));
      expect(js, contains('window.__oprepSaid && window.__oprepSaid(5, false)'));
      final stops = speaker.stops;
      await t.runAsync(() => s.handleMessage('{"t":"hush"}'));
      expect(speaker.stops, stops + 1);
      await teardown(t);
    });
  });
}
