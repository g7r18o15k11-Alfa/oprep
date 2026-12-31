// "पूरे पेपर": बने-बनाए मॉक + "+" से नया अभ्यास मॉक + हर मॉक की ऐप के अंदर वाली PDF (निदेशक, 25 दिसं)।
//   flutter test test/papergen/mock_list_test.dart            (SHOTS=/tmp/x हो तो तस्वीरें और PDF वहाँ)
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/secure_screen.dart';
import 'package:oprep/engine/paper_access.dart';
import 'package:oprep/engine/papergen/pg_service.dart';
import 'package:oprep/engine/papergen/practice_mocks.dart';
import 'package:oprep/pdf/mock_pdf.dart';
import 'package:oprep/pdf/pdf_file.dart';
import 'package:oprep/pdf/pdf_source.dart';
import 'package:oprep/screens/mock_pdf.dart';
import 'package:oprep/screens/papers.dart';
import 'package:oprep/screens/test_runner.dart';

import '../aaj_feedback_test.dart' show fonts;
import '../screens_test.dart' show app, seeded, teardown;
import '../ui_v031_test.dart' show phone;

final shots = Platform.environment['SHOTS'];

Future<void> pumpN(WidgetTester t, int n, [int ms = 80]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump(Duration(milliseconds: ms));
  }
}

Future<void> shot(WidgetTester t, String name) async {
  if (shots == null) return;
  await t.runAsync(() async {
    RenderObject o = t.element(find.byType(MaterialApp)).renderObject!;
    while (!o.isRepaintBoundary) {
      o = o.parent!;
    }
    final img = await (o.debugLayer! as OffsetLayer).toImage(o.paintBounds, pixelRatio: 2);
    final b = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$shots/$name.png').writeAsBytesSync(b!.buffer.asUint8List());
  });
}

Future<void> openList(WidgetTester t, AppState st, String exam) async {
  await t.pumpWidget(app(st, PapersScreen(exam: exam)));
  await pumpN(t, 8);
  await t.tap(find.byKey(const ValueKey('mt_mock_row')));
  await pumpN(t, 4);
}

Future<void> until(WidgetTester t, bool Function() ok, [int n = 600]) async {
  for (var i = 0; i < n && !ok(); i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump(const Duration(milliseconds: 60));
  }
}

/// डेटा उतरने में अटकी सेवा: 3/12 पर रुकती है, छूटने पर "नहीं मिला"
class _SlowService extends PapergenService {
  _SlowService(super.st);
  final gate = Completer<void>();
  @override
  Future<TestSpec?> specFor(String exam, int n, {void Function(int, int)? onProgress}) async {
    onProgress?.call(3, 12);
    await gate.future;
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  final secure = <String>[];
  setUpAll(() async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    m.setMockMethodCallHandler(SecureScreen.channel, (call) async {
      secure.add(call.method);
      return true;
    });
    await fonts();
    tmp = await Directory.systemTemp.createTemp('mpdf');
    MockPdf.debugDir = tmp;
  });
  tearDownAll(() => tmp.delete(recursive: true));

