// माइंड मैप असली Android WebView में (emulator): ताला, सातों विषय, मैप, सूत्र, पाठ-कार्ड, MCQ अभ्यास, असली बैक बटन, 320 चौड़ाई।
// CI इसे app/integration_test/ में रखता है और केवल उसी runner पर mind_map.dart में qaWeb जोड़ता है; ऐप का कोड नहीं बदलता।
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/pro_access.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/main.dart' as app;
import 'package:oprep/screens/mind_map.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/attention_popup.dart';
import 'package:oprep/widgets/common.dart' show AppScope, navigatorKey;
import 'package:oprep/widgets/premium_gate.dart';
import 'package:webview_flutter/webview_flutter.dart';

// ignore: avoid_print
void say(String s) => print('QA $s');

Future<void> wait(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<bool> until(WidgetTester t, String what, Future<bool> Function() ok, {int sec = 40}) async {
  final w = Stopwatch()..start();
  var y = await ok();
  while (!y && w.elapsed.inSeconds < sec) {
    await t.pump(const Duration(milliseconds: 100));
    y = await ok();
  }
  say('${y ? 'OK' : 'FAIL'} $what (${w.elapsedMilliseconds} ms)');
  return y;
}

Future<Object?> js(String x) async {
  try {
    final r = await qaWeb!.runJavaScriptReturningResult('JSON.stringify($x)');
    var v = r is String ? jsonDecode(r) : r;
    if (v is String) v = jsonDecode(v);
    return v;
  } catch (e) {
    return null;
  }
}

Future<void> check(String what, String x) async => say('${await js(x) == true ? 'OK' : 'FAIL'} $what');

Future<void> shot(WidgetTester t, String name) async {
  await wait(t, 700);
  say('SHOT $name -');
  await wait(t, 2500);
}

/// असली उँगली जैसा: फ़ोन की स्क्रीन पर adb का टैप
Future<void> tap(WidgetTester t, String sel) async {
  final p = await js('(()=>{const e=document.querySelector(${jsonEncode(sel)});if(!e)return null;if(!e.closest(".world,#world,#stage"))e.scrollIntoView({block:"center"});const r=e.getBoundingClientRect();return [r.x+r.width/2,r.y+r.height/2]})()');
  if (p is! List) return say('FAIL टैप की जगह नहीं मिली: $sel');
  final o = t.getTopLeft(find.byType(WebViewWidget)), d = t.view.devicePixelRatio;
  say('TAP ${((o.dx + (p[0] as num)) * d).round()} ${((o.dy + (p[1] as num)) * d).round()}');
  await wait(t, 1500);
}

Future<void> back(WidgetTester t) async {
  say('KEY BACK');
  await wait(t, 1500);
}

Future<void> openMap(WidgetTester t, String what) async {
  navigatorKey.currentState!.push<void>(MaterialPageRoute<void>(builder: (_) => const MindMapScreen()));
  await wait(t, 200);
  await until(t, 'माइंड मैप खुला: $what', () async => await js('document.querySelectorAll(".sbj button").length') == 7);
  await wait(t, 1500);
  final e = find.byType(LinearProgressIndicator).evaluate().length;
  say('${e == 0 ? 'OK' : 'FAIL'} ऊपर की लोडिंग-पट्टी हटी');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive
    ..shouldPropagateDevicePointerEvents = true; // नहीं तो परख-बाइंडिंग adb के असली टैप ऐप तक जाने ही नहीं देती

  testWidgets('mind map emulator flow', (t) async {
    final errs = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) {
      errs.add(d.exceptionAsString().split('\n').first);
      say('ERR ${errs.last}');
    };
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
    await wait(t, 1000);
    await app.main();
    await until(t, 'home', () async => find.byType(HomeShell).evaluate().isNotEmpty, sec: 120);
    for (var i = 0; i < 2; i++) {
      for (var k = 0; k < 150 && find.byType(AttentionPopup).evaluate().isEmpty; k++) {
        await wait(t, 100);
      }
      if (find.byType(AttentionPopup).evaluate().isEmpty) break; // हर बार दूसरा popup आए, यह ज़रूरी नहीं
      await back(t);
    }

    // 1. ताला (महीना ख़त्म, PRO नहीं)
    ProAccess.debugEnforce = true;
    ProAccess.debugPaid = false;
    ProAccess.debugTrial = false;
    await openMap(t, 'ताला');
    await tap(t, '.sbj [data-v=pol]');
    await check('राजव्यवस्था में मुफ़्त और बंद दोनों', '!!document.querySelector(".tps .lk")&&!!document.querySelector(".tps button:not(.lk)")');
    await shot(t, '1_lock_360');
    await tap(t, '.tps .lk');
    await until(t, 'बंद टॉपिक पर ऐप का PRO पन्ना', () async => find.byType(PremiumScreen).evaluate().isNotEmpty, sec: 10);
    await shot(t, '2_pro_360');
    await back(t);
    await until(t, 'बैक से वापस मैप पर', () async => find.byType(PremiumScreen).evaluate().isEmpty && find.byType(MindMapScreen).evaluate().isNotEmpty, sec: 10);
    await back(t);
    await until(t, 'बैक से मैप बंद, मुख्य पन्ना', () async => find.byType(MindMapScreen).evaluate().isEmpty && find.byType(HomeShell).evaluate().isNotEmpty, sec: 10);

    // 2. सब खुला
    ProAccess.debugPaid = true;
    for (final (w, density) in [('360', 480), ('320', 540)]) {
      if (w == '320') {
        say('DENSITY $density');
        await wait(t, 4000);
        say('चौड़ाई ${MediaQuery.of(navigatorKey.currentContext!).size.width}');
      }
      await openMap(t, 'सब खुला $w');
      await tap(t, '.sbj [data-v=his]');
      await check('ताला नहीं', '!document.querySelector(".tps .lk")');
      await shot(t, '3_subjects_$w');
      await tap(t, '.tps button');
      await until(t, 'इतिहास का मैप', () async => await js('document.querySelector("#map").classList.contains("on")&&__alfa.CID=="his-anc"') == true, sec: 15);
      await shot(t, '4_history_$w');
      await check('शाखाओं के अक्षर पढ़ने लायक, कोई किनारे से बाहर नहीं',
          '(()=>{const A=__alfa,k=A.map.root.children[0].children;return A.map.cam.s*parseFloat(getComputedStyle(k.find(n=>n.type=="sec").box.querySelector(".st")).fontSize)>=13.3&&k.every(n=>{const r=n.box.getBoundingClientRect();return r.left>=0&&r.right<=innerWidth})})()');
      await check('संकेत अपने-आप हटा', 'getComputedStyle(document.querySelector("#hint")).opacity=="0"');
      await until(t, 'MCQ अभ्यास का बटन', () async => await js('[...document.querySelectorAll("#map [data-pq]")].some(e=>e.offsetWidth>0)') == true, sec: 10);
      if (w == '360') {
        await tap(t, '#map [data-pq="HIS-ANC-01"]');
        await until(t, 'ऐप में उसी टॉपिक का अभ्यास', () async => find.byType(TestScreen).evaluate().isNotEmpty, sec: 60);
        if (find.byType(TestScreen).evaluate().isNotEmpty) {
          final s = t.state<TestScreenState>(find.byType(TestScreen));
          say('अभ्यास में ${s.qs.length} प्रश्न, टॉपिक ${s.qs.map((q) => q.topic).toSet().length}');
          await shot(t, '5_practice_360');
        }
        navigatorKey.currentState!.popUntil((r) => r.isFirst);
        await wait(t, 1000);
        await openMap(t, 'अभ्यास के बाद');
      } else {
        await back(t);
      }
      await tap(t, '.sbj [data-v=phy]');
      await tap(t, '.tps button');
      await until(t, 'भौतिकी का मैप', () async => await js('__alfa.CID=="phy-mec"') == true, sec: 15);
      await js('(()=>{const A=__alfa;let b;for(const t of A.D.topics)for(const s of t.sections)if(!b&&/[₂²√Δ]|\\\\frac/.test(JSON.stringify(s.blocks))&&s.blocks.some(x=>x.t=="box"))b=[t,s];A.openSection(b[0],b[1]);return 1})()');
      await shot(t, '6_formula_$w');
      await back(t);
      await check('बैक से नोट बंद, मैप बाकी', '!document.querySelector("#sheet").classList.contains("on")&&document.querySelector("#map").classList.contains("on")');
      await js('(()=>{const A=__alfa;A.revealSection(0,0,A.D.topics[0].sections[0].leaves[0],true);return 1})()');
      await wait(t, 1500);
      await check('पाठ-कार्ड खुला', '[...document.querySelectorAll(".node:not(.hide) .exp")].some(e=>e.offsetHeight>40)');
      await shot(t, '7_card_$w');
      navigatorKey.currentState!.popUntil((r) => r.isFirst);
      await wait(t, 1500);
    }
    say('DENSITY 480');
    say('DONE errors=${errs.length} ${errs.toSet().take(6).join(' || ')}');
    FlutterError.onError = old;
  }, timeout: Timeout.none);
}
