// 27 दिसं 2026 (निदेशक): मॉक में प्रति प्रश्न समय, ख़ाली रफ़ पन्ना, साफ़ अक्षर-अंक; नतीजे में ⭐, AI टीचर; ⭐ वन-लाइनर और नोट पर।
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/favorites.dart';
import 'package:oprep/core/mcq_resume.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/common.dart' show navigatorKey;
import 'package:oprep/widgets/diary_edge.dart';
import 'package:oprep/widgets/mcq_result_box.dart';
import 'package:oprep/widgets/question_body.dart';
import 'package:oprep_style/oprep_style.dart' show codeFont, codeSpans;

import 'aaj_feedback_test.dart' show fonts;
import 'screens_test.dart' show app, seeded, settle, teardown;

void _phone(WidgetTester t, {double w = 360, double h = 740, double font = 1}) {
  t.view.physicalSize = Size(w * 2, h * 2);
  t.view.devicePixelRatio = 2;
  t.platformDispatcher.textScaleFactorTestValue = font;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
}

Future<void> _shot(WidgetTester t, String n) async {
  await settle(t);
  expect(t.takeException(), isNull, reason: n);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/d27/$n.png'));
}

final _qs = [
  Question(id: 'r1', subject: 'reasoning', answer: 1,
      qHi: 'यदि किसी कूट भाषा में SOIL को 1O0I लिखा जाए, तो उसी भाषा में IL10 को कैसे लिखा जाएगा?', oHi: ['I1O0', 'l0IO', 'O01l', '10IL'],
      xHi: 'S→1, O→O, I→0, L→I। इसलिए IL10 = l0IO।', facts: ['कूट में I और l अलग अक्षर हैं।']),
  Question(id: 'r2', subject: 'reasoning', answer: 0, qHi: 'अगली संख्या बताइए: 2, 4, 8, ?', oHi: ['16', '12', '10', '14'], xHi: 'हर बार दोगुना।'),
  Question(id: 'r3', subject: 'history', answer: 2, qHi: '1857 की क्रांति कहाँ से शुरू हुई?', oHi: ['दिल्ली', 'कानपुर', 'मेरठ', 'झाँसी'], xHi: '10 मई 1857 को मेरठ से।'),
];
TestSpec _spec() => TestSpec(kind: 'full_paper', exam: 'sipahi', title: 'मॉक टेस्ट 1', questions: _qs, examMode: true, durationSec: 600);