  for (final (exam, w, lang) in [('sipahi', 320.0, 'hi'), ('ntpc', 360.0, 'en'), ('agniveer', 360.0, 'hi')]) {
    testWidgets('$exam $lang ${w.round()}: "+" से नया मॉक जुड़ता है और परीक्षा खुलती है', (t) async {
      phone(t, w: w, h: 700);
      final st = await seeded(t, lang: lang);
      await openList(t, st, exam);
      final add = find.byKey(const ValueKey('mt_add'));
      expect(add, findsOneWidget);
      expect(add.hitTestable(), findsOneWidget, reason: 'सूची लंबी हो तब भी "+" सामने दिखे');
      await shot(t, 'list_${exam}_${lang}_before');
      // अग्निवीर: 35 बने मॉक और सेना के 45 पेपर के बाद नए प्रश्न एक ही मॉक के बचते हैं (फिर साफ़ संदेश, नीचे का टेस्ट)
      final last = exam == 'agniveer' ? 1 : 2;
      for (var n = 1; n <= last; n++) {
        await t.tap(add);
        await until(t, () => PracticeMocks.of(st).made(exam).length == n);
        await pumpN(t, 6, 100);
      }
      expect(t.takeException(), isNull);
      await shot(t, 'list_${exam}_${lang}_after');
      final tile = find.byKey(ValueKey('mt_made_$last'));
      expect(tile, findsOneWidget);
      expect(find.byKey(ValueKey('mt_pdf_made_$last')), findsOneWidget);
      await t.tap(find.descendant(of: tile, matching: find.text(st.s.f('pm_title', {'n': last}))));
      await pumpN(t, 8, 100);
      await t.tap(find.text(st.s.t('start_paper')));
      await until(t, () => find.byType(TestScreen).evaluate().isNotEmpty);
      final ts = t.state<TestScreenState>(find.byType(TestScreen));
      expect(ts.spec.ref, 'pm:$exam:$last');
      expect(ts.spec.examMode, isTrue);
      expect(ts.qs.length, exam == 'agniveer' ? 50 : 100);
      await teardown(t);
    }, timeout: const Timeout(Duration(minutes: 2)));
  }

  testWidgets('प्रश्न ख़त्म: साफ़ संदेश, अधूरा या दोहराया मॉक नहीं', (t) async {
    phone(t);
    final st = await seeded(t);
    await t.runAsync(() async {
      final pm = PracticeMocks.of(st);
      try {
        while (true) {
          await pm.make('agniveer');
        }
      } on PracticeExhausted {
        // सब बन गए
      }
    });
    final n = PracticeMocks.of(st).made('agniveer').length;
    await openList(t, st, 'agniveer');
    await t.tap(find.byKey(const ValueKey('mt_add')));
    await until(t, () => find.text(st.s.t('pm_out_t')).evaluate().isNotEmpty);
    await pumpN(t, 6, 100);
    expect(find.text(st.s.t('pm_out_t')), findsOneWidget);
    await shot(t, 'list_exhausted');
    expect(PracticeMocks.of(st).made('agniveer').length, n);
    await teardown(t);
  });

