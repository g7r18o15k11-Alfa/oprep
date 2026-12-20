// क) आज पन्ना + साइड पैनल प्रोफ़ाइल — निदेशक का दूसरा फ़ीडबैक (19 दिसं 2026 रात, APK v0.5.1+20, बिहार दरोगा चुनकर)।
// • आज पन्ने के ऊपर परीक्षा बदलने की पट्टी (वही "अपनी परीक्षा बदलें" शीट)
// • 7 मिशन: ठोस रंग, सफ़ेद अक्षर ≥ 4.5:1, बड़ा सुनहरा "चलो ▶" ≥ 4.5:1, नाम एक पंक्ति में (320 पर भी)
// • मॉक-पंक्ति "साप्ताहिक मॉक टेस्ट दो"; प्रगति-डिब्बे का नाम "आज की पढ़ाई का प्रगति चार्ट"
// • साइड पैनल: बड़ा नाम + यूज़र नेम (बना हो तो); न बना हो तो "यूज़र नेम बनाएँ" छोटा बटन
// golden: flutter test --update-goldens test/aaj_round2_test.dart → test/goldens/aaj2/
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/engine/schedule.dart';
import 'package:oprep/screens/home.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/gfx/game.dart' show G;
import 'package:oprep/widgets/today/today_tasks.dart';

import 'aaj_feedback_test.dart' show fonts;
import 'screens_test.dart' show seeded, app, settle, teardown, testNow;

void _phone(WidgetTester t, double w, double h) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _shot(WidgetTester t, String name) async {
  await settle(t);
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump();
  expect(t.takeException(), isNull, reason: 'no overflow in $name');
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/aaj2/$name.png'));
}

/// दरोगा चुना हुआ (निदेशक ने यही देखा)
Future<AppState> _daroga(WidgetTester t, String lang, {bool username = false}) async {
  final st = await seeded(t, lang: lang, cloud: username ? (c) => CloudService(store: MemoryDocStore(now: c.now), auth: MemoryAuth(nextUid: 'u_aarav')) : null);
  st.currentExam = 'daroga';
  if (username) {
    await t.runAsync(() async {
      expect(await st.cloud.signIn(), isNull);
      expect(await st.cloud.createAccount('aarav_bihar'), isNull);
    });
  }
  return st;
}

