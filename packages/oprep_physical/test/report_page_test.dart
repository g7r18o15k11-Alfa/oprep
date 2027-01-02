// कोच रिपोर्ट का पन्ना असली तालिका और असली दौड़ों से: सलाह बदलती है, बोली में चार वाक्य + एक काम।
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Scrollable;
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_physical/src/screens/coach_report_screen.dart';

import 'run_flow_test.dart' hide main;
import 'support.dart';
import 'ways_test.dart' hide main;

RunSession _run(int ago, List<int> q) {
  final c = [for (var i = 1; i <= 4; i++) q.take(i).fold(0, (a, b) => a + b) * 1000];
  return RunSession(startedAt: DateTime.now().subtract(Duration(days: ago)), exam: PetExam.sipahi, gender: m, targetMeters: 1609.344, distanceMeters: 1609.344, elapsedMs: c.last, targetTimeMs: c.last, reachedTarget: true, lapsMs: c, partsMs: c.take(3).toList());
}

void main() {
  setUpAll(loadFonts);
  setUpAll(() => CoachBook.load(File('../../physical_app/assets/coach/coach_report.json').readAsStringSync()));
  tearDown(() => theme('dark'));
  for (final (w, hh, lang) in [(360.0, 800.0, 'hi'), (320.0, 640.0, 'en')]) {
    testWidgets('तीसरे चक्कर में टूटने वाला: दम की सलाह; घुटना छूते ही दर्द की, ट्रेनिंग की नहीं ($lang)', (t) async {
      final h = host(t, w: w, h: hh, lang: lang)..runs = [_run(28, [80, 82, 92, 93]), _run(20, [80, 81, 91, 92]), _run(12, [79, 81, 91, 91]), _run(4, [79, 80, 90, 90])];
      await h.open();
      await panel(h, 'progress');
      await see(t, k('pr_report'));
      await h.tap(k('pr_report'));
      await t.pumpAndSettle();
      neat(t, 'report');
      await shot('report_${lang}_1');
      final book = CoachBook.instance!;
      expect(find.text(book.planTitle('base', lang), skipOffstage: false), findsOneWidget);
      await h.tap(k('cr_listen'));
      await t.pumpAndSettle();
      final said = h.voice.said.last;
      expect(said, [for (final x in ['g_up', 'b_lap3', 'goal_7', 'p_base']) book.say(x, lang)].join(' '));
      await t.scrollUntilVisible(k('cr_knee'), 100, scrollable: find.descendant(of: find.byType(CoachReportScreen), matching: find.byType(Scrollable)).first);
      await h.tap(k('cr_knee'));
      await t.scrollUntilVisible(k('cr_danger'), 150, scrollable: find.descendant(of: find.byType(CoachReportScreen), matching: find.byType(Scrollable)).first);
      neat(t, 'report pain');
      await shot('report_${lang}_2');
      expect(find.text(book.planTitle('base', lang), skipOffstage: false), findsNothing);
      await h.end();
    });
  }
}