  // निदेशक, 25 दिसं: "Downloading paper data" की पट्टी शुरू वाले बटन को ढक रही थी
  testWidgets('डेटा उतरना उसी मॉक की पंक्ति में दिखता है, बटन ढकने वाली पट्टी नहीं', (t) async {
    phone(t);
    final st = await seeded(t, lang: 'en');
    st.store.write(PapergenService.storeKey, {pgSeriesFor('ntpc')!.gen: {'1': {'b': <String>[], 'l': 'en'}}});
    final slow = _SlowService(st);
    PapergenService.install(st, slow);
    await openList(t, st, 'ntpc');
    final tile = find.byKey(const ValueKey('mt_paper_1'));
    await t.scrollUntilVisible(tile, 200, scrollable: find.byType(Scrollable).last);
    await t.tap(tile);
    await pumpN(t, 6);
    await t.tap(find.text(st.s.t('start_paper')));
    await pumpN(t, 8);
    expect(find.byKey(const ValueKey('mt_download_line')), findsOneWidget);
    expect(find.descendant(of: tile, matching: find.byKey(const ValueKey('mt_download_line'))), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await shot(t, 'download_line');
    slow.gate.complete();
    await pumpN(t, 4);
    expect(find.byKey(const ValueKey('mt_download_line')), findsNothing);
    await teardown(t);
  });

  testWidgets('Pro ताला: मुफ़्त तीन के बाद "+" नया मॉक नहीं बनाता, ताले का पन्ना खुलता है', (t) async {
    phone(t);
    final st = await seeded(t);
    addTearDown(() => PaperAccess.trialAllFree = true);
    PaperAccess.trialAllFree = false;
    await openList(t, st, 'sipahi'); // 3 बने-बनाए मॉक मुफ़्त
    await t.tap(find.byKey(const ValueKey('mt_add')));
    await pumpN(t, 8, 100);
    expect(find.text(st.s.t('paper_locked_t')), findsOneWidget);
    expect(PracticeMocks.of(st).made('sipahi'), isEmpty);
    await teardown(t);
  });

  for (final (exam, lang) in [('sipahi', 'hi'), ('ntpc', 'en')]) {
    testWidgets('$exam $lang PDF: ऐप के अंदर बनती, खुलती है; बाहर भेजने का रास्ता नहीं; स्क्रीनशॉट बंद', (t) async {
      phone(t);
      final st = await seeded(t, lang: lang);
      await t.runAsync(() => PracticeMocks.of(st).make(exam));
      await openList(t, st, exam);
      final b = find.byKey(const ValueKey('mt_pdf_made_1'));
      await t.scrollUntilVisible(b, 120, scrollable: find.descendant(of: find.byKey(const ValueKey('mt_mock_row')), matching: find.byType(Scrollable)).first);
      secure.clear();
      await t.tap(b);
      await until(t, () => find.byType(MockPdfScreen).evaluate().isNotEmpty && t.state<MockPdfScreenState>(find.byType(MockPdfScreen)).pdf != null);
      final v = t.state<MockPdfScreenState>(find.byType(MockPdfScreen));
      expect(v.failed, isFalse);
      expect(v.pdf!.count, greaterThan(5));
      expect(secure, contains('on'));
      await until(t, () => find.byType(RawImage).evaluate().isNotEmpty);
      await shot(t, 'pdf_view_$exam');
      for (final i in [Icons.share_rounded, Icons.share, Icons.print, Icons.print_rounded, Icons.download_rounded, Icons.save_alt_rounded, Icons.open_in_new_rounded]) {
        expect(find.byIcon(i), findsNothing);
      }
      final f = (v.pdf! as MockPdfSource).pages.file;
      // ignore: avoid_print
      print('PDF $exam ${v.pdf!.count} पन्ने ${f.lengthSync() ~/ 1024} KB');
      if (shots != null) f.copySync('$shots/$exam.pdf');
      await t.tap(find.byKey(const ValueKey('mpdf_next')));
      await pumpN(t, 4, 100);
      expect(find.byKey(const ValueKey('mpdf_page_1')), findsOneWidget);
      Navigator.pop(t.element(find.byType(MockPdfScreen)));
      await pumpN(t, 8, 100);
      expect(secure.last, 'off');
      await teardown(t);
    }, timeout: const Timeout(Duration(minutes: 3)));
  }

  testWidgets('सुमेलन और लंबे प्रश्न वाली PDF: पढ़ने पर वही पन्ने; टूटी फ़ाइल null', (t) async {
    final st = await seeded(t);
    await t.runAsync(() async {
      final man = await st.repo.manifest('sipahi');
      final qs = <Question>[for (final q in await st.repo.subjectQuestions('sipahi', man.subject('polity')!)) if (q.qt == 'match' || q.qt == 'statement') q].take(40).toList();
      final f = await MockPdf.build(MockPdfDoc(exam: 'sipahi', examName: 'बिहार पुलिस सिपाही', title: 'जाँच', ref: 'match', lang: 'hi', questions: qs, minutes: 40, mark: 1, neg: 0, subjectName: (x) => man.subject(x)!.hi));
      if (shots != null) f.copySync('$shots/match.pdf');
      final p = PdfPages.open(f)!;
      final i = p.image(p.count - 1);
      expect(inflateRgba(i.z).length, i.w * i.h * 4);
      final cut = File('${tmp.path}/cut.pdf')..writeAsBytesSync(f.readAsBytesSync().sublist(0, 5000));
      expect(PdfPages.open(cut), isNull);
    });
    await teardown(t);
  });
}
