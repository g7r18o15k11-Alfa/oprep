// साझा ढाँचा (निदेशक, दूसरा फ़ीडबैक भाग 2 — "स्थायी नियम" 1 और 7): हर मुख्य टैब पर एक जैसा ऊपरी हिस्सा —
// PlayerBar (☰ · षट्कोण-अवतार · "लेवल N" · नाम · ID · रैंक · सिक्के) → बड़ा बीच का PageTitle → PageToolsRow।
// 320×640 पर ऊपरी हिस्सा < 150 dp, कुछ कटे/चढ़े नहीं; टैब-नाम: आज की पढ़ाई · स्टडी एरिया · सेल्फ़ स्टडी रूम ·
// कम्युनिटी · लीडर बोर्ड · प्रोग्रेस रिपोर्ट; साइड पैनल का बैज भी वही साझा PlayerBadge (large)।
// चलाएँ: flutter test test/s_shell_test.dart   (goldens: --update-goldens → test/goldens/s_shell/, gitignored)
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/player/player.dart';

import 'screens_test.dart' show seeded, app, settle, teardown, loadImages;
import 'support/test_fonts.dart';

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
  await loadAppFonts(); // समीक्षा 13: सारे ऐप-फ़ॉन्ट (□ न आए)
  await loadHandFonts();
}

