// फ़ोन-जाँच 3 (निदेशक, 20 दिसं), खंड B — MCQ चलते समय/बाद (परीक्षा-runner TestScreen + खेल-अभ्यास का भंडार):
// (1) नतीजे में हर प्रश्न का scroll-बॉक्स · (2) अभ्यास में पिछला प्रश्न · (3) अधूरा MCQ: रिकॉर्ड, पॉपअप, जारी, पूरा = मिटे,
// सप्ताह-भर पुराना अपने-आप मिटे · (4) प्रश्न के नीचे हिं|EN (ऊपर AppBar में नहीं)।
// पुराने कोड पर: mcq_result_box, q_prev, mcq_lang_below, mcq_resume नहीं मिलते; छोड़ा MCQ कहीं दर्ज नहीं होता था।
// PNG: flutter test --update-goldens test/b_mcq_test.dart → test/goldens/b_mcq/
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/mcq_resume.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/engine/paper.dart';
import 'package:oprep/engine/progress.dart';
import 'package:oprep/screens/game_practice.dart';
import 'package:oprep/widgets/mcq_result_box.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show McqResume, McqResumeEntry;

import 'screens_test.dart' show seeded, app, settle, teardown, testNow;
import 'support/test_fonts.dart';

Future<void> loadMcqFonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
  await loadAppFonts();
}

