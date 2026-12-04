// आवाज़ से मार्गदर्शन (4 दिसंबर 2026): ऐप का 🔊 बटन (ArcadeStudyHooks.guideButton) "MCQ टेस्ट" के शुरू-पन्ने की पट्टी में।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

import 'helpers.dart';

PracticeQuestion q(int i) => PracticeQuestion(id: 'q$i', textHi: 'प्रश्न $i?', textEn: 'Question $i?', optionsHi: ['$i', 'b', 'c', 'd'], optionsEn: ['$i', 'b', 'c', 'd'], answer: 0);

ArcadeConfig config(ArcadeStudyHooks hooks) => ArcadeConfig(
      lang: 'hi',
      level: WarriorLevel.bronze,
      spendableCoins: 0,
      progress: sampleProgress(),
      onStartPlay: (_, _) async => true,
      onResult: (_, _) {},
      sound: const SilentArcadeSound(),
      haptics: false,
      now: testNow,
      hooks: hooks,
    );

Future<void> open(WidgetTester t, ArcadeStudyHooks hooks) async {
  await show(
    t,
    Builder(
      builder: (ctx) => Material(
        child: TextButton(
          onPressed: () => ArcadePractice.open(ctx, config: config(hooks), request: PracticeRequest(id: 'x', titleHi: 'अभ्यास', questions: [for (var i = 1; i <= 12; i++) q(i)])),
          child: const Text('go'),
        ),
      ),
    ),
  );
  await t.tap(find.text('go'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(loadFonts);

  testWidgets('guideButton हो तो MCQ टेस्ट की पट्टी में "mcq" वाला बटन; न हो तो कुछ नहीं', (t) async {
    phone(t, size: const Size(320, 800));
    final asked = <String>[];
    await open(t, ArcadeStudyHooks(guideButton: (id) {
      asked.add(id);
      return SizedBox(key: ValueKey('guide_$id'), width: 40, height: 40);
    }));
    expect(find.byType(PracticeStartPage), findsOneWidget);
    expect(find.byKey(const ValueKey('guide_mcq')), findsOneWidget);
    expect(asked.toSet(), {'mcq'});
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await open(t, const ArcadeStudyHooks());
    expect(find.byType(PracticeStartPage), findsOneWidget);
    expect(find.byKey(const ValueKey('guide_mcq')), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
