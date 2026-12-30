// निदेशक (27 दिसं 2026, अग्निवीर का PYQ बटन ख़ाली मिला): "ब्लैंक रहना सही नहीं है"।
// ऐप में दिखने वाली हर परीक्षा में साइड पैनल का हर पढ़ाई-बटन दबाकर देखो: कोई ख़ाली या "जल्द" वाला पन्ना नहीं।
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/exam_shelf.dart';
import 'package:oprep/screens/papers.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/study.dart' show manifestPyq;
import 'package:oprep/widgets/app_drawer.dart';

import 'aaj_feedback_test.dart' show fonts;
import 'screens_test.dart' show seeded, app, settle, teardown;

const _empty = ['pz_empty_t', 'pz_papers_empty', 'pz_info_empty', 'pz_elig_empty', 'pz_ol_empty', 'pz_err_t', 'no_questions', 'kcov_no_pyq_model', 'mt_soon', 'exam_no_content'];
const _keys = ['dr_ess', 'dr_notes', 'dr_ol', 'dr_mcq', 'dr_ca', 'dr_papers', 'dr_pyq', 'dr_jobinfo', 'dr_elig', 'dr_syllabus'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await fonts();
  });

  final shown = [for (final e in examShelf.entries) if (e.value.ready && openRegions.contains(e.value.region)) e.key];

  testWidgets('पेपर वाली सूचियाँ सामग्री से मेल खाती हैं', (t) async {
    final st = await seeded(t);
    await t.runAsync(() async {
      final none = <String>{};
      for (final e in shown) {
        final mocks = await st.repo.mocks(e);
        final man = await st.repo.manifest(e);
        expect(mocks.any((m) => m.isSample), sampleExams.contains(e), reason: '$e नमूना पेपर');
        if (!mocks.any((m) => m.isPyq)) none.add(e);
        expect(manifestPyq(man), greaterThan(e == 'bssc_ldc_welfare' ? 40 : 100), reason: '$e PYQ');
        for (final m in mocks.where((m) => m.isSample)) {
          // 50 से कम प्रश्न हों तो पेपर पर साफ़ लिखा हो कि कौन-सा प्रश्न क्यों नहीं है
          expect(m.n, greaterThanOrEqualTo(49), reason: m.hi);
          expect(m.noteHi!.contains('नहीं रखा'), m.n < 50, reason: m.hi);
          final qs = (await st.repo.mock(e, m.id))!.questions;
          expect(qs, hasLength(m.n));
          for (final q in qs.where((q) => q.img != null)) {
            expect(st.repo.diagram(q.img!), isNotNull, reason: q.id);
          }
        }
      }
      expect(none, noFullPaperExams, reason: 'जिनका कोई पूरा असली पेपर नहीं');
    });
    await teardown(t);
  });

  for (final e in shown) {
    testWidgets('साइड पैनल के बटन: $e', (t) async {
      t.view.physicalSize = const Size(720, 1600);
      t.view.devicePixelRatio = 2;
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      final st = await seeded(t);
      st.profile.exams = [e];
      st.currentExam = e;
      AppDrawer.openAll();
      addTearDown(AppDrawer.resetSections);
      await t.runAsync(() => st.repo.manifest(e));
      for (final k in _keys) {
        await t.pumpWidget(app(st, HomeShell(key: UniqueKey())));
        await settle(t);
        await t.tap(find.byKey(const ValueKey('menu_button')));
        await settle(t);
        final f = find.byKey(ValueKey(k));
        await t.scrollUntilVisible(f, 200, scrollable: find.descendant(of: find.byKey(const ValueKey('drawer_list')), matching: find.byType(Scrollable)).first);
        await t.tap(f);
        for (var i = 0; i < 4; i++) {
          await settle(t);
        }
        expect(t.takeException(), isNull, reason: '$e $k');
        expect(find.byType(AppDrawer), findsNothing, reason: '$e $k: पन्ना खुला ही नहीं');
        for (final w in _empty) {
          expect(find.text(st.s.t(w)), findsNothing, reason: '$e $k → ${st.s.t(w)}');
        }
        if (e == 'agniveer' && (k == 'dr_pyq')) {
          expect(find.byType(PapersScreen), findsOneWidget);
          expect(find.textContaining('सेना नमूना पेपर 1'), findsWidgets);
          await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/d27/army_papers.png'));
          // दोनों पट्टियों का सिर (नीचे खुली सूची भी उसी डिब्बे में है)
          await t.tap(find.text(st.s.t('army_papers')).first);
          await settle(t);
          await t.tap(find.text(st.s.t('army_recall')).first);
          await settle(t);
          await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/d27/army_recall.png'));
          // याद वाला एक पेपर: शुरू करने वाला डिब्बा, फिर असली प्रश्न
          await t.tap(find.textContaining('03-06-2026').first);
          await settle(t);
          await t.tap(find.text(st.s.t('start_paper')));
          for (var i = 0; i < 4; i++) {
            await settle(t);
          }
          await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/d27/army_recall_q.png'));
        }
        // पढ़ाई-घड़ी पन्ना बंद होने पर रुकती है, इसलिए पहले पन्ने बंद
        t.state<NavigatorState>(find.byType(Navigator).first).popUntil((r) => r.isFirst);
        await settle(t);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 12)); // पन्नों की छोटी घड़ियाँ ख़त्म
      }
      await teardown(t);
    }, timeout: const Timeout(Duration(minutes: 4)));
  }
}