void _phone(WidgetTester t, {double w = 360, double h = 640}) {
  addTearDown(t.view.reset);
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Finder _k(String k) => find.byKey(ValueKey(k));

Future<void> _shot(WidgetTester t, String name) async {
  await loadImages(t);
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/s_shell/$name.png'));
}

/// Google से जुड़ा खाता (यूज़र नेम के साथ) — ID-पट्टी दिखे
Future<AppState> _shell(WidgetTester t, {String lang = 'hi', double w = 360, double h = 640}) async {
  _phone(t, w: w, h: h);
  final st = await seeded(t, lang: lang, cloud: (c) => CloudService(store: MemoryDocStore(now: c.now), auth: MemoryAuth(nextUid: 'u1')));
  await t.runAsync(() async {
    await st.cloud.signIn();
    await st.cloud.createAccount('aarav_bihar');
  });
  await t.pumpWidget(app(st, const HomeShell()));
  await settle(t);
  return st;
}

const _titles = {
  'hi': ['आज की पढ़ाई', 'स्टडी एरिया', 'सेल्फ़ स्टडी रूम', 'कम्युनिटी', 'प्रोग्रेस रिपोर्ट', 'लीडर बोर्ड'],
  'en': ["Today's Study", 'Study Area', 'Self Study Room', 'Community', 'Progress Report', 'Leader Board'],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('oprep/device'),
      (call) async => call.method == 'simCountry' ? 'in' : true,
    );
    await _fonts();
  });
  setUp(AppDrawer.resetSections);

  for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
    testWidgets('हर टैब ("आज" बिना शीर्षक): PlayerBar → PageTitle → औज़ार-पंक्ति, एक जैसे, $lang ${w.toInt()}', (t) async {
      final st = await _shell(t, lang: lang, w: w);
      expect(st.cloud.username, 'aarav_bihar');
      for (final i in [1, 2, 3, 5, 4]) {
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(i);
        await settle(t);
        expect(t.takeException(), isNull, reason: 'tab $i');
        // एक ही PlayerBar, एक ही शीर्षक (पन्ना अपना दूसरा ☰/नाम/सिक्का नहीं दिखाता)
        expect(find.byType(PlayerBar), findsOneWidget, reason: 'tab $i');
        expect(_k('menu_button').hitTestable(), findsOneWidget, reason: 'tab $i ☰');
        expect(_k('home_username').hitTestable(), findsOneWidget, reason: 'tab $i ID');
        expect(find.descendant(of: find.byType(PlayerBar), matching: find.text(st.s.t('ga_id').replaceAll('{u}', '@aarav_bihar'))), findsOneWidget);
        expect(find.descendant(of: find.byType(PlayerBar), matching: find.text(st.s.f('plb_level', {'n': st.coins.levelIndex + 1}))), findsOneWidget, reason: 'tab $i लेवल');
        final title = t.widget<Text>(_k('tab_title'));
        expect(title.data, _titles[lang]![i], reason: 'tab $i');
        // शीर्षक पूरा, बीच में
        final tr = t.getRect(_k('tab_title'));
        expect((tr.center.dx - w / 2).abs(), lessThan(2), reason: 'tab $i बीच में');
        final rt = t.widget<RichText>(find.descendant(of: _k('tab_title'), matching: find.byType(RichText)).first);
        final tp = TextPainter(text: rt.text, textDirection: TextDirection.ltr, maxLines: 1, textScaler: rt.textScaler)..layout(maxWidth: tr.width + .5);
        expect(tp.didExceedMaxLines, isFalse, reason: 'tab $i शीर्षक कटा');
        // ऊपरी हिस्से का ऊँचाई-बजट: < 150 dp (सामग्री को जगह)
        final tools = t.getRect(_k('page_tools'));
        expect(tools.bottom, lessThan(150), reason: 'tab $i ऊँचाई-बजट');
        // औज़ार शीर्षक के नीचे की पंक्ति में (बग़ल में नहीं), आपस में नहीं चढ़े, स्क्रीन में पूरे
        final pageTitle = t.getRect(find.byKey(ValueKey('page_title_$i')));
        final bell = t.getRect(_k('notify_bell').hitTestable().first);
        final chip = t.getRect(_k('lang_chip').hitTestable().first);
        final ai = t.getRect(find.descendant(of: _k('page_tools'), matching: _k(i == 1 ? 'notify_bell' : 'ai_teacher_btn')));
        final voice = t.getRect(find.descendant(of: _k('page_tools'), matching: _k('voice_replay')));
        for (final r in [bell, chip, ai, voice]) {
          expect(r.top, greaterThanOrEqualTo(t.getRect(_k('page_title')).bottom - .5), reason: 'tab $i: औज़ार शीर्षक के नीचे');
          expect(r.left, greaterThanOrEqualTo(0), reason: 'tab $i');
          expect(r.right, lessThanOrEqualTo(w + .5), reason: 'tab $i');
        }
        if (i != 1) expect(ai.overlaps(bell.deflate(1)), isFalse, reason: 'tab $i');
        expect(voice.overlaps(ai.deflate(1)), isFalse, reason: 'tab $i');
        expect(pageTitle.top, greaterThanOrEqualTo(t.getRect(find.byType(PlayerBar)).bottom), reason: 'tab $i क्रम');
        // ☰ सचमुच मेनू खोलता है (पहले टैब पर एक बार)
        await _shot(t, 'tab${i}_${lang}_${w.toInt()}');
      }
      await teardown(t);
    });
  }

  testWidgets('☰ मेनू खोलता है; बैज छूने पर प्रोफ़ाइल; साइड पैनल में वही साझा PlayerBadge (large)', (t) async {
    final st = await _shell(t);
    await t.tap(_k('menu_button').hitTestable());
    await settle(t);
    expect(find.byType(AppDrawer), findsOneWidget);
    final badge = find.descendant(of: find.byType(AppDrawer), matching: find.byType(PlayerBadge));
    expect(badge, findsOneWidget);
    expect(t.widget<PlayerBadge>(badge).size, PlayerBadgeSize.large);
    expect(find.descendant(of: badge, matching: find.text(st.s.f('plb_level', {'n': st.coins.levelIndex + 1}))), findsOneWidget);
    expect(find.descendant(of: badge, matching: find.text(st.coins.levelNameIn('hi'))), findsOneWidget);
    expect(_k('drawer_id'), findsOneWidget);
    await _shot(t, 'drawer_hi_360');
    await teardown(t);
  });

  testWidgets('बैज छूने पर "मेरी प्रोफ़ाइल"', (t) async {
    await _shell(t);
    await t.tap(_k('home_avatar').hitTestable());
    await settle(t);
    expect(find.byType(PlayerBar).hitTestable(), findsNothing, reason: 'प्रोफ़ाइल पन्ना ऊपर खुला');
    await teardown(t);
  });

  testWidgets('PlayerBadge: 3 आकार × रैंक (ब्रॉन्ज़/गोल्ड/OP लीजेंड), दूसरे खिलाड़ी का बैज (लीडरबोर्ड/दोस्त/सार्वजनिक प्रोफ़ाइल)', (t) async {
    _phone(t, w: 360, h: 760);
    final st = await seeded(t);
    const rows = [
      BoardRow(uid: 'a', username: 'neha_2026', level: 0, coins: 120, rank: 7),
      BoardRow(uid: 'b', username: 'rahul_bpsc_topper_long_name', level: 2, coins: 2450, rank: 2),
      BoardRow(uid: 'c', username: 'priya', level: 7, coins: 98000, rank: 1),
    ];
    await t.pumpWidget(app(
        st,
        Scaffold(
          backgroundColor: C.bg,
          body: SingleChildScrollView(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            PlayerBadge(data: PlayerBadgeData.me(st), size: PlayerBadgeSize.large),
            const SizedBox(height: 10),
            for (final s in PlayerBadgeSize.values)
              for (final r in rows)
                Padding(padding: const EdgeInsets.only(bottom: 8), child: PlayerBadge(data: PlayerBadgeData.fromBoardRow(r), size: s)),
            PlayerBadge(data: PlayerBadgeData.fromFriendRow(const FriendRow(uid: 'f', username: 'dost_1', status: 'ok'), level: 3), size: PlayerBadgeSize.small),
          ])),
        )));
    await settle(t);
    expect(t.takeException(), isNull);
    // रैंक के नाम और "लेवल N" लेवल-तालिका से
    expect(find.text('OP लीजेंड'), findsNWidgets(3));
    expect(find.text('लेवल 8'), findsNWidgets(2)); // large + medium (small में "LV 8")
    expect(find.text('LV 8'), findsOneWidget);
    expect(find.text('प्लैटिनम'), findsOneWidget);
    await _shot(t, 'badges_hi_360');
    await teardown(t);
  });
}
