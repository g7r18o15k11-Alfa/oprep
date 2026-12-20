// v0.3.7 (निदेशक): "कितने प्रश्न करने हैं?" (पहले से 10, − / + / लिखें, 1…उपलब्ध), "प्रश्न 3 / 10" पट्टी,
// आड़ी समय-पट्टी, खेल के बीच हिं/EN, रिकॉर्डिंग-शीट की गिनती राउंड पर।
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:oprep_arcade/src/ui/fx.dart';

import 'helpers.dart';

PracticeQuestion q(int i) => PracticeQuestion(
  id: 'q$i',
  textHi: 'प्रश्न संख्या $i क्या है?',
  textEn: 'What is question number $i?',
  optionsHi: ['$i', '${i + 100}', '${i + 200}', '${i + 300}'],
  optionsEn: ['$i', '${i + 100}', '${i + 200}', '${i + 300}'],
  answer: 0,
);

ArcadeConfig config({ValueListenable<int?>? count, Future<void> Function(BuildContext, ArcadePlayInfo)? before}) => ArcadeConfig(
  lang: 'hi',
  level: WarriorLevel.bronze,
  spendableCoins: 0,
  progress: sampleProgress(),
  onStartPlay: (_, _) async => true,
  onResult: (_, _) {},
  sound: const SilentArcadeSound(),
  haptics: false,
  now: testNow,
  hooks: ArcadeStudyHooks(record: ArcadeRecordHooks(questionCount: count, beforePlay: before)),
);

