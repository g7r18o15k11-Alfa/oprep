// दौर 2 (निदेशक, 19 दिसं रात, APK v0.5.1+20) — नोट्स-रीडर / वन-लाइनर / स्टॉप-वॉच।
// बग (स्टॉप-वॉच "चलती ही नहीं"): असली कारण — पढ़ाई-घड़ी StudyTracker हर Timer-धड़कन पर +1 सेकंड जोड़ती थी (बीता असली
// समय नहीं), इसलिए धड़कन देर से/छूटकर आए (फ़ोन पर आम) तो घड़ी पीछे/रुकी; और ऊपर की घड़ी का सौवाँ हिस्सा असली नहीं था —
// Ticker का अंदाज़ा, जो "हल्के इफ़ेक्ट"/कम-एनिमेशन (कम RAM वाले फ़ोन पर अपने-आप चालू) में दिखता ही नहीं था, Ticker चलता
// ही नहीं था। अब घड़ी = StudyTracker.todayMs (wall-clock, मिली-सेकंड) / स्टडी रूम चालू हो तो RoomSession.clockMs।
// PNG: flutter test --update-goldens test/j_notes_round2_test.dart → test/goldens/j_round2/
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/coins.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/core/study_time.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/screens/room.dart';
import 'package:oprep/widgets/markdown.dart';
import 'package:oprep/widgets/paged_reader.dart';
import 'package:oprep/widgets/study_zone.dart';
import 'package:oprep/widgets/topic_picker.dart' show StudyKindStrip, showMcqStartSheet;
import 'package:oprep/engine/study_pick.dart';
import 'package:oprep/media/topic_media.dart';
import 'package:oprep/widgets/topic_media_bar.dart';
import 'package:oprep/widgets/gfx/game.dart' show G;
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show seeded, app, settle, teardown;
import 'support/test_fonts.dart';

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('TiroDevanagariHindi')..addFont(rootBundle.load('assets/fonts/TiroDevanagariHindi-Regular.ttf'))).load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
  await loadAppFonts(); // समीक्षा 13: सारे ऐप-फ़ॉन्ट (□ न आए)
}

void _phone(WidgetTester t, {double w = 360, double h = 640, bool still = true}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: still);
}

Future<void> _wait(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await settle(t);
  }
}

/// fake time: ऐप की घड़ी और test की घड़ी साथ आगे
Future<void> _tick(WidgetTester t, AppState st, Duration d) async {
  st.clock.advance(d);
  await t.pump(d);
}

String _clock(WidgetTester t, Finder of) {
  final main = t.widget<Text>(find.descendant(of: of, matching: find.byKey(const ValueKey('study_clock_main')))).data!;
  final cs = t.widget<Text>(find.descendant(of: of, matching: find.byKey(const ValueKey('study_clock_cs')))).data!;
  return '$main$cs';
}

