// खंड SB_studybot_slot: ALFA Study Bot 🤖 WebView — खोल के नियम, लोकल सर्वर, असेट-मिलान, साइड पैनल (AI टीचर के बग़ल में),
// पढ़ाई टैब का कार्ड + proof-चित्र।
// चलाएँ: flutter test test/study_bot_slot_test.dart  (चित्र: --update-goldens → test/goldens/SB_slot/)
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/study_bot.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/common.dart' show navigatorKey;

import 'screens_test.dart' show seeded, app, settle, teardown;
import 'support/test_fonts.dart';

void _phone(WidgetTester t, {double w = 360, double h = 640}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

/// flutter_test हर HttpClient को नकली (400) बना देता है — सर्वर-जाँच के लिए असली client
class _RealHttp extends HttpOverrides {}

Widget _stub(String url, void Function(String) seen) {
  seen(url);
  return const ColoredBox(key: ValueKey('sb_web_stub'), color: kStudyBotBg);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), (call) async => false);
    await loadAppFonts();
  });
  setUp(() => RecordingController.instance = RecordingController(port: FakeRecorderPort()));
  tearDown(() => StudyBotScreen.debugWebOverride = null);

  group('खोल के नियम', () {
    test('URL: केवल 127.0.0.1 का token-पथ', () {
      expect(studyBotUrl(port: 47391, token: 'ab12'), 'http://127.0.0.1:47391/ab12/index.html');
      bool local(String u) => studyBotUrlIsLocal(u, port: 47391, token: 'ab12');
      expect(local('http://127.0.0.1:47391/ab12/index.html'), isTrue);
      expect(local('http://127.0.0.1:47391/ab12/index.html#x'), isTrue);
      expect(local('about:blank'), isTrue);
      for (final u in [
        'http://127.0.0.1:47391/zz99/index.html', // दूसरा token
        'http://127.0.0.1:47392/ab12/index.html', // दूसरा पोर्ट
        'http://localhost:47391/ab12/index.html',
        'https://127.0.0.1:47391/ab12/index.html',
        'http://127.0.0.1:47391/ab12/../x/index.html',
        'http://127.0.0.1:47391/ab12/__oprep/fonts/Mukta-Regular.ttf',
        'https://fonts.googleapis.com/css2?family=Mukta',
        'file:///android_asset/flutter_assets/assets/study_bot/site/index.html',
        'javascript:alert(1)',
        'intent://scan#Intent;end',
      ]) {
        expect(local(u), isFalse, reason: u);
      }
      expect(studyBotUrlIsLocal('http://127.0.0.1:47391/ab12/index.html', port: 47391, token: ''), isFalse);
    });

    test('बाहरी ऐप में केवल http(s)/WhatsApp/Telegram/फ़ोन/मेल — फ़ोन का localhost नहीं', () {
      expect(studyBotUrlIsExternal('https://t.me/alfaacademykne'), isTrue);
      expect(studyBotUrlIsExternal('https://wa.me/91?text=a'), isTrue);
      expect(studyBotUrlIsExternal('tel:9955150786'), isTrue);
      expect(studyBotUrlIsExternal('mailto:help@alfaacademy.in'), isTrue);
      for (final u in ['javascript:alert(1)', 'intent://x#Intent;end', 'file:///sdcard/a.html', 'https://', 'http://127.0.0.1:9/x', 'http://localhost/x', 'content://x/y']) {
        expect(studyBotUrlIsExternal(u), isFalse, reason: u);
      }
    });

    test('सर्वर-पथ: token के भीतर, बिना ../छिपी फ़ाइल; फ़ॉन्ट केवल ऐप के Mukta', () {
      expect(studyBotResolve('/t0k/index.html', 't0k'), (asset: 'assets/study_bot/site/index.html', mime: 'text/html; charset=utf-8'));
      expect(studyBotResolve('/t0k/', 't0k')?.asset, 'assets/study_bot/site/index.html');
      expect(studyBotResolve('/t0k/engine.js', 't0k')?.mime, startsWith('text/javascript'));
      expect(studyBotResolve('/t0k/data/meta.json', 't0k'), (asset: 'assets/study_bot/site/data/meta.json', mime: 'application/json; charset=utf-8'));
      expect(studyBotResolve('/t0k/__oprep/fonts/Mukta-ExtraBold.ttf', 't0k'), (asset: 'assets/fonts/Mukta-ExtraBold.ttf', mime: 'font/ttf'));
      for (final p in [
        '/index.html',
        '/x/index.html',
        '/t0k/../pubspec.yaml',
        '/t0k/%2e%2e/content/x.json',
        '/t0k/data/../../fonts/Mukta-Regular.ttf',
        '/t0k/.env',
        '/t0k/data//meta.json',
        '/t0k/__oprep/fonts/Poppins-Bold.ttf',
        '/t0k/__oprep/x.json',
        '/t0k/README.md',
        '/t0k/app.dart',
        'http://evil/t0k/index.html',
      ]) {
        expect(studyBotResolve(p, 't0k'), isNull, reason: p);
      }
    });

    test('back: alfaBack का true (bool या "true") = अंदर पीछे; बाकी = स्क्रीन बंद', () {
      expect(studyBotBackHandled(true), isTrue);
      expect(studyBotBackHandled('true'), isTrue);
      expect(studyBotBackHandled(false), isFalse);
      expect(studyBotBackHandled('false'), isFalse);
      expect(studyBotBackHandled(null), isFalse);
    });

    test('JS संदेश + शिम', () {
      expect(parseStudyBotUrlMessage('{"t":"url","u":"https://t.me/x"}'), 'https://t.me/x');
      expect(parseStudyBotUrlMessage('{"t":"url"}'), isNull);
      expect(parseStudyBotUrlMessage('nope'), isNull);
      final j = studyBotShimJs();
      expect(j, contains('window.Android.openUrl'));
      expect(j, contains('$kStudyBotChannel.postMessage'));
      expect(j, contains('window.alfaBack'));
      // पैकेज की असली खुली-परतें: शीट (#sheet.on), ☰ पैनल (#app.dopen), सहेजी चैट (#app.replay)
      for (final k in ["'on'", "'dopen'", "'replay'", 'closeSheet', 'closeDrawer', 'closeReplay', '__oprep/fonts/', 'Mukta-Regular.ttf', 'Mukta-SemiBold.ttf', 'Mukta-ExtraBold.ttf']) {
        expect(j, contains(k), reason: k);
      }
    });
  });

  group('असेट (पैकेज अपरिवर्तित)', () {
    test('pubspec में site/ और data/; डिस्क की हर फ़ाइल bundle में (नया उप-फ़ोल्डर = README का निर्देश)', () async {
      final y = File('pubspec.yaml').readAsStringSync();
      final dirs = Directory('assets/study_bot/site').listSync(recursive: true).whereType<Directory>().map((d) => '${d.path.replaceAll('\\', '/')}/').toList()
        ..add('assets/study_bot/site/');
      for (final d in dirs) {
        expect(y, contains('    - $d\n'), reason: 'pubspec.yaml में "$d" जोड़ें (assets/study_bot/README.md)');
      }
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final listed = manifest.listAssets().where((a) => a.startsWith('assets/study_bot/')).toSet();
      final onDisk = Directory('assets/study_bot/site').listSync(recursive: true).whereType<File>().map((f) => f.path.replaceAll('\\', '/')).toSet();
      expect(listed, onDisk, reason: 'हर उप-फ़ोल्डर pubspec में हो');
      for (final f in kStudyBotFonts.values) {
        expect((await rootBundle.load(f)).lengthInBytes, greaterThan(10000), reason: f);
      }
    });

    test('पैकेज जो माँगता है वह मौजूद: index → app.js/engine.js, Worker, data/*.json', () async {
      final html = await rootBundle.loadString(kStudyBotAsset);
      for (final f in RegExp(r'src="([^":]+)"').allMatches(html).map((m) => m.group(1)!)) {
        expect((await rootBundle.load('$kStudyBotRoot$f')).lengthInBytes, greaterThan(0), reason: f);
      }
      final js = await rootBundle.loadString('${kStudyBotRoot}app.js');
      final w = RegExp(r"new Worker\('([^']+)'\)").firstMatch(js);
      expect(w, isNotNull, reason: 'पैकेज Web Worker से बैंक खोलता है (file:// पर नहीं चलता → लोकल सर्वर)');
      expect((await rootBundle.load('$kStudyBotRoot${w!.group(1)}')).lengthInBytes, greaterThan(0));
      final eng = await rootBundle.loadString('${kStudyBotRoot}engine.js');
      expect(eng, contains("loadAll('data/'"));
      final subj = RegExp(r'SUBJ\s*=\s*\[([^\]]*)\]').firstMatch(eng);
      expect(subj, isNotNull);
      final codes = RegExp(r"'([A-Z]+)'").allMatches(subj!.group(1)!).map((m) => m.group(1)!).toList();
      expect(codes, isNotEmpty);
      for (final f in ['meta.json', for (final c in codes) ...['facts_$c.json', 'pyq_$c.json']]) {
        final b = await rootBundle.load('${kStudyBotRoot}data/$f');
        expect(b.lengthInBytes, greaterThan(100), reason: f);
      }
    });
  });

  group('लोकल सर्वर (असली HTTP)', () {
    test('index/engine/data/फ़ॉन्ट 200 + सही प्रकार और लंबाई; ग़लत token/../POST नहीं; release पर बंद', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final srv = StudyBotServer.instance;
        final url = await srv.acquire();
        expect(url.host, '127.0.0.1');
        expect(url.path, endsWith('/index.html'));
        final tok = url.pathSegments.first;
        expect(tok.length, 16);
        expect(srv.owns(url.toString()), isTrue);
        final c = HttpClient();
        Future<(int, String?, List<int>)> get(String path, {String method = 'GET'}) async {
          final q = await c.openUrl(method, url.replace(path: path));
          final r = await q.close();
          final body = await r.fold<List<int>>(<int>[], (a, b) => a..addAll(b));
          return (r.statusCode, r.headers.contentType?.mimeType, body);
        }

        final (s1, m1, b1) = await get('/$tok/index.html');
        expect(s1, 200);
        expect(m1, 'text/html');
        expect(utf8.decode(b1), contains('app.js'));
        final (s2, m2, _) = await get('/$tok/engine.js');
        expect((s2, m2), (200, 'text/javascript'));
        final meta = await rootBundle.load('${kStudyBotRoot}data/meta.json');
        final (s3, m3, b3) = await get('/$tok/data/meta.json');
        expect((s3, m3, b3.length), (200, 'application/json', meta.lengthInBytes));
        expect(jsonDecode(utf8.decode(b3)), contains('total'));
        final (s4, m4, b4) = await get('/$tok/__oprep/fonts/Mukta-Regular.ttf');
        expect((s4, m4), (200, 'font/ttf'));
        expect(b4.length, greaterThan(10000));
        expect((await get('/wrongtoken0000/index.html')).$1, 404);
        expect((await get('/$tok/../pubspec.yaml')).$1, 404);
        expect((await get('/$tok/data/nope.json')).$1, 404);
        expect((await get('/$tok/index.html', method: 'POST')).$1, 405);
        // दूसरी स्क्रीन (जैसे जल्दी-जल्दी दोबारा खोलना) वही सर्वर ले
        final url2 = await srv.acquire();
        expect(url2, url);
        await srv.release();
        expect(srv.running, isTrue);
        await srv.release();
        expect(srv.running, isFalse);
        expect(srv.owns(url.toString()), isFalse);
        c.close(force: true);
        // बंद सर्वर: नया कनेक्शन नहीं बनता
        final c2 = HttpClient();
        await expectLater(c2.getUrl(url).then((q) => q.close()), throwsA(anyOf(isA<SocketException>(), isA<HttpException>())));
        c2.close(force: true);
      }, _RealHttp());
    });
  });

  group('साइड पैनल प्रवेश', () {
    for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0), ('en', 320.0)]) {
      testWidgets('$lang $w: "ALFA Study Bot 🤖" AI टीचर के बग़ल में आधी पट्टी, छूने पर स्क्रीन (शीर्षक + लोकल URL), back पर बंद', (t) async {
        _phone(t, w: w);
        AppDrawer.openAll();
        String? opened;
        StudyBotScreen.debugWebOverride = (url) => _stub(url, (u) => opened = u);
        final st = await seeded(t, lang: lang);
        await t.pumpWidget(app(st, const HomeShell()));
        await settle(t);
        t.state<HomeShellState>(find.byType(HomeShell)).openMenu();
        await settle(t);
        final f = find.byKey(const ValueKey('dr_studybot'));
        expect(f.hitTestable(), findsOneWidget, reason: 'बिना स्क्रॉल के पहली स्क्रीन पर');
        expect(find.descendant(of: f, matching: find.text(st.s.t('lay_part_bot'))), findsOneWidget);
        expect(st.s.t('sb_title'), 'ALFA Study Bot 🤖', reason: 'हर भाषा/जगह एक ही नाम');
        // 25 दिसं (निदेशक): AI स्टडी टीचर | ALFA Study Bot एक ही पट्टी में, आधे-आधे
        final ai = t.getRect(find.byKey(const ValueKey('dr_ai_teacher'))), sb = t.getRect(f);
        expect(sb.top, ai.top);
        expect(sb.left, greaterThan(ai.right));
        expect(sb.width, moreOrLessEquals(ai.width, epsilon: .5));
        expect(sb.height, 44);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/SB_slot/drawer_${lang}_${w.toInt()}.png'));
        await t.tap(f);
        await settle(t);
        expect(t.takeException(), isNull);
        expect(find.byType(StudyBotScreen), findsOneWidget);
        expect(find.byKey(const ValueKey('sb_web_stub')), findsOneWidget);
        expect(opened, studyBotUrl(port: kStudyBotPort, token: 'debug'));
        expect(find.descendant(of: find.byKey(const ValueKey('sb_title')), matching: find.text('ALFA Study Bot 🤖')), findsOneWidget);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/SB_slot/screen_${lang}_${w.toInt()}.png'));
        await t.binding.handlePopRoute();
        await settle(t);
        expect(find.byType(StudyBotScreen), findsNothing);
        navigatorKey.currentState?.popUntil((r) => r.isFirst);
        await settle(t);
        await teardown(t);
      });
    }
  });

  group('पढ़ाई टैब का कार्ड', () {
    for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0), ('en', 320.0)]) {
      testWidgets('$lang $w: सबसे ऊपर, AI टीचर और माइंड मैप वाली पट्टी में 40–46dp, overflow नहीं, छूने पर स्क्रीन', (t) async {
        _phone(t, w: w);
        StudyBotScreen.debugWebOverride = (url) => _stub(url, (_) {});
        final st = await seeded(t, lang: lang);
        await t.pumpWidget(app(st, const HomeShell()));
        await settle(t);
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(1);
        await settle(t);
        final f = find.byKey(const ValueKey('study_studybot'));
        expect(f.hitTestable(), findsOneWidget, reason: 'बिना स्क्रॉल के पहली स्क्रीन पर');
        expect(t.takeException(), isNull, reason: 'कोई overflow नहीं');
        final r = t.getRect(f);
        expect(r.height, inInclusiveRange(40, 46));
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(w));
        // तीनों बटन एक ही पंक्ति में, बराबर; "डाउट" इसी पन्ने पर दोबारा नहीं
        final ai = t.getRect(find.byKey(const ValueKey('study_ai_teacher'))), map = t.getRect(find.byKey(const ValueKey('study_mindmap')));
        expect([ai.top, map.top], everyElement(closeTo(r.top, .5)));
        expect(ai.right < r.left && r.right < map.left, isTrue);
        expect(find.byKey(const ValueKey('ai_teacher_btn')).hitTestable(), findsNothing);
        final exam = t.getRect(find.byKey(const ValueKey('study_exam_badge'))), step1 = t.getRect(find.byKey(const ValueKey('study_step1_box')));
        expect(r.bottom, lessThanOrEqualTo(exam.top + 1), reason: 'परीक्षा की पट्टी से ऊपर');
        expect(exam.width, greaterThan(w * .85), reason: 'परीक्षा की पट्टी पूरी चौड़ाई में');
        expect(r.bottom, lessThanOrEqualTo(step1.top + 1));
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/SB_slot/study_${lang}_${w.toInt()}.png'));
        await t.tap(f);
        await settle(t);
        expect(t.takeException(), isNull);
        expect(find.byType(StudyBotScreen), findsOneWidget);
        navigatorKey.currentState?.popUntil((r) => r.isFirst);
        await settle(t);
        await teardown(t);
      });
    }
  });
}
