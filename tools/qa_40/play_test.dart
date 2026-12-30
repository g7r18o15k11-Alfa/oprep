// Play वाले रूप (flavor oprep) की जाँच: हर पन्ने का पाठ पढ़कर पैसे/PRO/APK के शब्द खोजना और चित्र। setprop debug.qa.mode play
import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/ai_teacher_api.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/widgets/premium_gate.dart' show openPayDesk;
import 'package:oprep/core/play_pay.dart';
import 'package:oprep/core/trial.dart';
import 'package:oprep/screens/find_friends.dart';
import 'package:oprep/screens/groups.dart';
import 'package:oprep/screens/pay_screen.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/pro_access.dart';
import 'package:oprep/main.dart' as app;
import 'package:oprep/screens/about.dart';
import 'package:oprep/screens/app_info_screen.dart';
import 'package:oprep/screens/ai_lesson.dart';
import 'package:oprep/screens/ai_teacher.dart';
import 'package:oprep/screens/cloud_ui.dart';
import 'package:oprep/screens/mind_map.dart';
import 'package:oprep/screens/papers.dart';
import 'package:oprep/screens/privacy.dart';
import 'package:oprep/screens/settings.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/study_bot.dart';
import 'package:oprep/widgets/common.dart' show AppScope, navigatorKey, page;

import 'qa_common.dart';

late WidgetTester t;
late AppState st;
NavigatorState get nav => navigatorKey.currentState!;
final bad = RegExp(r'UPI ID|@axl|Razorpay|रेज़रपे|रिचार्ज|recharge|अनलॉक कोड|unlock code|ट्रायल|\btrial\b|\bAPK\b|सीधा ऐप', caseSensitive: false);

void scan(String where) {
  for (final e in find.byType(RichText).evaluate()) {
    final x = (e.widget as RichText).text.toPlainText();
    if (bad.hasMatch(x)) say('WORD $where: ${x.replaceAll('\n', ' ')}');
  }
}

Future<void> visit(String name, Widget w, {int settle = 3500, int scrolls = 0, Future<void> Function()? inside}) async {
  say('PART $name');
  try {
    unawaited(nav.push<void>(page(w)));
    await wait(t, settle);
    scan(name);
    await shot(t, name);
    final z = t.view.physicalSize / t.view.devicePixelRatio;
    for (var i = 1; i <= scrolls; i++) {
      await t.dragFrom(Offset(z.width * .5, z.height * .65), Offset(0, -z.height * .5));
      await wait(t, 900);
      scan(name);
      await shot(t, '${name}_$i');
    }
    await inside?.call();
  } catch (e) {
    say('FAIL $name: ${'$e'.split('\n').first}');
  }
  for (var i = 0; i < 5 && nav.canPop(); i++) {
    say('KEY BACK');
    await wait(t, 2000);
  }
  check('$name से लौटे', !nav.canPop());
  nav.popUntil((r) => r.isFirst);
  await wait(t, 800);
}

