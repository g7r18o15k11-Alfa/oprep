// QA: असली Android (emulator) पर पुरानी और नई परीक्षा का रास्ता: नोट → वन-लाइनर → मॉक → नतीजा → PDF।
// CI इसे app/integration_test/ में रखकर चलाता है; ऐप का कोड इससे नहीं बदलता। तस्वीर के समय "SHOT <नाम>" छपता है,
// तब tools/qa_emu/drive.py स्क्रीन की तस्वीर लेता है।
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/engine/papergen/practice_mocks.dart';
import 'package:oprep/main.dart' as app;
import 'package:oprep/pdf/notes_pdf_repo.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/notes_pdf.dart';
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/screens/papers.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/attention_popup.dart';
import 'package:oprep/widgets/common.dart' show AppScope, navigatorKey;
import 'package:oprep/widgets/pdf_pager.dart';
import 'package:path_provider/path_provider.dart';

// ignore: avoid_print
void say(String s) => print('QA $s');

Future<void> wait(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<bool> until(WidgetTester t, String what, bool Function() ok, {int sec = 60}) async {
  final w = Stopwatch()..start();
  while (!ok() && w.elapsed.inSeconds < sec) {
    await t.pump(const Duration(milliseconds: 100));
  }
  say('${ok() ? 'OK' : 'FAIL'} $what (${w.elapsedMilliseconds} ms)');
  return ok();
}

String texts([int n = 40]) => find
    .byType(Text)
    .evaluate()
    .map((e) => (e.widget as Text).data ?? (e.widget as Text).textSpan?.toPlainText() ?? '')
    .where((x) => x.trim().isNotEmpty)
    .take(n)
    .join(' ~ ')
    .replaceAll('\n', ' ');

/// PDF वाला पन्ना FLAG_SECURE से ढका है (screencap काला आता है), इसलिए ऐप के अंदर से भी तस्वीर
Future<void> shot(WidgetTester t, String name) async {
  await wait(t, 600);
  try {
    RenderObject o = t.element(find.byType(MaterialApp)).renderObject!;
    while (!o.isRepaintBoundary) {
      o = o.parent!;
    }
    // ignore: invalid_use_of_protected_member
    final img = await (o.layer! as OffsetLayer).toImage(o.paintBounds, pixelRatio: 2);
    final b = await img.toByteData(format: ui.ImageByteFormat.png);
    final d = (await getExternalStorageDirectory())!.path;
    await File('$d/$name.png').writeAsBytes(b!.buffer.asUint8List(), flush: true);
    say('SHOT $name $d');
  } catch (e) {
    say('SHOT $name - ($e)');
  }
  await wait(t, 3000);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('OPrep emulator flow', (t) async {
    final errs = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) {
      errs.add(d.exceptionAsString().split('\n').first);
      say('ERR ${d.exceptionAsString().split('\n').first}');
    };
    // परीक्षार्थी की नक़ली जानकारी, ताकि ऐप सीधे मुख्य पन्ने पर खुले
    final seed = await AppState.create();
    seed
      ..lang = 'hi'
      ..adult = true
      ..onboarded = true
      ..streakCelebrated = 1000
      ..profile = (Profile()
        ..name = 'परीक्षण'
        ..dob = '2000-01-01'
        ..gender = 'M'
        ..education = '12'
        ..exams = ['sipahi', 'bpsc_ldc']
        ..createdAt = '2026-12-01')
      ..currentExam = 'sipahi'
      ..save();
    seed.store.flush();
    await wait(t, 1000);

    await app.main();
    await until(t, 'home', () => find.byType(HomeShell).evaluate().isNotEmpty, sec: 120);
    // D10: अपने-आप आने वाला popup फ़ोन के असली बैक बटन से बंद हो, मुख्य पन्ना बचे
    for (var i = 0; i < 2; i++) {
      if (!await until(t, 'popup ${i + 1} आया', () => find.byType(AttentionPopup).evaluate().isNotEmpty, sec: i == 0 ? 60 : 20)) break;
      await shot(t, '00_popup_$i');
      say('KEY BACK');
      await until(t, 'popup ${i + 1} बैक से बंद', () => find.byType(AttentionPopup).evaluate().isEmpty, sec: 30);
      await wait(t, 1500);
      say('${find.byType(HomeShell).evaluate().isNotEmpty ? 'OK' : 'FAIL'} बैक के बाद मुख्य पन्ना');
    }
    await shot(t, '00_home');

    for (final (exam, tid) in [('sipahi', null), ('bpsc_ldc', 'mb-bhr-geo-01')]) {
      final st = AppScope.read(navigatorKey.currentContext!);
      st.setExam(exam);
      final m = await st.repo.manifest(exam);
      final topic = tid == null ? m.subjects.first.topics.first : m.topicById[tid]!;
      final nav = navigatorKey.currentState!;
      Future<void> open(Widget w) async {
        nav.push<void>(MaterialPageRoute<void>(builder: (_) => w));
        await wait(t, 1500);
      }

      Future<void> back() async {
        nav.popUntil((r) => r.isFirst);
        await wait(t, 1500);
      }

      say('EXAM $exam ${topic.id} ${topic.name('hi')}');
      await wait(t, 2000);
      await shot(t, '${exam}_0_home');

      // 1. नोट
      final note = await st.repo.note(exam, topic.id);
      say('note chars hi=${note?.md.length} en=${note?.mdEn?.length}');
      await open(NotesScreen(exam: exam, topic: topic));
      await until(t, '$exam note body', () => find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key! as ValueKey).value}'.startsWith('notes_body_')).evaluate().isNotEmpty);
      await wait(t, 3000);
      await shot(t, '${exam}_1_note');
      await until(t, '$exam PDF button on note', () => find.byKey(const ValueKey('note_pdf_btn')).evaluate().isNotEmpty, sec: 30);

      // 2. उसी बटन से PDF
      if (find.byKey(const ValueKey('note_pdf_btn')).evaluate().isNotEmpty) {
        await t.tap(find.byKey(const ValueKey('note_pdf_btn')).first);
        await wait(t, 1500);
        final pick = find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key! as ValueKey).value}'.startsWith('npdf_pick_'));
        if (pick.evaluate().isNotEmpty) await t.tap(pick.first);
        await until(t, '$exam pdf opened', () => find.byType(PdfPager).evaluate().isNotEmpty, sec: 120);
        if (find.byType(PdfPager).evaluate().isEmpty) {
          final hit = await NotesPdfRepo.instance.find(NotesPdfRepo.examKey(exam, topic.id), 'hi');
          try {
            await NotesPdfRepo.instance.load(NotesPdfRepo.examKey(exam, topic.id), hit!.lang, hit.file);
          } catch (e) {
            say('pdf error $e');
          }
          say('pdf screen ${find.byType(NotesPdfScreen).evaluate().length} ${texts(8)}');
        }
        await wait(t, 4000);
        await shot(t, '${exam}_2_pdf');
      }
      await back();

      // 3. वन-लाइनर
      await open(OneLinersScreen(exam: exam, subject: topic.chapter.subject, topic: topic));
      await until(t, '$exam one-liners', () => find.byType(OneLinerPager).evaluate().isNotEmpty);
      await wait(t, 1500);
      say('oneliners ${t.widget<OneLinerPager>(find.byType(OneLinerPager)).items.length}');
      await shot(t, '${exam}_3_ol');
      await back();

      // 4. मॉक से नतीजे तक
      await open(PapersScreen(exam: exam));
      await wait(t, 2000);
      await t.tap(find.byKey(const ValueKey('mt_mock_row')));
      await wait(t, 1500);
      await t.tap(find.byKey(const ValueKey('mt_add')));
      await until(t, '$exam mock made', () => PracticeMocks.of(st).made(exam).isNotEmpty, sec: 120);
      await wait(t, 1500);
      await shot(t, '${exam}_4_mock_list');
      await t.tap(find.text(st.s.f('pm_title', {'n': 1})).first);
      await wait(t, 2000);
      await t.ensureVisible(find.text(st.s.t('start_paper')));
      await wait(t, 500);
      await t.tap(find.text(st.s.t('start_paper')));
      await until(t, '$exam test opened', () => find.byType(TestScreen).evaluate().isNotEmpty, sec: 120);
      await wait(t, 2500);
      final ts = t.state<TestScreenState>(find.byType(TestScreen));
      // पहले 5 प्रश्न सच में छूकर
      for (var i = 0; i < 5; i++) {
        final opt = find.byKey(ValueKey('opt_${ts.qs[ts.index].answer}'));
        await t.ensureVisible(opt.first);
        await wait(t, 300);
        await t.tap(opt.first);
        await wait(t, 500);
        if (i == 2) await shot(t, '${exam}_5_question');
        await t.tap(find.byKey(const ValueKey('q_next')).first);
        await wait(t, 500);
      }
      say('$exam tapped answers=${ts.answers.length} of ${ts.qs.length}, right=${[for (final e in ts.answers.entries) if (ts.qs[e.key].answer == e.value) 1].length}');
      ts.submit();
      await until(t, '$exam result', () => find.byKey(const ValueKey('res_score')).evaluate().isNotEmpty);
      await wait(t, 4000);
      say('$exam result: ${texts(30)}');
      say('${find.text('00:00').evaluate().isEmpty ? 'OK' : 'FAIL'} $exam नतीजे का समय');
      await shot(t, '${exam}_6_result');
      await back();
    }
    say('DONE errors=${errs.length} ${errs.toSet().take(6).join(' || ')}');
    FlutterError.onError = old;
  }, timeout: Timeout.none);
}
