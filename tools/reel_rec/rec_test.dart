// प्रचार-रील के लिए असली ऐप की स्क्रीन-रिकॉर्डिंग: फ़िज़िकल टैब → दौड़ → 1 मील (रास्ता rec.py के नक़ली GPS से)
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/main.dart' as app;
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/common.dart' show AppScope, navigatorKey;
import 'package:oprep_physical/oprep_physical.dart';

import 'qa_common.dart';

late WidgetTester t;

/// सच्चा स्पर्श (adb input tap), ताकि स्क्रीन पर उँगली का निशान दिखे
Future<void> touch(Finder f, {int then = 1500}) async {
  for (var i = 0; i < 100 && !has(f); i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  final p = t.getCenter(f.first) * t.view.devicePixelRatio;
  say('CMD input swipe ${p.dx.round()} ${p.dy.round()} ${p.dx.round()} ${p.dy.round()} 90');
  await wait(t, then);
}

void main() {
  final b = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  b.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  b.shouldPropagateDevicePointerEvents = true;
  testWidgets('rec', (tester) async {
    t = tester;
    catchErrors();
    final seed = await AppState.create();
    seed
      ..lang = 'hi'
      ..adult = true
      ..onboarded = true
      ..streakCelebrated = 1000
      ..profile = (Profile()
        ..name = 'OPrep'
        ..dob = '2004-01-01'
        ..gender = 'M'
        ..education = '12'
        ..exams = ['sipahi']
        ..createdAt = '2026-12-01')
      ..currentExam = 'sipahi'
      ..save();
    seed.physical
      ..setCoachName('')
      ..markNotifAsked();
    seed.store.flush();
    await wait(t, 1000);
    await app.main();
    await until(t, 'home', () => has(find.byType(HomeShell)), sec: 120);
    await closePopups(t);
    final st = AppScope.read(navigatorKey.currentContext!);
    final s = PStrings(st.lang);
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    await wait(t, 1500);
    say('GPS warm');
    say('REC start');
    await wait(t, 3000);
    await touch(find.byIcon(Icons.directions_run_outlined), then: 5000);
    if (HomeShellState.current!.index != HomeShellState.physicalTab) {
      say('NOTE टैब छूने से नहीं खुला');
      HomeShellState.current!.setTab(HomeShellState.physicalTab);
      await wait(t, 4000);
    }
    await shot(t, 'home_physical');
    await touch(find.text(s.t('start_run')), then: 3500);
    if (!has(find.byType(RunWatchScreen))) {
      say('NOTE बटन छूने से नहीं खुला');
      await t.tap(find.text(s.t('start_run')).first, warnIfMissed: false);
      await wait(t, 3000);
    }
    await shot(t, 'run_ready');
    final go = find.descendant(of: find.byType(RunWatchScreen), matching: find.text(s.t('start_run')));
    await until(t, 'GPS तैयार', () => has(go), sec: 60);
    await wait(t, 1000);
    await touch(go, then: 1200);
    final rs = t.state<RunWatchScreenState>(find.byType(RunWatchScreen));
    if (rs.tracker == null) {
      say('NOTE शुरू बटन दोबारा');
      await t.tap(go.first, warnIfMissed: false);
      await wait(t, 500);
    }
    say('GPS go');
    var next = 100;
    while ((rs.tracker?.state ?? RunState.finished) == RunState.running) {
      await t.pump(const Duration(milliseconds: 100));
      final d = rs.tracker!.distance;
      if (d >= next) {
        say('MARK $next ${rs.tracker!.elapsedMs} proj=${rs.tracker!.projectedFinishSec?.toStringAsFixed(1)}');
        if (next % 200 == 0) say('SCREEN live_$next');
        next += 100;
      }
    }
    say('FINISHED ${rs.tracker?.targetTimeMs}');
    await wait(t, 14000);
    await shot(t, 'done');
    await t.dragFrom(Offset(200, 600), const Offset(0, -420));
    await wait(t, 3000);
    await shot(t, 'done_2');
    say('REC stop');
    await sleepTts(st.lang);
    say('DONE errors=${errs.length} ${errs.toSet().take(6).join(' || ')}');
  }, timeout: Timeout.none);
}

/// ऐप की वही आवाज़ (फ़ोन का TTS) फ़ाइल में: वही वाक्य, वही रफ़्तार
Future<void> sleepTts(String lang) async {
  final tts = FlutterTts();
  try {
    say('TTS इंजन ${await tts.getEngines} hi=${await tts.isLanguageAvailable('hi-IN')} लगा=${await tts.isLanguageInstalled('hi-IN')}');
    final vs = ((await tts.getVoices) as List).where((v) => '${(v as Map)['locale']}'.startsWith('hi')).toList();
    say('TTS आवाज़ें $vs');
    await tts.setLanguage('hi-IN');
    await tts.setSpeechRate(0.5);
    await tts.awaitSynthCompletion(true);
    for (final (i, x) in spokenLines.indexed) {
      final n = 'say_${'$i'.padLeft(2, '0')}.wav';
      await tts.synthesizeToFile(x, n).timeout(const Duration(seconds: 25), onTimeout: () => null);
      say('TTSFILE $n $x');
    }
  } catch (e) {
    say('TTS नहीं $e');
  }
  await Future<void>.delayed(const Duration(seconds: 45));
  await stdout.flush();
}
