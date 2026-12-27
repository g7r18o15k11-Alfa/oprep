// APK 34 की तैयारी (27 दिसं 2026): फ़ोन आने पर खेल रुके, SSC GD का रविवार मॉक, दो नई बिहार परीक्षाएँ
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/pdf/notes_pdf_repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/exam_analysis.dart';
import 'package:oprep/core/record_prefs.dart' show RecMode;
import 'package:oprep/core/recorder.dart';
import 'package:oprep/core/theme.dart';
import 'package:oprep/core/theme_mode.dart';
import 'package:oprep/core/topic_trend.dart';
import 'package:oprep/engine/schedule.dart';
import 'package:oprep/engine/study_pick.dart';
import 'package:oprep/screens/ai_teacher.dart';
import 'package:oprep/screens/game_practice.dart';
import 'package:oprep/screens/home.dart' show LangPair;
import 'package:oprep/screens/launchers.dart';
import 'package:oprep/screens/onboarding.dart' show ProfileEditScreen;
import 'package:oprep/screens/notes.dart' show ReaderTopBar;
import 'package:oprep/screens/record_flow.dart' show RecordShareScreen;
import 'package:oprep/widgets/analysis_pdf.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/invite_snack.dart';

import 'screens_test.dart' show seeded, teardown;
import 'support/test_fonts.dart';