Future<PracticeOutcome?> openPractice(WidgetTester t, PracticeRequest r, {ValueListenable<int?>? count, Future<void> Function(BuildContext, ArcadePlayInfo)? before}) async {
  PracticeOutcome? out;
  await show(
    t,
    Builder(
      builder: (ctx) => Material(
        child: TextButton(
          onPressed: () async => out = await ArcadePractice.open(ctx, config: config(count: count, before: before), request: r),
          child: const Text('go'),
        ),
      ),
    ),
  );
  await t.tap(find.text('go'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  return out;
}

Finder opt(String text) => find.descendant(of: find.byType(PressButton), matching: find.text(text));

int fieldValue(WidgetTester t) => int.parse(t.widget<TextField>(find.byKey(const ValueKey('count_field'))).controller!.text);

void main() {
  setUpAll(loadFonts);

  test('पहले से 10, कम हों तो उतने', () {
    expect(defaultQuestionCount(25), 10);
    expect(defaultQuestionCount(7), 7);
    expect(defaultQuestionCount(0), 0);
  });

  testWidgets('शुरू-पन्ना: 10 पहले से · + / − · लिखी संख्या 1…उपलब्ध में · उतने ही प्रश्न का राउंड', (t) async {
    phone(t, size: const Size(360, 1400));
    await openPractice(t, PracticeRequest(id: 'x', titleHi: 'अभ्यास', questions: [for (var i = 1; i <= 25; i++) q(i)]));
    expect(find.byKey(const ValueKey('count_stepper')), findsOneWidget);
    expect(find.text('कितने प्रश्न करने हैं?'), findsOneWidget);
    expect(find.text('25 उपलब्ध'), findsOneWidget); // दौर 2: हेडिंग की पंक्ति में
    expect(fieldValue(t), 10);
    await t.tap(find.byKey(const ValueKey('count_plus')));
    await t.pump();
    expect(fieldValue(t), 11);
    await t.tap(find.byKey(const ValueKey('count_minus')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('count_minus')));
    await t.pump();
    expect(fieldValue(t), 9);
    // लिखें: 99 → 25 (उपलब्ध), 0 → 1
    await t.enterText(find.byKey(const ValueKey('count_field')), '99');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump();
    expect(fieldValue(t), 25);
    await t.enterText(find.byKey(const ValueKey('count_field')), '0');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump();
    expect(fieldValue(t), 1);
    await t.enterText(find.byKey(const ValueKey('count_field')), '3');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump();
    // दौर 2: बटन पर गिनती नहीं — केवल "स्टार्ट MCQ"
    expect(find.text('स्टार्ट MCQ'), findsOneWidget);
    expect(fieldValue(t), 3);
    await t.tap(find.byKey(const ValueKey('pr_start')));
    await t.pump();
    await t.pump();
    await t.pump(McqCountdown.total); // दौर 2: पूरी स्क्रीन 3-2-1
    await t.pump(const Duration(milliseconds: 100));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    // "प्रश्न 1 / 3" सुनहरी पट्टी · आड़ी समय-पट्टी (गोल घड़ी नहीं)
    expect(find.text('प्रश्न 1 / 3'), findsOneWidget);
    expect(find.byKey(const ValueKey('timer_bar')), findsOneWidget);
    expect(find.byType(TimerRing), findsNothing);
    await teardownWidget(t);
  });

  testWidgets('ऐप ने पहले से गिनती चुनी (initialCount) — वही दिखे; चुनौती (roundSize) — तय, stepper नहीं', (t) async {
    phone(t, size: const Size(360, 1400));
    await openPractice(t, PracticeRequest(id: 'x', titleHi: 'अभ्यास', questions: [for (var i = 1; i <= 30; i++) q(i)], initialCount: 20));
    expect(fieldValue(t), 20);
    await teardownWidget(t);
    phone(t, size: const Size(360, 1400));
    await openPractice(t, PracticeRequest(id: 'c', titleHi: 'चुनौती', questions: [for (var i = 1; i <= 12; i++) q(i)], roundSize: 12));
    expect(find.byKey(const ValueKey('count_stepper')), findsNothing);
    expect(find.text('12 प्रश्न (तय)'), findsOneWidget);
    await teardownWidget(t);
  });

  testWidgets('रिकॉर्डिंग-शीट की गिनती (10 · 20 · कस्टम) शुरू-पन्ने पर भी', (t) async {
    phone(t, size: const Size(360, 1400));
    final count = ValueNotifier<int?>(null);
    await openPractice(t, PracticeRequest(id: 'x', titleHi: 'अभ्यास', questions: [for (var i = 1; i <= 25; i++) q(i)]), count: count);
    expect(fieldValue(t), 10);
    count.value = 20;
    await t.pump();
    expect(fieldValue(t), 20);
    count.value = 99;
    await t.pump();
    expect(fieldValue(t), 25);
    await teardownWidget(t);
  });

  testWidgets('खेल के बीच हिं / EN: प्रश्न दूसरी भाषा में, आगे के प्रश्न भी उसी में', (t) async {
    phone(t, size: const Size(360, 1400));
    await openPractice(t, PracticeRequest(id: 'x', titleHi: 'अभ्यास', questions: [for (var i = 1; i <= 3; i++) q(i)]));
    await t.tap(find.byKey(const ValueKey('pr_start')));
    await t.pump();
    await t.pump();
    await t.pump(McqCountdown.total); // दौर 2: पूरी स्क्रीन 3-2-1
    await t.pump(const Duration(milliseconds: 100));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('प्रश्न संख्या 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('dq_lang')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('dq_lang')));
    await t.pump();
    expect(find.textContaining('What is question number 1'), findsOneWidget);
    await t.tap(opt('1'));
    await t.pump(const Duration(milliseconds: 1500));
    expect(find.textContaining('What is question number 2'), findsOneWidget);
    expect(find.text('प्रश्न 2 / 3'), findsOneWidget);
    await teardownWidget(t);
  });

  testWidgets('खेल शुरू होते ही (popup → शीट) चुनी गिनती उसी राउंड पर लगे; चुनौती पर नहीं', (t) async {
    phone(t, size: const Size(360, 1400));
    final count = ValueNotifier<int?>(null);
    ArcadePlayInfo? seen;
    await openPractice(
      t,
      PracticeRequest(id: 'x', titleHi: 'अभ्यास', questions: [for (var i = 1; i <= 25; i++) q(i)]),
      count: count,
      before: (c, info) async {
        seen = info;
        count.value = 4;
      },
    );
    await t.tap(find.byKey(const ValueKey('pr_start')));
    await t.pump();
    await t.pump();
    await t.pump(McqCountdown.total); // दौर 2: पूरी स्क्रीन 3-2-1
    await t.pump(const Duration(milliseconds: 100));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(seen?.maxCount, 25);
    expect(find.text('प्रश्न 1 / 4'), findsOneWidget);
    await teardownWidget(t);
  });

  testWidgets('ऐप का नियम-नोट गिनती के नीचे (मिशन: कम-से-कम N), पहले से N', (t) async {
    phone(t, size: const Size(360, 1400));
    await openPractice(
      t,
      PracticeRequest(id: 'daily', titleHi: 'रोज़ की क्विज़', questions: [for (var i = 1; i <= 50; i++) q(i)], initialCount: 45, countNote: 'मिशन पूरा करने के लिए कम-से-कम 45 प्रश्न करें'),
    );
    expect(fieldValue(t), 45);
    expect(find.byKey(const ValueKey('pr_count_note')), findsOneWidget);
    expect(find.text('मिशन पूरा करने के लिए कम-से-कम 45 प्रश्न करें'), findsOneWidget);
    await teardownWidget(t);
  });
}
