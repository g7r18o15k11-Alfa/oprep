// v0.3.7 (निदेशक की v0.3.6 पर राय): पढ़ाई टैब में क़दम-1 डिब्बे के अंदर तीन बटन, MCQ के बाद कठिनाई + "कितने प्रश्न",
// रिकॉर्डिंग-शीट के डिब्बे (username/नाम, 10 · 20 · कस्टम), रिकॉर्डिंग के दृश्य (2:3 खाना, 3 s intro, सुनहरी पट्टी),
// सेल्फ़ स्टडी रूम, प्रगति की सूची + सुझाव-popup, मेनू में पढ़ने के तीन तरीक़े, हल्का बिना-आवाज़ मार्गदर्शन।
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/record_prefs.dart';
import 'package:oprep/screens/game_practice.dart';
import 'package:oprep/screens/launchers.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/screens/progress.dart';
import 'package:oprep/screens/record_flow.dart';
import 'package:oprep/screens/room.dart';
import 'package:oprep/screens/study.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/coach_marks.dart';
import 'package:oprep/widgets/rec_visuals.dart';
import 'package:oprep/widgets/record_layer.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ArcadePractice, ArcadePlayInfo, PracticeRequest;

import 'screens_test.dart' show seeded, app, settle, teardown;

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  final mukta = FontLoader('Mukta')
    ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf'));
  await mukta.load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
}

