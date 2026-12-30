// 0.6.4 की जाँच। कौन-सा हिस्सा चले: setprop debug.qa.mode check|kill1|kill2|screens|events ; debug.qa.tag = चित्रों का आगे का नाम
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/favorites.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/engine/papergen/practice_mocks.dart';
import 'package:oprep/main.dart' as app;
import 'package:oprep/pdf/notes_pdf_repo.dart';
import 'package:oprep/screens/ai_lesson.dart';
import 'package:oprep/screens/app_info_screen.dart';
import 'package:oprep/screens/ai_teacher.dart';
import 'package:oprep/screens/current_affairs.dart';
import 'package:oprep/screens/diary.dart';
import 'package:oprep/screens/essentials.dart';
import 'package:oprep/screens/favorites.dart';
import 'package:oprep/screens/game_practice.dart';
import 'package:oprep/integrations.dart' show PhysicalScreen;
import 'package:oprep/screens/launchers.dart';
import 'package:oprep/screens/login_gate.dart';
import 'package:oprep/screens/mind_map.dart';
import 'package:oprep/screens/news.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/notes_pdf.dart';
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/screens/papers.dart';
import 'package:oprep/screens/record_flow.dart';
import 'package:oprep/screens/settings.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/study_bot.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/attention_popup.dart';
import 'package:oprep/widgets/common.dart' show AppScope, navigatorKey, page;
import 'package:oprep/widgets/premium_gate.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show RoughPage;
import 'package:oprep_physical/oprep_physical.dart';

import 'qa_common.dart';

late WidgetTester t;
late AppState st;
var tag = '';
NavigatorState get nav => navigatorKey.currentState!;
BuildContext get ctx => navigatorKey.currentContext!;
bool get atRoot => !nav.canPop();