void _phone(WidgetTester t, {double w = 360, double h = 640}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

Future<void> _shot(WidgetTester t, String name) async {
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/b_mcq/$name.png'));
}

Question _q(int i) => Question(
      id: 'bq$i',
      subject: 'polity',
      topic: 'pol-1',
      qHi: 'भारतीय संविधान का अनुच्छेद ${10 + i} किससे संबंधित है?',
      qEn: 'What does Article ${10 + i} of the Constitution deal with?',
      oHi: ['समानता $i', 'स्वतंत्रता $i', 'शिक्षा $i', 'धर्म $i'],
      oEn: ['Equality $i', 'Liberty $i', 'Education $i', 'Religion $i'],
      answer: 0,
      xHi: 'अनुच्छेद ${10 + i} समानता के अधिकार का हिस्सा है।',
      xEn: 'Article ${10 + i} is part of the Right to Equality.',
    );

TestSpec _spec({int n = 4, bool exam = false, String lang = 'hi'}) => TestSpec(
      kind: exam ? 'full_paper' : 'master_practice',
      exam: 'sipahi',
      title: lang == 'hi' ? 'राजव्यवस्था' : 'Polity',
      questions: [for (var i = 1; i <= n; i++) _q(i)],
      examMode: exam,
      durationSec: exam ? 600 : null,
      track: false,
    );

/// दिखने वाले क्रम में सही विकल्प
int _right(WidgetTester t) {
  final ts = t.state<TestScreenState>(find.byType(TestScreen));
  return ts.qs[ts.index].answer;
}

Future<void> _openViaStart(WidgetTester t, AppState st, TestSpec spec) async {
  await t.pumpWidget(app(
      st,
      Builder(
          builder: (c) => Scaffold(body: Center(child: TextButton(key: const ValueKey('go'), onPressed: () => startTest(c, () async => spec), child: const Text('go')))))));
  await t.pump();
  await t.tap(find.byKey(const ValueKey('go')));
  for (var i = 0; i < 4; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await loadMcqFonts();
  });

  testWidgets('भंडार: लिखें/पढ़ें/मिटाएँ; सप्ताह-भर पुराना अपने-आप मिटे; "सारा डेटा मिटाएँ" में शामिल', (t) async {
    final st = await seeded(t);
    final bank = McqResumeBank.of(st);
    bank.write(const McqResume(key: 'a', ids: ['x', 'y'], answers: [McqResumeEntry(id: 'x', ok: true)], ts: 0));
    expect(bank.read('a')!.ts, testNow.millisecondsSinceEpoch, reason: 'समय ऐप की घड़ी से');
    expect(bank.read('a')!.done, 1);
    st.clock.advance(const Duration(days: 6));
    expect(bank.read('a'), isNotNull);
    st.clock.advance(const Duration(days: 2));
    expect(bank.read('a'), isNull, reason: 'एक सप्ताह से पुराना');
    expect(st.store.read(McqResumeBank.key), isEmpty);
    bank.write(const McqResume(key: 'b', ids: ['x', 'y'], answers: [McqResumeEntry(id: 'x', ok: true)], ts: 0));
    bank.clear('b');
    expect(bank.read('b'), isNull);
    expect(Store.keys, contains(McqResumeBank.key));
  });

  testWidgets('प्रश्न-JSON आना-जाना; खेल का भंडार प्रश्न भी सहेजता है; GamePractice का अनुरोध resume के साथ', (t) async {
    final st = await seeded(t);
    final q = _q(3);
    final back = Question.fromJson(questionToJson(q));
    expect([back.id, back.qHi, back.oEn, back.answer, back.xEn], [q.id, q.qHi, q.oEn, q.answer, q.xEn]);
    final store = PracticeResumeStore(McqResumeBank.of(st), {q.id: q});
    store.write(McqResume(key: 'k', ids: [q.id, 'missing'], answers: [McqResumeEntry(id: q.id, chosen: 'समानता 3', ok: true)], ts: 0));
    final saved = savedQuestions(store.read('k'), {});
    expect(saved.single.qEn, q.qEn);
    expect(savedQuestions(store.read('k'), {q.id}), isEmpty);
    final spec = TestSpec(kind: 'topic', exam: 'sipahi', title: 'X', questions: [q], ref: 'pol-1');
    final gp = GamePractice(st, spec);
    expect(gp.request().resumeKey, 'sipahi|topic:pol-1');
    expect(gp.request().resumeStore, isNotNull);
    gp.roundSize = 5; // चुनौती
    expect(gp.request().resumeKey, isNull);
  });

  testWidgets('अभ्यास: पिछला प्रश्न; हिं|EN प्रश्न के नीचे (AppBar में नहीं); भाषा बदलने पर उत्तर वही', (t) async {
    _phone(t);
    final st = await seeded(t);
    await t.pumpWidget(app(st, TestScreen(spec: _spec())));
    await settle(t);
    expect(find.descendant(of: find.byType(AppBar), matching: find.byType(McqLangToggle)), findsNothing);
    expect(find.byKey(const ValueKey('mcq_lang_below')), findsOneWidget);
    await _shot(t, 'app_hi360_1_अभ्यास_प्रश्न_नीचे_भाषा');
    final ts = t.state<TestScreenState>(find.byType(TestScreen));
    ts.select(_right(t));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('q_next')));
    await settle(t);
    expect(ts.index, 1);
    await t.tap(find.byKey(const ValueKey('q_prev')));
    await settle(t);
    expect(ts.index, 0);
    await t.scrollUntilVisible(find.byKey(const ValueKey('mcq_lang_below')), 200, scrollable: find.descendant(of: find.byKey(const ValueKey('q_scroll')), matching: find.byType(Scrollable)));
    await t.tap(find.descendant(of: find.byKey(const ValueKey('mcq_lang_below')), matching: find.text('English')));
    await settle(t);
    expect(st.mcqLangFor('sipahi'), 'en');
    expect(find.textContaining('Article 11'), findsWidgets);
    expect(ts.answers.length, 1, reason: 'उत्तर वैसा ही');
    await _shot(t, 'app_hi360_2_पिछला_प्रश्न_EN');
    await teardown(t);
  });

  testWidgets('अधूरा MCQ (अभ्यास): छोड़ा → रिकॉर्ड → पॉपअप → आगे करें (प्रश्न 3 से) → जमा = रिकॉर्ड मिटा', (t) async {
    _phone(t);
    final st = await seeded(t);
    final spec = _spec();
    await _openViaStart(t, st, spec);
    expect(find.byType(TestScreen), findsOneWidget);
    var ts = t.state<TestScreenState>(find.byType(TestScreen));
    ts.select(_right(t));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('q_next')));
    await settle(t);
    ts.select((_right(t) + 1) % 4);
    await settle(t);
    final rec = McqResumeBank.of(st).read(testResumeKey(spec))!;
    expect(rec.done, 2);
    expect(rec.answers.map((a) => a.ok), [true, false]);
    // बीच में छोड़ें
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));

    await _openViaStart(t, st, spec);
    expect(find.byKey(const ValueKey('mcq_resume')), findsOneWidget);
    expect(find.text('आप प्रश्न 2 तक कर चुके हैं, प्रश्न 3 से आगे करें'), findsOneWidget);
    await _shot(t, 'app_hi360_3_अधूरा_MCQ_पॉपअप');
    await t.tap(find.byKey(const ValueKey('mcq_resume_go')));
    await settle(t);
    ts = t.state<TestScreenState>(find.byType(TestScreen));
    expect(ts.index, 2, reason: 'प्रश्न 3 से');
    expect(ts.answers.length, 2);
    expect(ts.answers[1] != ts.qs[1].answer, isTrue, reason: 'पुराना ग़लत उत्तर वही (विकल्प-क्रम भी वही)');
    ts.select(_right(t));
    ts.index = 3;
    ts.select(_right(t));
    ts.submit();
    await settle(t);
    expect(McqResumeBank.of(st).read(testResumeKey(spec)), isNull, reason: 'पूरा = रिकॉर्ड मिटा');
    expect(find.byKey(const ValueKey('mcq_result_box')), findsOneWidget);
    await teardown(t);
  });

  testWidgets('अधूरा MCQ (परीक्षा): "नए सिरे से" = रिकॉर्ड मिटे; आगे करें = बचा समय भी वही', (t) async {
    _phone(t);
    final st = await seeded(t);
    final spec = _spec(exam: true);
    await _openViaStart(t, st, spec);
    var ts = t.state<TestScreenState>(find.byType(TestScreen));
    ts.select(1);
    await t.pump(const Duration(seconds: 5));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    final left = McqResumeBank.of(st).read(testResumeKey(spec))!.extra['left'] as int;
    expect(left, lessThan(600));
    await _openViaStart(t, st, spec);
    await t.tap(find.byKey(const ValueKey('mcq_resume_go')));
    await settle(t);
    ts = t.state<TestScreenState>(find.byType(TestScreen));
    expect(ts.answers[0], 1);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    await _openViaStart(t, st, spec);
    await t.tap(find.byKey(const ValueKey('mcq_resume_fresh')));
    await settle(t);
    ts = t.state<TestScreenState>(find.byType(TestScreen));
    expect(ts.answers, isEmpty);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    expect(McqResumeBank.of(st).read(testResumeKey(spec)), isNull);
  });

  testWidgets('1/3 कटौती: बड़ा अंक असली अंक दिखाता है, चौथाई में गोल नहीं', (t) async {
    _phone(t);
    final st = await seeded(t);
    final spec = _spec(n: 6, exam: true);
    final answers = {0: spec.questions[0].answer, 1: spec.questions[1].answer, 2: spec.questions[2].answer, 3: (spec.questions[3].answer + 1) % 4};
    final res = scoreTest(spec.questions, answers, perCorrect: 1, perWrong: 1 / 3);
    expect((res.correct, res.wrong), (3, 1));
    final rec = TestRecord(id: 'r', kind: 'full_paper', exam: 'sipahi', title: spec.title, ts: testNow.millisecondsSinceEpoch, n: 6, correct: res.correct,
        wrong: res.wrong, score: res.score, max: res.max, durationSec: 312, bySubject: bySubject(spec.questions, answers));
    await t.pumpWidget(app(st, ResultScreen(spec: spec, result: res, answers: answers, record: rec)));
    await settle(t);
    expect(t.widget<Text>(find.byKey(const ValueKey('res_score'))).data, '2.67');
    await teardown(t);
  });

  for (final (tag, lang, w) in [('hi360', 'hi', 360.0), ('hi320', 'hi', 320.0), ('en360', 'en', 360.0)]) {
    testWidgets('नतीजा-बॉक्स $tag', (t) async {
      _phone(t, w: w);
      final st = await seeded(t, lang: lang);
      st.setMcqLang('sipahi', lang);
      final spec = _spec(n: 6, exam: true, lang: lang);
      final answers = {0: 0, 1: 2, 2: 0, 4: 1, 5: 0};
      final res = scoreTest(spec.questions, answers, perCorrect: 1, perWrong: .25);
      final rec = TestRecord(id: 'r', kind: 'full_paper', exam: 'sipahi', title: spec.title, ts: testNow.millisecondsSinceEpoch, n: 6, correct: res.correct,
          wrong: res.wrong, score: res.score, max: res.max, durationSec: 312, bySubject: bySubject(spec.questions, answers));
      await t.pumpWidget(app(st, ResultScreen(spec: spec, result: res, answers: answers, record: rec)));
      await settle(t);
      final box = find.byKey(const ValueKey('mcq_result_box'));
      expect(box, findsOneWidget);
      final page = t.getSize(find.byType(ResultScreen)).height;
      expect(t.getSize(box).height, greaterThanOrEqualTo((page - kToolbarHeight) * .5 - 1), reason: 'सूची को कम से कम आधा पन्ना');
      final btns = t.getRect(find.byKey(const ValueKey('res_btns')));
      expect(btns.bottom, lessThanOrEqualTo(t.getRect(box).top), reason: 'बटन सूची के ऊपर, हमेशा दिखते');
      expect(btns.height, 44);
      await _shot(t, 'app_${tag}_4_नतीजा_हर_प्रश्न');
      Finder row(int i, String s) => find.descendant(of: find.byKey(ValueKey('mcq_result_$i')), matching: find.textContaining(s, findRichText: true));
      final hi = lang == 'hi';
      expect(row(0, hi ? 'सही उत्तर' : 'Correct answer'), findsOneWidget);
      expect(row(0, hi ? 'व्याख्या' : 'Explanation'), findsOneWidget);
      expect(row(1, hi ? 'ग़लत' : 'Wrong'), findsOneWidget);
      expect(row(1, hi ? 'शिक्षा 2' : 'Education 2'), findsOneWidget, reason: 'आपका उत्तर');
      await t.scrollUntilVisible(find.byKey(const ValueKey('mcq_result_3')), 120, scrollable: find.descendant(of: find.descendant(of: box, matching: find.byType(ListView)), matching: find.byType(Scrollable)));
      expect(row(3, hi ? 'छोड़ा' : 'Skipped'), findsOneWidget);
      // केवल ग़लत → छोड़ा और सही हटें; पूरा पन्ना उसी फ़िल्टर पर; वापस = नतीजा
      final wrongIdx = mcqFilterIdx(spec.questions, answers, McqFilter.wrong);
      expect(wrongIdx, isNot(contains(3)));
      await t.tap(find.byKey(const ValueKey('mcq_filter_wrong')));
      await settle(t);
      expect(find.byKey(const ValueKey('mcq_result_3')), findsNothing);
      expect(find.byKey(ValueKey('mcq_result_${wrongIdx.first}')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('review_all')));
      await settle(t);
      expect(t.widget<ReviewScreen>(find.byType(ReviewScreen)).filter, McqFilter.wrong);
      await _shot(t, 'app_${tag}_5_पूरा_पन्ना');
      await t.binding.handlePopRoute();
      await settle(t);
      expect(find.byType(ReviewScreen), findsNothing);
      expect(box, findsOneWidget);
      expect(t.takeException(), isNull);
      await teardown(t);
    });
  }
}
