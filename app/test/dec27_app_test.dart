// निदेशक की 27 दिसं 2026 की माँगें (0.6.3), ऐप की तरफ़: इस हफ़्ते के काम, अपना साप्ताहिक टेस्ट, आज का समाचार।
// golden (चित्र): flutter test --update-goldens test/dec27_app_test.dart → test/goldens/d27/
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/ai_teacher_api.dart' show AitResp;
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/coins.dart';
import 'package:oprep/core/news_store.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/core/theme.dart';
import 'package:oprep/engine/builder.dart';
import 'package:oprep/engine/mission.dart';
import 'package:oprep/engine/progress.dart';
import 'package:oprep/screens/launchers.dart';
import 'package:oprep/screens/news.dart';
import 'package:oprep/screens/papers.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/attention_popup.dart';
import 'package:oprep/widgets/common.dart' show AppScope, navigatorKey;
import 'package:oprep/widgets/today/today_tasks.dart';

import 'screens_test.dart' show seeded, app, settle, teardown;
import 'support/test_fonts.dart';

final saturday = DateTime(2026, 12, 5, 10);

void _phone(WidgetTester t, {double w = 360, double h = 740, double font = 1}) {
  t.view.physicalSize = Size(w * 2, h * 2);
  t.view.devicePixelRatio = 2;
  t.platformDispatcher.textScaleFactorTestValue = font;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _shot(WidgetTester t, String n) async {
  await settle(t);
  expect(t.takeException(), isNull, reason: n);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/d27/$n.png'));
}

Future<void> _wait(WidgetTester t, bool Function() ok, {int tries = 60}) async {
  for (var i = 0; i < tries && !ok(); i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 80));
  }
  expect(ok(), isTrue);
}

/// इस हफ़्ते पढ़े टॉपिक (नोट पूरा)
List<Topic> _read(AppState st, int n) {
  final ts = st.repo.manifestIfLoaded(st.exam)!.subjects.expand((x) => x.topics.take(2)).where((x) => x.hasNotes && x.q >= 12).take(n).toList();
  for (final x in ts) {
    st.progress.markNoteRead(st.exam, x);
  }
  return ts;
}

/// नमूना अंक: पाँच ख़बरें, लंबा पाठ
Map<String, Object?> _news(String date, {bool on = true, List<String> preview = const [], int n = 5, int v = 1}) => {
      'v': v,
      'on': on,
      'preview': preview,
      'next_url': '',
      'date': date,
      'title': {'hi': 'आज का समाचार', 'en': "Today's News"},
      'minutes': 2,
      'items': [
        for (var i = 0; i < n; i++)
          {
            'id': '$date-${i + 1}',
            'cat': ['award', 'bihar', 'sport', 'scheme', 'defence'][i % 5],
            'day': date,
            'hi': {
              't': ['22 बच्चों को प्रधानमंत्री राष्ट्रीय बाल पुरस्कार', 'दरभंगा के रोहित कुमार को राष्ट्रीय बाल पुरस्कार', 'महिला टी-20: भारत ने दक्षिण अफ्रीका को 5 विकेट से हराया', 'नमूना योजना का शीर्षक, जो दो पंक्तियों तक लंबा जा सकता है', 'नमूना रक्षा समाचार'][i % 5],
              'p': 'राष्ट्रपति द्रौपदी मुर्मु ने 26 दिसंबर को नई दिल्ली में 22 बच्चों को यह पुरस्कार दिया। ये बच्चे 16 राज्यों और केंद्र शासित प्रदेशों से हैं।',
            },
            'en': i == 0 ? {'t': '22 children receive the national award', 'p': 'President Droupadi Murmu gave the award to 22 children in New Delhi.'} : null,
            'src': [
              {
                'name': {'hi': 'PIB, भारत सरकार', 'en': 'PIB, Govt. of India'},
                'url': 'https://pib.gov.in/x',
              },
            ],
          },
      ],
      'mcq': [
        for (var i = 0; i < 3; i++)
          {
            'id': '$date-q$i',
            'item': '$date-1',
            'a': 2,
            'hi': {'q': 'प्रश्न ${i + 1}: कितने बच्चों को पुरस्कार मिला?', 'o': ['16', '20', '22', '26'], 'x': '22 बच्चों को।'},
            'en': null,
          },
      ],
      'audio': {'hi': null, 'en': null},
      'say': {'hi': ['आज का समाचार।'], 'en': null},
    };

