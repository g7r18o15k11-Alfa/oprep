// आवाज़ से मार्गदर्शन (4 दिसंबर 2026): ऐप का 🔊 बटन (PhysicalHome.guideButton → RunWatchScreen.guideAction) रनिंग घड़ी की पट्टी में।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';

/// (घर-पन्ने पर लगातार चलने वाला animation — pumpAndSettle नहीं)
Future<void> _pumps(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('PhysicalHome → "दौड़ शुरू करें" → रनिंग घड़ी की पट्टी में "run" वाला बटन', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    final asked = <String>[];
    await t.pumpWidget(MaterialApp(
      theme: physicalTheme(),
      home: PhysicalHome(
        exam: PetExam.sipahi,
        gender: PetGender.male,
        lang: 'hi',
        showAppBar: true,
        guideButton: (id) {
          asked.add(id);
          return SizedBox(key: ValueKey('guide_$id'), width: 40, height: 40);
        },
      ),
    ));
    await _pumps(t);
    expect(find.byKey(const ValueKey('guide_run')), findsNothing, reason: 'फ़िज़िकल का घर-पन्ना नहीं');
    final start = find.text(PStrings('hi').t('start_run'));
    await t.scrollUntilVisible(start, 200, scrollable: find.byType(Scrollable).first);
    await t.tap(start);
    await _pumps(t);
    expect(find.byType(RunWatchScreen), findsOneWidget);
    expect(find.descendant(of: find.byType(AppBar), matching: find.byKey(const ValueKey('guide_run'))), findsOneWidget);
    expect(asked, ['run']);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
