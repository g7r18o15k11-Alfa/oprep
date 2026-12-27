// प्रोग्रेस रिपोर्ट (निदेशक, दूसरा फ़ीडबैक भाग 2 — "गेमिंग मोड / कैरेक्टर-शीट"):
// ढहने वाले खंड (केवल छात्र-कार्ड + आज/इस हफ़्ते खुले), 3D पट्टियों की टेबल, क्रमवार उभरना + गिनती चढ़ना, हल्का संगीत
// (पन्ना छोड़ते ही बंद, 🎵 से बंद), स्टडी-टाइम ग्राफ़ (बड़ा "लक्ष्य 4 घंटे", "टैप ए बार" नहीं), कमज़ोर टॉपिक लाल,
// "Fix Mistakes" पट्टी छोटी, शेल का PlayerBar/PageTitle पन्ने में दोहराया नहीं, 320×640 पर कुछ कटा नहीं।
// proof: flutter test --update-goldens test/n_progress_test.dart → test/goldens/n_progress/ (gitignored)
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/screens/arcade.dart' show musicPortOverride, resetGameMusic;
import 'package:oprep/screens/coins_hub.dart';
import 'package:oprep/screens/progress.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/fx/reveal.dart';
import 'package:oprep/widgets/player/player.dart';
import 'package:oprep/widgets/progress/sheet.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show FakeMusicPort;

import 'progress_fx_test.dart' show makeState, Level, host;
import 'screens_test.dart' show app, settle, teardown, loadImages;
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

Finder _k(String k) => find.byKey(ValueKey(k));

void _phone(WidgetTester t, {double w = 360, double h = 640, bool reduce = true}) {
  addTearDown(t.view.reset);
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: reduce);
}

/// शेल में प्रोग्रेस टैब, Google से जुड़ा खाता (ID-पट्टी दिखे)
Future<AppState> _shell(WidgetTester t, {String lang = 'hi', double w = 360, double h = 640, Level level = Level.adv, bool tips = false}) async {
  _phone(t, w: w, h: h);
  ProgressTab.tipsEnabled = tips;
  addTearDown(() => ProgressTab.tipsEnabled = true);
  final st = await makeState(t, lang: lang, level: level, cloud: (c) => CloudService(store: MemoryDocStore(now: c.now), auth: MemoryAuth(nextUid: 'u1')));
  await t.runAsync(() async {
    await st.cloud.signIn();
    await st.cloud.createAccount('aarav_bihar');
  });
  st.streakCelebrated = 1000; // स्ट्रीक-जश्न popup proof को न ढके
  await t.pumpWidget(app(st, const HomeShell()));
  await settle(t);
  t.state<HomeShellState>(find.byType(HomeShell)).setTab(4);
  await settle(t);
  await t.pump(const Duration(seconds: 9)); // सूचनाएँ (toast) हटें
  await settle(t);
  return st;
}

Future<void> _shot(WidgetTester t, String name) async {
  await loadImages(t);
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/n_progress/$name.png'));
}

Finder _list() => find.descendant(of: find.byType(ProgressTab), matching: find.byType(Scrollable)).first;

/// खंड की पट्टी को पन्ने के ऊपर लाओ (proof में पूरा खंड दिखे)
Future<void> _scrollTo(WidgetTester t, String id) async {
  final f = _k('pg_sec_$id');
  if (f.evaluate().isEmpty) {
    t.state<ScrollableState>(_list()).position.jumpTo(0);
    await t.pump();
    if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 200, scrollable: _list());
  }
  final sc = t.state<ScrollableState>(_list());
  final top = t.getRect(find.byType(ProgressTab)).top;
  await t.pump(); // scrollUntilVisible आख़िरी खिसकाव के बाद pump नहीं करता: rect पुराना रहता है
  sc.position.jumpTo((sc.position.pixels + t.getRect(f).top - top - 4).clamp(0.0, sc.position.maxScrollExtent));
  await settle(t);
}

Future<void> _open(WidgetTester t, String id) async {
  await _scrollTo(t, id);
  await t.tap(_k('pg_sec_$id'));
  await settle(t);
}