NewsStore _store(AppState st, Object? Function(String url) body) => NewsStore(st.store, st.clock, http: (m, uri, h, b, to) async {
      final x = body('$uri');
      return x == null ? const AitResp(0, '') : AitResp(200, x is String ? x : jsonEncode(x));
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
  });
  setUp(() {
    RecordingController.instance = RecordingController(port: FakeRecorderPort());
    AttentionQueue.instance.clear();
  });

  group('हफ़्ता', () {
    testWidgets('एक बार ही गिनती, लक्ष्य पर सिक्के, सब पूरे = बड़ा इनाम; सोमवार को नया; पुराना डेटा बचता है', (t) async {
      final st = await seeded(t);
      st.clock.set(saturday);
      final p = st.progress;
      final c0 = st.coins.earned;
      expect(p.week, '2026-11-30', reason: 'हफ़्ता सोमवार से');
      expect(p.markWeek('loot', lootMatch, target: weekLootSteps), isFalse);
      expect(p.markWeek('loot', lootMatch, target: weekLootSteps), isFalse, reason: 'दूसरा मैच शेयर की जगह नहीं लेता');
      expect(st.coins.earned, c0);
      expect(p.markWeek('loot', lootShare, target: weekLootSteps), isTrue);
      expect(st.coins.earned, c0 + CoinRules.weekTask);
      for (final i in st.weekItems()) {
        if (!i.done) p.markWeek(i.id, 'x');
      }
      st.settle();
      st.settle();
      expect(p.weeksWon, 1);
      expect(p.weekCount('all'), 1);
      st.store.flush();
      await t.runAsync(st.reloadLocal);
      expect(st.progress.weeksWon, 1);
      expect(st.weekItems().where((i) => i.id != 'wfix').every((i) => i.done), isTrue);
      st.clock.set(DateTime(2026, 12, 7, 6)); // अगला सोमवार
      expect(st.weekItems().any((i) => i.done), isFalse);
      await teardown(t);
    });

    test('वज़न से बँटवारा: हर टॉपिक से कम से कम 1, ज़्यादा वज़न को ज़्यादा, सीमा से ऊपर नहीं', () {
      expect(StudyBuilder.shareByWeight([30, 10, 1], [99, 99, 99], 25).reduce((a, b) => a + b), 25);
      final n = StudyBuilder.shareByWeight([30, 10, 1], [99, 99, 99], 25);
      expect(n[0] > n[1] && n[1] > n[2] && n[2] >= 1, isTrue, reason: '$n');
      expect(StudyBuilder.shareByWeight([30, 1], [3, 4], 25), [3, 4], reason: 'नए प्रश्न ख़त्म = टेस्ट छोटा');
      expect(StudyBuilder.shareByWeight([5, 4, 3], [9, 9, 9], 2), [1, 1, 0], reason: 'जगह कम हो तो ऊँचे वज़न वाले');
    });

    testWidgets('साप्ताहिक टेस्ट: केवल इसी हफ़्ते पढ़े टॉपिक, केवल नए प्रश्न, ग़लत हुए अधिकतम 2; दोबारा खोलने पर वही; हफ़्ता बदलने पर अधूरा बचे', (t) async {
      _phone(t);
      final st = await seeded(t);
      st.progress.reset();
      st.clock.set(DateTime(2026, 11, 25, 9));
      final old = _read(st, 5).last; // पिछले हफ़्ते पढ़ा
      st.clock.set(saturday);
      final ts = _read(st, 4);
      expect(st.progress.studiedTopics(st.exam, st.progress.week), [for (final x in ts) x.id]);
      final all = (await t.runAsync(() => st.repo.topicQuestions(st.exam, ts.first)))!;
      for (final q in all.take(5)) {
        st.progress.answer(st.exam, q, false);
      }
      final spec = (await t.runAsync(() => Launch.weekTest(st, st.exam)))!;
      expect(spec.examMode, isTrue);
      expect(spec.questions.length, StudyBuilder.weekTestSize);
      expect({for (final q in spec.questions) q.topic}, {for (final x in ts) x.id}, reason: 'हर पढ़ा टॉपिक है, कोई और नहीं');
      expect(spec.questions.any((q) => q.topic == old.id), isFalse);
      final seen = spec.questions.where((q) => st.progress.qa.containsKey(q.id));
      expect(seen.length, 2, reason: 'ग़लत हुए अधिकतम 2; बाकी सब नए');
      final again = (await t.runAsync(() => Launch.weekTest(st, st.exam)))!;
      expect([for (final q in again.questions) q.id], [for (final q in spec.questions) q.id]);

      // आधा करके छोड़ा, नया हफ़्ता लगा: वही टेस्ट आगे से
      await t.pumpWidget(app(st, const SizedBox()));
      navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => TestScreen(spec: spec)));
      await settle(t);
      final s = t.state<TestScreenState>(find.byType(TestScreen));
      for (var i = 0; i < 6; i++) {
        s.goTo(i);
        s.select(0);
      }
      navigatorKey.currentState!.pop();
      await settle(t);
      st.clock.set(DateTime(2026, 12, 8, 9));
      expect(Launch.weekUnfinished(st, st.exam), '2026-11-30');
      final back = (await t.runAsync(() => Launch.weekTest(st, st.exam, resumeLast: true)))!;
      expect(testResumeKey(back), testResumeKey(spec));
      expect([for (final q in back.questions) q.id], [for (final q in spec.questions) q.id]);
      await teardown(t);
    });

    testWidgets('आज पन्ना: रोज़ के 6 और हफ़्ते के 3 निदेशक के नाम-क्रम में; साप्ताहिक टेस्ट अब पेपर वाले पन्ने पर (शनि-रवि)', (t) async {
      _phone(t, h: 1240);
      final st = await seeded(t);
      await t.pumpWidget(app(st, const HomeShell()));
      await settle(t);
      List<String> names(String list) => [for (final e in find.descendant(of: find.byKey(ValueKey(list)), matching: find.byType(AajMissionStrip)).evaluate()) (e.widget as AajMissionStrip).task.title];
      expect(names('mission_list'), ['करंट अफ़ेयर्स', 'एसेंशियल किट', 'स्टडी नोट्स', '50 वन-लाइनर्स', 'MCQ गेम', 'मॉक टेस्ट']);
      expect(names('week_list'), ['पिछले वर्षों का पेपर', 'दोस्त के साथ Coin Loot खेलो, रिकॉर्ड और शेयर करो', 'अपनी ग़लतियाँ सुधारें']);
      expect(t.getTopLeft(find.byKey(const ValueKey('week_head'))).dy, greaterThan(t.getBottomLeft(find.byKey(const ValueKey('mission_list'))).dy));
      await _shot(t, 'mission_hi360');
      st.progress.reset();
      navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => PapersScreen(exam: st.exam)));
      await _wait(t, () => find.byKey(const ValueKey('mt_week_row')).evaluate().isNotEmpty);
      await settle(t);
      await t.tap(find.byKey(const ValueKey('mt_week_row')));
      await settle(t);
      expect(find.byKey(const ValueKey('week_small')), findsNothing, reason: 'बुधवार: बंद, केवल बताता है कि कब खुलेगा');
      st.clock.set(saturday);
      navigatorKey.currentState!.pop();
      await settle(t);
      navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => PapersScreen(exam: st.exam)));
      await _wait(t, () => find.byKey(const ValueKey('mt_week_row')).evaluate().isNotEmpty);
      await settle(t);
      await t.tap(find.byKey(const ValueKey('mt_week_row')));
      await settle(t);
      expect(find.byKey(const ValueKey('week_small')), findsOneWidget);
      expect(find.byKey(const ValueKey('week_start')), findsNothing);
      await _shot(t, 'week_none');
      await t.tap(find.byKey(const ValueKey('week_study')));
      await settle(t);
      expect(HomeShellState.current!.index, 1, reason: 'पढ़ाई टैब');
      await teardown(t);
    });

    for (final (lang, w, font) in [('hi', 320.0, 1.3), ('en', 320.0, 1.3), ('en', 360.0, 1.0)]) {
      testWidgets('आज पन्ना $lang ${w.toInt()} ×$font: नाम कटे नहीं, छूने की जगह ≥ 40', (t) async {
        _phone(t, w: w, h: 1300, font: font);
        final st = await seeded(t, lang: lang);
        await t.pumpWidget(app(st, const HomeShell()));
        await settle(t);
        for (final e in find.byType(AajMissionStrip).evaluate()) {
          expect(e.size!.height, greaterThanOrEqualTo(40));
        }
        await _shot(t, 'mission_$lang${w.toInt()}_${(font * 10).round()}');
        await teardown(t);
      });
    }

    testWidgets('साप्ताहिक टेस्ट का नतीजा: टॉपिक-वार, नोट का बटन, पिछले हफ़्ते से तुलना, हफ़्ते का काम पूरा', (t) async {
      _phone(t);
      final st = await seeded(t);
      st.progress.reset();
      st.clock.set(saturday);
      _read(st, 5);
      st.progress.addTest(TestRecord(id: 'w0', kind: 'week_test', exam: st.exam, title: 'x', ts: 1, n: 25, correct: 9, wrong: 16, score: 9, max: 25, durationSec: 60, weekKey: '2026-11-23'));
      final spec = (await t.runAsync(() => Launch.weekTest(st, st.exam)))!;
      await t.pumpWidget(app(st, const SizedBox()));
      navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => TestScreen(spec: spec)));
      await settle(t);
      final s = t.state<TestScreenState>(find.byType(TestScreen));
      for (var i = 0; i < 20; i++) {
        s.goTo(i);
        s.select(i.isEven ? s.qs[i].answer : (s.qs[i].answer + 1) % 4);
      }
      for (var i = 0; i < 125; i++) {
        await t.pump(const Duration(seconds: 1));
      }
      s.submit();
      await settle(t);
      await _wait(t, () => find.byType(ResultScreen).evaluate().isNotEmpty);
      expect(st.progress.tests.firstWhere((r) => r.id != 'w0' && r.kind == 'week_test').durationSec, inInclusiveRange(120, 140), reason: 'असली बीता समय, 00:00 नहीं');
      expect(find.byKey(const ValueKey('week_topics')), findsOneWidget);
      expect(find.text(st.s.f('wk_up', {'n': 4})), findsOneWidget);
      await _shot(t, 'week_result');
      await teardown(t);
    });
  });

  group('समाचार', () {
    testWidgets('सख़्त जाँच: बंद, preview, नया ढाँचा, 3 से कम, टूटा JSON, एक छलाँग; सिक्के एक बार; 30 अंक', (t) async {
      final st = await seeded(t);
      st.clock.set(DateTime(2026, 12, 5, 10));
      Object? body = _news('2026-12-05', on: false, preview: ['h:f9fc23a0']);
      final n = _store(st, (u) => body);
      await n.refresh();
      expect(n.visible, isFalse, reason: 'छात्रों को नहीं');
      expect(NewsStore.previewMark('ABCD-1234'), 'h:13a87fd1', reason: 'server वाली छाप');
      n.appId = 'ZZ99ZZ99';
      expect(n.visible, isFalse, reason: 'छाप किसी और फ़ोन की');
      n.appId = 'AB12-CD34';
      expect(n.visible, isTrue, reason: 'डैश से फ़र्क़ नहीं');
      n.appId = 'AB12CD34';
      expect(n.visible, isTrue, reason: 'निदेशक का फ़ोन');
      expect(n.popupDue, isTrue);
      n.popupShown();
      expect(n.popupDue, isFalse, reason: 'दिन में एक बार');
      body = null;
      await n.refresh(force: true);
      expect(n.today, isNotNull, reason: 'नेट नहीं = सहेजा अंक रहे');
      body = 'टूटा {';
      await n.refresh(force: true);
      expect(n.today, isNotNull);
      body = _news('2026-12-05', n: 2);
      await n.refresh(force: true);
      expect(n.today, isNull, reason: 'ख़बर हटाई गई तो फ़ोन से भी हटे');
      body = _news('2026-12-05', v: 2);
      await n.refresh(force: true);
      expect(n.visible, isFalse);
      final hop = _store(st, (u) => u == kNewsUrl ? {..._news('2026-12-05', on: false), 'next_url': 'https://x.in/a.json'} : {..._news('2026-12-05'), 'next_url': 'https://y.in/'});
      await hop.refresh();
      expect(hop.visible, isTrue, reason: 'एक ही छलाँग');
      expect((hop.payOnce(['a', 'b']), hop.payOnce(['a', 'c'])), (2, 1));
      for (var d = 1; d <= 31; d++) {
        st.clock.set(DateTime(2027, 1, d, 10));
        final x = _store(st, (u) => _news('2027-01-${'$d'.padLeft(2, '0')}'));
        x.load();
        await x.refresh();
        if (d == 31) expect(x.issues.length, NewsStore.keepIssues);
      }
      await teardown(t);
    });

    testWidgets('popup घर पर, दिन में एक बार, ✕; खेल/टेस्ट के बीच नहीं; आख़िर तक पढ़ा = मिशन पूरा; फिर पन्ना', (t) async {
      _phone(t);
      final st = await seeded(t);
      Object? body = _news(st.today);
      NewsStore.defaultHttp = (m, uri, h, b, to) async => AitResp(200, jsonEncode(body));
      addTearDown(() => body = null);
      await t.pumpWidget(AppScope(
        notifier: st,
        child: MaterialApp(
            theme: buildTheme(), debugShowCheckedModeBanner: false, navigatorKey: navigatorKey, home: const HomeShell(), builder: (c, w) => AttentionHost(navigatorKey: navigatorKey, child: w!)),
      ));
      await settle(t);
      // कोई दूसरा पन्ना (टेस्ट) खुला हो तो popup रुका रहे
      navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('टेस्ट चल रहा है'))));
      await settle(t);
      await t.runAsync(() => st.news.refresh(force: true));
      await settle(t);
      expect(AttentionQueue.instance.items.where((x) => x.id.startsWith('news')), isEmpty);
      navigatorKey.currentState!.pop();
      await settle(t);
      expect(find.byKey(const ValueKey('news_popup')), findsOneWidget);
      await _shot(t, 'news_popup');
      expect(st.progress.doneToday('news'), isFalse);
      await t.drag(find.byKey(const ValueKey('news_list')), const Offset(0, -3000));
      await settle(t);
      expect(st.progress.doneToday('news'), isTrue);
      expect(find.byKey(const ValueKey('news_quiz')), findsOneWidget);
      await _shot(t, 'news_popup_end');
      await t.tap(find.byKey(const ValueKey('news_close')));
      await settle(t);
      expect(find.byKey(const ValueKey('news_popup')), findsNothing);
      navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => const SizedBox()));
      await settle(t);
      navigatorKey.currentState!.pop();
      await settle(t);
      expect(find.byKey(const ValueKey('news_popup')), findsNothing, reason: 'आज दोबारा नहीं');
      expect(find.byKey(const ValueKey('mission_bar_news')), findsNothing, reason: 'समाचार "आज" की सूची में नहीं (28 दिसं)');
      expect(st.weekItems().map((m) => m.id), contains('loot'));
      await _shot(t, 'mission_news');
      navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => const NewsScreen()));
      await settle(t);
      await _shot(t, 'news_page');
      await teardown(t);
    });

    testWidgets('आज का अंक न हो (नेट नहीं, 404, ख़ाली, 2 ख़बरें, कल का अंक): popup नहीं खुलता, ऐप सामान्य', (t) async {
      _phone(t);
      final st = await seeded(t);
      Object? body;
      var code = 200;
      NewsStore.defaultHttp = (m, uri, h, b, to) async => switch (body) { null => const AitResp(0, ''), final String x => AitResp(code, x), final x => AitResp(code, jsonEncode(x)) };
      await t.pumpWidget(AppScope(
        notifier: st,
        child: MaterialApp(
            theme: buildTheme(), debugShowCheckedModeBanner: false, navigatorKey: navigatorKey, home: const HomeShell(), builder: (c, w) => AttentionHost(navigatorKey: navigatorKey, child: w!)),
      ));
      await settle(t);
      final kal = DateTime.parse(st.today).subtract(const Duration(days: 1)).toIso8601String().substring(0, 10);
      for (final (c, b) in <(int, Object?)>[(200, null), (404, ''), (200, ''), (200, '{}'), (200, _news(st.today, n: 0)), (200, _news(st.today, n: 2)), (200, _news(kal))]) {
        (code, body) = (c, b);
        await t.runAsync(() => st.news.refresh(force: true));
        await settle(t);
        expect(st.news.popupDue, isFalse, reason: '$c $b');
        expect(find.byKey(const ValueKey('news_popup')), findsNothing, reason: '$c $b');
        expect(AttentionQueue.instance.items.where((x) => x.id.startsWith('news')), isEmpty);
        expect(t.takeException(), isNull);
      }
      await teardown(t);
    });

    testWidgets('320 × 1.3 English: कुछ कटे नहीं; English न हो तो हिंदी पाठ', (t) async {
      _phone(t, w: 320, h: 568, font: 1.3);
      final st = await seeded(t, lang: 'en');
      NewsStore.defaultHttp = (m, uri, h, b, to) async => AitResp(200, jsonEncode(_news(st.today)));
      await t.runAsync(() => st.news.refresh(force: true));
      await t.pumpWidget(app(st, const NewsScreen()));
      await _shot(t, 'news_en320');
      expect(find.text('22 children receive the national award'), findsOneWidget);
      await teardown(t);
    });
  });
}
