// QA (केवल runner पर): असली ऐप में MCQ का संगीत। हर पड़ाव पर "QA MARK <n> <नाम> want=<on|off> …" छपता है, drive.py फ़ोन की अपनी
// audio-सूची (dumpsys audio) से मिलाकर /data/local/tmp/qa_ack में वही n लिखता है, तब परख आगे बढ़ती है।
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/voice_guide.dart';
import 'package:oprep/main.dart' as app;
import 'package:oprep/screens/ai_lesson.dart';
import 'package:oprep/screens/arcade.dart' show appGameMusic;
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/common.dart' show AppScope, navigatorKey;

// ignore: avoid_print
void say(String s) => print('QA $s');
Finder k(String x) => find.byKey(ValueKey(x));
bool has(Finder f) => f.evaluate().isNotEmpty;
AppState get st => AppScope.read(navigatorKey.currentContext!);

Future<void> wait(WidgetTester t, int ms) async {
  final w = Stopwatch()..start();
  while (w.elapsedMilliseconds < ms) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await t.pump();
  }
}

Future<bool> until(WidgetTester t, String what, bool Function() ok, {int sec = 60}) async {
  final w = Stopwatch()..start();
  while (!ok() && w.elapsed.inSeconds < sec) {
    await wait(t, 100);
  }
  final r = ok();
  say('${r ? 'STEP' : 'BLOCKED'} $what (${w.elapsedMilliseconds} ms)');
  return r;
}

Future<void> tap(WidgetTester t, String key) async {
  final f = k(key).hitTestable();
  if (!has(f)) return say('BLOCKED बटन नहीं: $key');
  await t.tap(f.first, warnIfMissed: false);
  await wait(t, 400);
}

String button() {
  if (!has(k('game_music'))) return 'none';
  final i = find.descendant(of: k('game_music'), matching: find.byType(Icon)).evaluate();
  return i.any((e) => (e.widget as Icon).icon == Icons.music_note_rounded) ? 'on' : 'off';
}

int _n = 0;
Future<void> mark(WidgetTester t, String name, {required bool on, String? act, int settle = 2500}) async {
  await wait(t, settle);
  final n = ++_n;
  final m = appGameMusic(st);
  say('MARK $n $name want=${on ? 'on' : 'off'} btn=${button()} playing=${m.playing} held=${m.held}${act == null ? '' : ' act=$act'}');
  final f = File('/data/local/tmp/qa_ack');
  final w = Stopwatch()..start();
  while (w.elapsed.inSeconds < 150) {
    await wait(t, 200);
    try {
      if (f.readAsStringSync().trim() == '$n') return;
    } catch (_) {}
  }
  say('BLOCKED host का जवाब नहीं: $n');
}

late TestSpec Function() spec;

Future<void> openMcq(WidgetTester t) async {
  unawaited(startTest(navigatorKey.currentContext!, () async => spec()));
  if (!await until(t, 'MCQ का शुरू-पन्ना', () => has(k('pr_start')))) return;
  await wait(t, 1500);
  if (has(k('mcq_resume_fresh'))) await tap(t, 'mcq_resume_fresh');
  await wait(t, 500);
  await tap(t, 'pr_start');
  await until(t, 'MCQ चालू', () => has(k('game_music')) && has(k('fall_opt_0')), sec: 40);
}

Future<void> leave(WidgetTester t) async {
  final nav = navigatorKey.currentState!;
  for (var i = 0; i < 25 && nav.canPop(); i++) {
    for (final x in ['mcq_ask_yes', 'mcq_exit']) {
      if (has(k(x).hitTestable())) {
        await tap(t, x);
        break;
      }
    }
    if (nav.canPop() && !has(k('mcq_ask_yes'))) await nav.maybePop();
    await wait(t, 700);
  }
  say('${nav.canPop() ? 'BLOCKED' : 'STEP'} मुख्य पन्ने पर');
}