/// ऐप पीछे हो या adb कुछ कर रहा हो: frame की राह न देखें
Future<void> sleep(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

Future<void> cmd(String c, {int ms = 2500}) async {
  say('CMD $c');
  await sleep(ms);
}

Future<void> home(int ms) async {
  await cmd('input keyevent 3', ms: ms);
}

Future<void> front() async {
  say('FRONT');
  await sleep(4000);
}

Future<void> back({int ms = 1800}) async {
  say('KEY BACK');
  await wait(t, ms);
}

Future<void> part(String name, Future<void> Function() f) async {
  say('PART $name');
  final n = errs.length;
  try {
    await f();
  } catch (e, s) {
    say('FAIL हिस्सा $name टूटा: ${'$e'.split('\n').take(2).join(' ')} @ ${'$s'.split('\n').where((l) => l.contains('_test.dart')).take(2).join(' < ')}');
    await shot(t, '${tag}broken_${name.replaceAll(' ', '_')}');
  }
  if (errs.length > n) say('FAIL $name में ${errs.length - n} अंदरूनी त्रुटि');
  try {
    nav.popUntil((r) => r.isFirst);
  } catch (_) {}
  await wait(t, 1200);
}

/// पन्ना खोलो → चित्र → (नीचे तक) → असली बैक से बंद
Future<void> visit(String name, Widget w, {int settle = 3500, int scrolls = 0, Future<void> Function()? inside, int maxBack = 1}) => part(name, () async {
      nav.push<void>(page(w));
      await wait(t, settle);
      await shot(t, '$tag$name');
      for (var i = 1; i <= scrolls; i++) {
        await scroll();
        await shot(t, '$tag${name}_$i');
      }
      await inside?.call();
      var n = 0;
      while (!atRoot && n < 5) {
        await back();
        n++;
      }
      check('$name बैक से बंद', atRoot && n <= maxBack, '$n बार');
    });

Future<void> scroll([double dy = -430]) async {
  final z = t.view.physicalSize / t.view.devicePixelRatio;
  await t.dragFrom(Offset(z.width * .5, z.height * .62), Offset(0, dy * z.height / 800));
  await wait(t, 900);
}

Future<void> startGame() async {
  final m = await st.repo.manifest('sipahi');
  final spec = await Launch.topicPractice(st, 'sipahi', m.subjects.first.topics.toList()[2]);
  unawaited(openGamePractice(ctx, spec!));
  await wait(t, 3000);
  if (has(k('mcq_resume_fresh'))) await tapF(t, k('mcq_resume_fresh'), then: 2000);
  await tapF(t, k('pr_start'), then: 500);
  await until(t, 'खेल शुरू', () => has(k('fall_opt_0')), sec: 40);
  await wait(t, 2500);
}

bool get paused => has(k('pause_go'));

// ------------------------------------------------------------------ हिस्से

Future<void> modeCheck() async {
  saySnap(st);
  say('PREFS after');
  await wait(t, 3000);
  await shot(t, 'up_home');
  await part('मॉक सूची', () async {
    nav.push<void>(page(const PapersScreen(exam: 'sipahi')));
    await wait(t, 2500);
    if (!has(find.text(st.s.f('pm_title', {'n': 2})))) await tapF(t, k('mt_mock_row'));
    check('दोनों बने मॉक दिखे', has(find.text(st.s.f('pm_title', {'n': 1}))) && has(find.text(st.s.f('pm_title', {'n': 2}))), PracticeMocks.of(st).made('sipahi').length);
    await shot(t, 'up_papers');
    await tapF(t, find.text(st.s.f('pm_title', {'n': 2})), then: 2000);
    await tapF(t, find.text(st.s.t('start_paper')), then: 500);
    await until(t, 'अधूरे मॉक का सवाल', () => has(k('mcq_resume')), sec: 60);
    await shot(t, 'up_resume_ask');
    await tapF(t, k('mcq_resume_go'), then: 2500);
    final ts = t.state<TestScreenState>(find.byType(TestScreen));
    check('अधूरा मॉक वहीं से', ts.answers.length == 6, '${ts.answers.length} उत्तर, सूचकांक ${ts.index}');
    await shot(t, 'up_resumed_mock');
    await back();
    await shot(t, 'up_leave_ask');
    await tapF(t, find.text(st.s.t('leave')).last, then: 2000);
  });
  await part('अधूरा खेल', () async {
    final m = await st.repo.manifest('sipahi');
    final spec = await Launch.topicPractice(st, 'sipahi', m.subjects.first.topics.toList()[1]);
    unawaited(openGamePractice(ctx, spec!));
    await until(t, 'अधूरे खेल का सवाल', () => has(k('mcq_resume')), sec: 20);
    say('सवाल: ${has(k('mcq_resume_text')) ? texts(60).length : ''}');
    await shot(t, 'up_game_ask');
    await tapF(t, k('mcq_resume_go'), then: 5000);
    await shot(t, 'up_game_go');
    check('खेल आगे चला', has(k('fall_opt_0')) || has(typeNamed('DrillPlayPage')));
  });
  for (final (e, id, want) in [('sipahi', '', true), ('daroga', 'daroga-mock-prahar-bdm006', false)]) {
    await part('अधूरा पेपर $e', () async {
      final all = await st.repo.mocks(e);
      final mm = id.isEmpty ? all.firstWhere((x) => x.isPyq) : all.firstWhere((x) => x.id == id);
      final sp = await Launch.mock(st, e, mm);
      unawaited(startTest(ctx, () async => sp!));
      await wait(t, 4000);
      final asked = has(k('mcq_resume'));
      say('अधूरा पेपर $e ${mm.id}: सवाल पूछा $asked');
      if (want) check('अधूरा असली पेपर बचा', asked);
      await shot(t, 'up_part_$e');
      if (asked) await tapF(t, k('mcq_resume_go'), then: 2500);
      if (has(find.byType(TestScreen))) say('उत्तर ${t.state<TestScreenState>(find.byType(TestScreen)).answers.length} प्रश्न ${sp!.questions.length}');
    });
  }
  for (final i in [4, 1, 6]) {
    HomeShellState.current!.setTab(i);
    await wait(t, 4000);
    await shot(t, 'up_tab$i');
  }
}

Future<void> modeKill1() async {
  final n = st.diary.create(subject: 'history', subjectName: 'इतिहास');
  st.diary.write(n.id, RoughPage(text: 'क़त्ल से पहले लिखा नोट 123').encode());
  st.diary.addFolder('मेरा फ़ोल्डर');
  final m = await st.repo.manifest('sipahi');
  final q = (await st.repo.subjectQuestions('sipahi', m.subjects.first)).first;
  st.fav.toggle(Fav(kind: FavKind.values.first, ref: q.id, exam: 'sipahi', subject: q.subject, head: '${q.qHi}'));
  st.progress.answer('sipahi', q, true);
  await wait(t, 3000);
  // पन्ने पर सच में टाइप करके भी
  nav.push<void>(page(const DiaryScreen()));
  await wait(t, 2500);
  await shot(t, 'diary_list');
  say('KILLREADY notes=${st.diary.all.length} fav=${st.fav.count} coins=${st.coins.balance}');
  await wait(t, 6000);
}

Future<void> modeKill2() async {
  check('डायरी का नोट बचा', st.diary.all.any((n) => n.text.contains('नोट 123')), st.diary.all.length);
  check('फ़ोल्डर बचा', st.diary.folders.any((f) => f.name == 'मेरा फ़ोल्डर'));
  check('पसंदीदा बचा', st.fav.count == 1, st.fav.count);
  say('coins=${st.coins.balance} qa=${st.progress.qa.length}');
}

Future<void> modeScreens() async {
  final small = tag.startsWith('s');
  say('SIZE ${t.view.physicalSize / t.view.devicePixelRatio} scale ${t.platformDispatcher.textScaleFactor} pad ${t.view.padding.top / t.view.devicePixelRatio}');
  for (final i in [0, 1, 6, 4, 3, 2, 5]) {
    await part('टैब $i', () async {
      HomeShellState.current!.setTab(i);
      await wait(t, 4500);
      await shot(t, '${tag}tab$i');
      for (var j = 1; j <= (i == 0 || i == 4 || i == 6 ? 3 : 2); j++) {
        await scroll();
        await shot(t, '${tag}tab${i}_$j');
      }
      await scroll(3000);
    });
  }
  // स्टडी एरिया की पट्टी से तीनों पन्ने, सच में छूकर
  HomeShellState.current!.setTab(1);
  await wait(t, 3000);
  for (final (key, type, ms) in [('study_ai_teacher', 'AiTeacherScreen', 5000), ('study_studybot', 'StudyBotScreen', 9000), ('study_mindmap', 'MindMapScreen', 15000)]) {
    await part(key, () async {
      await tapF(t, k(key), then: ms);
      check('$key से पन्ना खुला', has(typeNamed(type)));
      await shot(t, '$tag$key');
      var n = 0;
      while (!atRoot && n < 5) {
        await back(ms: 2500);
        n++;
      }
      check('$key बैक से लौटा', atRoot, '$n बार');
    });
  }
  await visit('ai_lesson', const AiLessonScreen(), settle: 12000, maxBack: 3);
  await visit('diary', const DiaryScreen(), inside: () async {
    await tapF(t, k('dy_new'), then: 2500);
    await shot(t, '${tag}diary_note');
    if (has(k('rough_text'))) {
      await tapF(t, k('rough_text'), then: 2000);
      await shot(t, '${tag}diary_type');
    }
    say('डायरी के बटन: ${find.byType(Tooltip).evaluate().map((e) => (e.widget as Tooltip).message).toList()} ${texts(25)}');
  }, maxBack: 4);
  await visit('favorites', const FavoritesScreen());
  await visit('news', const NewsScreen(), settle: 5000, scrolls: 1);
  await visit('pay', const PremiumScreen(), settle: 6000, scrolls: 2);
  await visit('settings', const SettingsScreen(), scrolls: 2);
  await visit('ca', const CurrentAffairsScreen(), scrolls: 1);
  // सेना के 45 पेपर
  await visit('army_papers', const PapersScreen(exam: 'agniveer'), settle: 4000, inside: () async {
    await tapF(t, k('mt_sample_row'), then: 2500);
    await shot(t, '${tag}army_open');
    final all = [for (final m in await st.repo.mocks('agniveer')) if (m.isSample) m];
    check('सेना के पेपर', all.length == 45, all.length);
  }, maxBack: 1);
  final army = [for (final m in await st.repo.mocks('agniveer')) if (m.isSample) m];
  var pics = 0;
  for (final m in army) {
    final spec = await Launch.mock(st, 'agniveer', m);
    if (spec == null || spec.questions.length < 49) say('FAIL सेना पेपर ${m.id}: ${spec?.questions.length}');
    pics += spec?.questions.where((q) => '${q.qHi}${q.oHi}'.contains(RegExp(r'\[\[|<svg|asset|dg:'))).length ?? 0;
  }
  say('सेना पेपर पढ़े ${army.length}, चित्र-संकेत $pics');
  await part('सेना पेपर', () async {
    final spec = await Launch.mock(st, 'agniveer', army.first);
    nav.push<void>(page(TestScreen(spec: spec!)));
    await wait(t, 3500);
    if (has(find.byType(AttentionPopup))) await back();
    final ts = t.state<TestScreenState>(find.byType(TestScreen));
    for (final i in [0, 20, 40, ts.qs.length - 1]) {
      ts.goTo(i);
      await shot(t, '${tag}army_q$i');
    }
    await tapF(t, k('opt_1'));
    await tapF(t, k('exam_submit'));
    await shot(t, '${tag}army_submit_ask');
    await back();
    check('जमा वाली खिड़की बैक से बंद, टेस्ट चालू', has(find.byType(TestScreen)) && !ts.toString().contains('defunct'));
    ts.submit();
    await until(t, 'नतीजा', () => has(k('res_score')));
    await wait(t, 2500);
    await shot(t, '${tag}army_result');
    await back(ms: 2500);
    check('नतीजे से बैक: टेस्ट दोबारा न दिखे', !has(find.byType(TestScreen)));
  });
  // नोट और वन-लाइनर
  final m = await st.repo.manifest('sipahi');
  final topic = m.subjects.first.topics.first;
  await visit('note', NotesScreen(exam: 'sipahi', topic: topic), settle: 5000, maxBack: 2, inside: () async {
    if (has(k('nv_choice'))) await shot(t, '${tag}note_choice');
    say('नोट: ${texts(20)}');
  });
  await visit('oneliner', OneLinersScreen(exam: 'sipahi', subject: topic.chapter.subject, topic: topic));
  // खेल-पन्ना
  await part('mcq setup', () async {
    final spec = await Launch.topicPractice(st, 'sipahi', topic);
    unawaited(openGamePractice(ctx, spec!));
    await wait(t, 3500);
    await shot(t, '${tag}mcq_setup');
    await scroll();
    await shot(t, '${tag}mcq_setup_1');
    await tapF(t, k('pr_start'), then: 7000);
    await shot(t, '${tag}mcq_game');
    await back();
    await shot(t, '${tag}mcq_leave_ask');
    await tapF(t, k('mcq_ask_yes'), then: 3000);
  });
  if (!small) {
    st.setLang('en');
    for (final i in [0, 1, 6, 4]) {
      HomeShellState.current!.setTab(i);
      await wait(t, 4000);
      await shot(t, '${tag}en_tab$i');
    }
    st.setLook('light');
    for (final i in [0, 1, 6, 4]) {
      HomeShellState.current!.setTab(i);
      await wait(t, 4000);
      await shot(t, '${tag}light_tab$i');
    }
    st
      ..setLook('dark')
      ..setLang('hi');
  }
  await modeRun();
}

Future<void> modeRun() async {
  await part('दौड़', () async {
    for (final deny in [true, false]) {
      nav.push<void>(page(RunWatchScreen(exam: PetExam.sipahi, gender: PetGender.male, lang: st.lang)));
      await wait(t, 4000);
      say('GPS अनुमति ${deny ? 'सेवा बंद' : 'चालू'}: ${texts(25)}');
      if (deny) {
        await cmd('settings put secure location_mode 0', ms: 3000);
        nav.pop();
        await wait(t, 1000);
        nav.push<void>(page(RunWatchScreen(exam: PetExam.sipahi, gender: PetGender.male, lang: st.lang)));
        await wait(t, 3000);
        await shot(t, '${tag}run_gps_off');
        await back();
        check('GPS बंद पर बैक', atRoot);
        await cmd('settings put secure location_mode 3', ms: 3000);
        continue;
      }
      say('RUN start'); // drive.py 4.6 मी/से से GPS चलाता है
      await wait(t, 8000);
      await shot(t, '${tag}run_ready');
      final go = find.text(PStrings(st.lang).t('start_run'));
      if (!await until(t, 'दौड़ का बटन', () => has(go), sec: 40)) break;
      await tapF(t, go);
      await wait(t, 20000);
      await shot(t, '${tag}run_live');
      if (tag.startsWith('s')) {
        say('RUN stop');
        break;
      }
      await home(1000);
      say('SAVE run_bg dumpsys activity services in.alfaacademy.oprep.direct');
      await sleep(15000);
      await front();
      final s = t.state<RunWatchScreenState>(find.byType(RunWatchScreen));
      check('पीछे रहकर भी दूरी गिनी', (s.tracker?.distance ?? 0) > 100, '${s.tracker?.distance.round()} मी');
      await until(t, '400 मी', () => (s.tracker?.distance ?? 0) > 420, sec: 120);
      await shot(t, '${tag}run_400');
      await back();
      await shot(t, '${tag}run_back_mid');
      say('दौड़ के बीच बैक: पन्ना ${has(find.byType(RunWatchScreen))} ${texts(12)}');
      say('RUN stop');
    }
  });
}

Future<void> modeEvents() async {
  st
    ..setSound(true)
    ..setMusic(true);
  final m = await st.repo.manifest('sipahi');
  final topic = m.subjects.first.topics.first;
  // 1. खेल: बैक, पीछे जाना, कॉल, स्क्रीन, नेट
  await part('खेल', () async {
    await startGame();
    say('SAVE audio_play dumpsys audio');
    await shot(t, 'ev_game');
    await back();
    check('बैक पर पूछा', has(k('mcq_ask_yes')));
    await shot(t, 'ev_game_back');
    await back();
    check('दूसरा बैक: खिड़की बंद, खेल वहीं', !has(k('mcq_ask_yes')) && has(typeNamed('DrillPlayPage')));
    // रफ़ खुला हो तब बैक
    if (has(k('rough_handle'))) {
      await tapF(t, k('rough_handle'), then: 2000);
      await shot(t, 'ev_game_rough');
      await back();
      check('रफ़ बैक से बंद, खेल वहीं', !has(k('rough_panel')) && has(typeNamed('DrillPlayPage')) && !has(k('mcq_ask_yes')));
    }
    await home(5000);
    say('SAVE audio_home dumpsys audio');
    await sleep(3000);
    await front();
    await wait(t, 1500);
    check('लौटने पर खेल रुका मिला', paused);
    await shot(t, 'ev_game_return');
    if (paused) await tapF(t, k('pause_go'), then: 3000);
    check('आगे चला', !paused);
    say('EMU gsm call 5551234');
    await wait(t, 5000);
    check('घंटी पर खेल रुका', paused);
    say('SCREEN ev_call');
    say('SAVE audio_ring dumpsys audio');
    await sleep(2500);
    await cmd('input keyevent 5', ms: 5000);
    say('SCREEN ev_call_on');
    say('SAVE audio_call dumpsys audio');
    await sleep(3000);
    say('EMU gsm cancel 5551234');
    await sleep(4000);
    await front();
    await wait(t, 6000);
    check('कॉल के बाद खेल मौजूद, अपने-आप नहीं चला', has(typeNamed('DrillPlayPage')) && paused, 'रुका=$paused');
    say('SAVE audio_aftercall dumpsys audio');
    await shot(t, 'ev_after_call');
    if (paused) await tapF(t, k('pause_go'), then: 2500);
    check('कॉल के बाद छात्र के दबाने पर चला', !paused);
    await cmd('input keyevent 26', ms: 5000);
    say('SAVE audio_off dumpsys audio');
    await sleep(3000);
    await cmd('input keyevent 26', ms: 2000);
    await cmd('wm dismiss-keyguard', ms: 3000);
    await front();
    await wait(t, 1500);
    check('स्क्रीन बंद के बाद खेल रुका मिला', paused);
    if (paused) await tapF(t, k('pause_go'), then: 2500);
    await cmd('cmd connectivity airplane-mode enable', ms: 4000);
    for (var i = 0; i < 2; i++) {
      if (has(k('fall_opt_0'))) await t.tap(k('fall_opt_0').first, warnIfMissed: false);
      await wait(t, 4000);
      for (final n in ['mcq_next', 'dq_next']) {
        if (has(k(n))) await t.tap(k(n).first, warnIfMissed: false);
        await wait(t, 800);
      }
    }
    await shot(t, 'ev_game_offline');
    check('नेट बंद में खेल चला', (GamePractice.last?.first.length ?? 0) > 0, GamePractice.last?.first.length);
    await back();
    if (has(k('mcq_ask_yes'))) await tapF(t, k('mcq_ask_yes'), then: 3000);
    say('SAVE audio_left dumpsys audio');
    await wait(t, 3000);
  });
  // 2. नेट बंद में हर बड़ा पन्ना (हवाई मोड अब भी चालू)
  for (final i in [0, 1, 6, 4, 3, 2, 5]) {
    await part('नेट बंद टैब $i', () async {
      HomeShellState.current!.setTab(i);
      await wait(t, 3500);
      await shot(t, 'off_tab$i');
    });
  }
  HomeShellState.current!.setTab(0);
  await visit('off_ai_teacher', const AiTeacherScreen(), settle: 6000, maxBack: 2);
  await visit('off_ai_lesson', const AiLessonScreen(), settle: 10000, maxBack: 3);
  await visit('off_bot', const StudyBotScreen(), settle: 8000, maxBack: 2);
  await visit('off_mindmap', const MindMapScreen(), settle: 15000, maxBack: 3);
  await visit('off_pay', const PremiumScreen(), settle: 8000);
  await visit('off_news', const NewsScreen(), settle: 4000);
  await visit('off_note', NotesScreen(exam: 'sipahi', topic: topic), settle: 4000, maxBack: 2);
  await cmd('cmd connectivity airplane-mode disable', ms: 12000);
  // 3. परीक्षा: बैक, पीछे जाना, खिड़की खुली रहते समय ख़त्म
  await part('परीक्षा', () async {
    final mock = PracticeMocks.of(st).made('sipahi');
    final all = await st.repo.mocks('sipahi');
    final meta = all.firstWhere((x) => !x.isSample);
    say('बने मॉक ${mock.length}');
    unawaited(startTest(ctx, () => Launch.mock(st, 'sipahi', meta)));
    if (!await until(t, 'परीक्षा खुली', () => has(find.byType(TestScreen)), sec: 60)) return;
    await wait(t, 3000);
    if (has(find.byType(AttentionPopup))) await back();
    for (var i = 0; i < 3; i++) {
      await tapF(t, k('opt_$i'), then: 400);
      await tapF(t, k('q_next'), then: 400);
    }
    var ts = t.state<TestScreenState>(find.byType(TestScreen));
    await home(8000);
    await front();
    await wait(t, 1500);
    check('पीछे जाकर लौटे: परीक्षा वहीं', has(find.byType(TestScreen)) && ts.answers.length == 3, ts.answers.length);
    await back();
    check('बैक पर पूछा', has(find.text(st.s.t('leave_test_q'))));
    await back();
    check('दूसरे बैक पर परीक्षा वहीं', has(find.byType(TestScreen)) && !has(find.text(st.s.t('leave_test_q'))));
    await back();
    await tapF(t, find.text(st.s.t('leave')).last, then: 2500);
    check('छोड़ी', !has(find.byType(TestScreen)));
    unawaited(startTest(ctx, () => Launch.mock(st, 'sipahi', meta)));
    await until(t, 'आगे करने का सवाल', () => has(k('mcq_resume')), sec: 40);
    await tapF(t, k('mcq_resume_go'), then: 2500);
    ts = t.state<TestScreenState>(find.byType(TestScreen));
    check('उत्तर वापस', ts.answers.length == 3, ts.answers.length);
  });
  for (final win in ['submit', 'palette', 'rough']) {
    await part('समय ख़त्म $win', () async {
      final qs = (await st.repo.topicQuestions('sipahi', topic)).take(5).toList();
      nav.push<void>(page(TestScreen(spec: TestSpec(kind: 'full_paper', exam: 'sipahi', title: 'जाँच $win', questions: qs, examMode: true, durationSec: 16, ref: 'qa-$win'))));
      await wait(t, 2500);
      if (has(find.byType(AttentionPopup))) await back(ms: 800);
      await tapF(t, k('opt_0'), then: 200);
      final key = {'submit': 'exam_submit', 'palette': 'palette_btn', 'rough': 'rough_handle'}[win]!;
      if (has(k(key))) await tapF(t, k(key), then: 700);
      await shot(t, 'ev_time_$win');
      await until(t, 'समय ख़त्म पर नतीजा', () => has(k('res_score')), sec: 30);
      await wait(t, 1500);
      check('नतीजे के ऊपर कोई खिड़की नहीं', !has(k('palette_sheet')) && !has(find.text(st.s.t('submit_q'))) && !has(k('rough_panel')));
      await shot(t, 'ev_time_${win}_res');
      await back(ms: 2500);
      check('बैक पर टेस्ट दोबारा नहीं', !has(find.byType(TestScreen)));
    });
  }
  // 4. समाचार: Drive से उतरना, सुनना, पीछे जाने पर रुकना
  await part('समाचार', () async {
    await st.news.refresh(force: true);
    say('समाचार दिखे=${st.news.visible} अंक=${st.news.issues.length} आज=${st.news.today?.day} आज IST=${st.news.todayIst}');
    nav.push<void>(page(const NewsScreen()));
    await wait(t, 4000);
    await shot(t, 'ev_news');
    if (has(k('news_listen'))) {
      await tapF(t, k('news_listen'), then: 8000);
      say('SAVE audio_news dumpsys audio');
      await shot(t, 'ev_news_listen');
      await home(5000);
      say('SAVE audio_news_home dumpsys audio');
      await sleep(3000);
      await front();
    }
    await back();
    check('समाचार से बैक', atRoot);
  });
  for (final l in ['light', 'white']) {
    st.setLook(l);
    await wait(t, 2500);
    await modeRec(0, '_$l');
  }
  st.setLook('dark');
}

/// बीच में ऐप पीछे जाए: बनावट से रिकॉर्डिंग रुककर सहेजी जाती है, लौटने पर शेयर-पन्ना
Future<void> modeRecBg() async {
  await part('रिकॉर्डिंग और पीछे जाना', () async {
    unawaited(startAppRecording(ctx));
    await wait(t, 3000);
    await tapF(t, k('rec_go'), then: 500);
    say('UITAP Start|START|Start now|शुरू करें|Share screen|Next|Record');
    for (var i = 0; i < 25 && !RecordingController.instance.recording; i++) {
      await sleep(1000);
    }
    await wait(t, 8000);
    await cmd('input keyevent 3', ms: 8000);
    await front();
    await wait(t, 5000);
    check('पीछे जाने पर रुककर सहेजी', RecordingController.instance.state == RecState.saved, RecordingController.instance.state);
    await shot(t, 'ev_rec_bg_back');
    say('लौटने पर: ${texts(12)}');
    if (!atRoot) await back();
  });
}

Future<void> modeRec(int min, [String sfx = '']) async {
  // 5. रिकॉर्डिंग छोटी
  await part('रिकॉर्डिंग$sfx', () async {
    unawaited(startAppRecording(ctx));
    await wait(t, 3000);
    await shot(t, 'ev_rec_setup$sfx');
    await tapF(t, k('rec_go'), then: 500);
    say('UITAP Start|START|Start now|शुरू करें|Share screen|Next|Record');
    for (var i = 0; i < 25 && !RecordingController.instance.recording; i++) {
      await sleep(1000);
      if (i == 9) say('UITAP Start|START|Start now|Share screen|Record');
    }
    check('रिकॉर्डिंग शुरू', RecordingController.instance.recording, RecordingController.instance.error);
    if (!RecordingController.instance.recording) return;
    await wait(t, 6000);
    await shot(t, 'ev_rec_live$sfx');
    HomeShellState.current!.setTab(1);
    if (min > 0) {
      await tapF(t, k('rec_pause'), then: 4000);
      check('रोका', RecordingController.instance.paused);
      await tapF(t, k('rec_pause'), then: 2000);
      check('फिर चला', !RecordingController.instance.paused);
      for (var i = 0; i < min * 3; i++) {
        HomeShellState.current!.setTab([0, 1, 4, 6][i % 4]);
        await wait(t, 19000);
        if (!RecordingController.instance.recording) return check('रिकॉर्डिंग बीच में बंद', false, i);
      }
    }
    await wait(t, 6000);
    // छात्र वाला "बंद करें": अंत का QR पर्दा इसी से आता है
    await tapF(t, k('rec_stop'), then: 1500);
    await shot(t, 'ev_rec_outro$sfx');
    await until(t, 'सहेजी', () => RecordingController.instance.state == RecState.saved, sec: 40);
    await wait(t, 5000);
    await shot(t, 'ev_rec_share$sfx');
    say('SAVE movies ls -laR /sdcard/Movies /sdcard/DCIM');
    await wait(t, 3000);
    await back();
  });
}


/// तीनों थीम: हर टैब नीचे तक, मेन्यू, और बड़े पन्ने
Future<void> modeLooks() async {
  final small = tag.startsWith('s');
  final m = await st.repo.manifest('sipahi');
  final topic = m.subjects.first.topics.first;
  // हर मोड़ पर बदलना: डार्क → लाइट → सफ़ेद → डार्क
  for (final l in ['light', 'white', 'dark']) {
    st.setLook(l);
    await wait(t, 2500);
    for (final i in [0, 1, 6, 4, 3, 2, 5]) {
      await part('$l टैब $i', () async {
        HomeShellState.current!.setTab(i);
        await wait(t, 3500);
        await shot(t, '$tag${l}_tab$i');
        for (var j = 1; j <= (i == 4 || i == 6 ? 3 : i == 2 || i == 5 ? 1 : 2); j++) {
          await scroll();
          await shot(t, '$tag${l}_tab${i}_$j');
        }
        await scroll(3000);
      });
    }
    HomeShellState.current!.setTab(0);
    await part('$l मेन्यू', () async {
      HomeShellState.current!.openMenu();
      await wait(t, 2500);
      await shot(t, '$tag${l}_menu');
      await back();
      if (HomeShellState.current!.menuOpen) {
        say('NOTE $l मेन्यू 1.8 सेकंड बाद भी खुला');
        await wait(t, 4000);
        await shot(t, '$tag${l}_menu_stuck');
      }
      check('$l मेन्यू बैक से बंद', !HomeShellState.current!.menuOpen);
    });
    await visit('${l}_note', NotesScreen(exam: 'sipahi', topic: topic), settle: 5000, maxBack: 2, inside: () async {
      if (has(k('nv_text'))) {
        await tapF(t, k('nv_text'), then: 3000);
        await shot(t, '$tag${l}_note_text');
      }
    });
    await visit('${l}_oneliner', OneLinersScreen(exam: 'sipahi', subject: topic.chapter.subject, topic: topic));
    await visit('${l}_pay', const PremiumScreen(), settle: 5000, scrolls: 1);
    await visit('${l}_settings', const SettingsScreen(), scrolls: 1);
    await visit('${l}_ca', const CurrentAffairsScreen());
    await visit('${l}_diary', const DiaryScreen());
    await visit('${l}_ai', const AiTeacherScreen(), settle: 5000, maxBack: 2);
    await visit('${l}_lesson', const AiLessonScreen(), settle: 10000, maxBack: 3);
    await visit('${l}_mindmap', const MindMapScreen(), settle: 13000, maxBack: 3);
    await part('$l खेल', () async {
      final spec = await Launch.topicPractice(st, 'sipahi', topic);
      unawaited(openGamePractice(ctx, spec!));
      await wait(t, 3500);
      if (has(k('mcq_resume_fresh'))) await tapF(t, k('mcq_resume_fresh'), then: 2000);
      await shot(t, '$tag${l}_mcq_setup');
      await tapF(t, k('pr_start'), then: 500);
      await until(t, '$l खेल शुरू', () => has(k('fall_opt_0')), sec: 40);
      await wait(t, 2500);
      await shot(t, '$tag${l}_mcq_game');
      if (has(k('fall_opt_0'))) await t.tap(k('fall_opt_0').first, warnIfMissed: false);
      await wait(t, 2500);
      await shot(t, '$tag${l}_mcq_answer');
      await back();
      await shot(t, '$tag${l}_mcq_leave');
      if (has(k('mcq_ask_yes'))) await tapF(t, k('mcq_ask_yes'), then: 2500);
    });
    await part('$l परीक्षा', () async {
      final qs = (await st.repo.topicQuestions('sipahi', topic)).take(5).toList();
      nav.push<void>(page(TestScreen(spec: TestSpec(kind: 'full_paper', exam: 'sipahi', title: 'जाँच $l', questions: qs, examMode: true, durationSec: 600, ref: 'qa-$tag$l'))));
      await wait(t, 3000);
      if (has(find.byType(AttentionPopup))) await back(ms: 800);
      await tapF(t, k('opt_0'), then: 500);
      await shot(t, '$tag${l}_exam');
      t.state<TestScreenState>(find.byType(TestScreen)).submit();
      await until(t, 'नतीजा', () => has(k('res_score')));
      await wait(t, 2500);
      await shot(t, '$tag${l}_result');
    });
    await part('$l दूसरे फ़ोन पर login', () async {
      final auth = MemoryAuth(nextUid: 'u_1');
      final c = CloudService(store: MemoryDocStore(), auth: auth, requireLogin: true);
      final s2 = await AppState.create(repo: ContentRepo(const AssetContentSource()), cloud: c);
      say('login ${await c.signIn()} ${await c.createAccount('qa_test_1')}');
      await c.moveAway();
      check('बाहर हुआ', c.movedAway && !c.gateOpen);
      nav.push<void>(page(AppScope(notifier: s2, child: const LoginGate())));
      await wait(t, 2500);
      check('"दूसरे फ़ोन पर खुला है" पन्ना', has(k('lg_moved')));
      await shot(t, '$tag${l}_moved');
      auth.nextUid = 'u_2';
      await tapF(t, k('google_login'), then: 2500);
      check('दूसरा खाता: पहले पूछा', has(k('lg_held')));
      await shot(t, '$tag${l}_held');
      nav.pop();
      await wait(t, 800);
      c.dispose();
    });
    if (small && l == 'white') continue;
  }
}

const newA = ['patna_high_court', 'ssc_matric', 'ssc_steno'];
const newB = ['bihar_fireman_homeguard', 'bssc_office_attendant', 'bssc_field_assistant', 'bssc_ldc_welfare', 'ssc_matric', 'ssc_steno'];

/// हर परीक्षा का हर मॉक इसी बने ऐप से खोलना (हल्का रूप), समय सहित; फिर हर परीक्षा का अपना बना मॉक
Future<void> modeMocks() async {
  var n = 0, qs = 0, slow = 0;
  for (final e in allExams) {
    final all = await st.repo.mocks(e);
    for (final m in all) {
      final w = Stopwatch()..start();
      final sp = await Launch.mock(st, e, m);
      if (w.elapsedMilliseconds > slow) {
        slow = w.elapsedMilliseconds;
        say('सबसे धीमा $slow ms $e ${m.id}');
      }
      n++;
      qs += sp?.questions.length ?? 0;
      if (sp == null || sp.questions.length != m.n || sp.questions.any((q) => ('${q.qHi ?? ''}${q.qEn ?? ''}').trim().isEmpty || (q.oHi ?? q.oEn ?? const []).length < 4)) say('FAIL मॉक $e ${m.id}: ${sp?.questions.length}/${m.n}');
    }
    say('मॉक $e ${all.length}');
    await wait(t, 200);
  }
  say('सब मॉक $n, प्रश्न $qs, सबसे धीमा $slow ms');
  for (final e in allExams) {
    for (final lang in ['hi', 'en']) {
      st.setLang(lang);
      try {
        final pm = PracticeMocks.of(st);
        final m = await pm.make(e);
        final sp = await pm.spec(e, m);
        final bad = sp!.questions.where((q) => (lang == 'en' ? q.qEn ?? q.qHi : q.qHi ?? q.qEn) == null).length;
        say('${bad == 0 && sp.questions.length == m.ids.length ? 'OK' : 'FAIL'} बना मॉक $e $lang ${sp.questions.length} प्रश्न ${sp.durationSec! ~/ 60} मिनट');
      } catch (x) {
        say('FAIL बना मॉक $e $lang $x');
      }
      await wait(t, 200);
    }
  }
  st.setLang('hi');
  await visit('appinfo', const AppInfoScreen(), scrolls: 3);
}

/// नई परीक्षाएँ, सच में नेट से PDF
Future<void> modeExams() async {
  for (final e in tag.split('_')[0] == 'a' ? newA : newB) {
    st.setExam(e);
    await wait(t, 2500);
    for (final i in [0, 1, 4]) {
      await part('$e टैब $i', () async {
        HomeShellState.current!.setTab(i);
        await wait(t, 3500);
        await shot(t, '${e}_tab$i');
      });
    }
    final m = await st.repo.manifest(e);
    final ts = m.subjects.expand((s) => s.topics).toList();
    final topic = ts[ts.length ~/ 3];
    say('$e विषय ${m.subjects.length} टॉपिक ${ts.length}; चुना ${topic.id}');
    await visit('${e}_note_text', NotesScreen(exam: e, topic: topic), settle: 5000, maxBack: 2, inside: () async {
      if (has(k('nv_text'))) await tapF(t, k('nv_text'), then: 3000);
      await shot(t, '${e}_note');
    });
    for (final (n, lang) in [(0, 'hi'), (ts.length - 1, 'hi'), (ts.length ~/ 2, 'en')]) {
      if (await NotesPdfRepo.instance.find('$e/${ts[n].id}', lang) == null) {
        say('PDF सूची में नहीं $e/${ts[n].id}');
        continue;
      }
      await part('$e PDF $n $lang', () async {
        nav.push<void>(page(NotesPdfScreen(pdf: (key: '$e/${ts[n].id}', title: 'जाँच'), lang: lang)));
        await until(t, 'PDF $e/${ts[n].id} $lang खुली', () => has(typeNamed('PdfPager')), sec: 90);
        await wait(t, 3000);
        await shot(t, '${e}_pdf_$n');
        await back();
        check('PDF से बैक', atRoot);
      });
    }
    await visit('${e}_oneliner', OneLinersScreen(exam: e, subject: topic.chapter.subject, topic: topic));
    await visit('${e}_papers', PapersScreen(exam: e), settle: 3500, scrolls: 1);
    await visit('${e}_ess', EssentialsScreen(exam: e), settle: 3000, scrolls: 1);
    await part('$e MCQ', () async {
      final spec = await Launch.topicPractice(st, e, topic);
      unawaited(openGamePractice(ctx, spec!));
      await wait(t, 3000);
      await tapF(t, k('pr_start'), then: 500);
      await until(t, '$e खेल शुरू', () => has(k('fall_opt_0')), sec: 40);
      await wait(t, 2500);
      await t.tap(k('fall_opt_0').first, warnIfMissed: false);
      await wait(t, 2500);
      await shot(t, '${e}_mcq');
      await back();
      if (has(k('mcq_ask_yes'))) await tapF(t, k('mcq_ask_yes'), then: 2500);
    });
    await part('$e मॉक', () async {
      final all = await st.repo.mocks(e);
      final spec = await Launch.mock(st, e, all.first);
      say('$e मॉक ${all.length}, पहला ${spec?.questions.length} प्रश्न ${spec?.durationSec} से. ${spec?.perCorrect}/${spec?.perWrong}');
      nav.push<void>(page(TestScreen(spec: spec!)));
      await wait(t, 3500);
      if (has(find.byType(AttentionPopup))) await back();
      await shot(t, '${e}_mock');
      final x = t.state<TestScreenState>(find.byType(TestScreen));
      x.goTo(x.qs.length - 1);
      await shot(t, '${e}_mock_last');
      await tapF(t, k('opt_1'));
      x.submit();
      await until(t, '$e नतीजा', () => has(k('res_score')));
      await wait(t, 2000);
      await shot(t, '${e}_mock_res');
    });
  }
  st.setExam('sipahi');
}

/// फ़िज़िकल: रिपोर्ट PNG/PDF, कूद की फ़ोटो, दौड़
Future<void> modePhys() async {
  await part('रिपोर्ट', () async {
    HomeShellState.current!.setTab(6);
    await wait(t, 4000);
    await shot(t, 'ph_home');
    for (final f in ['png', 'pdf']) {
      if (!has(k('ph_share_sipahi'))) await tapF(t, k('ph_head_sipahi'), then: 1500);
      await tapF(t, k('ph_share_sipahi'), then: 1500);
      check('रिपोर्ट का चुनाव', has(k('ph_share_sheet')));
      if (f == 'png') await shot(t, 'ph_share_sheet');
      await tapF(t, find.text(PStrings(st.lang).t('rp_$f')), then: 200);
      await sleep(9000);
      say('SCREEN ph_share_$f');
      await sleep(3000);
      say('SAVE ph_top_$f dumpsys activity activities');
      await sleep(1500);
      say('KEY BACK');
      await sleep(2500);
      await front();
      await wait(t, 2000);
    }
    say('PULLREPORT');
    await sleep(6000);
  });
  await part('फ़ोटो', () async {
    HomeShellState.current!.setTab(6);
    await wait(t, 3000);
    Future<void> openStrip() async {
      if (!has(k('ph_striphead_sipahi_highJump')) && !has(find.byWidgetPredicate((w) => '${w.key}'.contains('ph_striphead_sipahi_high')))) await tapF(t, k('ph_head_sipahi'), then: 1500);
      if (!has(k('ph_add_photo'))) await tapF(t, find.byWidgetPredicate((w) => '${w.key}'.contains('ph_striphead_sipahi_high')), then: 1800);
    }

    await openStrip();
    await tapF(t, k('ph_add_photo'), then: 1500);
    check('फ़ोटो कहाँ से', has(k('ph_source')));
    await shot(t, 'ph_source');
    await tapF(t, find.text(PStrings(st.lang).t('ph_gallery')), then: 200);
    await sleep(6000);
    say('PICKPHOTO ph_picker');
    for (var i = 0; i < 30 && st.physical.photos.isEmpty; i++) {
      await sleep(1000);
    }
    await wait(t, 2500);
    check('गैलरी की फ़ोटो जुड़ी', st.physical.photos.length == 1, st.physical.photos.length);
    await openStrip();
    if (has(k('ph_add_photo'))) await t.ensureVisible(k('ph_add_photo').first);
    await shot(t, 'ph_photo_added');
    await tapF(t, k('ph_add_photo'), then: 1500);
    await tapF(t, find.text(PStrings(st.lang).t('ph_camera')), then: 200);
    await sleep(9000);
    say('CAMERA ph_camera');
    for (var i = 0; i < 45 && st.physical.photos.length < 2; i++) {
      await sleep(1000);
    }
    if (st.physical.photos.length < 2) {
      await front();
      say('KEY BACK');
    }
    await wait(t, 3000);
    say('${st.physical.photos.length == 2 ? 'OK' : 'NOTE'} कैमरे की फ़ोटो [${st.physical.photos.length}]');
    await shot(t, 'ph_photo_two');
    final n = st.physical.photos.length;
    if (n > 0) {
      await tapF(t, find.byWidgetPredicate((w) => '${w.key}'.contains('ph_photo_physical_photos') || '${w.key}'.contains('/physical_photos/')).first, then: 2500);
      await shot(t, 'ph_photo_view');
      say('फ़ोटो पन्ना: ${texts(20)}');
      await tapF(t, find.text(PStrings(st.lang).t('ph_delete')), then: 1500);
      await shot(t, 'ph_photo_del_ask');
      check('मिटाने से पहले पूछा', st.physical.photos.length == n);
      await tapF(t, find.text(PStrings(st.lang).t('pl_delete')), then: 2500);
      check('फ़ोटो मिटी', st.physical.photos.length == n - 1, st.physical.photos.length);
      await shot(t, 'ph_photo_after');
    }
  });
  await modeRun();
}

/// साफ़ नया फ़ोन: पहली बार खोलना (नेट बंद)
Future<void> modeFresh() async {
  await wait(t, 6000);
  await shot(t, 'fresh_1');
  say('पहला पन्ना: ${texts(30)}');
  for (final l in ['हिंदी', 'English']) {
    say('$l ${has(find.text(l))}');
  }
  for (var i = 2; i < 8; i++) {
    final next = [find.text('हिंदी'), find.text(st.s.t('next')), find.text('आगे'), find.text('आगे बढ़ें'), find.textContaining('आगे')].where(has).toList();
    if (next.isEmpty) break;
    await tapF(t, next.first, then: 2500);
    await shot(t, 'fresh_$i');
    say('पन्ना $i: ${texts(12)}');
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets('0.6.4', (tester) async {
    t = tester;
    catchErrors();
    final mode = await prop('debug.qa.mode');
    tag = await prop('debug.qa.tag');
    if (tag == '-') tag = '';
    say('MODE $mode $tag');
    await app.main();
    if (mode == 'fresh') {
      await modeFresh();
      return say('DONE fresh errors=${errs.length} ${errs.toSet().take(6).join(' || ')}');
    }
    await until(t, 'home', () => has(find.byType(HomeShell)), sec: 120);
    await closePopups(t, shots: mode == 'check', first: mode == 'check' ? 45 : 15);
    st = AppScope.read(ctx);
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    switch (mode) {
      case 'check':
        await modeCheck();
      case 'kill1':
        await modeKill1();
      case 'kill2':
        await modeKill2();
      case 'screens':
        await modeScreens();
      case 'rec':
        await modeRecBg();
        st.setLook('white');
        await wait(t, 2000);
        await modeRec(2, '_long');
      case 'events':
        await modeEvents();
      case 'looks':
        await modeLooks();
      case 'exams':
        await modeExams();
      case 'mocks':
        await modeMocks();
      case 'phys':
        await modePhys();
    }
    say('DONE $mode errors=${errs.length} ${errs.toSet().take(6).join(' || ')}');
  }, timeout: Timeout.none);
}