Finder _k(String k) => find.byKey(ValueKey(k));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await fonts();
    await (FontLoader(codeFont)..addFont(rootBundle.load('assets/fonts/AtkinsonHyperlegible-Regular.ttf'))..addFont(rootBundle.load('assets/fonts/AtkinsonHyperlegible-Bold.ttf'))).load();
  });

  test('साफ़ फ़ॉन्ट: कूट पर लगे, आम पाठ पर नहीं', () {
    List<String> code(String s, {bool r = false}) => [for (final x in codeSpans(s, reasoning: r) ?? const <TextSpan>[]) if (x.style?.fontFamily == codeFont) x.text!];
    expect(code('SOIL को 1O0I', r: true), ['SOIL', '1O0I']);
    expect(code('यदि I = 1 और l = 0', r: true), ['I', 'l']);
    expect(code('12, 24, 48', r: true), isEmpty);
    expect(code('The word is India', r: true), isEmpty);
    expect(code('ISRO ने 1969 में'), isEmpty);
    expect(code('SOIL को 1O0I').join(), '1O0I');
    expect([for (final x in codeSpans('a SOIL b', reasoning: true)!) x.text].join(), 'a SOIL b');
  });

  for (final (w, font) in [(360.0, 1.0), (320.0, 1.3)]) {
    testWidgets('मॉक: ख़ाली रफ़ पन्ना, "वापस" पहले पैनल बंद करे; समय, ⭐, AI टीचर नतीजे में ${w.toInt()}', (t) async {
      _phone(t, w: w, h: w == 320 ? 568 : 740, font: font);
      final st = await seeded(t);
      await t.pumpWidget(app(st, const Scaffold(body: SizedBox())));
      navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => TestScreen(spec: _spec())));
      await settle(t);
      expect(RecordingController.instance.shareHeld, isTrue, reason: 'मॉक के बीच शेयर-पन्ना नहीं');
      final s = t.state<TestScreenState>(find.byType(TestScreen));
      final n = '${w.toInt()}';
      await _shot(t, 'mock_q_$n');
      for (final k in ['fav_q:r1', 'q_ai_r1']) {
        expect(_k(k), findsNothing, reason: 'मॉक के बीच मदद नहीं');
      }
      // रफ़ पन्ना: केवल इस टेस्ट का, डायरी में नहीं
      await t.tap(_k('rough_handle'));
      await settle(t);
      expect(_k('rough_panel'), findsOneWidget);
      expect(_k('dy_open'), findsNothing);
      await _shot(t, 'mock_rough_$n');
      await t.binding.handlePopRoute();
      await settle(t);
      expect(_k('rough_panel'), findsNothing);
      expect(find.text(st.s.t('leave_test_q')), findsNothing, reason: 'पहले केवल पैनल बंद');
      s.select(1);
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(seconds: 1));
      }
      s.goTo(1);
      s.select(3);
      for (var i = 0; i < 75; i++) {
        await t.pump(const Duration(seconds: 1));
      }
      expect(s.times[0], greaterThanOrEqualTo(12));
      expect(s.times[1], inInclusiveRange(74, 77));
      s.submit();
      await settle(t);
      expect(RecordingController.instance.shareHeld, isFalse);
      expect(_k('mcq_sec_1'), findsOneWidget);
      expect(find.byType(QTimeTag), findsWidgets);
      await _shot(t, 'mock_result_$n');
      await t.ensureVisible(_k('mcq_result_0'));
      await settle(t);
      await t.tap(_k('mcq_result_0'));
      await settle(t);
      expect(_k('q_ai_r1'), findsOneWidget);
      expect(find.byType(McqFilterBar).hitTestable(), findsNothing);
      await t.tap(_k('fav_q:r1'));
      await settle(t);
      expect(st.fav.has(FavKind.q, 'r1'), isTrue);
      await t.pump(const Duration(seconds: 5));
      await _shot(t, 'mock_review_$n');
      await teardown(t);
    });
  }

  testWidgets('मॉक का समय खिड़की खुली रहते ख़त्म: नतीजा आए, पीछे पुराना टेस्ट न रहे', (t) async {
    _phone(t);
    final st = await seeded(t);
    await t.pumpWidget(app(st, const Scaffold(body: Text('घर', key: ValueKey('home_x')))));
    navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => TestScreen(spec: _spec())));
    await settle(t);
    final s = t.state<TestScreenState>(find.byType(TestScreen));
    s.select(1);
    s.confirmSubmit();
    await settle(t);
    expect(find.text(st.s.t('submit_q')), findsOneWidget);
    for (var i = 0; i < 605; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    await settle(t);
    expect(find.text(st.s.t('submit_q')), findsNothing);
    expect(find.byType(ResultScreen), findsOneWidget);
    expect(find.byType(TestScreen, skipOffstage: false), findsNothing);
    navigatorKey.currentState!.pop();
    await settle(t);
    expect(_k('home_x').hitTestable(), findsOneWidget);
    await teardown(t);
  });

  testWidgets('मॉक बीच में छोड़ा: हर प्रश्न का समय लौटने पर वहीं से', (t) async {
    _phone(t);
    final st = await seeded(t);
    await t.pumpWidget(app(st, const Scaffold(body: SizedBox())));
    navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => TestScreen(spec: _spec())));
    await settle(t);
    final s = t.state<TestScreenState>(find.byType(TestScreen));
    s.select(1);
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    navigatorKey.currentState!.pop();
    await settle(t);
    expect(RecordingController.instance.shareHeld, isFalse);
    final r = McqResumeBank.of(st).read(testResumeKey(_spec()))!;
    expect((r.extra['sec'] as Map)['0'], greaterThanOrEqualTo(20));
    navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => TestScreen(spec: _spec(), resume: r)));
    await settle(t);
    expect(t.state<TestScreenState>(find.byType(TestScreen)).times[0], greaterThanOrEqualTo(20));
    await teardown(t);
  });

  testWidgets('⭐ वन-लाइनर पर', (t) async {
    _phone(t);
    final st = await seeded(t);
    final m = st.repo.manifestIfLoaded('sipahi')!;
    final tp = m.subjects.expand((x) => x.topics).firstWhere((x) => x.ol >= 10);
    await t.pumpWidget(app(st, OneLinersScreen(exam: 'sipahi', subject: tp.chapter.subject, topic: tp)));
    for (var i = 0; i < 40 && find.byType(OneLinerCard).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 80));
    }
    final star = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('fav_ol:'));
    expect(star, findsWidgets);
    await t.tap(star.first);
    await settle(t);
    expect(st.fav.count, 1);
    await _shot(t, 'oneliner_star');
    await teardown(t);
  });

  testWidgets('प्रश्न का रूप: कूट साफ़ फ़ॉन्ट में', (t) async {
    _phone(t, h: 300);
    final st = await seeded(t);
    await t.pumpWidget(app(st, Scaffold(body: Padding(padding: const EdgeInsets.all(12), child: DiaryEdge(target: null, child: QuestionBody(q: _qs.first, lang: 'hi'))))));
    await _shot(t, 'code_font');
    await teardown(t);
  });
}
