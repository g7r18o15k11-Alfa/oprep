// मिलान-प्रश्न और नतीजा पन्ने का रूप (निदेशक, 27 दिसं 2026): असली प्रश्न, 320/360 चौड़े फ़ोन, अक्षर 1.0 और 1.3।
// टेस्ट-runner, नतीजे की सूची, पूरा पन्ना और असली खेल (GamePractice + arcade); कुछ बाहर न निकले, अक्षर कटे नहीं।
// PNG: test/goldens/match/ (हल्का रूप: --dart-define=LOOK=light)
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/engine/paper.dart';
import 'package:oprep/engine/progress.dart';
import 'package:oprep/screens/game_practice.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/question_body.dart';

import 'b_mcq_test.dart' show loadMcqFonts;
import 'screens_test.dart' show seeded, app, teardown, testNow;

Question _load(String id) {
  final exam = id.split('-').first;
  for (final f in Directory('assets/content/$exam/q').listSync(recursive: true).whereType<File>()) {
    if (!f.path.endsWith('.json.gz') || f.path.endsWith('index.json.gz')) continue;
    final j = jsonDecode(utf8.decode(gzip.decode(f.readAsBytesSync())));
    for (final r in (j is List ? j : (j as Map)['questions'] as List).whereType<Map>()) {
      if (r['id'] == id) return Question.fromJson(r.cast<String, dynamic>());
    }
  }
  throw StateError(id);
}

void main() {
  setUpAll(loadMcqFonts);
  const ids = ['sipahi-q-005021', 'sipahi-q-005022', 'daroga-q-004005', 'ntpc-q-009898'];

  void phone(WidgetTester t, double w, double h, double scale) {
    t.view.physicalSize = Size(w * 2, h * 2);
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = scale;
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
  }

  Future<void> tick(WidgetTester t, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  for (final (w, h, scale, lang) in [(360.0, 760.0, 1.0, 'hi'), (320.0, 568.0, 1.3, 'hi'), (360.0, 760.0, 1.0, 'en')]) {
    final tag = '${lang}_${w.toInt()}_${(scale * 10).toInt()}';
    Future<void> shot(WidgetTester t, String n) => expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/match/${tag}_$n.png'));
    final qs = [for (final i in ids) _load(i)];

    testWidgets('टेस्ट और नतीजा $tag', (t) async {
      phone(t, w, h, scale);
      final st = await seeded(t, lang: lang);
      st.setMcqLang('sipahi', lang);
      final spec = TestSpec(kind: 'master_practice', exam: 'sipahi', title: 'इतिहास', questions: qs, track: false);
      await t.pumpWidget(app(st, TestScreen(spec: spec)));
      await tick(t);
      expect(find.byType(CodeOptionView), findsWidgets);
      await shot(t, '1_प्रश्न');
      final ts = t.state<TestScreenState>(find.byType(TestScreen));
      ts.select((ts.qs[0].answer + 1) % 4);
      await tick(t);
      expect(find.byKey(const ValueKey('match_answer_table')), findsOneWidget);
      await Scrollable.ensureVisible(t.element(find.byKey(const ValueKey('match_answer_table'))), alignment: .1);
      await tick(t);
      await shot(t, '2_व्याख्या');
      expect(t.takeException(), isNull);

      final answers = {0: (qs[0].answer + 1) % 4, 1: qs[1].answer, 2: (qs[2].answer + 1) % 4};
      final res = scoreTest(qs, answers, perCorrect: 1, perWrong: .25);
      final rec = TestRecord(id: 'r', kind: 'full_paper', exam: 'sipahi', title: spec.title, ts: testNow.millisecondsSinceEpoch, n: 4, correct: res.correct,
          wrong: res.wrong, score: res.score, max: res.max, durationSec: 312, bySubject: bySubject(qs, answers));
      await t.pumpWidget(app(st, ResultScreen(spec: TestSpec(kind: 'full_paper', exam: 'sipahi', title: 'PRAHAR A-1002', questions: qs, examMode: true, perWrong: .25), result: res, answers: answers, record: rec, auto: true)));
      await tick(t);
      expect(t.getSize(find.byKey(const ValueKey('mcq_result_box'))).height, greaterThanOrEqualTo((h - kToolbarHeight) / 2 - 1));
      await shot(t, '3_नतीजा');
      await t.tap(find.byKey(const ValueKey('review_all')));
      await tick(t);
      await shot(t, '4_पूरा_पन्ना');
      expect(t.takeException(), isNull);
      await teardown(t);
    });

    testWidgets('खेल $tag', (t) async {
      phone(t, w, h, scale);
      final st = await seeded(t, lang: lang);
      st.setMcqLang('sipahi', lang);
      final spec = TestSpec(kind: 'topic', exam: 'sipahi', title: lang == 'hi' ? 'सिंधु घाटी सभ्यता' : 'Indus valley', questions: qs, track: false);
      late BuildContext ctx;
      await t.pumpWidget(app(st, Scaffold(body: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }))));
      await t.runAsync(() => st.repo.info('sipahi'));
      openGamePractice(ctx, spec, seed: 4);
      await tick(t, 10);
      await shot(t, '5_खेल_शुरू');
      await t.tap(find.byKey(const ValueKey('pr_start')));
      await tick(t, 30);
      await shot(t, '6_खेल_प्रश्न');
      expect(find.byType(CodeOptionView), findsWidgets);
      await t.tap(find.byKey(const ValueKey('fall_opt_0')));
      await tick(t, 5);
      await shot(t, '7_खेल_उत्तर');
      for (var i = 0; i < 3; i++) {
        await t.tap(find.byKey(const ValueKey('mcq_next')));
        await tick(t, 3);
        final o = find.byKey(ValueKey('fall_opt_${i + 1}'));
        if (o.evaluate().isNotEmpty) await t.tap(o);
        await tick(t, 3);
      }
      if (find.byKey(const ValueKey('mcq_review_box')).evaluate().isEmpty) await t.tap(find.byKey(const ValueKey('mcq_next')));
      await tick(t, 8);
      await shot(t, '8_खेल_नतीजा');
      expect(find.byKey(const ValueKey('mcq_review_box')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('mcq_review_open')));
      await tick(t);
      await shot(t, '9_खेल_पूरा_पन्ना');
      expect(t.takeException(), isNull);
      // पूरा पन्ना बंद → नतीजा वही → बाहर
      await t.binding.handlePopRoute();
      await tick(t);
      expect(find.byKey(const ValueKey('mcq_review_box')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('mcq_exit')));
      await tick(t, 10);
      expect(find.byKey(const ValueKey('mcq_review_box')), findsNothing);
      await t.binding.handlePopRoute(); // शुरुआत वाला पन्ना
      await tick(t, 10);
      await teardown(t);
    });
  }
}
