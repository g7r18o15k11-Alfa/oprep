// फ़ोन-जाँच 3, लहर 2 — खंड F1 (पॉलिश), निदेशक के 8 बिंदु:
//  1 साइड पैनल: "मास्टर बैंक सारी परीक्षाएँ" ख़ास (सुनहरा किनारा + चमक + आगे-पीछे हिलती उँगली)
//  2 नोट्स रीडर: पढ़ने की दिशा का स्थायी बटन (↔ पन्ने / ↕ scroll), फुल स्क्रीन में भी, चुनाव याद
//  3 वन-लाइनर डिब्बे ज़्यादा चौड़े · 4 लीडरबोर्ड के "इस हफ़्ते / अब तक / मेरा ज़िला" GameStrip-शैली
//  5 MCQ-संगीत: ऐप पीछे/लौटना खेल के अपने pause को न तोड़े (मुख्य जड़-कारण-टेस्ट: packages/oprep_arcade/test/f1_music_stop_test.dart)
//  6 "आज" के आख़िर की सुझाव-पट्टियाँ: लंबा नाम 2 पंक्ति · 7 PlayerBar सिक्के: अलग पट्टी नहीं, बड़े, घूमता सिक्का
//  8 सेल्फ़ स्टडी स्टॉप-वॉच: चलते समय हल्का प्रभाव, "लक्ष्य 50 मिनट" आसमानी
// चलाएँ: flutter test --update-goldens test/f1_polish_test.dart   PNG: test/goldens/F1_polish/
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/screens/arcade.dart' show appGameMusic, musicPortOverride, resetGameMusic, pauseGameMusic, resumeAppMusic, holdMusic, releaseMusic;
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/screens/room.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/gfx/coin_counter.dart';
import 'package:oprep/widgets/gfx/game.dart' show CoinShine;
import 'package:oprep/widgets/paged_reader.dart';
import 'package:oprep/widgets/player/player.dart';
import 'package:oprep/widgets/today/today_tasks.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show MusicPort, MusicState, MusicStyle;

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
  await loadAppFonts();
  await loadHandFonts();
}

void _phone(WidgetTester t, {double w = 360, double h = 640, bool still = true}) {
  addTearDown(t.view.reset);
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: still);
}

Finder _k(String k) => find.byKey(ValueKey(k));

Future<void> _wait(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await settle(t);
  }
}

Future<void> _shot(WidgetTester t, String name) async {
  await loadImages(t);
  await settle(t);
  expect(t.takeException(), isNull, reason: 'no overflow in $name');
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/F1_polish/$name.png'));
}

Future<AppState> _shell(WidgetTester t, {String lang = 'hi', double w = 360, double h = 640, bool still = true}) async {
  _phone(t, w: w, h: h, still: still);
  final st = await seeded(t, lang: lang, cloud: (c) => CloudService(store: MemoryDocStore(now: c.now), auth: MemoryAuth(nextUid: 'u1')));
  await t.runAsync(() async {
    await st.cloud.signIn();
    await st.cloud.createAccount('aarav_bihar');
  });
  st.coins.earn('quiz', 1240, popup: false);
  await t.pumpWidget(app(st, const HomeShell()));
  await settle(t);
  return st;
}

/// native संगीत-player की नक़ल (हर call तुरंत लागू)
class _Native implements MusicPort {
  bool playing = false, paused = false;
  @override
  Future<bool> has(String id) async => true;
  @override
  Future<void> load(String id, List<Uint8List> layers) async {}
  @override
  Future<String> play(String id, List<double> gains, double volume, {bool force = false}) async {
    playing = true;
    paused = false;
    return 'ok';
  }

  @override
  Future<void> gains(List<double> g) async {}
  @override
  Future<void> duck(int ms) async {}
  @override
  Future<void> pause() async => paused = true;
  @override
  Future<void> resume() async => paused = !playing;
  @override
  Future<void> stop() async => playing = paused = false;
  bool get audible => playing && !paused;
}

