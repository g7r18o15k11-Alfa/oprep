// क) आज पन्ना + साइड पैनल प्रोफ़ाइल — निदेशक का दूसरा फ़ीडबैक (19 दिसं 2026 रात, APK v0.5.1+20, बिहार दरोगा चुनकर)।
// • आज पन्ने के ऊपर परीक्षा बदलने की पट्टी (वही "अपनी परीक्षा बदलें" शीट)
// • 7 मिशन: ठोस रंग, सफ़ेद अक्षर ≥ 4.5:1, बड़ा सुनहरा "चलो ▶" ≥ 4.5:1, नाम एक पंक्ति में (320 पर भी)
// • मॉक-पंक्ति "साप्ताहिक मॉक टेस्ट दो"; प्रगति-डिब्बे का नाम "आज की पढ़ाई का प्रगति चार्ट"
// • साइड पैनल: बड़ा नाम + यूज़र नेम (बना हो तो); न बना हो तो "यूज़र नेम बनाएँ" छोटा बटन
// • (दौर 2, भाग 2) मिशन-पट्टियाँ साइड-पैनल की पट्टियों जैसी सपाट (ठोस रंग, कोई ग्रेडिएंट/झुकाव नहीं); 8 मिशन
//   (7 + साप्ताहिक मॉक); सुनहरी पट्टी "आज के मिशन 1/8" → प्रगति-पट्टी → "हर मिशन +5 · सब पूरे +25" → पट्टियाँ;
//   ख़ाली परीक्षा (NTPC) में मिशन 1/2 = साफ़ "ALFA … जल्द आ रहे हैं" पन्ना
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
import 'package:oprep/screens/alfa_soon.dart';
import 'package:oprep/screens/notes.dart' show NotesScreen;
import 'package:oprep/screens/oneliners.dart' show DailyOneLinersScreen;
import 'package:oprep/screens/home.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/gfx/game.dart' show G, SlantBorder;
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
    // पूरी हुई पट्टी (गहरा ठोस रूप) पर भी सफ़ेद शीर्षक साफ़; ✓ बटन पट्टी से अलग दिखे
    for (final id in ids) {
      final done = aajStripDoneColor(aajStripColor(id));
      expect(done.a, 1.0);
      expect(contrastRatio(done, aajStripText), greaterThanOrEqualTo(4.5), reason: '$id (पूरा) शीर्षक');
      expect(contrastRatio(done, aajDoneBg), greaterThanOrEqualTo(3), reason: '$id (पूरा) ✓ बनाम पट्टी');
    }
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

    testWidgets('$tag आज (दरोगा): परीक्षा-पट्टी, प्रगति चार्ट, "आज के मिशन N/8", 8 सपाट पट्टियाँ एक-एक पंक्ति', (t) async {
      _phone(t, w, 640);
      final st = await _daroga(t, lang);
      await t.pumpWidget(app(st, const HomeShell()));
      await settle(t);
      // परीक्षा बदलने की पट्टी ऊपर (शेल के PlayerBar/PageTitle/औज़ार ≈148dp के ठीक नीचे), नाम दरोगा
      final bar = find.byKey(const ValueKey('aaj_exam_bar'));
      expect(bar, findsOneWidget);
      expect(t.getRect(bar).bottom, lessThan(230));
      expect(find.descendant(of: bar, matching: find.text(st.examName('daroga'))), findsOneWidget);
      expect(find.text(st.s.t('aaj2_progress_t')), findsOneWidget);
      // शेल का शीर्षक "आज की पढ़ाई" (PageTitle) — पन्ना अपना दूसरा शीर्षक/हेडर नहीं लगाता
      expect(find.byKey(const ValueKey('page_title')), findsOneWidget);
      expect(find.byKey(const ValueKey('home_header')), findsOneWidget);
      await _shot(t, '${tag}_01_aaj');

      // 8 मिशन = 7 + साप्ताहिक मॉक; सुनहरी पट्टी "आज के मिशन" + "n/8"
      final items = st.mission('daroga');
      final strips = [
        for (final e in find.descendant(of: find.byKey(const ValueKey('mission_list')), matching: find.byType(AajMissionStrip)).evaluate()) e.widget as AajMissionStrip,
      ];
      expect(strips.length, 8);
      expect(strips.map((s) => s.task.id).toList(), ['notes', 'ol', 'ca', 'quiz', 'arcade', 'paper', 'room', 'missed']);
      final done = strips.where((s) => s.task.done).length;
      expect(find.descendant(of: find.byKey(const ValueKey('home_mission_head')), matching: find.text(st.s.t('aaj2_missions'))), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const ValueKey('home_mission_count'))).data, '$done/8');
      // क्रम: सुनहरी पट्टी → प्रगति-पट्टी → "हर मिशन +5 · सब पूरे +25" → पहली मिशन-पट्टी
      final head = t.getRect(find.byKey(const ValueKey('home_mission_head')));
      final hud = t.getRect(find.byKey(const ValueKey('home_mission_bar')));
      final coins = t.getRect(find.byKey(const ValueKey('home_mission_coins')));
      final first = t.getRect(find.byKey(const ValueKey('mission_bar_notes')));
      expect(head.bottom, lessThanOrEqualTo(hud.top));
      expect(hud.bottom, lessThanOrEqualTo(coins.top));
      expect(coins.bottom, lessThanOrEqualTo(first.top));
      expect(coins.top - hud.bottom, lessThan(12), reason: 'सिक्कों की पंक्ति प्रगति-पट्टी के ठीक नीचे');
      // "रेस्ट डे" संदेश प्रगति-डिब्बे में नहीं
      expect(find.descendant(of: find.byKey(const ValueKey('study_today')), matching: find.text(st.s.t('tk_rest'))), findsNothing);
      // वन-लाइनर का नाम लक्ष्य से मेल खाता है (50)
      expect(t.widget<Text>(find.byKey(const ValueKey('mtitle_ol'))).data, st.s.f('aaj2_m_ol', {'n': 50}));
      expect(t.widget<Text>(find.byKey(const ValueKey('mtitle_ol'))).data, lang == 'hi' ? '50 वन-लाइनर दोहराओ' : 'Revise 50 one-liners');

      for (final sw in strips) {
        final id = sw.task.id;
        final f = find.byKey(ValueKey('mission_bar_$id'));
        await t.ensureVisible(f);
        final title = find.byKey(ValueKey('mtitle_$id'));
        final p = t.renderObject<RenderParagraph>(title);
        expect(p.didExceedMaxLines, isFalse, reason: '$tag $id: "${(t.widget<Text>(title)).data}" एक पंक्ति में पूरा');
        expect(t.getSize(f).height, lessThanOrEqualTo(46));
        // सपाट: कोई Transform (झुकाव/perspective) नहीं; पट्टी का भराव एक ठोस रंग, ग्रेडिएंट नहीं
        expect(find.descendant(of: f, matching: find.byType(Transform)), findsNothing, reason: '$id: झुकाव नहीं');
        final box = t.widget<Container>(find.descendant(of: f, matching: find.byType(Container)).first);
        final deco = box.decoration! as ShapeDecoration;
        expect(deco.gradient, isNull, reason: '$id: ग्रेडिएंट नहीं');
        expect(deco.color, isNotNull);
        expect(deco.color!.a, 1.0, reason: '$id: ठोस रंग');
        expect(deco.shape, isA<SlantBorder>(), reason: '$id: बग़ल से तिरछे कटे किनारे');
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
      expect(find.text(st.s.t('aaj2_make_username')), findsWidgets);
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

  testWidgets('बिना छूटे मॉक के (सोम–शनि): आठवीं पट्टी "साप्ताहिक मॉक टेस्ट दो" 🔒 रवि — दबाने पर कुछ नहीं खुलता', (t) async {
    _phone(t, 360, 1600);
    final st = await _daroga(t, 'hi');
    st.profile.createdAt = '2026-12-01'; // 29 नवं के बाद बना — कोई मॉक छूटा नहीं
    await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: TodayTab()))));
    await settle(t);
    final f = find.byKey(const ValueKey('mission_bar_mock'));
    expect(f, findsOneWidget);
    expect(find.descendant(of: f, matching: find.text('साप्ताहिक मॉक टेस्ट दो')), findsOneWidget);
    expect(find.descendant(of: f, matching: find.text('रवि')), findsOneWidget);
    expect(t.widget<AajMissionStrip>(f).task.locked, isTrue);
    expect(t.widget<Text>(find.byKey(const ValueKey('home_mission_count'))).data, endsWith('/8'));
    await t.tap(f);
    await settle(t);
    expect(find.byType(TodayTab), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    await teardown(t);
  });

  // खंड K (20 दिसं): NTPC में अब NCERT मास्टर नोट्स + परीक्षा-वार वन-लाइनर (exam_coverage.py) — "ख़ाली परीक्षा" अब केवल
  // वह जिसकी सामग्री इस फ़ोन में ही नहीं (manifest नहीं → AlfaSoon); NTPC का मिशन सीधे नोट्स/वन-लाइनर खोलता है
  for (final kind in ['notes', 'ol']) {
    testWidgets('NTPC (नोट्स/वन-लाइनर अब हैं): मिशन "$kind" → सीधे पढ़ना, "जल्द आ रहे हैं" नहीं', (t) async {
      _phone(t, 360, 1600);
      final st = await seeded(t);
      st.currentExam = 'ntpc';
      await t.runAsync(() => st.repo.manifest('ntpc'));
      await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: TodayTab()))));
      await settle(t);
      await t.tap(find.byKey(ValueKey('mission_bar_$kind')));
      for (var i = 0; i < 4; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await settle(t);
      }
      expect(find.byType(AlfaSoonScreen), findsNothing);
      expect(find.byType(kind == 'notes' ? NotesScreen : DailyOneLinersScreen), findsOneWidget);
      await teardown(t);
    });
  }

  testWidgets('लाइव चमक-रेखा: बारी-बारी (एक समय में एक पट्टी), ठोस रेखा', (t) async {
    // AajGlintLine.x: अपनी बारी के बाहर null; बारी में बाएँ से दाएँ
    expect(AajGlintLine.x(0, 1, 8, 300), isNull);
    expect(AajGlintLine.x(.5 / 8, 0, 8, 300), isNotNull);
    expect(AajGlintLine.x(.5 / 8, 1, 8, 300), isNull);
    final a = AajGlintLine.x(1.1 / 8, 1, 8, 300)!, b = AajGlintLine.x(1.6 / 8, 1, 8, 300)!;
    expect(b, greaterThan(a));
  });

  // निदेशक के लिए सबूत: 360×800 — पूरा आज पन्ना (शेल सहित) + साइड पैनल
  testWidgets('360×800 सबूत: आज पन्ना + साइड पैनल (यूज़र नेम बना/नहीं बना)', (t) async {
    _phone(t, 360, 800);
    final st = await _daroga(t, 'hi', username: true);
    await t.pumpWidget(app(st, const HomeShell()));
    await settle(t);
    await _shot(t, 'hi360x800_01_aaj');
    await t.drag(find.byType(ListView).first, const Offset(0, -400));
    await _shot(t, 'hi360x800_02_aaj_missions');
    await teardown(t);
  });

  testWidgets('पूरा पन्ना एक चित्र में (360 × लंबा)', (t) async {
    _phone(t, 360, 1240);
    final st = await _daroga(t, 'hi');
    await t.pumpWidget(app(st, const HomeShell()));
    await settle(t);
    await _shot(t, 'hi360_full_aaj');
    await teardown(t);
  });
}