/// पन्ने के क्रम में: कमज़ोर टॉपिक सबसे ऊपर (निदेशक, 25 दिसं)
const _sections = ['weak', 'today', 'study', 'subjects', 'mock', 'pet'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });

  group('ढाँचा', () {
    for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
      testWidgets('$lang ${w.toInt()}: केवल आज/इस हफ़्ते खुला, बाक़ी बंद; शेल का शीर्षक, पन्ने में दोहराव नहीं; कुछ कटा नहीं', (t) async {
        final st = await _shell(t, lang: lang, w: w);
        expect(t.takeException(), isNull);
        expect(find.byType(PlayerBar), findsOneWidget, reason: 'शेल की एक ही प्लेयर-पट्टी');
        expect(t.widget<Text>(_k('tab_title')).data, st.s.t('plb_t_progress'));
        // छात्र-कार्ड = साझा PlayerBadge (large)
        final badge = t.widget<PlayerBadge>(_k('pg_badge'));
        expect(badge.size, PlayerBadgeSize.large);
        // खंड: today खुला, बाक़ी बंद
        expect(_k('pg_body_weak'), findsOneWidget);
        expect(_k('pg_body_today'), findsOneWidget);
        for (final id in _sections.skip(2)) {
          expect(_k('pg_body_$id'), findsNothing, reason: id);
        }
        // बंद पट्टियाँ — छूने से खुलती हैं
        final sc = t.state<ScrollableState>(find.descendant(of: find.byType(ProgressTab), matching: find.byType(Scrollable)).first);
        sc.position.jumpTo(sc.position.maxScrollExtent);
        await settle(t);
        for (final id in _sections.skip(2)) {
          final r = t.getRect(_k('pg_band_$id'));
          expect(r.height, lessThanOrEqualTo(44), reason: id);
          expect(r.left, greaterThanOrEqualTo(0), reason: id);
          expect(r.right, lessThanOrEqualTo(w), reason: id);
        }
        // टेबल की पंक्तियाँ: पतली (≤ 44), स्क्रीन के अंदर
        sc.position.jumpTo(0);
        await settle(t);
        for (final k in ['tile_today', 'tile_week', 'tile_q', 'tile_coins', 'tile_mistakes', 'tile_tests']) {
          final r = t.getRect(_k(k));
          expect(r.height, lessThanOrEqualTo(44), reason: k);
          expect(r.right, lessThanOrEqualTo(w), reason: k);
        }
        await teardown(t);
      });
    }

    testWidgets('हर खंड खुलता-बंद होता है; स्टडी टाइम: बड़ा "लक्ष्य 4 घंटे", "किसी स्तंभ को छुएँ" पाठ नहीं; कमज़ोर टॉपिक लाल', (t) async {
      final st = await _shell(t, h: 800);
      for (final id in _sections.skip(2)) {
        await _open(t, id);
        expect(_k('pg_body_$id'), findsOneWidget, reason: id);
        expect(t.takeException(), isNull, reason: id);
      }
      await _scrollTo(t, 'study');
      expect(find.text(st.s.t('pg_chart_tap')), findsNothing);
      expect(t.widget<Text>(_k('pg_goal_big')).data, st.s.f('pgr_goal', {'h': 4}));
      expect(t.getSize(_k('pg_goal_big')).height, greaterThanOrEqualTo(20));
      await _scrollTo(t, 'weak');
      final weak = t.widget<PgSection>(find.ancestor(of: _k('pg_body_weak'), matching: find.byType(PgSection)));
      expect(weak.titleColor.r, greaterThan(weak.titleColor.g), reason: 'शीर्षक लाल, सुनहरा नहीं');
      await _open(t, 'weak');
      expect(_k('pg_body_weak'), findsNothing, reason: 'दोबारा छूने पर बंद');
      await teardown(t);
    });

    testWidgets('"Fix Mistakes" सुझाव-पट्टी छोटी (≤ 44 dp)', (t) async {
      await _shell(t, tips: true);
      final strip = _k('pg_tip');
      expect(strip, findsOneWidget);
      expect(t.getRect(strip).height, lessThanOrEqualTo(44));
      await teardown(t);
    });

    testWidgets('"इस हफ़्ते" छूने पर बंद स्टडी-टाइम खंड ख़ुद खुलकर हफ़्ते-वार ग्राफ़', (t) async {
      final st = await _shell(t, h: 800);
      expect(_k('pg_body_study'), findsNothing);
      await t.tap(_k('tile_week'));
      await settle(t);
      expect(_k('pg_body_study'), findsOneWidget);
      expect(find.text(st.s.t('pg_total_6w')), findsOneWidget);
      await teardown(t);
    });

    testWidgets('छात्र-कार्ड: बैज → प्रोफ़ाइल, बटुआ → सिक्का-हब', (t) async {
      ProgressTab.lastRoute = null;
      await _shell(t, h: 800);
      await t.tap(_k('pg_badge'));
      await settle(t);
      expect(ProgressTab.lastRoute, 'profile');
      navigatorKey.currentState!.pop();
      await settle(t);
      await t.tap(_k('pg_wallet'));
      await settle(t);
      expect(ProgressTab.lastRoute, 'coins');
      expect(find.byType(CoinsHubScreen), findsOneWidget);
      navigatorKey.currentState!.pop();
      await settle(t);
      await teardown(t);
    });
  });

  group('एनिमेशन', () {
    setUp(() => ProgressTab.tipsEnabled = false);
    tearDown(() => ProgressTab.tipsEnabled = true);

    testWidgets('खुलते ही क्रमवार उभरना (ऊपर पहले) और गिनती 0 से चढ़ती, फिर स्थिर', (t) async {
      _phone(t, h: 800, reduce: false);
      final st = await makeState(t, level: Level.adv);
      await t.pumpWidget(host(st));
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      RevealState r(String id) => t.state<RevealState>(find.byWidgetPredicate((w) => w is Reveal && w.id == id));
      await t.pump(const Duration(milliseconds: 120));
      // ऊपर का खाना आगे, नीचे वाला पीछे (क्रमवार)
      expect(r('intro_0').debugValue, greaterThan(r('intro_2').debugValue));
      // गिनती बीच में: आज पढ़ाई का मान अभी अंतिम से कम
      await t.pump(const Duration(milliseconds: 380));
      final mid = t.widget<Text>(find.descendant(of: _k('pg_val_today'), matching: find.byType(Text))).data!;
      expect(mid, isNot(fmtHM(st, st.tracker.todaySeconds)), reason: 'अभी चढ़ रही है');
      expect(r('row_today').debugValue, inExclusiveRange(0, 1));
      await t.pump(const Duration(seconds: 2));
      await t.pump(const Duration(milliseconds: 100));
      expect(r('row_today').debugValue, 1);
      expect(t.widget<Text>(find.descendant(of: _k('pg_val_today'), matching: find.byType(Text))).data, fmtHM(st, st.tracker.todaySeconds));
      expect(r('intro_2').debugValue, 1);
      await teardown(t);
    });

    testWidgets('reduce-motion: सब सीधे अंतिम रूप में (कोई उभरना/गिनती नहीं)', (t) async {
      _phone(t, h: 800);
      final st = await makeState(t, level: Level.adv);
      await t.pumpWidget(host(st));
      await t.pump();
      expect(t.widget<Text>(find.descendant(of: _k('pg_val_today'), matching: find.byType(Text))).data, fmtHM(st, st.tracker.todaySeconds));
      await teardown(t);
    });

    testWidgets('golden: बीच-एनिमेशन (पट्टियाँ उभरती, गिनती चढ़ती)', (t) async {
      _phone(t, h: 800, reduce: false);
      final st = await makeState(t, level: Level.adv);
      await t.pumpWidget(host(st));
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      await t.pump(const Duration(milliseconds: 360));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/n_progress/anim_mid_hi_360.png'));
      await t.pump(const Duration(seconds: 3));
      await teardown(t);
    });
  });

  group('हल्का संगीत', () {
    late FakeMusicPort port;
    setUp(() {
      ProgressTab.tipsEnabled = false;
      port = FakeMusicPort()..loaded.add('focus');
      musicPortOverride = port;
      resetGameMusic();
    });
    tearDown(() {
      ProgressTab.tipsEnabled = true;
      musicPortOverride = null;
      resetGameMusic();
    });

    testWidgets('पन्ना खुले तो शांत "focus" संगीत; टैब बदलते ही बंद; लौटने पर फिर', (t) async {
      _phone(t, h: 800);
      final st = await makeState(t, level: Level.mid);
      st.streakCelebrated = 1000;
      await t.pumpWidget(app(st, const HomeShell()));
      await settle(t);
      expect(port.calls.where((c) => c.startsWith('play')), isEmpty, reason: '"आज" टैब पर नहीं');
      t.state<HomeShellState>(find.byType(HomeShell)).setTab(4);
      await settle(t);
      expect(port.calls.where((c) => c.startsWith('play:focus')), hasLength(1));
      t.state<HomeShellState>(find.byType(HomeShell)).setTab(0);
      await settle(t);
      expect(port.calls.last, 'stop');
      t.state<HomeShellState>(find.byType(HomeShell)).setTab(4);
      await settle(t);
      expect(port.calls.where((c) => c.startsWith('play:focus')), hasLength(2));
      await teardown(t);
    });

    testWidgets('दूसरा पन्ना खुले (सिक्का-हब) तो बंद', (t) async {
      _phone(t, h: 800);
      final st = await makeState(t, level: Level.mid);
      await t.pumpWidget(host(st));
      await settle(t);
      expect(port.calls.where((c) => c.startsWith('play:focus')), hasLength(1));
      await t.tap(find.byKey(const ValueKey('pg_wallet')));
      await settle(t);
      expect(port.calls.last, 'stop');
      expect(t.state<ProgressTabState>(find.byType(ProgressTab, skipOffstage: false)).musicStarted, isFalse);
      await teardown(t);
    });

    testWidgets('0.6.2 से आया छात्र: तीन पुरानी पसंदों में से कोई भी बंद थी → सब जगह बंद; चालू करने पर सब जगह चालू, दोबारा खुलने पर भी', (t) async {
      _phone(t, h: 800);
      final st = await makeState(t, level: Level.mid);
      await t.runAsync(() async {
        expect(st.musicOn, isTrue);
        st.store.write(AppState.oldPageMusicKey, {'on': false});
        await st.reloadLocal();
        expect(st.musicOn, isFalse);
        expect(st.arcade.progress.studyMusicOn, isFalse);
        st.setMusic(true);
        await st.reloadLocal();
        expect(st.musicOn, isTrue);
        expect(st.arcade.progress.studyMusicOn, isTrue);
        st.setMusic(false);
        await st.reloadLocal();
        expect(st.musicOn, isFalse);
      });
    });

    testWidgets('🎵 बटन: बंद → संगीत रुके और पसंद याद रहे; सेटिंग "खेल का संगीत" बंद हो तो बजे ही नहीं', (t) async {
      _phone(t, h: 800);
      final st = await makeState(t, level: Level.mid);
      await t.pumpWidget(host(st));
      await settle(t);
      await t.tap(_k('pg_music'));
      await settle(t);
      expect(port.calls.last, 'stop');
      expect(st.musicOn, isFalse, reason: 'पूरे ऐप की एक ही सेटिंग');
      // फिर से खोलें — पसंद बंद, कोई play नहीं
      await t.pumpWidget(const SizedBox());
      await settle(t);
      port.calls.clear();
      await t.pumpWidget(host(st));
      await settle(t);
      expect(port.calls.where((c) => c.startsWith('play')), isEmpty);
      await t.tap(_k('pg_music'));
      await settle(t);
      expect(port.calls.where((c) => c.startsWith('play:focus')), hasLength(1));
      // वही एक सेटिंग खेल और फ़्लैश-कार्ड में; पढ़ाई की आवाज़ और बटन की ध्वनि पर कोई असर नहीं
      expect(st.arcade.progress.studyMusicOn, isTrue);
      await t.tap(_k('pg_music'));
      await settle(t);
      expect(find.text(st.s.t('pgr_music_off')), findsOneWidget);
      expect(st.arcade.progress.studyMusicOn, isFalse);
      expect(st.soundOn, isTrue);
      st.arcade.setProgress(st.arcade.progress..studyMusicOn = true); // खेल के भीतर का 🎵 बटन
      expect(st.musicOn, isTrue);
      st.musicOn = true;
      // ऐप-सेटिंग का संगीत बंद
      await t.pumpWidget(const SizedBox());
      await settle(t);
      port.calls.clear();
      st.musicOn = false;
      await t.pumpWidget(host(st));
      await settle(t);
      expect(port.calls.where((c) => c.startsWith('play')), isEmpty);
      await teardown(t);
    });
  });

  // ---------------------------------------------------------------- proof (golden)
  group('proof', () {
    for (final (lang, w, h) in [('hi', 360.0, 640.0), ('hi', 320.0, 640.0), ('en', 360.0, 640.0), ('hi', 360.0, 800.0), ('en', 360.0, 800.0)]) {
      final tag = '${lang}_${w.toInt()}x${h.toInt()}';
      testWidgets('proof $tag भरा: ऊपर (ढहे खंड) + हर खंड खुला', (t) async {
        await _shell(t, lang: lang, w: w, h: h);
        await _shot(t, '01_top_full_$tag');
        // नीचे की ढही पट्टियाँ
        final sc = t.state<ScrollableState>(find.descendant(of: find.byType(ProgressTab), matching: find.byType(Scrollable)).first);
        sc.position.jumpTo(sc.position.maxScrollExtent);
        await settle(t);
        await _shot(t, '02_collapsed_full_$tag');
        sc.position.jumpTo(0);
        await settle(t);
        for (final (i, id) in _sections.skip(1).indexed) {
          await _open(t, id);
          await _scrollTo(t, id);
          await _shot(t, '0${i + 3}_open_${id}_full_$tag');
          await _open(t, id); // फिर बंद
        }
        expect(t.takeException(), isNull);
        await teardown(t);
      });

      testWidgets('proof $tag नया छात्र', (t) async {
        await _shell(t, lang: lang, w: w, h: h, level: Level.fresh);
        await _shot(t, '10_top_fresh_$tag');
        for (final id in ['study', 'mock', 'weak']) {
          await _open(t, id);
          await _scrollTo(t, id);
          await _shot(t, '11_open_${id}_fresh_$tag');
          await _open(t, id);
        }
        expect(t.takeException(), isNull);
        await teardown(t);
      });
    }

    testWidgets('proof hi 360x800 बीच वाला छात्र + सुझाव-पट्टी', (t) async {
      await _shell(t, h: 800, level: Level.mid, tips: true);
      await _shot(t, '20_top_mid_tip_hi_360x800');
      await teardown(t);
    });
  });
}