Future<void> clip(WidgetTester t, String id) async {
  say('STEP मार्गदर्शन $id शुरू: ${await VoiceGuide.instance.play(id)}');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets('music', (t) async {
    final old = FlutterError.onError;
    FlutterError.onError = (d) => say('ERR ${d.exceptionAsString().split('\n').first}');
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
        ..exams = ['sipahi']
        ..createdAt = '2026-12-01')
      ..currentExam = 'sipahi'
      ..save();
    seed.store.flush();
    await wait(t, 500);
    await app.main();
    await until(t, 'home', () => has(find.byType(HomeShell)), sec: 120);
    await wait(t, 8000);
    navigatorKey.currentState!.popUntil((r) => r.isFirst);
    await wait(t, 1000);
    try {
      final man = await st.repo.manifest('sipahi');
      final sub = man.subjects.firstWhere((s) => !const {'maths', 'math', 'reasoning'}.contains(s.id));
      final topic = sub.topics.first;
      final qs = (await st.repo.topicQuestions('sipahi', topic)).toList();
      say('STEP विषय ${sub.id} टॉपिक ${topic.id} प्रश्न ${qs.length} musicOn=${st.musicOn}');
      spec = () => TestSpec(kind: 'topic', exam: 'sipahi', title: 'QA', questions: qs, ref: topic.id);

      await mark(t, 'मुख्य_पन्ना', on: false);
      await openMcq(t); // शुरू-पन्ने पर पहली बार का मार्गदर्शन भी अपने-आप बोलता है
      await mark(t, 'पहला_MCQ_(शुरू-पन्ने_के_मार्गदर्शन_के_बाद)', on: true);
      await leave(t);
      await mark(t, 'पहले_MCQ_से_बाहर', on: false);

      await clip(t, 'notes');
      await mark(t, 'मार्गदर्शन_बोल_रहा', on: false, settle: 800);
      await until(t, 'मार्गदर्शन पूरा', () => VoiceGuide.instance.current == null, sec: 90);
      await openMcq(t);
      await mark(t, 'पूरे_मार्गदर्शन_के_बाद_MCQ', on: true);
      await tap(t, 'game_music');
      await mark(t, 'संगीत_बटन_बंद', on: false);
      await tap(t, 'game_music');
      await mark(t, 'संगीत_बटन_फिर_चालू', on: true);
      await mark(t, 'ऐप_पीछे_गया', on: false, act: 'home'); // host: HOME, नाप, वापस
      await until(t, 'ऐप लौटा', () => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed, sec: 60);
      await wait(t, 2500);
      if (has(k('pause_go').hitTestable())) {
        await mark(t, 'लौटा,_खेल_रुका_हुआ', on: false);
        await tap(t, 'pause_go');
      }
      await mark(t, 'लौटकर_खेल_जारी', on: true);
      await leave(t);
      await mark(t, 'दूसरे_MCQ_से_बाहर', on: false);

      await clip(t, 'progress');
      await wait(t, 2000); // बीच में ही MCQ खोलें: पन्ना बदलते ही क्लिप रुकती है
      await openMcq(t);
      await mark(t, 'अधूरे_मार्गदर्शन_के_बाद_MCQ', on: true);
      await leave(t);
      await mark(t, 'तीसरे_MCQ_से_बाहर', on: false);

      unawaited(navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => const AiLessonScreen())));
      await wait(t, 9000);
      say('STEP AI टीचर खुला: ${has(find.byType(AiLessonScreen))}');
      await mark(t, 'AI_टीचर_के_भीतर', on: false);
      navigatorKey.currentState!.popUntil((r) => r.isFirst);
      await wait(t, 2000);
      await openMcq(t);
      await mark(t, 'AI_टीचर_के_बाद_MCQ', on: true);
      await tap(t, 'game_music');
      await leave(t);
      await openMcq(t);
      await mark(t, 'बंद_पसंद_याद:_अगला_MCQ', on: false);
      await tap(t, 'game_music');
      await mark(t, 'वहीं_फिर_चालू', on: true);
      await leave(t);
      await mark(t, 'अंत_में_बाहर', on: false);
    } catch (e, s) {
      say('BLOCKED अपवाद $e | ${s.toString().split('\n').take(3).join(' | ')}');
    }
    say('DONE $_n');
    FlutterError.onError = old;
  }, timeout: Timeout.none);
}