const _variants = [('hi', 360.0), ('hi', 320.0), ('en', 360.0)];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async => null);
    await _fonts();
  });

  testWidgets('5: ऐप पीछे → लौटना खेल के अपने pause को न तोड़े; मार्गदर्शन-क्लिप और ऐप के hold अलग', (t) async {
    final st = await seeded(t);
    await t.runAsync(() async {
      final port = _Native();
      musicPortOverride = port;
      resetGameMusic();
      addTearDown(() {
        musicPortOverride = null;
        resetGameMusic();
      });
      final m = appGameMusic(st);
      final game = Object();
      await m.start(MusicStyle.race, owner: game);
      expect(port.audible, isTrue);
      m.pause(owner: game); // खेल का ⏸
      pauseGameMusic(); // ऐप पीछे
      resumeAppMusic(); // ऐप लौटा
      await Future<void>.delayed(Duration.zero);
      expect(port.audible, isFalse, reason: 'खेल रुका है — लौटने पर संगीत अपने-आप न बजे');
      m.resume(owner: game);
      await Future<void>.delayed(Duration.zero);
      expect(port.audible, isTrue);
      holdMusic('voice'); // मार्गदर्शन-क्लिप
      await Future<void>.delayed(Duration.zero);
      expect(port.audible, isFalse);
      pauseGameMusic();
      releaseMusic('voice'); // क्लिप ख़त्म, पर ऐप अभी पीछे
      await Future<void>.delayed(Duration.zero);
      expect(port.audible, isFalse);
      resumeAppMusic();
      await Future<void>.delayed(Duration.zero);
      expect(port.audible, isTrue);
      m.stop(owner: game);
      await Future<void>.delayed(Duration.zero);
      expect(port.playing, isFalse);
    });
  });

  testWidgets('MCQ संगीत (28 दिसं): कुछ न बज रहा हो तब आई मार्गदर्शन-क्लिप / AI टीचर / माइक के बाद भी संगीत बजे और बटन सच बोले', (t) async {
    final st = await seeded(t);
    await t.runAsync(() async {
      final port = _Native();
      musicPortOverride = port;
      resetGameMusic();
      addTearDown(() {
        musicPortOverride = null;
        resetGameMusic();
      });
      final m = appGameMusic(st);
      final game = Object();
      for (final by in ['voice', 'lesson', 'mic']) {
        holdMusic(by); // उस समय कोई संगीत नहीं; पहले यह रोक ऐप बंद होने तक रह जाती थी
        releaseMusic(by);
        await m.start(MusicStyle.race, owner: game);
        await Future<void>.delayed(Duration.zero);
        expect(port.audible, isTrue, reason: by);
        expect(m.state.value, MusicState.on, reason: by);
        m.stop(owner: game);
        await Future<void>.delayed(Duration.zero);
        expect(m.state.value, MusicState.off);
      }
    });
  });

  testWidgets('7: PlayerBar में सिक्के बिना अलग पट्टी — घूमता बड़ा सिक्का + बड़ी गिनती; "+N" का लक्ष्य वही', (t) async {
    await _shell(t);
    final bar = find.byType(PlayerBar);
    final counter = find.descendant(of: bar, matching: find.byType(CoinCounter));
    expect(counter, findsOneWidget);
    expect(find.descendant(of: bar, matching: find.byType(CoinShine)), findsNothing, reason: 'अलग तिरछी पट्टी हटी');
    expect(coinChipKey.currentWidget, isA<CoinCounter>());
    final count = t.widget<Text>(find.descendant(of: counter, matching: _k('coin_count')));
    expect(count.style!.fontSize, greaterThanOrEqualTo(20));
    expect(t.getSize(find.descendant(of: counter, matching: _k('coin_spin'))).width, greaterThanOrEqualTo(24));
    await teardown(t);
  });

  testWidgets('7: एनिमेशन चालू पर सिक्का घूमता है; बंद पर स्थिर', (t) async {
    _phone(t, still: false);
    final st = await seeded(t);
    await t.pumpWidget(app(st, Scaffold(body: Center(child: CoinChip.wallet(st.coins.balance)))));
    await t.pump();
    final spin = find.byType(SpinCoin);
    expect(spin, findsOneWidget);
    double sx() {
      final tr = find.descendant(of: spin, matching: find.byType(Transform));
      return tr.evaluate().isEmpty ? 1 : t.widget<Transform>(tr.last).transform.storage[0];
    }

    final seen = <double>{};
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 80));
      seen.add((sx() * 100).roundToDouble());
    }
    expect(seen.length, greaterThan(3), reason: 'चौड़ाई बदलती रही = घूमता');
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    await t.pumpWidget(app(st, Scaffold(body: Center(child: CoinChip.wallet(st.coins.balance)))));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.descendant(of: find.byType(SpinCoin), matching: find.byType(Transform)), findsNothing, reason: 'एनिमेशन बंद = स्थिर');
    await teardown(t);
  });

  testWidgets('1: साइड पैनल में मास्टर बैंक ख़ास — सुनहरी किनार, चमक, उँगली', (t) async {
    await _shell(t);
    await t.tap(_k('menu_button').hitTestable());
    await settle(t);
    expect(find.byType(AppDrawer), findsOneWidget);
    expect(_k('dr_master'), findsOneWidget);
    expect(find.descendant(of: _k('dr_master'), matching: _k('dr_master_finger')), findsOneWidget);
    expect(t.getSize(_k('dr_master')).height, lessThanOrEqualTo(52));
    await teardown(t);
  });

  testWidgets('2: नोट्स — दिशा-बटन पूरी-स्क्रीन के बाएँ; ↕ पर खड़ा scroll; याद रहता है; फुल स्क्रीन में हमेशा दिखे', (t) async {
    _phone(t);
    final st = await seeded(t);
    final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
    await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
    await _wait(t);
    final toggle = _k('reader_scroll_toggle');
    expect(toggle, findsOneWidget);
    expect(t.getRect(toggle).right, lessThanOrEqualTo(t.getRect(_k('note_src_full')).left + 1), reason: 'पूरी-स्क्रीन बटन के बाएँ');
    expect(t.widget<PagedReader>(find.byType(PagedReader)).vertical, isFalse, reason: 'पहले से आड़े पन्ने');
    expect(_k('reader_scroll_h'), findsOneWidget);
    await t.tap(toggle);
    await _wait(t);
    expect(t.widget<PagedReader>(find.byType(PagedReader)).vertical, isTrue);
    expect(_k('reader_scroll'), findsOneWidget, reason: 'खड़ा scroll');
    expect(_k('reader_pages'), findsNothing);
    expect(ReaderScrollPref.vertical(st), isTrue, reason: 'याद रहे');
    // scroll करने से पढ़ने की जगह बढ़ती है
    await t.drag(_k('reader_scroll'), const Offset(0, -400));
    await settle(t);
    // फुल स्क्रीन: पट्टी छिपने के बाद भी दिशा-बटन
    await t.tap(_k('note_src_full'));
    await _wait(t);
    await t.pump(BookReaderChrome.controlsFor + const Duration(milliseconds: 200));
    await settle(t);
    final ns = t.state<NotesScreenState>(find.byType(NotesScreen));
    expect(ns.controls, isFalse);
    expect(_k('reader_scroll_toggle_full').hitTestable(), findsOneWidget);
    await t.tap(_k('reader_scroll_toggle'));
    await _wait(t);
    expect(ReaderScrollPref.vertical(st), isFalse);
    expect(_k('reader_pages'), findsOneWidget, reason: 'फिर आड़े पन्ने');
    ns.setFullscreen(false);
    await settle(t);
    await teardown(t);
    // नया पन्ना: चुनाव याद
    ReaderScrollPref.set(st, true);
    await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
    await _wait(t);
    expect(t.widget<PagedReader>(find.byType(PagedReader)).vertical, isTrue);
    await teardown(t);
  });

  testWidgets('6: "आज" की सुझाव-पट्टी — लंबा नाम 2 पंक्ति में, पढ़ने लायक़ आकार (सिकुड़ता नहीं)', (t) async {
    _phone(t, w: 320);
    final st = await seeded(t);
    final task = TodayTask(
      id: 'weak',
      icon: Icons.trending_up_rounded,
      color: Colors.teal,
      title: 'कमज़ोर टॉपिक: भारतीय राष्ट्रीय आंदोलन और गांधी युग — 10 MCQ फिर से',
      sub: '',
      why: null,
      reward: null,
      rewardShort: null,
      action: '',
      onTap: () {},
    );
    await t.pumpWidget(app(st, Scaffold(body: Padding(padding: const EdgeInsets.all(12), child: AajMissionStrip(task: task, color: Colors.teal, fontIndex: 0, wrap: true)))));
    await settle(t);
    expect(t.takeException(), isNull);
    final title = find.byKey(const ValueKey('mtitle_weak'));
    expect(find.ancestor(of: title, matching: find.byType(FittedBox)), findsNothing, reason: 'सिकुड़ाने वाला FittedBox नहीं');
    expect(t.getSize(title).height, greaterThan(25), reason: 'दो पंक्तियाँ');
    expect(t.widget<Text>(find.descendant(of: title, matching: find.byType(Text)).first).maxLines, 2);
    await teardown(t);
  });

  testWidgets('8: स्टॉप-वॉच चलते समय प्रभाव (एनिमेशन चालू), "लक्ष्य" आसमानी; एनिमेशन बंद पर प्रभाव नहीं', (t) async {
    _phone(t, still: false);
    final st = await seeded(t);
    await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: RoomTab()))));
    await t.pump(const Duration(milliseconds: 300));
    final goal = t.widget<Text>(_k('room_goal_text'));
    expect(goal.style!.color!.withValues(alpha: 1), isSameColorAs(RoomStopwatch.sky));
    expect(_k('room_clock_aura'), findsNothing, reason: 'बंद घड़ी = शांत');
    await t.tap(_k('room_start'));
    await t.pump(const Duration(milliseconds: 300));
    expect(_k('room_clock_aura'), findsOneWidget);
    await t.tap(_k('room_pause'));
    await t.pump(const Duration(milliseconds: 300));
    expect(_k('room_clock_aura'), findsNothing, reason: 'रुकी घड़ी = शांत');
    st.finishRoom();
    st.room.dismissSummary();
    await t.pump(const Duration(milliseconds: 300));
    await teardown(t);
  });

  group('golden', () {
    for (final (lang, w) in _variants) {
      final v = '${lang}_${w.toInt()}';
      testWidgets('$v: आज (PlayerBar सिक्के), साइड पैनल, सेल्फ़ स्टडी (चलती घड़ी), लीडरबोर्ड', (t) async {
        final st = await _shell(t, lang: lang, w: w);
        await _shot(t, '01_आज_सिक्के_$v');
        await t.tap(_k('menu_button').hitTestable());
        await settle(t);
        await _shot(t, '02_साइड_पैनल_मास्टर_$v');
        Navigator.of(t.element(find.byType(AppDrawer))).pop();
        await settle(t);
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(2);
        await settle(t);
        await t.ensureVisible(_k('room_start'));
        await t.tap(_k('room_start'));
        await settle(t);
        await _shot(t, '03_स्टॉपवॉच_$v');
        st.finishRoom();
        st.room.dismissSummary();
        st.profile.district = 'पटना';
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(5);
        await settle(t);
        await _shot(t, '04_लीडरबोर्ड_बटन_$v');
        await teardown(t);
      });

      testWidgets('$v: नोट्स दिशा-बटन, खड़ा scroll, फुल स्क्रीन; वन-लाइनर', (t) async {
        _phone(t, w: w);
        final st = await seeded(t, lang: lang);
        final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
        await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
        await _wait(t);
        await _shot(t, '05_नोट्स_दिशा_बटन_$v');
        await t.tap(_k('reader_scroll_toggle'));
        await _wait(t);
        await _shot(t, '06_नोट्स_खड़ा_scroll_$v');
        await t.tap(_k('note_src_full'));
        await _wait(t);
        await t.pump(BookReaderChrome.controlsFor + const Duration(milliseconds: 200));
        await settle(t);
        await _shot(t, '07_फुल_स्क्रीन_दिशा_बटन_$v');
        t.state<NotesScreenState>(find.byType(NotesScreen)).setFullscreen(false);
        await settle(t);
        await t.pumpWidget(app(st, OneLinersScreen(exam: 'sipahi', subject: tp.chapter.subject, topic: tp, chapter: tp.chapter)));
        await _wait(t);
        await _shot(t, '08_वन_लाइनर_चौड़े_$v');
        await teardown(t);
      });
    }
  });
}
