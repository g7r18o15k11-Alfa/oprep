// पुराने संस्करण (0.5.7 / 0.6.2) में छात्र जैसी पढ़ाई भरना: आधी API से, आधी सच में छूकर। फिर ऊपर से 0.6.3 डलता है।
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/pro_access.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/engine/papergen/practice_mocks.dart';
import 'package:oprep/main.dart' as app;
import 'package:oprep/screens/game_practice.dart';
import 'package:oprep/screens/launchers.dart';
import 'package:oprep/screens/papers.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/common.dart' show AppScope, navigatorKey;
import 'package:oprep_physical/oprep_physical.dart';

import 'qa_common.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets('seed', (t) async {
    catchErrors();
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
        ..exams = ['sipahi', 'daroga']
        ..createdAt = '2026-12-01')
      ..currentExam = 'sipahi'
      ..save();
    seed.store.flush();
    await wait(t, 1000);
    await app.main();
    await until(t, 'home', () => has(find.byType(HomeShell)), sec: 120);
    await closePopups(t);
    final st = AppScope.read(navigatorKey.currentContext!);
    final nav = navigatorKey.currentState!;
    final m = await st.repo.manifest('sipahi');
    final sub = m.subjects.first;
    final tp = sub.topics.toList();
    final qs = await st.repo.subjectQuestions('sipahi', sub);
    for (var i = 0; i < 60; i++) {
      final q = qs[i * (qs.length ~/ 60)];
      st.progress.answer('sipahi', q, i % 4 != 0, save: false);
    }
    st.progress.commit();
    for (final x in tp.take(3)) {
      st.progress.markNoteRead('sipahi', x);
    }
    st.progress.markOneLiners(25, exam: 'sipahi', topic: tp.first, highWater: 25);
    st.progress.recordTopicQuiz('sipahi', tp.first, 80);
    st.coins.earn('qa', 777, popup: false);
    st.physical.addPet(PetTestEntry(date: DateTime(2026, 12, 20), exam: PetExam.sipahi, gender: PetGender.male, results: const PetResults(runSeconds: 330, highJumpInches: 48, longJumpInches: 150, shotPutInches: 210)));
    st.physical.addRun(RunSession(startedAt: DateTime(2026, 12, 21, 6), exam: PetExam.sipahi, gender: PetGender.male, targetMeters: 1609, distanceMeters: 1609, elapsedMs: 340000, reachedTarget: true, targetTimeMs: 340000));
    st.physical.addWeight(WeightEntry(date: DateTime(2026, 12, 22), kg: 63.5));
    st.setMcqLang('sipahi', 'en');
    st.stepReadSize(1);
    st.setSound(false);
    st.setLook('light');
    check('फ़्री महीना चालू', ProAccess.unlocked);

    // मॉक: एक पूरा, एक अधूरा
    nav.push<void>(MaterialPageRoute<void>(builder: (_) => const PapersScreen(exam: 'sipahi')));
    await wait(t, 2500);
    for (var i = 0; i < 4 && !has(k('mt_add')); i++) {
      await tapF(t, k('mt_mock_row'), then: 2500);
    }
    for (var n = 1; n <= 2; n++) {
      await tapF(t, k('mt_add'));
      await until(t, 'मॉक $n बना', () => PracticeMocks.of(st).made('sipahi').length >= n, sec: 120);
      await wait(t, 1500);
    }
    for (var n = 1; n <= 2; n++) {
      await tapF(t, find.text(st.s.f('pm_title', {'n': n})), then: 2000);
      await tapF(t, find.text(st.s.t('start_paper')), then: 500);
      if (!await until(t, 'मॉक $n खुला', () => has(find.byType(TestScreen)), sec: 120)) break;
      await wait(t, 2500);
      final ts = t.state<TestScreenState>(find.byType(TestScreen));
      for (var i = 0; i < 4 + n; i++) {
        await tapF(t, k('opt_${i.isEven ? ts.qs[ts.index].answer : 0}'), then: 300);
        await tapF(t, k('q_next'), then: 300);
      }
      say('मॉक $n उत्तर ${ts.answers.length}');
      if (n == 1) {
        ts.submit();
        await until(t, 'नतीजा', () => has(k('res_score')));
        await wait(t, 3000);
        nav.pop();
        await wait(t, 2000);
      } else {
        await shot(t, 'old_mock_before');
        say('KEY BACK');
        await until(t, 'छोड़ें पूछा', () => has(find.text(st.s.t('leave'))), sec: 20);
        await tapF(t, find.text(st.s.t('leave')).last, then: 2500);
        check('मॉक से बाहर', !has(find.byType(TestScreen)));
      }
    }
    nav.popUntil((r) => r.isFirst);
    await wait(t, 1500);

    for (final (e, id) in [('sipahi', ''), ('daroga', 'daroga-mock-prahar-bdm006')]) {
      final all = await st.repo.mocks(e);
      final mm = id.isEmpty ? all.firstWhere((x) => x.isPyq) : all.firstWhere((x) => x.id == id);
      final sp = await Launch.mock(st, e, mm);
      nav.push<void>(MaterialPageRoute<void>(builder: (_) => TestScreen(spec: sp!)));
      await wait(t, 3000);
      final x = t.state<TestScreenState>(find.byType(TestScreen));
      for (var i = 0; i < 5; i++) {
        await tapF(t, k('opt_${x.qs[x.index].answer}'), then: 300);
        await tapF(t, k('q_next'), then: 300);
      }
      say('अधूरा $e ${mm.id} उत्तर ${x.answers.length}');
      nav.popUntil((r) => r.isFirst);
      await wait(t, 1500);
    }

    // खेल-अभ्यास अधूरा
    final spec = await Launch.topicPractice(st, 'sipahi', tp[1]);
    openGamePractice(navigatorKey.currentContext!, spec!);
    await wait(t, 3000);
    // लेवल-अप की सूचना स्टार्ट बटन के ऊपर आती है (6 सेकंड)
    await wait(t, 9000);
    for (var i = 0; i < 4 && has(k('pr_start')); i++) {
      await tapF(t, k('pr_start'), then: 7000);
    }
    await until(t, 'खेल शुरू', () => has(k('fall_opt_0')), sec: 40);
    for (var i = 0; i < 3; i++) {
      await until(t, 'खेल का विकल्प', () => has(k('fall_opt_0')), sec: 20);
      await wait(t, 1500);
      if (has(k('fall_opt_0'))) await t.tap(k('fall_opt_0').first, warnIfMissed: false);
      await wait(t, 3500);
      for (final n in ['mcq_next', 'dq_next']) {
        if (has(k(n))) await t.tap(k(n).first, warnIfMissed: false);
        await wait(t, 600);
      }
    }
    say('खेल में उत्तर ${GamePractice.last?.first.length}');
    await shot(t, 'old_game');
    nav.popUntil((r) => r.isFirst);
    await wait(t, 3000);
    st.store.flush();
    await wait(t, 2000);
    await shot(t, 'old_home');
    saySnap(st);
    say('PREFS before');
    await wait(t, 4000);
    say('DONE errors=${errs.length}');
  }, timeout: Timeout.none);
}
