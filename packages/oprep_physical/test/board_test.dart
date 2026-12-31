// ALFA PET कोच का नतीजा, "आज का टेस्ट", फ़्री/PRO का ताला और My Progress; चित्र run_flow_test जैसे।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/screens/test_board.dart';

import 'run_flow_test.dart' hide main;
import 'support.dart';

Finder key(String k) => find.byKey(ValueKey(k));

PetTestEntry day(int d, PetResults r) => PetTestEntry(date: DateTime(2026, 12, d), exam: PetExam.sipahi, gender: PetGender.male, results: r);
final log = [
  day(12, const PetResults(runSeconds: 352, highJumpInches: 48, shotPutInches: 204)),
  day(16, const PetResults(runSeconds: 341, highJumpInches: 48, shotPutInches: 204)),
  day(20, const PetResults(runSeconds: 333, highJumpInches: 50, shotPutInches: 216)),
  day(24, const PetResults(runSeconds: 326, highJumpInches: 52, shotPutInches: 216)),
  day(28, const PetResults(runSeconds: 318, highJumpInches: 52, shotPutInches: 216)),
];

void main() {
  setUpAll(loadFonts);
  tearDown(() => theme('dark'));

  Future<Host> host(WidgetTester t, {bool locked = false, int? left, double w = 360, double h = 800, double scale = 1, String lang = 'hi'}) async {
    final x = Host(t, w: w, h: h, scale: scale, lang: lang)
      ..board = true
      ..player = lang == 'hi' ? 'मनोज कुमार' : 'Manoj Kumar'
      ..pet = [...log]
      ..pro = ProGate(locked: locked, freeLeft: left, onPro: () => pros++);
    pros = 0;
    await x.open();
    await art(t);
    return x;
  }

  for (final (id, look, w, h, scale) in [('dark', 'dark', 360.0, 800.0, 1.0), ('light', 'light', 360.0, 800.0, 1.0), ('white', 'white', 360.0, 800.0, 1.0), ('small', 'dark', 320.0, 640.0, 1.3)]) {
    testWidgets('दौड़ → नतीजा → ऊँची कूद → कार्ड → प्रगति ($id)', (t) async {
      theme(look);
      final x = await host(t, left: 2, w: w, h: h, scale: scale);
      neat(t, 'घड़ी');
      expect(key('rd_free'), findsOneWidget);
      await shot('${id}_1_watch');
      await x.start();
      await x.go(700, 5.2);
      neat(t, 'दौड़');
      await shot('${id}_2_live');
      await x.go(1620, 5.2);
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      expect(x.runs, hasLength(1), reason: 'पूरी दौड़ अपने-आप सहेजी');
      expect(key('tb_board'), findsOneWidget);
      neat(t, 'नतीजा');
      await shot('${id}_3_result');
      expect(key('tb_next'), findsOneWidget);
      await x.tap(key('tb_next'));
      expect(find.byType(TestBoard), findsOneWidget);
      neat(t, 'अगली स्पर्धा');
      await t.tapAt(const Offset(10, 10));
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      await t.ensureVisible(key('rw_progress'));
      await x.tap(key('rw_progress'));
      expect(key('pr_level'), findsOneWidget);
      neat(t, 'प्रगति');
      await shot('${id}_4_progress');
      await x.end();
    });
  }

  testWidgets('फ़्री मोड: घड़ी चलती है, कोच चुप, केवल समय; ताले पर PRO', (t) async {
    final x = await host(t, locked: true);
    neat(t, 'घड़ी');
    await shot('free_1_watch');
    await x.start();
    x.voice.said.clear();
    await x.go(700, 5.2);
    expect(x.voice.said, isEmpty);
    expect(key('rw_marks'), findsNothing);
    expect(key('rw_locked'), findsOneWidget);
    neat(t, 'दौड़');
    await shot('free_2_live');
    await x.go(1620, 5.2);
    await t.pump(const Duration(seconds: 1));
    expect(x.runs, hasLength(1), reason: 'डेटा बनता रहे');
    expect(key('rw_done_marks'), findsNothing);
    neat(t, 'नतीजा');
    await shot('free_3_result');
    expect(pros, 0);
    await x.tap(key('tb_high_jump'));
    expect(pros, 1);
    await x.tap(key('rw_progress'));
    expect(key('pro_lock'), findsOneWidget);
    neat(t, 'प्रगति');
    await shot('free_4_progress');
    await t.tapAt(const Offset(180, 600));
    expect(pros, 2);
    await x.end();
  });
}

int pros = 0;
