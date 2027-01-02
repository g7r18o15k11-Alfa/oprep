// टेस्ट के आस-पास के रास्ते, असली पन्नों पर: पहले टेस्ट से पहले तकनीक और वार्म-अप, दर्द, दोस्त की दौड़, अभ्यास, अपना ट्रैक।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';

import 'run_flow_test.dart' hide main;
import 'support.dart';

Finder k(String x) => find.byKey(ValueKey(x));

Host host(WidgetTester t, {double w = 360, double h = 800, String lang = 'hi'}) => Host(t, w: w, h: h, lang: lang)
  ..board = true
  ..player = 'मनोज'
  ..targets = {'sipahi_male': 360};

/// पैनल की एक पंक्ति
Future<void> panel(Host h, String id) async {
  await h.tap(k('rd_menu'));
  await h.t.pumpAndSettle();
  await h.t.scrollUntilVisible(k('rd_p_$id'), 120, scrollable: find.descendant(of: k('rd_panel'), matching: find.byType(Scrollable)));
  await h.tap(k('rd_p_$id'));
  await h.t.pump(const Duration(milliseconds: 500));
}

Future<void> see(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(loadFonts);
  tearDown(() => theme('dark'));

  testWidgets('पहले टेस्ट से पहले तकनीक और वार्म-अप, दूसरे से पहले नहीं; मुड़ जाए तो फिर दिखे', (t) async {
    final h = host(t)..warmUp = true;
    await h.open();
    await h.tap(k('rd_start'));
    expect(find.byType(TechniqueScreen), findsOneWidget);
    neat(t, 'technique');
    Navigator.of(t.element(find.byType(TechniqueScreen))).pop();
    await t.pumpAndSettle();
    expect(h.warmUp, isTrue);
    await h.tap(k('rd_start'));
    await h.tap(k('tq_go'));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(WarmupScreen), findsOneWidget);
    await see(t, k('wu_shin'));
    await h.tap(k('wu_shin'));
    await h.tap(k('wu_go'));
    await t.pump(const Duration(milliseconds: 500));
    expect(h.warmUp, isFalse);
    expect(h.run.widget.shin, isTrue);
    expect(h.run.widget.pain, isFalse);
    await h.end();
  });

  testWidgets('दर्द: Easy Run सलाह से शुरू; फिर भी टेस्ट = नरम कोच; आराम = पहला पन्ना', (t) async {
    final h = host(t);
    await h.open();
    await h.tap(k('rd_pain'));
    await see(t, k('pk_shin'));
    await h.tap(k('pk_shin'));
    await see(t, k('pk_press'));
    await h.tap(k('pk_press'));
    await see(t, k('pk_go'));
    await h.tap(k('pk_go'));
    await t.pump(const Duration(milliseconds: 500));
    expect(h.run.widget.practice!.kind, RunKind.easy);
    // 1 मील 6:00 का धावक: 89 का चक्कर, आराम से 134; 15–20 मिनट
    expect((h.run.widget.practice!.meters, h.run.widget.practice!.seconds), (3200, 1073));
    await h.tap(k('rw_count'));
    await h.go(840, 400 / 90);
    expect(h.voice.said.where((x) => x.contains('दम बन रहा है')), isNotEmpty, reason: '${h.voice.said}');
    await h.end();

    final j = host(t);
    await j.open();
    await j.tap(k('rd_pain'));
    await see(t, k('pk_shin'));
    await j.tap(k('pk_shin'));
    await see(t, k('pk_running'));
    await j.tap(k('pk_running'));
    await see(t, k('pk_test'));
    await j.tap(k('pk_test'));
    await t.pump(const Duration(milliseconds: 500));
    expect((j.run.widget.practice, j.run.widget.pain, j.run.widget.shin), (null, true, true));
    await j.end();
  });

  testWidgets('दोस्त की दौड़: अपना नाम, अपना लक्ष्य; मालिक के रिकॉर्ड में कुछ नहीं; फिर "मैं"', (t) async {
    final h = host(t);
    await h.open();
    await h.tap(k('rd_friend'));
    await t.enterText(k('fr_name'), 'रोहन');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await h.tap(k('fr_go'));
    await t.pumpAndSettle();
    expect(find.textContaining('रोहन'), findsWidgets);
    neat(t, 'friend home');
    await shot('way_friend_home');
    await h.tap(k('rw_target_360'));
    expect(h.targets, {'sipahi_male': 360});
    await h.start();
    await h.go(1700, 1609.344 / 340);
    await h.jog();
    neat(t, 'friend result');
    await shot('way_friend_result');
    expect(find.text('रोहन · ट्रायल'), findsOneWidget);
    expect((h.runs.length, h.pet.length, h.trials.length), (0, 0, 1));
    expect(h.voice.said.any((x) => x.contains('रोहन')) && !h.voice.said.any((x) => x.contains('मनोज')), isTrue);
    await h.tap(k('rc_share'));
    expect(h.shared, ['रोहन']);
    Navigator.of(t.element(find.byType(RunWatchScreen))).pop();
    await t.pumpAndSettle();
    expect(find.textContaining('ट्रायल'), findsNothing);
    await h.end();
  });

  testWidgets('अभ्यास-दौड़: 800 मी., अंक नहीं, इतिहास में अलग, टेस्ट के रिकॉर्ड में नहीं', (t) async {
    final h = host(t);
    await h.open();
    await panel(h, 'practice');
    await h.tap(k('dist_800'));
    neat(t, 'practice');
    await h.tap(k('pc_start'));
    await t.pump(const Duration(milliseconds: 500));
    expect(h.run.widget.practice!.seconds, 178);
    neat(t, 'practice count');
    await shot('way_practice_count');
    await h.tap(k('rw_count'));
    await h.go(450, 800 / 176);
    neat(t, 'practice live');
    await shot('way_practice_live');
    expect(h.voice.said.any((x) => x.contains('यही लय')), isTrue, reason: '${h.voice.said}');
    await h.go(900, 800 / 176);
    await h.jog();
    neat(t, 'practice result');
    await shot('way_practice_result');
    expect(k('rw_practice_vs'), findsOneWidget);
    expect(h.runs.single.kind, RunKind.practice);
    expect(RunSession.fromJson(h.runs.single.toJson()).kind, RunKind.practice);
    expect((h.runs.single.marks, h.runs.single.passed), (null, null));
    expect(PhysicalLog(exam: PetExam.sipahi, gender: m, runs: h.runs).hasData, isFalse);
    await h.tap(k('rw_practice_ok'));
    await t.pumpAndSettle();
    expect(find.byType(RunWatchScreen), findsNothing);
    await h.end();
  });

  testWidgets('रिदम प्रैक्टिस: हर चक्कर का समय बोले', (t) async {
    final h = host(t);
    await h.open();
    await panel(h, 'practice');
    await h.tap(k('pc_rhythm'));
    await see(t, k('pc_lap_85'));
    await h.tap(k('pc_lap_85'));
    await h.tap(k('pc_start'));
    await t.pump(const Duration(milliseconds: 500));
    expect((h.run.widget.practice!.kind, h.run.widget.practice!.seconds), (RunKind.rhythm, 170));
    await h.tap(k('rw_count'));
    await h.go(450, 400 / 95);
    expect(h.voice.said.where((x) => x.contains('95') && x.contains('85')), hasLength(1), reason: '${h.voice.said}');
    await h.end();
  });

  testWidgets('अपना ट्रैक: नापो, नाम दो, उसी पर दौड़ो, हटाओ', (t) async {
    final h = host(t);
    await h.open();
    await panel(h, 'measure');
    await h.fix();
    await h.tap(k('dist_400'));
    await h.tap(k('mt_go'));
    for (var i = 0; i < 300; i++) {
      h.ms += 1000;
      h.meters += 1.4;
      await h.fix();
    }
    neat(t, 'measure');
    await shot('way_measure');
    await h.tap(k('mt_go'));
    await t.pumpAndSettle();
    await t.enterText(k('mt_name'), 'गाँव की सड़क');
    await h.tap(k('mt_save'));
    await t.pumpAndSettle();
    expect(h.tracks.single.name, 'गाँव की सड़क');
    expect(h.tracks.single.meters, closeTo(420, 10));
    await see(t, find.text('गाँव की सड़क'));
    await shot('way_tracks');
    await h.tap(find.text('गाँव की सड़क'));
    await t.pumpAndSettle();
    await h.tap(k('mt_use'));
    await t.pumpAndSettle();
    expect(find.textContaining('${h.tracks.single.meters} '), findsWidgets);
    neat(t, 'practice on track');
    await h.end();
  });

  for (final (w, hh, lang) in [(320.0, 568.0, 'hi'), (360.0, 640.0, 'en')]) {
    testWidgets('छोटा फ़ोन $w $lang: दोस्त और अभ्यास', (t) async {
      final h = host(t, w: w, h: hh, lang: lang);
      await h.open();
      await panel(h, 'practice');
      await h.tap(k('pc_start'));
      await t.pump(const Duration(milliseconds: 500));
      neat(t, 'count');
      await h.tap(k('rw_count'));
      await h.go(500, 5);
      await h.jog();
      neat(t, 'result');
      await shot('way_small_$lang');
      await h.end();
    });
  }
}