void phone(WidgetTester t, {double w = 360, double h = 800}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> shot(WidgetTester t, String name) async {
  await settle(t);
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump();
  expect(t.takeException(), isNull, reason: 'no overflow in $name');
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/v37/$name.png'));
}

Future<void> pumpTab(WidgetTester t, AppState st, Widget tab) async {
  await t.pumpWidget(app(st, Scaffold(body: SafeArea(child: tab))));
  await settle(t);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });

  // ================================================================== 1. पढ़ाई टैब
  group('पढ़ाई टैब: क़दम-1 डिब्बे में तीन बटन, MCQ के बाद कठिनाई + गिनती', () {
    for (final lang in ['hi', 'en']) {
      for (final w in [360.0, 320.0]) {
        testWidgets('$lang ${w.toInt()} पढ़ाई टैब + MCQ शीट', (t) async {
          phone(t, w: w);
          final st = await seeded(t, lang: lang);
          await pumpTab(t, st, const StudyTab());
          final box = find.byKey(const ValueKey('study_step1'));
          expect(find.descendant(of: box, matching: find.byKey(const ValueKey('study_go_mcq'))), findsOneWidget);
          expect(find.byKey(const ValueKey('lvl_1')), findsNothing, reason: 'स्तर पढ़ाई टैब पर नहीं');
          await shot(t, '${lang}_${w.toInt()}_study');
          await teardown(t);
        });
      }
    }

    testWidgets('v0.3.8: MCQ दबाने पर सीधे एक खिड़की — सारे स्तरों का सेट, पिछला स्तर पहले से, टॉपिक-डिब्बे की पंक्ति', (t) async {
      phone(t);
      final st = await seeded(t);
      st.setStudyFinder(st.exam, {...?st.studyFinder[st.exam], 'lvl': 2});
      PracticeRequest? req;
      GamePractice.opener = (c, {required config, required request, openExamRunner}) async {
        req = request;
        return null;
      };
      addTearDown(() => GamePractice.opener = ArcadePractice.open);
      await pumpTab(t, st, const StudyTab());
      await t.tap(find.byKey(const ValueKey('study_go_mcq')));
      for (var i = 0; i < 4; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await settle(t);
      }
      expect(find.byType(AlertDialog), findsNothing, reason: '"तैयार हो रहा है" वाली रोकने वाली खिड़की नहीं');
      expect(req, isNotNull);
      expect(req!.initialLevel, 2);
      expect(req!.initialCount, 10);
      expect(req!.subtitle, isNotEmpty);
      expect({for (final q in req!.questions) q.level}.length, greaterThan(1), reason: 'सारे स्तर — चुनाव खिड़की पर');
      expect(req!.roundSize, isNull);
      await teardown(t);
    });
  });

  // ================================================================== 2. सेल्फ़ स्टडी रूम
  group('सेल्फ़ स्टडी रूम', () {
    for (final lang in ['hi', 'en']) {
      for (final w in [360.0, 320.0]) {
        testWidgets('$lang ${w.toInt()} नाम, साफ़ पाठ, रुका-टाइमर डिब्बा, ब्रेक ज़ोन पट्टी', (t) async {
          phone(t, w: w, h: 1400);
          final st = await seeded(t, lang: lang);
          st.room.endedRed = true;
          await pumpTab(t, st, const RoomTab());
          expect(find.text(st.s.t('room_title')), findsOneWidget);
          expect(st.s.t('room_title'), lang == 'hi' ? 'सेल्फ़ स्टडी रूम' : 'Self Study Room');
          expect(st.s.t('tab_room'), st.s.t('room_title'));
          expect(find.byKey(const ValueKey('room_red_ended')), findsOneWidget);
          expect(find.byKey(const ValueKey('room_break')), findsOneWidget);
          await shot(t, '${lang}_${w.toInt()}_room');
          await teardown(t);
        });
      }
    }
  });

  // ================================================================== 3. रिकॉर्डिंग की पसंद (v0.3.8 शीट: v038_test.dart)
  test('पसंद सहेजी जाती है (नाम/username, गिनती)', () {
    final p = RecordPrefs()
      ..count = 20
      ..countCustom = false;
    expect(p.chosenCount(25), 20);
    expect(p.chosenCount(12), 12);
    expect(RecordPrefs.fromJson(p.toJson()).count, 20);
    expect(RecordPrefs.fromJson((RecordPrefs()..showRealName = true).toJson()).showRealName, isTrue);
  });

  // ================================================================== 4. रिकॉर्डिंग के दृश्य
  group('रिकॉर्डिंग के दृश्य', () {
    test('intro 1 सेकंड ज़्यादा (3 s), हलचल 2 s · चेहरे का खाना 2:3 खड़ा', () {
      expect(introDuration, const Duration(seconds: 3));
      expect(introAnimDuration, const Duration(seconds: 2));
      for (final large in [false, true]) {
        final s = faceBoxSize(large);
        expect(s.width / s.height, closeTo(2 / 3, .001));
      }
      expect(recIdentity(realName: true, name: 'आरव कुमार', username: 'aarav'), 'आरव कुमार');
      expect(recIdentity(realName: true, name: ' ', username: 'aarav'), '@aarav');
      expect(recIdentity(realName: false, name: 'आरव', username: 'aarav'), '@aarav');
    });

    for (final lang in ['hi', 'en']) {
      testWidgets('$lang नीचे की पट्टी (नाम चुना) + लाल रिकॉर्ड बटन', (t) async {
        phone(t, h: 300);
        final st = await seeded(t, lang: lang);
        await t.pumpWidget(app(
            st,
            const Scaffold(
              backgroundColor: Color(0xFF0B0E14),
              body: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                RecordStartButton(info: ArcadePlayInfo(gameId: 'practice', titleHi: 'प्रश्न-बारिश', titleEn: 'Question Rain', maxCount: 25)),
                RecStrip(mode: RecMode.game, username: 'aarav_kne', name: 'आरव कुमार', district: 'किशनगंज'),
                RecStrip(mode: RecMode.game, username: 'aarav_kne', district: 'Kishanganj'),
              ]),
            )));
        await settle(t);
        expect(find.text('आरव कुमार · किशनगंज · oprep.in'), findsOneWidget);
        expect(find.text('@aarav_kne · Kishanganj · oprep.in'), findsOneWidget);
        expect(find.text(alfaPowered), findsNWidgets(2));
        await shot(t, '${lang}_rec_strip_button');
        await teardown(t);
      });
    }
  });

  // ================================================================== 5. प्रगति
  group('मेरी प्रगति: सूची + सुझाव-popup', () {
    for (final lang in ['hi', 'en']) {
      testWidgets('$lang आज/हफ़्ता एक डिब्बे में सूची', (t) async {
        phone(t, h: 1600);
        final st = await seeded(t, lang: lang);
        ProgressTab.tipsEnabled = false;
        addTearDown(() => ProgressTab.tipsEnabled = true);
        await pumpTab(t, st, const ProgressTab());
        final list = find.byKey(const ValueKey('pg_today_list'));
        expect(list, findsOneWidget);
        for (final k in ['tile_today', 'tile_week', 'tile_q', 'tile_coins']) {
          expect(find.descendant(of: list, matching: find.byKey(ValueKey(k))), findsOneWidget, reason: k);
        }
        await t.pump(const Duration(seconds: 8)); // सूचनाएँ हटें
        await shot(t, '${lang}_progress_list');
        await teardown(t);
      });
    }

    testWidgets('सुझाव: एक बार में एक, बंद करने लायक, दिन में एक बार', (t) async {
      phone(t);
      final st = await seeded(t);
      // ग़लती-डायरी में एक प्रश्न → "fix" सुझाव
      final m = st.repo.manifestIfLoaded(st.exam)!;
      Question? q;
      await t.runAsync(() async => q = (await st.repo.subjectQuestions(st.exam, m.subjects.firstWhere((s) => s.q > 0))).first);
      st.progress.answer(st.exam, q!, false);
      ProgressTab.tipDelay = Duration.zero;
      addTearDown(() => ProgressTab.tipDelay = const Duration(milliseconds: 700));
      await pumpTab(t, st, const ProgressTab());
      expect(find.byKey(const ValueKey('pg_tip')), findsOneWidget);
      await shot(t, 'hi_progress_tip');
      await t.tap(find.byKey(const ValueKey('pg_tip_close')));
      await settle(t);
      expect(find.byKey(const ValueKey('pg_tip')), findsNothing);
      // हर सुझाव दिन में एक ही बार: अगली बार कोई दूसरा (या कोई नहीं) — वही दोबारा कभी नहीं
      final shown = <String>{...(st.store.read(ProgressTab.tipKey) ?? const {}).keys};
      expect(shown, contains('fix'));
      for (var visit = 0; visit < 4; visit++) {
        await t.pumpWidget(const SizedBox());
        await settle(t);
        await pumpTab(t, st, const ProgressTab());
        if (find.byKey(const ValueKey('pg_tip')).evaluate().isEmpty) break;
        final now = {...(st.store.read(ProgressTab.tipKey) ?? const {}).keys};
        expect(now.length, shown.length + 1, reason: 'एक बार में एक, नया ही');
        shown.addAll(now);
        await t.tap(find.byKey(const ValueKey('pg_tip_close')));
        await settle(t);
      }
      await t.pumpWidget(const SizedBox());
      await settle(t);
      await pumpTab(t, st, const ProgressTab());
      expect(find.byKey(const ValueKey('pg_tip')), findsNothing, reason: 'सब दिख चुके — आज और नहीं');
      await teardown(t);
    });
  });

  // ================================================================== 6. मेनू
  group('मेनू: "पढ़ाई का सामान" में पढ़ने के तीन तरीक़े', () {
    for (final lang in ['hi', 'en']) {
      for (final w in [360.0, 320.0]) {
        testWidgets('$lang ${w.toInt()} स्टडी नोट्स · वन-लाइनर · MCQ अभ्यास', (t) async {
          phone(t, w: w);
          final st = await seeded(t, lang: lang);
          final dw = w * .8 > 320 ? 320.0 : w * .8;
          await t.pumpWidget(app(st, Scaffold(drawer: SizedBox(width: dw, child: const AppDrawer()), body: const SizedBox())));
          await settle(t);
          t.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
          await settle(t);
          for (final k in ['dr_notes', 'dr_ol', 'dr_mcq', 'dr_ess', 'dr_ca']) {
            expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
          }
          await shot(t, '${lang}_${w.toInt()}_drawer_material');
          await teardown(t);
        });
      }
    }
  });

  // ================================================================== 7. मार्गदर्शन
  group('मार्गदर्शन: सिर्फ़ 3 टैब, हर एक पर ≤2, आवाज़ नहीं', () {
    testWidgets('hi पढ़ाई टैब: पहला क़दम हल्के परदे के साथ', (t) async {
      phone(t);
      final st = await seeded(t);
      st.store.write(TourStore.key, {'new': true, 'seen': <String>[]});
      await t.pumpWidget(app(st, Scaffold(body: SafeArea(child: Builder(builder: (c) {
        maybeShowTour(c, 'study');
        return const StudyTab();
      })))));
      await settle(t);
      await t.pump(const Duration(milliseconds: 600));
      await settle(t);
      expect(find.byKey(const ValueKey('tour_bubble')), findsOneWidget);
      expect(find.text(st.s.t('t7_tour_study_1')), findsOneWidget);
      await shot(t, 'hi_tour_study_1');
      await t.tap(find.byKey(const ValueKey('tour_next')));
      await settle(t);
      expect(find.text(st.s.t('t7_tour_study_2')), findsOneWidget);
      await shot(t, 'hi_tour_study_2');
      await t.tap(find.byKey(const ValueKey('tour_next')));
      await settle(t);
      expect(find.byKey(const ValueKey('tour_bubble')), findsNothing);
      await teardown(t);
    });
  });

  // ================================================================== 8. मिशन की रोज़ की क्विज़ (निदेशक का नियम)
  group('मिशन-क्विज़: लक्ष्य जितने प्रश्न पर ही ✓', () {
    test('tk_quiz_t लक्ष्य उसी constant से', () {
      expect(Launch.missionQuizTarget, 20); // निदेशक 19 दिसं 2026: मिशन 4 = MCQ गेम, 20 सवाल
    });

    testWidgets('गिनती पहले से 45 + नोट; 10 पर सिक्के हाँ, ✓ नहीं; 45 पर ✓', (t) async {
      final st = await seeded(t);
      st.progress.doneByDay.clear();
      late TestSpec spec;
      await t.runAsync(() async => spec = (await Launch.dailyQuiz(st, st.exam))!);
      final n = Launch.missionQuizTarget;
      expect(spec.questions.length, greaterThanOrEqualTo(n));
      expect((spec.count, spec.minCount), (n, n));
      expect(st.s.f('tk_quiz_t', {'n': n}), contains('$n'));
      // खेल का शुरू-पन्ना: वही गिनती + "मिशन पूरा करने के लिए कम-से-कम 45 प्रश्न करें"
      final req = GamePractice(st, spec).request();
      expect(req.initialCount, n);
      expect(req.countNote, st.s.f('t7_quiz_min', {'n': n}));
      // 10 प्रश्न: सिक्के मिलते हैं, मिशन का ✓ नहीं
      final coins0 = st.coins.balance;
      final ten = spec.questions.take(10).toList();
      recordRun(st, spec, ten, {for (var i = 0; i < ten.length; i++) i: ten[i].answer}, durationSec: 60, attemptId: 'a', answeredLive: false);
      expect(st.progress.doneToday('quiz'), isFalse);
      expect(st.coins.balance, greaterThan(coins0));
      // 45 प्रश्न: ✓
      final all = spec.questions.take(n).toList();
      recordRun(st, spec, all, {for (var i = 0; i < all.length; i++) i: all[i].answer}, durationSec: 600, attemptId: 'b', answeredLive: false);
      expect(st.progress.doneToday('quiz'), isTrue);
      // दूसरी जगह (टॉपिक MCQ) शर्त नहीं, पहले से 10
      expect(missionQuizDone(TestSpec(kind: 'topic', exam: st.exam, title: 'x', questions: const []), 3), isTrue);
      await teardown(t);
    });
  });
}