void main() {
  setUpAll(loadAppFonts);

  test('छोटा वीडियो हर जगह 3 मिनट', () {
    for (final m in RecMode.values) {
      expect(maxSecondsFor(m), 180);
      expect(warnSecondsFor(m), 165);
    }
  });

  testWidgets('SSC GD का रविवार मॉक: छात्र की भाषा वाला, कटौती 0.25', (t) async {
    final st = await seeded(t);
    await t.runAsync(() async {
      for (final lang in ['hi', 'en']) {
        st.setLang(lang);
        for (var w = 0; w < 6; w++) {
          final sp = (await Launch.weeklyMock(st, 'sscgd', Schedule.epochSunday.add(Duration(days: 7 * w))))!;
          expect(sp.perWrong, .25, reason: sp.title);
          expect(sp.ref, isNot(endsWith(lang == 'hi' ? '-en' : '-hi')));
        }
      }
    });
  });

  testWidgets('BPSC AEDO और बिहार सिविल कोर्ट: हर टॉपिक में नोट, वन-लाइनर, MCQ; अंक पर्चे वाले', (t) async {
    final st = await seeded(t);
    await t.runAsync(() async {
      for (final (exam, papers, mark, neg) in [('bpsc_aedo', 8, 1.0, 1 / 3), ('bihar_civil_court', 6, 1.0, 0.0)]) {
        expect(allExams, contains(exam));
        expect(kCommissionMarking[exam]!.$2, closeTo(neg, .001));
        final m = await st.repo.manifest(exam);
        for (final x in m.topicById.values) {
          expect(x.hasNotes && x.ol > 0 && x.q > 0, isTrue, reason: '$exam ${x.id}: नोट ${x.hasNotes}, वन-लाइनर ${x.ol}, MCQ ${x.q}');
        }
        final mocks = await st.repo.mocks(exam);
        expect(mocks, isNotEmpty);
        expect(mocks.length, lessThanOrEqualTo(papers));
        for (final k in mocks) {
          expect(k.marking.correct, mark, reason: k.id);
          expect(k.marking.wrong, closeTo(neg, .001), reason: k.id);
        }
        final a = (await ExamAnalysis.load(exam))!;
        expect(a.recent.papers, greaterThan(0));
        expect(TopicTrends.exams, contains(exam));
      }
      expect((await ExamAnalysis.load('bpsc_aedo'))!.before.papers, 0, reason: 'एक ही बार हुई परीक्षा: तुलना नहीं दिखती');
    });
  });

  testWidgets('BPSC AEDO और सिविल कोर्ट: हर टॉपिक पर उसके विषय की विश्लेषण PDF का बटन', (t) async {
    final st = await seeded(t);
    await t.runAsync(() async {
      final repo = NotesPdfRepo.instance;
      for (final (exam, n) in const [('bpsc_aedo', 11), ('bihar_civil_court', 6)]) {
        final all = <String>{};
        for (final sub in (await st.repo.manifest(exam)).subjects) {
          for (final ch in sub.chapters) {
            for (final x in ch.topics) {
              final l = await AnalysisPdfs.find(repo, exam, StudyPick(subject: sub, chapter: ch, topic: x, scope: PickScope.topic, tab: 0));
              expect(l, hasLength(1), reason: '$exam ${x.id}');
              all.addAll(l);
            }
          }
        }
        expect(all, hasLength(n), reason: exam);
      }
    });
  });

  for (final look in ['dark', 'light', 'white']) {
    testWidgets('न्योते की सूचना: "शेयर करें" पढ़ा जाए, नया पन्ना खुलते ही हटे ($look)', (t) async {
      final st = await seeded(t);
      st.setLook(look);
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(AppScope(
        notifier: st,
        child: Builder(builder: (_) => MaterialApp(theme: buildTheme(), navigatorKey: nav, navigatorObservers: [InviteSnack.observer], home: const Scaffold(body: SizedBox()))),
      ));
      InviteSnack.show(t.element(find.byType(SizedBox).first), SnackBar(duration: const Duration(seconds: 6), content: const Text('सिल्वर'), action: SnackBarAction(label: 'शेयर करें', onPressed: () {})));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      final c = DefaultTextStyle.of(t.element(find.text('शेयर करें'))).style.color!;
      final bg = Theme.of(t.element(find.byType(SnackBar))).snackBarTheme.backgroundColor!;
      final (a, b) = (Color(c.toARGB32()).computeLuminance(), Color(bg.toARGB32()).computeLuminance());
      expect((a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05)), greaterThan(4.5));
      nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('MCQ सेटअप'))));
      await t.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      st.setLook('dark');
      await teardown(t);
    });
  }

  // स्वतंत्र जाँच E5–E10 (27 दिसं): तीनों थीम, छोटा फ़ोन, अक्षर 1.3
  for (final look in ['dark', 'light', 'white']) {
    testWidgets('$look: शीर्ष-पट्टी पर घड़ी/बैटरी दिखे, प्रोफ़ाइल की पट्टियाँ और "टीचर बदलें" पूरे', (t) async {
      final st = await seeded(t);
      st.setLook(look);
      applyLook(st);
      addTearDown(t.view.reset);
      t.view.physicalSize = const Size(320 * 2, 640 * 2);
      t.view.devicePixelRatio = 2;
      t.view.padding = const FakeViewPadding(top: 48);
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      Future<void> open(Widget w) async {
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(AppScope(notifier: st, child: MaterialApp(theme: buildTheme(), home: AnnotatedRegion<SystemUiOverlayStyle>(value: lookOverlay(), child: w))));
        for (var i = 0; i < 8; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
      }

      Brightness? icons() => SystemChrome.latestStyle?.statusBarIconBrightness;
      await open(const Scaffold(appBar: GoldTitleBar(title: 'सेटिंग')));
      expect(icons(), look == 'white' ? Brightness.light : Brightness.dark);
      await open(const Scaffold(body: Column(children: [ReaderTopBar()])));
      expect(icons(), look == 'dark' ? Brightness.light : Brightness.dark);
      expect(t.takeException(), isNull);

      await open(const ProfileEditScreen());
      final strip = find.byKey(const ValueKey('gp_sec_frame'), skipOffstage: false);
      await t.scrollUntilVisible(strip, 200, scrollable: find.byType(Scrollable).first);
      await t.pump();
      expect(t.takeException(), isNull);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/fixes_034/${look}_profile.png'));

      await open(const AiTeacherScreen());
      final (face, tag) = (t.getRect(find.byKey(const ValueKey('ait_face'))), t.getRect(find.text(st.s.t('ait_switch'))));
      if (look == 'white') expect(tag.top, greaterThanOrEqualTo(face.bottom - .5));
      expect(t.takeException(), isNull);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/fixes_034/${look}_ai.png'));

      await open(Scaffold(appBar: AppBar(actions: [LangPair(hi: true, onPick: (_) {})])));
      await expectLater(find.byType(AppBar), matchesGoldenFile('goldens/fixes_034/${look}_lang.png'));
      await open(const RecordShareScreen(mode: RecMode.app, result: RecordResult(ok: true, gallery: 'content://x', seconds: 16, audioLostMs: 2100)));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/fixes_034/${look}_share.png'));
      expect(t.takeException(), isNull);
      st.setLook('dark');
      applyLook(st);
      await teardown(t);
    });
  }
}
