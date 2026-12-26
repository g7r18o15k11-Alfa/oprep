// खंड I (फ़ोन-जाँच 3, लहर 2): माइंड मैप WebView — खोल के नियम, असेट, साइड पैनल प्रवेश + proof-चित्र
// चलाएँ: flutter test test/i_mindmap_test.dart  (चित्र: --update-goldens → test/goldens/i_mindmap/)
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/screens/mind_map.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/common.dart' show navigatorKey;

import 'screens_test.dart' show seeded, app, settle, teardown;
import 'support/test_fonts.dart';

void _phone(WidgetTester t, {double w = 360, double h = 640}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Finder _drawerScroll() => find.descendant(of: find.byKey(const ValueKey('drawer_list')), matching: find.byType(Scrollable)).first;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), (call) async => false);
    await loadAppFonts();
  });
  setUp(() => RecordingController.instance = RecordingController(port: FakeRecorderPort()));
  tearDown(() => MindMapScreen.debugWebOverride = null);

  group('खोल के नियम', () {
    test('URL: केवल स्थानीय असेट, ?pro= ऐप के प्रो-स्टेटस से', () {
      expect(mindMapUrl(pro: true), 'file:///android_asset/flutter_assets/assets/mindmap/www/index.html?pro=1');
      expect(mindMapUrl(pro: false), endsWith('index.html?pro=0'));
      expect(mindMapUrlIsLocal(mindMapUrl(pro: false)), isTrue);
      expect(mindMapUrlIsLocal('file:///android_asset/flutter_assets/assets/mindmap/www/index.html#x'), isTrue);
      expect(mindMapUrlIsLocal('about:blank'), isTrue);
    });

    test('बाहरी साइट / दूसरी फ़ाइलें WebView में नहीं', () {
      for (final u in [
        'https://www.alfaacademy.in',
        'http://example.com/x',
        'https://wa.me/919955150786?text=hi',
        'file:///android_asset/flutter_assets/assets/content/x.json',
        'file:///android_asset/flutter_assets/assets/mindmap/www/../../content/x.json',
        'file:///data/data/in.oprep.app/shared_prefs/x.xml',
        'javascript:alert(1)',
        'intent://scan#Intent;end',
        'content://x/y',
      ]) {
        expect(mindMapUrlIsLocal(u), isFalse, reason: u);
      }
    });

    test('बाहरी ऐप में केवल http(s)/WhatsApp/Telegram/फ़ोन/मेल', () {
      expect(mindMapUrlIsExternal('https://t.me/alfaacademykne'), isTrue);
      expect(mindMapUrlIsExternal('https://wa.me/91?text=a'), isTrue);
      expect(mindMapUrlIsExternal('https://form.jotform.com/263491494974069'), isTrue);
      expect(mindMapUrlIsExternal('tel:9955150786'), isTrue);
      expect(mindMapUrlIsExternal('javascript:alert(1)'), isFalse);
      expect(mindMapUrlIsExternal('intent://x#Intent;end'), isFalse);
      expect(mindMapUrlIsExternal('file:///sdcard/a.html'), isFalse);
      expect(mindMapUrlIsExternal('https://'), isFalse);
    });

    test('back: alfaBack का true (bool या "true") = अंदर पीछे; बाकी = स्क्रीन बंद', () {
      expect(mindMapBackHandled(true), isTrue);
      expect(mindMapBackHandled('true'), isTrue);
      expect(mindMapBackHandled(false), isFalse);
      expect(mindMapBackHandled('false'), isFalse);
      expect(mindMapBackHandled(null), isFalse);
      expect(mindMapBackHandled('null'), isFalse);
    });

    test('JS चैनल संदेश', () {
      expect(parseMindMapMessage('{"t":"url","u":"https://t.me/x"}'), (type: 'url', url: 'https://t.me/x', light: false));
      expect(parseMindMapMessage('{"t":"unlock"}'), (type: 'unlock', url: null, light: false));
      // खंड M: Android.setBars (दिन/रात) → ऊपर-नीचे की पट्टियाँ
      expect(parseMindMapMessage('{"t":"bars","l":true}'), (type: 'bars', url: null, light: true));
      expect(parseMindMapMessage('{"t":"bars","l":false}'), (type: 'bars', url: null, light: false));
      expect(parseMindMapMessage('{"t":"url"}'), isNull);
      expect(parseMindMapMessage('nope'), isNull);
      expect(parseMindMapMessage('[1]'), isNull);
    });

    test('शिम: Android.openUrl चैनल से; ?pro=0 में माइंड मैप का अपना कोड-पन्ना (#unl) OPrep के प्रीमियम पर', () {
      final free = mindMapShimJs(pro: false), pro = mindMapShimJs(pro: true);
      expect(free, contains('window.Android.openUrl'));
      expect(free, contains('$kMindMapChannel.postMessage'));
      expect(free, contains("getElementById('unl')"));
      expect(pro, contains('window.Android.openUrl'));
      expect(pro, isNot(contains("getElementById('unl')")));
      // खंड M: मूल खोल का Android.setBars भी, और शिम लगते ही मौजूदा थीम बताए (setTheme शिम से पहले चल चुका होता है)
      for (final j in [free, pro]) {
        expect(j, contains('window.Android.setBars'));
        expect(j, contains("post({t:'bars', l:document.body.classList.contains('light')})"));
      }
    });
  });

  group('असेट (पैकेज अपरिवर्तित)', () {
    test('pubspec में तीनों फ़ोल्डर', () {
      final y = File('pubspec.yaml').readAsStringSync();
      for (final d in ['assets/mindmap/www/', 'assets/mindmap/www/fonts/', 'assets/mindmap/www/img/']) {
        expect(y, contains('    - $d\n'), reason: d);
      }
    });

    test('index.html जिन फ़ाइलों को बुलाता है वे bundle में हैं; हर असेट-फ़ाइल bundle में', () async {
      final html = await rootBundle.loadString(kMindMapAsset);
      expect(html, contains('src="app.js"'));
      for (final f in ['app.js', 'data.js', 'style.css', 'fonts/fonts.css', 'img/alfa-white.png', 'img/alfa-navy.png']) {
        expect((await rootBundle.load('assets/mindmap/www/$f')).lengthInBytes, greaterThan(0), reason: f);
      }
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final listed = manifest.listAssets().where((a) => a.startsWith('assets/mindmap/')).toSet();
      final onDisk = Directory('assets/mindmap/www').listSync(recursive: true).whereType<File>().map((f) => f.path.replaceAll('\\', '/')).toSet();
      expect(listed, onDisk, reason: 'हर उप-फ़ोल्डर pubspec में हो');
      // app.js खोल से यही नाम माँगता है
      final js = await rootBundle.loadString('assets/mindmap/www/app.js');
      expect(js, contains('Android.openUrl'));
      expect(js, contains('window.alfaBack'));
      expect(js, contains('get("pro")'));
    });
  });

  group('साइड पैनल प्रवेश', () {
    for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
      testWidgets('$lang $w: "माइंड मैप" पंक्ति दिखे, छूने पर माइंड मैप स्क्रीन (स्थानीय URL), back पर बंद', (t) async {
        _phone(t, w: w);
        AppDrawer.openAll();
        String? opened;
        MindMapScreen.debugWebOverride = (url) {
          opened = url;
          return const ColoredBox(key: ValueKey('mm_web_stub'), color: Color(0xFF040A1C));
        };
        final st = await seeded(t, lang: lang);
        await t.pumpWidget(app(st, const HomeShell()));
        await settle(t);
        final shell = t.state<HomeShellState>(find.byType(HomeShell));
        shell.openMenu();
        await settle(t);
        final f = find.byKey(const ValueKey('dr_mindmap'));
        await t.scrollUntilVisible(f, 150, scrollable: _drawerScroll());
        await t.pump();
        final c = Scrollable.ensureVisible(t.element(f), alignment: .5);
        await t.pump();
        await c;
        await settle(t);
        expect(find.descendant(of: f, matching: find.text(st.s.t('mm_dr_title'))), findsOneWidget);
        // Play/Debug build: प्रीमियम-तंत्र बंद = सब खुला
        expect(Premium.instance.active(), isTrue);
        expect(find.descendant(of: f, matching: find.text(st.s.t('mm_dr_s'))), findsOneWidget);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/i_mindmap/drawer_${lang}_${w.toInt()}.png'));
        await t.tap(f);
        await settle(t);
        expect(t.takeException(), isNull);
        expect(find.byType(MindMapScreen), findsOneWidget);
        expect(find.byKey(const ValueKey('mm_web_stub')), findsOneWidget);
        expect(opened, mindMapUrl(pro: true));
        // निदेशक (20 दिसं): हर माइंड मैप पन्ने के ऊपर शीर्षक
        expect(find.descendant(of: find.byKey(const ValueKey('mm_title')), matching: find.text(st.s.t('mm_title'))), findsOneWidget);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/i_mindmap/screen_${lang}_${w.toInt()}.png'));
        // back (WebView नहीं → alfaBack नहीं चला → स्क्रीन बंद)
        await t.binding.handlePopRoute();
        await settle(t);
        expect(find.byType(MindMapScreen), findsNothing);
        navigatorKey.currentState?.popUntil((r) => r.isFirst);
        await settle(t);
        await teardown(t);
      });
    }
  });
}
