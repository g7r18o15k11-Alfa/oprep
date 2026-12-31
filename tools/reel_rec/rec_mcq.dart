// प्रचार-रील: "सवाल गेम" की असली स्क्रीन-रिकॉर्डिंग: आज के मिशन → MCQ गेम → 20 सवाल → सिक्के → मिशन पूरा।
// runner पर स्क्रीन ≈3-7 फ़्रेम/सेकंड ही बनती है, इसलिए ऐप की घड़ी slow गुना धीमी चलती है (timeDilation + Timer);
// वीडियो बाद में उतना ही तेज़ किया जाता है, तो गति वही असली ऐप वाली दिखती है।
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/main.dart' as app;
import 'package:oprep/screens/game_practice.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/common.dart' show AppScope, navigatorKey;

import 'qa_common.dart';

const slow = 4;
int zk = 1;
late WidgetTester t;

Future<void> v(int ms) => wait(t, ms * zk);

Future<void> touch(Finder f, {int then = 800, bool see = false}) async {
  for (var i = 0; i < 200 && !has(f); i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  if (!has(f)) return say('FAIL नहीं मिला $f');
  if (see) {
    await Scrollable.ensureVisible(f.evaluate().first, alignment: .6, duration: const Duration(milliseconds: 500));
    await v(500);
  }
  final p = t.getCenter(f.first) * t.view.devicePixelRatio;
  say('CMD input swipe ${p.dx.round()} ${p.dy.round()} ${p.dx.round()} ${p.dy.round()} ${70 * zk}');
  await v(then);
}

String norm(String x) => x.replaceAll(RegExp(r'\s+'), '');
String under(Finder f) => norm(find
    .descendant(of: f, matching: find.byType(RichText))
    .evaluate()
    .map((e) => (e.widget as RichText).text.toPlainText())
    .join(' '));

void main() {
  final b = runZoned(
    IntegrationTestWidgetsFlutterBinding.ensureInitialized,
    zoneSpecification: ZoneSpecification(
      createTimer: (self, parent, zone, d, f) => parent.createTimer(zone, d * zk, f),
      createPeriodicTimer: (self, parent, zone, d, f) => parent.createPeriodicTimer(zone, d * zk, f),
    ),
  );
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
      ..currentExam = 'sipahi';
    // डेमो खाता: बाकी पाँच मिशन पहले से पूरे, केवल MCQ गेम बाकी
    for (final x in ['ca', 'ess', 'room', 'ol', 'paper']) {
      seed.progress.markTask(x);
    }
    final d = DateTime.now();
    seed.progress.olByDay['${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}'] = 50;
    seed.save();
    seed.physical
      ..setCoachName('')
      ..markNotifAsked();
    seed.store.flush();
    await wait(t, 1000);
    await app.main();
    await until(t, 'home', () => has(find.byType(HomeShell)), sec: 120);
    await closePopups(t);
    final st = AppScope.read(navigatorKey.currentContext!);
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    await wait(t, 1500);
    say('NOTE मिशन ${st.progress.tasksToday} सिक्के ${st.coins.balance}');
    await shot(t, 'home');
    zk = slow;
    timeDilation = slow.toDouble();
    say('SLOW $slow');
    say('REC start');
    await wait(t, 4000);
    say('MARK home');
    await v(1200);
    final row = k('mission_bar_quiz');
    await touch(row, then: 1500, see: true);
    if (!has(k('pr_start'))) {
      say('NOTE पट्टी छूने से नहीं खुला: ${texts(20)}');
      await t.tap(row.first, warnIfMissed: false);
    }
    await until(t, 'सेटअप', () => has(k('pr_start')), sec: 90);
    await v(1500);
    say('MARK setup');
    say('SCREEN setup');
    await v(800);
    await touch(k('mcq_type_simple'), then: 1200); // सीधा तथ्य: छोटे, पढ़ने लायक़ सवाल
    say('SCREEN setup2');
    await touch(k('pr_start'), then: 100);
    await until(t, 'पहला सवाल', () => has(k('fall_opt_0')), sec: 90);
    final qs = GamePractice.last!.spec.questions;
    say('NOTE प्रश्न ${qs.length}');
    var done = 0;
    String? prev;
    final w = Stopwatch()..start();
    while (!has(k('mcq_stats')) && w.elapsed.inMinutes < 11 && done < 24) {
      if (!has(k('fall_opt_0'))) {
        await t.pump(const Duration(milliseconds: 100));
        continue;
      }
      final seen = [for (var i = 0; i < 5 && has(k('fall_opt_$i')); i++) under(k('fall_opt_$i'))];
      final q = qs.where((q) {
        final o = q.options(st.lang);
        return q.id != prev && o.length == seen.length && [for (var i = 0; i < o.length; i++) seen[i].contains(norm(o[i]))].every((x) => x);
      }).firstOrNull;
      if (q == null) {
        await t.pump(const Duration(milliseconds: 100));
        continue;
      }
      await v(done == 1 ? 19000 : done < 3 ? 1300 : 700); // दूसरे सवाल पर विकल्प ज़मीन के पास तक गिरें
      say('MARK q${done + 1} ${q.id} उत्तर=${q.answer} ${q.text(st.lang).replaceAll('\n', ' ')} :: ${q.options(st.lang).join(' | ')}');
      if (done == 1) say('SCREEN play');
      if (done == 1) say('NOTE मिशन ${st.progress.olToday}');
      final n0 = GamePractice.last!.first.length;
      for (var a = 0; a < 3 && GamePractice.last!.first.length == n0; a++) {
        await touch(k('fall_opt_${q.answer}'), then: 250);
        for (var i = 0; i < 20 && GamePractice.last!.first.length == n0; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
      }
      done++;
      prev = q.id;
      say('MARK a$done लड़ी=${GamePractice.last!.combo.streak} बोनस=${GamePractice.last!.combo.bonus} दर्ज=${GamePractice.last!.first.length}');
    }
    await until(t, 'नतीजा', () => has(k('mcq_stats')), sec: 60);
    say('MARK result');
    await v(3500);
    say('SCREEN result');
    say('NOTE नतीजा ${texts(40)}');
    await v(500);
    await touch(k('mcq_exit'), then: 1500);
    for (var i = 0; i < 4 && !(has(k('home_mission_count')) && !has(k('pr_start')) && !has(k('mcq_stats'))); i++) {
      say('KEY BACK');
      await v(1200);
    }
    say('MARK home2 मिशन ${st.progress.tasksToday.length} सिक्के ${st.coins.balance}');
    await v(3500);
    say('SCREEN home2');
    await v(1500);
    await t.dragFrom(const Offset(180, 300), Offset(0, math.min(400, 300)));
    await v(2500);
    say('SCREEN home3');
    await wait(t, 3000);
    say('REC stop');
    await wait(t, 9000);
    say('DONE errors=${errs.length} ${errs.toSet().take(6).join(' || ')}');
  }, timeout: Timeout.none);
}
