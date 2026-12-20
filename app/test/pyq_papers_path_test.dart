// v0.3.2 regression guard — निदेशक का repro: "पुराने पेपर (PYQ) में सही उत्तर हमेशा A"।
// असली रास्ता: पूरे पेपर और पुराने पेपर (PapersScreen) → PYQ पेपर छुएँ → नियम-पत्र → "पेपर शुरू करें" → TestScreen
// (परीक्षा-मोड) → हर प्रश्न पर स्क्रीन की विकल्प-पंक्तियाँ बनाम पेपर-फ़ाइल की कुंजी → सब "A" चुनकर जमा → परिणाम
// (सब-A का अंक ≈ 25%, 100% नहीं) → समीक्षा (हरा = दिखने वाला सही अक्षर)।
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/screens/papers.dart';
import 'package:oprep/screens/test_runner.dart';

import 'screens_test.dart' show seeded, app, teardown;
import 'ui_v031_test.dart' show phone;

/// पेपर-फ़ाइल सीधे (ऐप के loader से नहीं) — id → (विकल्प हिंदी/English, कुंजी)
Map<String, (List<String>?, List<String>?, int)> rawKey(String exam, String id) {
  final b = File('assets/content/$exam/mocks/$id.json.gz').readAsBytesSync();
  final j = jsonDecode(utf8.decode(gzip.decode(b))) as Map<String, dynamic>;
  return {
    for (final q in (j['questions'] as List).cast<Map<String, dynamic>>())
      q['id'] as String: ((q['o'] as List?)?.cast<String>(), (q['oe'] as List?)?.cast<String>(), (q['a'] as num).toInt()),
  };
}