/// रिले की नक़ल: पाँचों मुफ़्त डाउट ख़त्म
Future<AitResp> empty(String m, Uri u, Map<String, String> h, String? b, Duration d) async {
  final quota = {'free_left': 0, 'paid_left': 0, 'paid_expires': null, 'per_tap': true};
  if (u.host == 'drive.google.com' || (u.host == 'qa.invalid' && !u.path.endsWith('/quota') && !u.path.endsWith('/ask'))) return AitResp(200, jsonEncode({'base': 'https://relay.example/ait/v1', 'at': 'x'}));
  if (u.path.endsWith('/quota')) return AitResp(200, jsonEncode(quota));
  return AitResp(402, jsonEncode({'error': 'quota', 'quota': quota}));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets('play', (tester) async {
    t = tester;
    catchErrors();
    if (await prop('debug.qa.mode') == 'onb') {
      await app.main();
      await wait(t, 6000);
      for (final f in [find.text('हिंदी'), find.textContaining('सिपाही'), find.textContaining('आगे'), find.textContaining('आगे')]) {
        scan('onb');
        say('नया छात्र: ${texts(40)}');
        await shot(t, 'onb_${f.hashCode % 1000}');
        if (has(f)) await tapF(t, f, then: 3000);
      }
      scan('onb');
      await shot(t, 'onb_last');
      return say('DONE onb errors=${errs.length} ${errs.toSet().take(6).join(' || ')}');
    }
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
    await until(t, 'home', () => has(find.byType(HomeShell)), sec: 150);
    await closePopups(t, shots: true, first: 30);
    st = AppScope.read(navigatorKey.currentContext!);
    check('रूप Play का', Flavor.name == 'oprep' && Flavor.packageId == 'in.oprep.app', Flavor.name);
    check('ताले चालू, फ़्री महीना खुला', Premium.instance.enabled && ProAccess.enforced && !ProAccess.paid, 'unlocked=${ProAccess.unlocked} days=${Trial.instance.daysLeft}');
    check('Razorpay बंद', !Flavor.playUcb && Flavor.playShop);
    const ps = PlayStore();
    final ids = kPlayIds.values.toList();
    for (var i = 0; i < 3; i++) {
      final r = await Future.wait<Object>([ps.prices(ids), ps.purchases()]);
      say('BILL साथ-साथ $i: ${(r[0] as (String, Map<String, num>)).$1} / ${(r[1] as (String, List<PlayBuy>)).$1}');
      await wait(t, 3000);
    }
    say('BILL अकेला: ${(await ps.purchases()).$1}');
    await visit('pay', PayScreen(desk: openPayDesk(navigatorKey.currentContext!)), settle: 9000, scrolls: 3, inside: () async => say('PAY: ${texts(60)}'));
    await visit('find', const FindFriendsScreen(), settle: 4000);
    await visit('groups', const GroupsScreen(), settle: 4000);
    for (final lang in ['hi', 'en']) {
      st.setLang(lang);
      for (var i = 0; i < 7; i++) {
        HomeShellState.current!.setTab(i);
        await wait(t, 3500);
        scan('$lang tab$i');
        await shot(t, '${lang}_tab$i');
      }
      HomeShellState.current!.setTab(0);
      await wait(t, 1500);
      await visit('${lang}_mindmap', const MindMapScreen(), settle: 15000);
      await visit('${lang}_studybot', const StudyBotScreen(), settle: 9000);
      await visit('${lang}_papers', const PapersScreen(exam: 'sipahi'), scrolls: 2);
      await visit('${lang}_settings', const SettingsScreen(), scrolls: 3);
      await visit('${lang}_privacy', const PrivacyScreen(), scrolls: 2);
      await visit('${lang}_about', const AboutScreen(), scrolls: 5);
      await visit('${lang}_appinfo', const AppInfoScreen(), scrolls: 4);
      await visit('${lang}_delete', const DeleteAccountScreen(), scrolls: 1);
      await visit('${lang}_ai_empty', AiTeacherScreen(http: empty), settle: 6000, inside: () async {
        if (has(k('ait_mode_fast'))) await tapF(t, k('ait_mode_fast'), then: 2000);
        if (has(k('ait_input'))) {
          await t.enterText(k('ait_input'), '240 का 15%?');
          await wait(t, 500);
          await tapF(t, k('ait_send'), then: 4000);
        }
        scan('${lang}_ai_empty बाद');
        say('AI: ${texts(30)}');
        await shot(t, '${lang}_ai_empty_after');
        check('रिचार्ज पन्ना नहीं खुला', !has(typeNamed('AitRechargeScreen')) && !has(typeNamed('PayScreen')));
      });
    }
    await visit('ai_lesson', const AiLessonScreen(), settle: 12000);
    say('DONE play errors=${errs.length} ${errs.toSet().take(6).join(' || ')}');
  }, timeout: Timeout.none);
}
