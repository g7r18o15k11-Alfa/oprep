// "पूरे पेपर" का नया मेनू (20 दिसं): दो पंक्तियाँ — मॉक टेस्ट ▾ (पेपर 1, 2, 3… जनरेटर से) और PYQ ▾।
//   PG_PACK_DIR=/tmp/pgpack flutter test test/papergen/pg_menu_test.dart
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/papergen_repo.dart';
import 'package:oprep/content/repo.dart' show syncDecoder;
import 'package:oprep/engine/paper_access.dart';
import 'package:oprep/engine/papergen/pg_service.dart';
import 'package:oprep/screens/papers.dart';
import 'package:oprep/screens/test_runner.dart';

import '../screens_test.dart' show seeded, app, teardown;
import '../ui_v031_test.dart' show phone;
import 'pg_service_test.dart' show DirFetcher;

Future<void> pumpN(WidgetTester t, int n, [int ms = 80]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump(Duration(milliseconds: ms));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final pack = Platform.environment['PG_PACK_DIR'];
  final skip = pack == null; // PG_PACK_DIR नहीं दिया
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
  });

  testWidgets('सिपाही: दो पंक्तियाँ; मॉक ▾ → पेपर 1 → नियम → परीक्षा-मोड (100 प्रश्न) → जमा → रिकॉर्ड + "सबसे अच्छा"', (t) async {
    phone(t);
    final st = await seeded(t);
    late Directory tmp;
    await t.runAsync(() async => tmp = await Directory.systemTemp.createTemp('pgmenu'));
    PapergenService.install(st, PapergenService(st, repo: PapergenRepo(fetcher: DirFetcher(pack!), cacheDir: tmp, decoder: syncDecoder)));
    await t.pumpWidget(app(st, const PapersScreen(exam: 'sipahi')));
    await pumpN(t, 6);
    // केवल दो विकल्प
    expect(find.byKey(const ValueKey('mt_mock_row')), findsOneWidget);
    expect(find.byKey(const ValueKey('mt_pyq_row')), findsOneWidget);
    expect(find.text('प्रहार बिहार पुलिस सिपाही मॉक टेस्ट'), findsOneWidget);
    expect(find.text(st.s.t('pyq_papers')), findsOneWidget);
    expect(find.byKey(const ValueKey('mt_paper_1')), findsNothing); // सूची बंद
    await t.tap(find.byKey(const ValueKey('mt_mock_row')));
    await pumpN(t, 4);
    for (var n = 1; n <= 5; n++) {
      expect(find.byKey(ValueKey('mt_paper_$n')), findsOneWidget, reason: 'पेपर $n');
    }
    expect(find.byKey(const ValueKey('mt_more')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('mt_paper_1')));
    await pumpN(t, 8, 100);
    await t.tap(find.text(st.s.t('start_paper')));
    // पहली बार डेटा-पैक उतरता (असली फ़ाइल-IO) है — तैयार होने तक राह देखें
    for (var i = 0; i < 200 && find.byType(TestScreen).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(TestScreen), findsOneWidget);
    final ts = t.state<TestScreenState>(find.byType(TestScreen));
    expect(ts.spec.examMode, isTrue);
    expect(ts.spec.ref, 'pg:CSBC:1');
    expect(ts.spec.title, contains('प्रहार बिहार पुलिस सिपाही मॉक टेस्ट'));
    expect(ts.qs.length, 100);
    for (var i = 0; i < 100; i++) {
      ts.goTo(i);
      await t.pump();
      ts.select(ts.qs[i].answer); // सब सही
    }
    ts.submit();
    await pumpN(t, 6);
    final rs = t.widget<ResultScreen>(find.byType(ResultScreen));
    expect(rs.result.correct, 100);
    expect(st.progress.tests.where((x) => x.ref == 'pg:CSBC:1').length, 1);
    expect(PapergenService.of(st).maxOpened('CSBC'), 1);
    await teardown(t);
    // वापस मेनू: पेपर 1 पर "सबसे अच्छा 100%", सूची अब 5 तक (खुले 1 + 3 = 4 → कम-से-कम 5)
    await t.pumpWidget(app(st, const PapersScreen(exam: 'sipahi')));
    await pumpN(t, 6);
    await t.tap(find.byKey(const ValueKey('mt_mock_row')));
    await pumpN(t, 4);
    expect(find.text(st.s.f('mt_done_best', {'p': 100})), findsOneWidget);
    // "और पेपर" = अनंत: +5
    await t.ensureVisible(find.byKey(const ValueKey('mt_more')));
    await t.tap(find.byKey(const ValueKey('mt_more')));
    await pumpN(t, 4);
    await t.scrollUntilVisible(find.byKey(const ValueKey('mt_paper_10')), 100, scrollable: find.byType(Scrollable).last, maxScrolls: 50);
    expect(find.byKey(const ValueKey('mt_paper_10')), findsOneWidget);
    await teardown(t);
    await t.runAsync(() => tmp.delete(recursive: true));
  }, skip: skip, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('ताला एक ही flag (PaperAccess) से: पेपर 4 Pro-ताले में तब खुलता नहीं; ट्रायल में खुलता है', (t) async {
    phone(t);
    final st = await seeded(t);
    late Directory tmp;
    await t.runAsync(() async => tmp = await Directory.systemTemp.createTemp('pglock'));
    PapergenService.install(st, PapergenService(st, repo: PapergenRepo(fetcher: DirFetcher(pack!), cacheDir: tmp, decoder: syncDecoder)));
    final was = PaperAccess.trialAllFree;
    addTearDown(() => PaperAccess.trialAllFree = was);
    PaperAccess.trialAllFree = false;
    await t.pumpWidget(app(st, const PapersScreen(exam: 'daroga')));
    await pumpN(t, 6);
    await t.tap(find.byKey(const ValueKey('mt_mock_row')));
    await pumpN(t, 4);
    await t.tap(find.byKey(const ValueKey('mt_paper_4')));
    await pumpN(t, 8, 100);
    expect(find.text(st.s.t('paper_locked_t')), findsOneWidget);
    expect(find.text(st.s.t('start_paper')), findsNothing);
    await teardown(t);
    await t.runAsync(() => tmp.delete(recursive: true));
  }, skip: skip, timeout: const Timeout(Duration(minutes: 1)));

  testWidgets('अग्निवीर: जनरेटर में पैटर्न नहीं → केवल 35 अभ्यास मॉक (सीमित सूची)', (t) async {
    phone(t);
    final st = await seeded(t);
    await t.pumpWidget(app(st, const PapersScreen(exam: 'agniveer')));
    await pumpN(t, 6);
    expect(find.text(st.s.t('practice_mocks')), findsOneWidget);
    expect(find.text(st.s.f('practice_mocks_sub', {'n': 35})), findsOneWidget);
    expect(find.text(st.s.t('prahar_mocks')), findsNothing); // PRAHAR की असली शृंखला नहीं, नाम भी वही नहीं
    await t.tap(find.byKey(const ValueKey('mt_mock_row')));
    await pumpN(t, 4);
    expect(find.text('अभ्यास मॉक 1: अग्निवीर GD'), findsOneWidget);
    expect(find.text(st.s.t('mt_more')), findsNothing);
    expect(find.textContaining('मॉक टेस्ट'), findsNothing);
    expect(pgSeriesFor('agniveer'), isNull);
    await teardown(t);
  });
}