Future<void> pumpN(WidgetTester t, int n, [int ms = 80]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump(Duration(milliseconds: ms));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final report = <String>[];
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
  });
  tearDownAll(() {
    // ignore: avoid_print
    print('PYQ PATH\n${report.join('\n')}');
  });

  for (final exam in ['sipahi', 'daroga', 'ntpc', 'sscgd']) {
    testWidgets('$exam: पुराने पेपर → परीक्षा-मोड → जमा → समीक्षा; सही उत्तर A/B/C/D में बँटा, सब-A ≈ 25%', (t) async {
      phone(t);
      final st = await seeded(t);
      late List<MockMeta> papers;
      await t.runAsync(() async => papers = await st.repo.mocks(exam));
      final pyq = papers.where((m) => m.isPyq).toList();
      // sscgd में PYQ पेपर नहीं (20 दिसं से उसका मॉक टेस्ट जनरेटर का है: test/papergen/pg_menu_test.dart में जाँचा)
      if (pyq.isEmpty) {
        expect(exam, 'sscgd');
        await teardown(t);
        return;
      }
      final pick = [pyq.first, pyq[pyq.length ~/ 2]];
      for (final m in pick) {
        await t.runAsync(() => st.repo.mock(exam, m.id));
        final key = rawKey(exam, m.id);
        await t.pumpWidget(app(st, PapersScreen(exam: exam)));
        await pumpN(t, 4);
        await t.tap(find.byKey(const ValueKey('mt_pyq_row'))); // 20 दिसं: PYQ ▾ सूची खोलें
        await pumpN(t, 4);
        final tile = find.text(m.title(st.lang));
        await t.scrollUntilVisible(tile, 400, scrollable: find.byType(Scrollable).first, maxScrolls: 500);
        Scrollable.ensureVisible(t.element(tile), alignment: .5);
        await pumpN(t, 4);
        await t.tap(tile);
        await pumpN(t, 8, 100);
        await t.tap(find.text(st.s.t('start_paper')));
        await pumpN(t, 20);
        expect(find.byType(TestScreen), findsOneWidget, reason: m.id);
        final ts = t.state<TestScreenState>(find.byType(TestScreen));
        expect(ts.spec.examMode, isTrue);
        expect(ts.spec.kind, 'full_paper');
        final pos = [0, 0, 0, 0, 0];
        var fromRaw = 0;
        for (var i = 0; i < ts.qs.length; i++) {
          ts.goTo(i);
          await t.pump();
          final shown = ts.qs[i];
          final rows = t.widgetList<OptionRow>(find.byType(OptionRow)).toList();
          final lang = shown.showLang(st.mcqLangFor(exam));
          final raw = key[shown.id]!;
          final rawOpts = (lang == 'en' ? (raw.$2 ?? raw.$1) : (raw.$1 ?? raw.$2))!;
          final correctText = rawOpts[raw.$3];
          // स्क्रीन पर सही पाठ किस अक्षर पर है
          final at = [for (var k = 0; k < rows.length; k++) if (rows[k].text == correctText) k];
          expect(at, isNotEmpty, reason: '${m.id} ${shown.id}: सही विकल्प स्क्रीन पर नहीं');
          expect(at.contains(shown.answer), isTrue, reason: '${m.id} ${shown.id}: ऐप की कुंजी ≠ स्क्रीन का सही विकल्प');
          pos[shown.answer]++;
          if ([for (final r in rows) r.text].join('|') == rawOpts.join('|')) fromRaw++;
          ts.select(0); // निदेशक का सवाल: सब "A" चुनें तो?
        }
        final n = ts.qs.length;
        for (var k = 0; k < 4; k++) {
          expect(pos[k] / n, inInclusiveRange(.15, .40), reason: '${m.id} positions $pos');
        }
        ts.submit();
        await pumpN(t, 6);
        final rs = t.widget<ResultScreen>(find.byType(ResultScreen));
        final allA = rs.result.correct / n;
        expect(allA, lessThan(.40), reason: '${m.id}: सब-A से $allA सही — उत्तर A पर झुके हैं');
        report.add('$exam | ${m.id} | n=$n | A/B/C/D=${pos.take(4).join('/')} | all-A score ${(allA * 100).round()}% | same order as file: $fromRaw/$n');
        // समीक्षा: ऊपर से 12 प्रश्न — हरा विकल्प = दिखने वाला सही अक्षर; बैनर वही अक्षर
        await t.scrollUntilVisible(find.text(st.s.t('review_all')), 300, scrollable: find.descendant(of: find.byType(ResultScreen), matching: find.byType(Scrollable)).first);
        Scrollable.ensureVisible(t.element(find.text(st.s.t('review_all'))), alignment: .5);
        await pumpN(t, 3);
        await t.tap(find.text(st.s.t('review_all')));
        await pumpN(t, 6);
        final checked = <int>{};
        for (var pass = 0; pass < 12 && checked.length < 12; pass++) {
          for (final e in find.descendant(of: find.byType(ReviewScreen), matching: find.byType(QuestionView)).evaluate()) {
            final qv = e.widget as QuestionView;
            final i = rs.spec.questions.indexWhere((q) => identical(q, qv.q));
            if (i < 0 || checked.contains(i)) continue;
            final rows = t.widgetList<OptionRow>(find.descendant(of: find.byWidget(qv), matching: find.byType(OptionRow))).toList();
            if (rows.length != qv.q.options(qv.q.showLang(st.mcqLangFor(exam))).length) continue; // आधा दिखा
            final green = [for (final r in rows) if (r.state == OptState.correct) r.letter];
            expect(green, [String.fromCharCode(65 + qv.q.answer)], reason: '${m.id} review q$i');
            final raw = key[qv.q.id]!;
            final rawOpts = (qv.q.showLang(st.mcqLangFor(exam)) == 'en' ? (raw.$2 ?? raw.$1) : (raw.$1 ?? raw.$2))!;
            expect(rows.firstWhere((r) => r.state == OptState.correct).text, rawOpts[raw.$3], reason: '${m.id} review q$i text');
            checked.add(i);
          }
          await t.drag(find.descendant(of: find.byType(ReviewScreen), matching: find.byType(Scrollable)).first, const Offset(0, -500));
          await pumpN(t, 2);
        }
        expect(checked.length, greaterThanOrEqualTo(6), reason: '${m.id}: समीक्षा में कम प्रश्न जाँचे');
        await teardown(t);
      }
    }, timeout: const Timeout(Duration(minutes: 6)));
  }
}
