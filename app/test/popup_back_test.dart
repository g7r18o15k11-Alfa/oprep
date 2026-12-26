// स्वतंत्र जाँच (27 दिसं 2026): फ़ोन के बैक बटन से popup बंद करने पर नीचे का मुख्य पन्ना भी हट जाता था (काली/ख़ाली स्क्रीन),
// और हर टेस्ट के नतीजे में लगा समय 00:00 आता था। दोनों दोबारा न हों।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/study_nudge.dart';
import 'package:oprep/core/mcq_resume.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/attention_popup.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/study_nudge_popup.dart';

import 'screens_test.dart' show app, seeded, teardown;
import 'ui_v031_test.dart' show phone;

void main() {
  for (final how in ['back', 'later', 'x']) {
    testWidgets('popup बंद ($how): मुख्य पन्ना बना रहे', (t) async {
      phone(t, w: 360, h: 780);
      final st = await seeded(t);
      await t.pumpWidget(AppScope(
          notifier: st,
          child: MaterialApp(
              theme: buildTheme(),
              navigatorKey: navigatorKey,
              builder: (c, ch) => AttentionHost(navigatorKey: navigatorKey, child: ch!),
              home: const HomeShell())));
      await t.pump(const Duration(milliseconds: 500));
      AttentionQueue.instance.show(studyNudgeItem(StudyNudge(st), NudgeKind.battery));
      await _pumps(t, 6);
      expect(find.byType(AttentionPopup), findsOneWidget);
      if (how == 'back') {
        await t.binding.handlePopRoute();
      } else if (how == 'later') {
        await t.tap(find.text(st.s.t('nt_ask_later')));
      } else {
        await t.tap(find.byIcon(Icons.close_rounded).last);
      }
      await _pumps(t, 12);
      expect(find.byType(AttentionPopup), findsNothing);
      expect(find.byType(HomeShell), findsOneWidget);
      await teardown(t);
    });
  }

  testWidgets('closeOwnPage: बंद हो रहा पन्ना दोबारा pop न करे; ऊपर खुला पन्ना बचा रहे', (t) async {
    late BuildContext own;
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const Text('home')));
    MaterialPageRoute<void> r(String s) => MaterialPageRoute<void>(builder: (c) {
          if (s == 'own') own = c;
          return Text(s);
        });
    nav.currentState!.push(r('own'));
    await t.pumpAndSettle();
    nav.currentState!.pop();
    await t.pump(const Duration(milliseconds: 50));
    expect(own.mounted, isTrue); // बंद होने की चाल अभी चल रही है
    closeOwnPage(own);
    await t.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);

    nav.currentState!.push(r('own'));
    await t.pumpAndSettle();
    nav.currentState!.push(r('top'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    closeOwnPage(own);
    await t.pumpAndSettle();
    expect(find.text('top'), findsOneWidget);
    nav.currentState!.pop();
    await t.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(find.text('own'), findsNothing);
  });

  for (final exam in [true, false]) {
    testWidgets('नतीजे में लगा समय (${exam ? 'घड़ी वाला, फिर अधूरा दोबारा खोला' : 'बिना घड़ी'})', (t) async {
      phone(t, w: 360, h: 780);
      final st = await seeded(t);
      late TestSpec spec;
      await t.runAsync(() async {
        final qs = (await st.repo.topicQuestions('sipahi', (await st.repo.manifest('sipahi')).topicById['history-1-1']!)).take(5).toList();
        spec = TestSpec(kind: 'topic', exam: 'sipahi', title: 'x', questions: qs, examMode: exam, durationSec: exam ? 600 : null, ref: 'history-1-1');
      });
      Future<TestScreenState> open([Key? k]) async {
        await t.pumpWidget(app(st, TestScreen(key: k, spec: spec, resume: k == null ? null : McqResumeBank.of(st).read(testResumeKey(spec)))));
        await t.pump(const Duration(milliseconds: 100));
        return t.state<TestScreenState>(find.byType(TestScreen));
      }

      var s = await open();
      s.select(1);
      if (exam) {
        await _pumps(t, 40, 1000); // 40 सेकंड घड़ी चली
        s.select(2);
        await t.pumpWidget(const SizedBox());
        s = await open(const ValueKey('again'));
        await _pumps(t, 20, 1000);
      } else {
        st.clock.advance(const Duration(seconds: 75));
      }
      s.submit(auto: true);
      await _pumps(t, 12);
      final sec = t.widget<ResultScreen>(find.byType(ResultScreen)).record.durationSec;
      expect(sec, exam ? inInclusiveRange(58, 62) : 75);
      await teardown(t);
    });
  }
}

Future<void> _pumps(WidgetTester t, int n, [int ms = 100]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(Duration(milliseconds: ms));
  }
}