const _sizes = [('hi', 360.0), ('hi', 320.0), ('en', 360.0)];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await fonts();
  });
  setUp(() => RecordingController.instance = RecordingController(port: FakeRecorderPort()));

  test('कंट्रास्ट (WCAG AA ≥ 4.5:1): हर मिशन-रंग × सफ़ेद शीर्षक/उप-पंक्ति; "चलो ▶"; "बदलें"', () {
    final ids = ['notes', 'ol', 'ca', 'quiz', 'arcade', 'paper', 'room', 'ess', 'pet', 'mock', 'missed', 'weak', 'levelup'];
    final seen = <int>{};
    for (final id in ids) {
      final bg = aajStripColor(id);
      expect(bg.a, 1.0, reason: '$id: ठोस रंग');
      expect(contrastRatio(bg, aajStripText), greaterThanOrEqualTo(4.5), reason: '$id शीर्षक');
      expect(contrastRatio(bg, aajStripSub(bg)), greaterThanOrEqualTo(4.5), reason: '$id उप-पंक्ति');
      // eslint: पट्टी पर सुनहरा बटन दिखे (गैर-पाठ UI ≥ 3:1)
      expect(contrastRatio(bg, aajGoBg), greaterThanOrEqualTo(3), reason: '$id: बटन बनाम पट्टी');
      if (!['missed'].contains(id)) seen.add(bg.toARGB32());
    }
    // सातों मुख्य मिशन के अलग-अलग रंग
    expect({for (final id in ids.take(7)) aajStripColor(id).toARGB32()}.length, 7);
    expect(contrastRatio(aajGoBg, aajGoText), greaterThanOrEqualTo(4.5), reason: '"चलो ▶"');
    expect(contrastRatio(AajExamBar.changeBg, Colors.white), greaterThanOrEqualTo(4.5), reason: '"बदलें"');
    expect(contrastRatio(G.green, const Color(0xFF04140A)), greaterThanOrEqualTo(4.5), reason: '✓');
    // रिपोर्ट के लिए संख्याएँ
    for (final id in ids) {
      final bg = aajStripColor(id);
      // ignore: avoid_print
      print('contrast $id: title ${contrastRatio(bg, aajStripText).toStringAsFixed(2)} · sub ${contrastRatio(bg, aajStripSub(bg)).toStringAsFixed(2)} · go-vs-strip ${contrastRatio(bg, aajGoBg).toStringAsFixed(2)}');
    }
    // ignore: avoid_print
    print('contrast GO ${contrastRatio(aajGoBg, aajGoText).toStringAsFixed(2)} · change ${contrastRatio(AajExamBar.changeBg, Colors.white).toStringAsFixed(2)} · done ${contrastRatio(G.green, const Color(0xFF04140A)).toStringAsFixed(2)}');
  });

  for (final (lang, w) in _sizes) {
    final tag = '$lang${w.toInt()}';

    testWidgets('$tag आज (दरोगा): परीक्षा-पट्टी, प्रगति चार्ट, 7 मिशन एक-एक पंक्ति', (t) async {
      _phone(t, w, 640);
      final st = await _daroga(t, lang);
      await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: TodayTab()))));
      await settle(t);
      // परीक्षा बदलने की पट्टी ऊपर (पहली स्क्रीन में), नाम दरोगा
      final bar = find.byKey(const ValueKey('aaj_exam_bar'));
      expect(bar, findsOneWidget);
      expect(t.getRect(bar).bottom, lessThan(200));
      expect(find.descendant(of: bar, matching: find.text(st.examName('daroga'))), findsOneWidget);
      expect(find.text(st.s.t('aaj2_progress_t')), findsOneWidget);
      await _shot(t, '${tag}_01_aaj');

      final items = st.mission('daroga');
      expect(items.length, greaterThanOrEqualTo(7));
      for (final i in items) {
        final title = find.byKey(ValueKey('mtitle_${i.id}'));
        await t.ensureVisible(title);
        final p = t.renderObject<RenderParagraph>(title);
        expect(p.didExceedMaxLines, isFalse, reason: '$tag ${i.id}: "${(t.widget<Text>(title)).data}" एक पंक्ति में पूरा');
        expect(t.getSize(find.byKey(ValueKey('mission_bar_${i.id}'))).height, lessThanOrEqualTo(48));
      }
      // "आज/Today" दोहराया नहीं
      for (final i in items) {
        final s = t.widget<Text>(find.byKey(ValueKey('mtitle_${i.id}'))).data!;
        expect(s.contains('आज') || s.contains('Today') || s.contains("today's"), isFalse, reason: s);
      }
      await t.drag(find.byType(ListView).first, const Offset(0, -300));
      await _shot(t, '${tag}_02_aaj_missions');
      await teardown(t);
    });

    testWidgets('$tag साइड पैनल: यूज़र नेम बना हुआ', (t) async {
      _phone(t, w, 640);
      AppDrawer.resetSections();
      final st = await _daroga(t, lang, username: true);
      await t.pumpWidget(app(st, const HomeShell()));
      await settle(t);
      t.state<HomeShellState>(find.byType(HomeShell)).openMenu();
      await settle(t);
      expect(find.descendant(of: find.byKey(const ValueKey('drawer_id')), matching: find.text('${st.s.t('dr2_id')} · @aarav_bihar')), findsOneWidget);
      expect(find.byKey(const ValueKey('drawer_make_username')), findsNothing);
      // 320 पर भी पूरा यूज़र नेम (पहले "ID ·" के बाद कट जाता था)
      final idText = find.descendant(of: find.byKey(const ValueKey('drawer_id')), matching: find.byType(RichText));
      expect(t.renderObject<RenderParagraph>(idText).didExceedMaxLines, isFalse);
      await _shot(t, '${tag}_03_drawer_username');
      await teardown(t);
    });

    testWidgets('$tag साइड पैनल: यूज़र नेम नहीं बना → "यूज़र नेम बनाएँ"', (t) async {
      _phone(t, w, 640);
      AppDrawer.resetSections();
      final st = await _daroga(t, lang);
      await t.pumpWidget(app(st, const HomeShell()));
      await settle(t);
      t.state<HomeShellState>(find.byType(HomeShell)).openMenu();
      await settle(t);
      expect(find.byKey(const ValueKey('drawer_id')), findsNothing);
      expect(find.byKey(const ValueKey('drawer_make_username')), findsOneWidget);
      expect(find.text(st.s.t('aaj2_make_username')), findsOneWidget);
      await _shot(t, '${tag}_04_drawer_no_username');
      await teardown(t);
    });
  }

  testWidgets('लाइव प्रभाव: एक ही साझा लूप, बारी-बारी चमक; "कम एनिमेशन" में बिल्कुल स्थिर', (t) async {
    t.view.physicalSize = const Size(360 * 3, 900 * 3);
    t.view.devicePixelRatio = 3.0;
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
    final st = await _daroga(t, 'hi');
    await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: TodayTab()))));
    await t.pump(const Duration(milliseconds: 1800));
    // सारी पट्टियों को एक ही Animation मिलता है (एक AnimationController = एक लूप)
    final glows = {for (final e in find.byType(AajMissionStrip).evaluate()) (e.widget as AajMissionStrip).glow};
    expect(glows.length, 1);
    expect(glows.single, isNotNull);
    expect((glows.single! as AnimationController).isAnimating, isTrue);
    await expectLater(find.byKey(const ValueKey('home_mission')), matchesGoldenFile('goldens/aaj2/live_sweep_frame.png'));
    await t.pumpWidget(const SizedBox());
    await teardown(t);
  });

  testWidgets('कम एनिमेशन: चमक नहीं (glow = null)', (t) async {
    _phone(t, 360, 900);
    final st = await _daroga(t, 'hi');
    await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: TodayTab()))));
    await settle(t);
    for (final e in find.byType(AajMissionStrip).evaluate()) {
      expect((e.widget as AajMissionStrip).glow, isNull);
    }
    await teardown(t);
  });

  testWidgets('परीक्षा-पट्टी दबाने पर परीक्षा-शीट; दूसरी परीक्षा चुनते ही आज पन्ना उसी का', (t) async {
    _phone(t, 360, 800);
    final st = await _daroga(t, 'hi');
    await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: TodayTab()))));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('aaj_exam_change')));
    await settle(t);
    expect(find.byType(ExamSwitchSheet), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('exam_pick_sipahi')));
    await settle(t);
    expect(st.exam, 'sipahi');
    expect(find.descendant(of: find.byKey(const ValueKey('aaj_exam_bar')), matching: find.text(st.examName('sipahi'))), findsOneWidget);
    await teardown(t);
  });

  testWidgets('"यूज़र नेम बनाएँ" → login के बाद यूज़र नेम शीट (मौजूदा रास्ता)', (t) async {
    _phone(t, 360, 800);
    AppDrawer.resetSections();
    final st = await seeded(t, cloud: (c) => CloudService(store: MemoryDocStore(now: c.now), auth: MemoryAuth(nextUid: 'u_new')));
    await t.pumpWidget(app(st, const HomeShell()));
    await settle(t);
    t.state<HomeShellState>(find.byType(HomeShell)).openMenu();
    await settle(t);
    await t.tap(find.byKey(const ValueKey('drawer_make_username')));
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await settle(t);
    }
    expect(find.byKey(const ValueKey('un_field')), findsOneWidget);
    await teardown(t);
  });

  testWidgets('मॉक-पंक्ति (रविवार / छूटा मॉक) = "साप्ताहिक मॉक टेस्ट दो"', (t) async {
    _phone(t, 360, 1600);
    final st = await _daroga(t, 'hi');
    await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: TodayTab()))));
    await settle(t);
    // testNow बुधवार है; प्रोफ़ाइल 28 नवं से — 29 नवं का रविवार छूटा
    expect(Schedule.mockWindowOpen(testNow), isFalse);
    expect(find.descendant(of: find.byKey(const ValueKey('mission_bar_missed')), matching: find.text('साप्ताहिक मॉक टेस्ट दो')), findsOneWidget);
    await teardown(t);
  });
}