Future<void> _shot(WidgetTester t, String name) async {
  await t.pump();
  expect(t.takeException(), isNull, reason: 'no overflow in $name');
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/j_round2/$name.png'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final sysUi = <String>[];
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method.startsWith('SystemChrome.setEnabledSystemUI')) sysUi.add('${call.method}:${call.arguments}');
      return null;
    });
    await _fonts();
  });

  // ------------------------------------------------------------------ ग.3 स्टॉप-वॉच: असली बीता समय
  group('स्टॉप-वॉच = असली बीता समय (wall-clock), मिली-सेकंड तक', () {
    Future<(StudyTracker, Clock)> tracker() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final s = Store(prefs);
      final clock = Clock(DateTime(2026, 12, 20, 9));
      return (StudyTracker(s, clock, CoinLedger(s, clock)), clock);
    }

    test('धड़कन देर से आए तब भी बीता असली समय जुड़ता है (पहले: हर धड़कन = +1 सेकंड)', () async {
      final (tr, clock) = await tracker();
      tr.enter('notes');
      clock.advance(const Duration(milliseconds: 2345));
      expect(tr.todayMs, 2345, reason: 'बिना धड़कन के भी अभी का समय (मिली-सेकंड) दिखे');
      // फ़ोन ने timer 5 सेकंड रोके रखा, फिर एक ही धड़कन
      clock.advance(const Duration(milliseconds: 2655));
      tr.tick();
      expect(tr.todaySeconds, 5, reason: 'पुराना कोड यहाँ 1 देता था');
      expect(tr.todayMs, 5000);
      tr.exit('notes');
      clock.advance(const Duration(seconds: 30));
      expect(tr.todayMs, 5000, reason: 'पढ़ाई-स्क्रीन बंद = घड़ी रुकी');
      tr.dispose();
    });

    test('रुकना केवल नियम पर: 3 मिनट बिना छुए (idle) / ऐप पीछे; फिर छूते ही आगे', () async {
      final (tr, clock) = await tracker();
      tr.enter('notes');
      clock.advance(const Duration(minutes: 5));
      expect(tr.todayMs, 3 * 60 * 1000, reason: 'आख़िरी टच + 3 मिनट तक ही');
      expect(tr.counting, isFalse);
      tr.touch(); // लौट आए — बीच का idle समय नहीं जुड़ा
      clock.advance(const Duration(seconds: 10));
      expect(tr.todayMs, 3 * 60 * 1000 + 10000);
      tr.didChangeAppLifecycleState(AppLifecycleState.paused);
      clock.advance(const Duration(minutes: 1));
      expect(tr.todayMs, 3 * 60 * 1000 + 10000, reason: 'ऐप पीछे = गिनती नहीं');
      tr.didChangeAppLifecycleState(AppLifecycleState.resumed);
      clock.advance(const Duration(milliseconds: 1500));
      tr.tick();
      expect(tr.todayMs, 3 * 60 * 1000 + 11500);
      tr.exit('notes');
      tr.dispose();
    });

    test('प्रदर्शन: MM:SS.mmm; घंटा तभी जब एक घंटा पूरा', () {
      expect(StudyClock.full(0), '00:00.000');
      expect(StudyClock.full(7 * 60000 + 42318), '07:42.318');
      expect(StudyClock.full(59 * 60000 + 59999), '59:59.999');
      expect(StudyClock.full(3600000), '1:00:00.000');
      expect(StudyClock.full(2 * 3600000 + 5 * 60000 + 7009), '2:05:07.009');
    });

    for (final still in [true, false]) {
      testWidgets('नोट्स खुलते ही ऊपर की घड़ी चलती है (बिना छुए), मिली-सेकंड बदलते हैं; बंद-खुलने पर वहीं से (कम-एनिमेशन: $still)', (t) async {
        _phone(t, still: still);
        final st = await seeded(t);
        // seed में आज 1.5 घंटे पढ़ाई पहले से — यहाँ घंटे से कम वाला रूप देखना है
        final today = dayKey(st.clock.now());
        st.tracker.totalSeconds -= st.tracker.secondsByDay[today] ?? 0;
        st.tracker.secondsByDay[today] = 0;
        final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
        await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
        await _wait(t);
        final clock = find.byKey(const ValueKey('reader_clock'));
        final a = _clock(t, clock);
        expect(a, matches(RegExp(r'^\d\d:\d\d\.\d{3}$')), reason: 'शुरू में तीन हिस्से');
        await _tick(t, st, const Duration(milliseconds: 1234));
        final b = _clock(t, clock);
        expect(b, isNot(a), reason: 'घड़ी चली');
        expect(st.tracker.todayMs, greaterThanOrEqualTo(1234));
        expect(b, StudyClock.full(st.tracker.todayMs));
        await _tick(t, st, const Duration(milliseconds: 377));
        expect(_clock(t, clock), isNot(b), reason: 'मिली-सेकंड भी चलते हैं');
        expect(_clock(t, clock), StudyClock.full(st.tracker.todayMs));
        // घड़ी पर कोई सुनहरी किनार/डिब्बा नहीं; अंक सुनहरे
        final digits = t.widget<Text>(find.descendant(of: clock, matching: find.byKey(const ValueKey('study_clock_main'))));
        expect(digits.style!.color, G.gold1);
        expect(find.descendant(of: clock, matching: find.byWidgetPredicate((w) => w is Container && w.decoration is ShapeDecoration)), findsNothing);
        // बंद करके दोबारा खोलें — आज का कुल समय सँभला
        final before = st.tracker.todayMs;
        await t.pumpWidget(const SizedBox());
        await _tick(t, st, const Duration(seconds: 20)); // बंद रहते नहीं गिना
        expect(st.tracker.todayMs, before);
        await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
        await _wait(t);
        expect(st.tracker.todayMs, greaterThanOrEqualTo(before));
        expect(st.tracker.todayMs, lessThan(before + 1500));
        await teardown(t);
      });
    }

    testWidgets('एक घंटा पूरा → चौथा हिस्सा (घंटा) जुड़ता है', (t) async {
      _phone(t);
      final st = await seeded(t);
      final today = dayKey(st.clock.now());
      st.tracker.totalSeconds += 3599 - (st.tracker.secondsByDay[today] ?? 0);
      st.tracker.secondsByDay[today] = 3599;
      final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
      await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
      await _wait(t);
      final clock = find.byKey(const ValueKey('reader_clock'));
      expect(_clock(t, clock), startsWith('59:59.'));
      await _tick(t, st, const Duration(seconds: 2));
      expect(_clock(t, clock), matches(RegExp(r'^1:00:0\d\.\d{3}$')));
      await teardown(t);
    });

    testWidgets('स्टडी रूम चालू: नोट्स की घड़ी = रूम की वही असली घड़ी (हरी पट्टी जैसी)', (t) async {
      _phone(t);
      final st = await seeded(t);
      st.room.start(50 * 60);
      final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
      await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
      await _wait(t);
      await _tick(t, st, const Duration(seconds: 65, milliseconds: 432));
      expect(_clock(t, find.byKey(const ValueKey('reader_clock'))), StudyClock.full(st.room.clockMs));
      expect(_clock(t, find.byKey(const ValueKey('room_banner'))), StudyClock.full(st.room.clockMs));
      st.room.pause();
      await t.pump();
      final frozen = _clock(t, find.byKey(const ValueKey('reader_clock')));
      await _tick(t, st, const Duration(seconds: 3));
      expect(_clock(t, find.byKey(const ValueKey('reader_clock'))), frozen, reason: 'रोकें = रुकी');
      await teardown(t);
    });
  });

  // ------------------------------------------------------------------ ग.1 डिफ़ॉल्ट फ़ॉन्ट Tiro
  testWidgets('नोट्स का डिफ़ॉल्ट फ़ॉन्ट Tiro; ख़ुद चुना फ़ॉन्ट सहेजा रहता है', (t) async {
    final st = await seeded(t);
    expect(st.readFont, 'TiroDevanagariHindi');
    expect(st.readFontChosen, isFalse);
    st.save();
    var j = Map<String, dynamic>.of(st.store.read('oprep_state_v2')!);
    expect(j.containsKey('rfont'), isFalse, reason: 'बिना चुनाव = सहेजा मान नहीं');
    // पुराना उपयोगकर्ता जिसने Hind चुना था → वही
    j['rfont'] = 'Hind';
    st.store.write('oprep_state_v2', j);
    await t.runAsync(st.load);
    expect(st.readFont, 'Hind');
    // बिना सहेजे मान वाला पुराना उपयोगकर्ता (पहले Mukta डिफ़ॉल्ट था, सहेजा नहीं जाता था) → Tiro
    j.remove('rfont');
    st.store.write('oprep_state_v2', j);
    await t.runAsync(st.load);
    expect(st.readFont, 'TiroDevanagariHindi');
    // अब ख़ुद Mukta चुना → सहेजा जाता है (अगली बार भी Mukta)
    st.setReadFont('Mukta');
    j = Map<String, dynamic>.of(st.store.read('oprep_state_v2')!);
    expect(j['rfont'], 'Mukta');
    await t.runAsync(st.load);
    expect(st.readFont, 'Mukta');
    expect(st.readFontChosen, isTrue);
  });

  // ------------------------------------------------------------------ ग.2 तालिका: स्वाभाविक नाप + आड़ा खिसकना
  group('तालिका', () {
    Future<void> pumpTable(WidgetTester t, AppState st, List<List<String>> rows) async {
      await t.pumpWidget(app(
          st,
          Scaffold(
              body: Center(
                  child: SizedBox(width: 300, child: MdBlockView(MdTable(rows), tableHint: st.s.t('ns2_table_swipe')))))));
      await t.pump();
      await t.pump();
    }

    testWidgets('2 खाने पर भी लंबा पाठ सिकुड़ता नहीं — चौड़ी तालिका खिसकती है + संकेत', (t) async {
      _phone(t);
      final st = await seeded(t);
      final long = List.filled(12, 'लंबा शब्द').join(' ');
      await pumpTable(t, st, [
        ['विषय', 'विवरण'],
        ['पहला', long],
        ['दूसरा', long],
      ]);
      final sc = t.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('md_table_scroll')), matching: find.byType(Scrollable)));
      expect(sc.position.maxScrollExtent, greaterThan(20), reason: 'पुराना नियम इसे 300 में मोड़ देता था');
      expect(find.byKey(const ValueKey('md_table_hint')), findsOneWidget);
      // खिसकाकर अंत तक → संकेत हटे
      sc.position.jumpTo(sc.position.maxScrollExtent);
      await t.pump();
      await t.pump();
      expect(find.byKey(const ValueKey('md_table_hint')), findsNothing);
      await teardown(t);
    });

    testWidgets('छोटी तालिका पूरी चौड़ाई में, कोई खिसकना/संकेत नहीं', (t) async {
      _phone(t);
      final st = await seeded(t);
      await pumpTable(t, st, [
        ['क', 'ख'],
        ['1', '2'],
      ]);
      final sc = t.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('md_table_scroll')), matching: find.byType(Scrollable)));
      expect(sc.position.maxScrollExtent, 0);
      expect(find.byKey(const ValueKey('md_table_hint')), findsNothing);
      expect(t.getSize(find.byType(Table)).width, closeTo(300, 1));
      await teardown(t);
    });
  });

  // ------------------------------------------------------------------ ग.4 / ग.5 / ग.6
  testWidgets('3-रंग पट्टी: तीन बराबर हिस्से, बीच में पतली रेखा, चुना पूरे खाने में भरा — नोट्स और वन-लाइनर में एक ही widget', (t) async {
    _phone(t);
    final st = await seeded(t);
    final m = st.repo.manifestIfLoaded('sipahi')!;
    final tp = m.topicById['history-1-1']!;
    for (final (screen, sel) in [(NotesScreen(exam: 'sipahi', topic: tp) as Widget, 0), (OneLinersScreen(exam: 'sipahi', subject: m.subject('history')!, topic: tp), 1)]) {
      await t.runAsync(() => st.repo.oneliners('sipahi', 'history'));
      await t.pumpWidget(app(st, screen));
      await _wait(t);
      final strip = find.byKey(const ValueKey('reader_tabs'));
      expect(t.widget(strip), isA<StudyKindStrip>());
      final w = [for (var i = 0; i < 3; i++) t.getSize(find.byKey(ValueKey('reader_tab_fill_$i'))).width];
      expect(w[0], closeTo(w[1], .6));
      expect(w[1], closeTo(w[2], .6));
      final r0 = t.getRect(find.byKey(const ValueKey('reader_tab_fill_0')));
      final r1 = t.getRect(find.byKey(const ValueKey('reader_tab_fill_1')));
      expect(r1.left - r0.right, lessThan(2), reason: 'हिस्से जुड़े — केवल पतली खड़ी रेखा');
      expect(find.byKey(const ValueKey('reader_tab_div_1')), findsOneWidget);
      expect(find.byKey(const ValueKey('reader_tab_div_2')), findsOneWidget);
      final fill = t.widget<Container>(find.byKey(ValueKey('reader_tab_fill_$sel')));
      final g = (fill.decoration as BoxDecoration).gradient as LinearGradient;
      expect(g.colors.last, StudyKindStrip.colors[sel], reason: 'चुना हिस्सा अपने रंग से पूरा भरा');
      expect(t.getSize(find.byKey(ValueKey('reader_tab_fill_$sel'))).height, StudyKindStrip.height);
    }
    await teardown(t);
  });

  testWidgets('फुल स्क्रीन: तीसरा नीला बटन → सब पट्टियाँ हटें, सिर्फ़ पाठ (नियंत्रण बीच-टैप पर); बैक = सामान्य नोट्स; फ़ोन की पट्टियाँ लौटें', (t) async {
    _phone(t);
    final st = await seeded(t);
    final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
    await t.pumpWidget(app(st, Navigator(onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('पढ़ाई टैब'))))));
    final nav = t.state<NavigatorState>(find.byType(Navigator).last);
    nav.push(MaterialPageRoute<void>(builder: (_) => NotesScreen(exam: 'sipahi', topic: tp)));
    await _wait(t);
    final rd = t.state<PagedReaderState>(find.byType(PagedReader));
    final pages0 = rd.pages;
    rd.goTo(2, animate: false);
    await settle(t);
    expect(find.byKey(const ValueKey('note_src_full')), findsOneWidget);
    final fullBtn = t.widget<Container>(find.descendant(of: find.byKey(const ValueKey('note_src_full')), matching: find.byType(Container)).first);
    expect(((fullBtn.decoration as ShapeDecoration).gradient as LinearGradient).colors.first.b, greaterThan(.8), reason: 'नीला भराव');
    sysUi.clear();
    await t.tap(find.byKey(const ValueKey('note_src_full')));
    await _wait(t);
    final ns = t.state<NotesScreenState>(find.byType(NotesScreen));
    expect(ns.fullscreen, isTrue);
    for (final k in ['notes_gold_bar', 'topic_bar', 'reader_tabs', 'note_src_toggle', 'reader_encourage', 'reader_page_line']) {
      expect(find.byKey(ValueKey(k)), findsNothing, reason: '$k फुल स्क्रीन में नहीं');
    }
    // दौर 3 (निदेशक, 20 दिसं): नीचे दाएँ का तैरता फुल-स्क्रीन बटन हटा (वहाँ अब हिं/EN); अंदर जाते ही नियंत्रण-पट्टी एक बार दिखती है
    expect(find.byKey(const ValueKey('reader_full_fab')), findsNothing);
    expect(find.byKey(const ValueKey('reader_ctl_top')), findsOneWidget);
    expect(sysUi.join(), contains('immersiveSticky'));
    await t.pump(BookReaderChrome.controlsFor + const Duration(milliseconds: 200));
    expect(ns.controls, isFalse, reason: 'पट्टी अपने-आप छिपी — सिर्फ़ पाठ');
    expect(t.state<PagedReaderState>(find.byType(PagedReader)).pages, lessThanOrEqualTo(pages0), reason: 'पन्ने में ज़्यादा पाठ');
    expect(t.state<PagedReaderState>(find.byType(PagedReader)).page, greaterThan(0), reason: 'पढ़ने की जगह बनी रही');
    await _shot(t, 'notes_fullscreen');
    // बैक → सामान्य नोट्स (पन्ना बंद नहीं)
    sysUi.clear();
    await nav.maybePop();
    await _wait(t);
    expect(find.byType(NotesScreen), findsOneWidget);
    expect(ns.fullscreen, isFalse);
    expect(find.byKey(const ValueKey('notes_gold_bar')), findsOneWidget);
    expect(sysUi.join(), contains('setEnabledSystemUIOverlays'), reason: 'पट्टियाँ वापस (manual + सारी overlays)');
    // ALFA/NCERT पट्टी के बटन से अंदर, नियंत्रण-पट्टी के ⤡ से बाहर
    await t.tap(find.byKey(const ValueKey('note_src_full')));
    await _wait(t);
    expect(ns.fullscreen, isTrue);
    await t.tap(find.byKey(const ValueKey('reader_ctl_exit')));
    await _wait(t);
    expect(ns.fullscreen, isFalse);
    // फुल स्क्रीन में ही पन्ना हटा → फ़ोन की पट्टियाँ वापस
    await t.tap(find.byKey(const ValueKey('note_src_full')));
    await _wait(t);
    sysUi.clear();
    await t.pumpWidget(const SizedBox());
    expect(sysUi.join(), contains('setEnabledSystemUIOverlays'), reason: 'पट्टियाँ वापस (manual + सारी overlays)');
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('नोट्स के नीचे पिछला/अगला बटन नहीं — पतली पन्ना-रेखा; स्वाइप चलता है', (t) async {
    _phone(t);
    final st = await seeded(t);
    final tp = st.repo.manifestIfLoaded('sipahi')!.topicById['history-1-1']!;
    await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
    await _wait(t);
    expect(find.byKey(const ValueKey('reader_prev')), findsNothing);
    expect(find.byKey(const ValueKey('reader_next')), findsNothing);
    expect(find.byKey(const ValueKey('reader_page_no')), findsOneWidget);
    expect(t.getSize(find.byKey(const ValueKey('reader_page_line'))).height, lessThanOrEqualTo(PagedReader.navHeight));
    await t.fling(find.byKey(const ValueKey('reader_pages')), const Offset(-300, 0), 1200);
    await settle(t);
    expect(t.state<PagedReaderState>(find.byType(PagedReader)).page, 1);
    await teardown(t);
  });

  // ------------------------------------------------------------------ proof PNG
  for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
    final tag = '${lang}_${w.toInt()}';
    testWidgets('$tag proof: नोट्स (सामान्य · तालिका) · वन-लाइनर · रूम की घड़ी', (t) async {
      _phone(t, w: w);
      final st = await seeded(t, lang: lang);
      final m = st.repo.manifestIfLoaded('sipahi')!;
      final tp = m.topicById['history-1-1']!;
      await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
      await _wait(t);
      await _tick(t, st, const Duration(minutes: 2, seconds: 7, milliseconds: 318));
      await _shot(t, '${tag}_notes');
      // तालिका वाला पन्ना (हो तो)
      final rd = t.state<PagedReaderState>(find.byType(PagedReader));
      for (var p = 0; p < rd.pages; p++) {
        rd.goTo(p, animate: false);
        await settle(t);
        if (find.byKey(const ValueKey('md_table_scroll')).evaluate().isNotEmpty) {
          await _shot(t, '${tag}_notes_table');
          break;
        }
      }
      await t.runAsync(() => st.repo.oneliners('sipahi', 'history'));
      await t.pumpWidget(app(st, OneLinersScreen(exam: 'sipahi', subject: m.subject('history')!, topic: tp)));
      await _wait(t);
      await _shot(t, '${tag}_oneliners');
      st.room.start(50 * 60);
      await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: RoomTab()))));
      await settle(t);
      await _tick(t, st, const Duration(minutes: 7, seconds: 42, milliseconds: 318));
      await _shot(t, '${tag}_room_clock');
      await teardown(t);
    });
  }

  // ------------------------------------------------------------------ घ) MCQ सेटअप (हर परीक्षा में एक जैसा) + ऑडियो नोट्स
  for (final exam in ['daroga', 'sipahi']) {
    for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
      final tag = '${exam}_${lang}_${w.toInt()}';
      testWidgets('$tag MCQ सेटअप: कठिनाई नहीं, "N उपलब्ध", − N +, 10·20·…·सभी, "स्टार्ट MCQ"', (t) async {
        _phone(t, w: w);
        final st = await seeded(t, lang: lang);
        st.currentExam = exam;
        st.setStudyFinder(exam, {'lvl': 3}); // पुराना सहेजा "कठिन" — बेअसर रहे
        late final dynamic m;
        await t.runAsync(() async => m = await st.repo.manifest(exam));
        final sub = (m.subjects as List).firstWhere((x) => x.q > 30);
        final pick = StudyPick(subject: sub, scope: PickScope.subject, tab: 2, lvl: 3);
        await t.pumpWidget(app(st, Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => showMcqStartSheet(c, exam, pick), child: const Text('go')))))));
        await t.tap(find.text('go'));
        for (var i = 0; i < 6; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
          await settle(t);
        }
        expect(find.byKey(const ValueKey('pr_start')), findsOneWidget);
        expect(find.byKey(const ValueKey('mcq_level_box')), findsNothing);
        expect(find.byKey(const ValueKey('mcq_time_line')), findsNothing);
        expect(find.byKey(const ValueKey('count_avail')), findsNothing);
        expect(find.byKey(const ValueKey('pr_count_avail')), findsOneWidget);
        expect(find.byKey(const ValueKey('pr_quick_all')), findsOneWidget);
        expect(find.byKey(const ValueKey('pr_quick_10')), findsOneWidget);
        expect(find.descendant(of: find.byKey(const ValueKey('pr_start')), matching: find.text(lang == 'hi' ? 'स्टार्ट MCQ' : 'Start MCQ')), findsOneWidget);
        await _shot(t, '${tag}_mcq_setup');
        // खिड़की बंद → खेल-सत्र ख़त्म (पढ़ाई-घड़ी exit)
        await t.state<NavigatorState>(find.byType(Navigator).first).maybePop();
        for (var i = 0; i < 4; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
          await settle(t);
        }
        expect(st.tracker.inZone, isFalse);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 2));
      });
    }
  }

  testWidgets('वन-लाइनर: टॉपिक का ऑडियो हो तो एक ही बटन "ऑडियो नोट्स"', (t) async {
    _phone(t);
    final st = await seeded(t);
    await t.pumpWidget(app(st, Scaffold(body: Column(children: [TopicMediaBar(entry: TopicMediaEntry(audio: MediaFile('audio/x.mp3', '', 1)))]))));
    await settle(t);
    expect(find.text('ऑडियो नोट्स'), findsOneWidget);
    expect(find.textContaining('सब सुनें'), findsNothing);
    await _shot(t, 'ol_audio_notes_btn');
    await teardown(t);
  });
}
