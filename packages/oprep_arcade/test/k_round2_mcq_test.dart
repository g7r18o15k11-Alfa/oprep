// दौर 2 (निदेशक, 20 दिसं): साझा MCQ-सेटअप (प्रकार → गिनती → स्टार्ट) · पूरी स्क्रीन 3-2-1 · हर MCQ में एक ही लेआउट (प्रश्न नीचे,
// विकल्प ऊपर से गिरते — कथन/सुमेलन/लंबे विकल्प भी; पहले ये "स्थिर मैदान" में जाते थे जहाँ प्रश्न ऊपर था) · गिरते बटन तिरछे आयत।
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:oprep_arcade/src/games/course.dart';
import 'package:oprep_arcade/src/ui/fx.dart';

import 'helpers.dart';

PracticeQuestion q(int i, {String qt = 'simple', String? text, List<String>? opts}) => PracticeQuestion(
  id: 'q$i',
  textHi: text ?? 'प्रश्न संख्या $i क्या है?',
  optionsHi: opts ?? ['$i', '${i + 100}', '${i + 200}', '${i + 300}'],
  answer: 0,
  qtype: qt,
);

Future<void> openPractice(WidgetTester t, PracticeRequest r) async {
  final cfg = ArcadeConfig(
    lang: 'hi',
    level: WarriorLevel.bronze,
    spendableCoins: 0,
    progress: sampleProgress(),
    onStartPlay: (_, _) async => true,
    onResult: (_, _) {},
    sound: const SilentArcadeSound(),
    haptics: false,
    now: testNow,
  );
  await show(
    t,
    Builder(
      builder: (ctx) => Material(child: TextButton(onPressed: () => ArcadePractice.open(ctx, config: cfg, request: r), child: const Text('go'))),
    ),
  );
  await t.tap(find.text('go'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(loadFonts);

  test('rainOnly: कथन/सुमेलन/लंबे विकल्प भी रेन (पहले arena = प्रश्न ऊपर)', () {
    const long = DrillItem(id: 'x', prompt: 'निम्नलिखित कथनों पर विचार कीजिए', options: ['केवल 1 और 2 सही हैं', 'केवल 2 और 3 सही हैं', 'केवल 1 और 3', 'सभी'], correctIndex: 0, qtype: 'statement');
    expect(DrillRules.skinFor(long, DrillSkin.rain), DrillSkin.arena, reason: 'पुराना नियम (दूसरे खेल) वैसा ही');
    expect(DrillRules.skinFor(long, DrillSkin.rain, rainOnly: true), DrillSkin.rain);
  });

  testWidgets('सेटअप: सब मिक्स + 8 प्रकार; ख़ाली प्रकार फीका "जल्द"; प्रकार चुनने पर गिनती; ग़लतियाँ-रूप का संदेश', (t) async {
    phone(t, size: const Size(360, 1600));
    await openPractice(
      t,
      PracticeRequest(
        id: 'x',
        titleHi: 'इतिहास',
        questions: [for (var i = 1; i <= 20; i++) q(i), for (var i = 21; i <= 26; i++) q(i, qt: 'statement')],
        mixCount: 15,
        typeIds: kCommissionQTypes,
      ),
    );
    expect(find.byKey(const ValueKey('mcq_type_mix')), findsOneWidget);
    for (final k in kCommissionQTypes) {
      expect(find.byKey(ValueKey('mcq_type_$k')), findsOneWidget);
    }
    expect(find.text('15 उपलब्ध'), findsOneWidget, reason: 'सब मिक्स = ऐप का मिश्रण');
    expect(find.descendant(of: find.byKey(const ValueKey('mcq_type_match')), matching: find.text('जल्द')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('mcq_type_statement')));
    await t.pump();
    expect(find.text('6 उपलब्ध'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('mcq_type_simple')));
    await t.pump();
    expect(find.text('26 उपलब्ध'), findsOneWidget);
    // फीका प्रकार चुना नहीं जा सकता
    await t.tap(find.byKey(const ValueKey('mcq_type_match')));
    await t.pump();
    expect(find.text('26 उपलब्ध'), findsOneWidget);
    await teardownWidget(t);
  });

  testWidgets('hideEmptyTypes (Essential Kit): जो प्रकार हैं ही नहीं वे छिपते हैं, "जल्द" नहीं; दो प्रकार हों तो केवल वही दो', (t) async {
    phone(t, size: const Size(360, 1600));
    await openPractice(
      t,
      PracticeRequest(
        id: 'h2',
        titleHi: 'डेक',
        questions: [for (var i = 1; i <= 8; i++) q(i), for (var i = 9; i <= 12; i++) q(i, qt: 'statement')],
        typeIds: kCommissionQTypes,
        hideEmptyTypes: true,
      ),
    );
    expect(find.byKey(const ValueKey('mcq_types_box')), findsOneWidget);
    expect(find.byKey(const ValueKey('mcq_type_mix')), findsOneWidget);
    expect(find.byKey(const ValueKey('mcq_type_simple')), findsOneWidget);
    expect(find.byKey(const ValueKey('mcq_type_statement')), findsOneWidget);
    for (final gone in ['negative', 'match', 'assertion', 'sequence', 'numeric', 'picture']) {
      expect(find.byKey(ValueKey('mcq_type_$gone')), findsNothing, reason: gone);
    }
    expect(find.text('जल्द'), findsNothing);
  });

  testWidgets('hideEmptyTypes: केवल एक प्रकार (पहाड़े जैसा डेक) हो तो "किस तरह के प्रश्न?" का खंड ही नहीं', (t) async {
    phone(t, size: const Size(360, 1600));
    await openPractice(
      t,
      PracticeRequest(id: 'h1', titleHi: 'पहाड़े', questions: [for (var i = 1; i <= 10; i++) q(i)], typeIds: kCommissionQTypes, hideEmptyTypes: true),
    );
    expect(find.byKey(const ValueKey('mcq_types_box')), findsNothing);
    expect(find.byKey(const ValueKey('pr_count_box')), findsOneWidget, reason: 'गिनती का खंड रहता है');
    expect(find.text('जल्द'), findsNothing);
  });

  testWidgets('ग़लतियाँ-रूप: "इसमें आपने ग़लती नहीं की"', (t) async {
    phone(t, size: const Size(360, 1600));
    await openPractice(t, PracticeRequest(id: 'm', titleHi: 'ग़लतियाँ', questions: [for (var i = 1; i <= 4; i++) q(i)], typeIds: kCommissionQTypes, mistakesMode: true));
    expect(find.text('इसमें आपने ग़लती नहीं की'), findsNWidgets(7));
    await teardownWidget(t);
  });

  testWidgets('स्टार्ट → पूरी स्क्रीन 3-2-1 → खेल; लंबे विकल्प भी गिरते, तिरछे आयत, प्रश्न नीचे', (t) async {
    phone(t, size: const Size(360, 1000));
    await openPractice(
      t,
      PracticeRequest(
        id: 'x',
        titleHi: 'राजव्यवस्था',
        questions: [
          for (var i = 1; i <= 3; i++)
            q(i, qt: 'statement', text: 'निम्नलिखित कथनों पर विचार कीजिए: 1. संसद … 2. राष्ट्रपति … कौन-से सही हैं?', opts: ['केवल 1 और 2 सही हैं', 'केवल 2 और 3 सही हैं', 'केवल 1 और 3 सही हैं', 'तीनों कथन सही हैं']),
        ],
      ),
    );
    await t.tap(find.byKey(const ValueKey('pr_start')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(McqCountdown), findsOneWidget);
    expect(find.byKey(const ValueKey('mcq_countdown_3')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 800));
    expect(find.byKey(const ValueKey('mcq_countdown_2')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 800));
    expect(find.byKey(const ValueKey('mcq_countdown_1')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 900));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(McqCountdown), findsNothing);
    expect(find.byKey(const ValueKey('rain_area')), findsOneWidget, reason: 'कथन वाला प्रश्न भी रेन में');
    expect(find.byKey(const ValueKey('fall_opt_0')), findsOneWidget);
    final btn = t.widget<PressButton>(find.descendant(of: find.byKey(const ValueKey('fall_opt_0')), matching: find.byType(PressButton)));
    expect(btn.slant, greaterThan(0), reason: 'अंडाकार नहीं, तिरछे किनारे वाला आयत');
    final rain = t.getRect(find.byKey(const ValueKey('rain_area')));
    final strip = t.getRect(find.byKey(const ValueKey('dq_strip')));
    expect(strip.top, greaterThanOrEqualTo(rain.bottom - 1), reason: 'प्रश्न नीचे');
    await teardownWidget(t);
  });

  // स्वतंत्र जाँच E9 (27 दिसं): छोटे फ़ोन पर अक्षर 1.3 हो तो विकल्प की दूसरी पंक्ति कटती थी, "मोहनजोदड़ो" की मात्रा अलग पंक्ति में जाती थी
  for (final (n, opts) in const [
    ('लंबे', ['नगर-नियोजन और जल-निकास प्रणाली', 'पत्थर के महल', 'लोहे के औज़ार', 'बड़े मंदिर']),
    ('छोटे', ['मोहनजोदड़ो', 'कालीबंगन', 'धौलावीरा', 'हड़प्पा']),
  ]) {
    testWidgets('गिरते विकल्प ($n): 320 चौड़ाई, अक्षर 1.3 पर हर विकल्प पूरा, कोई शब्द न टूटे', (t) async {
      phone(t, size: const Size(320, 640));
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await openPractice(t, PracticeRequest(id: 'e9', titleHi: 'इतिहास', questions: [for (var i = 1; i <= 3; i++) q(i, opts: opts)]));
      await t.ensureVisible(find.byKey(const ValueKey('pr_start')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('pr_start')));
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      for (var i = 0; i < 4; i++) {
        final box = find.byKey(ValueKey('fall_opt_$i'));
        final para = t.renderObject<RenderParagraph>(find.descendant(of: box, matching: find.byWidgetPredicate((w) => w is RichText && opts.contains(w.text.toPlainText()))));
        expect(para.didExceedMaxLines, isFalse);
        expect(para.getMinIntrinsicWidth(double.infinity), lessThanOrEqualTo(para.size.width + .5), reason: 'शब्द बीच से टूटा');
        expect(para.textSize.height, lessThanOrEqualTo(para.size.height + .5), reason: 'पंक्ति कटी');
      }
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/drills/e9_$n.png'));
      expect(t.takeException(), isNull);
      await teardownWidget(t);
    });
  }

  // E8 (27 दिसं): शब्द-बारिश में 320 चौड़ाई, अक्षर 1.3 पर समय ख़त्म होते ही नियम और "अगला सवाल" पैनल से बाहर जाते थे, "catches" की जगह "catch" दिखता था
  testWidgets('शब्द-बारिश: छोटे फ़ोन पर हर स्तर का पहला प्रश्न, विकल्प और उत्तर के बाद "अगला सवाल" पूरे', (t) async {
    phone(t, size: const Size(320, 640));
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    for (final lang in ['en', 'hi']) {
      final course = wordRainCourse(lang, 'hi');
      for (var i = 0; i < course.levels.length; i++) {
        await show(t, CourseLessonPage(env: makeEnv(ArcadeGames.wordRain, 'hi'), course: course, index: i));
        await t.scrollUntilVisible(find.byKey(const ValueKey('course_play')), 200, scrollable: find.byType(Scrollable).first);
        await t.tap(find.byKey(const ValueKey('course_play')));
        for (var j = 0; j < 70; j++) {
          await t.pump(const Duration(milliseconds: 250));
        }
        expect(t.takeException(), isNull, reason: course.levels[i].id);
        for (final e in find.descendant(of: find.byKey(const ValueKey('rain_area')), matching: find.byType(RichText)).evaluate()) {
          final para = e.renderObject! as RenderParagraph;
          expect(para.didExceedMaxLines, isFalse, reason: para.text.toPlainText());
          expect(para.getMinIntrinsicWidth(double.infinity), lessThanOrEqualTo(para.size.width + .5), reason: para.text.toPlainText());
        }
        final next = find.textContaining('अगला सवाल');
        if (next.evaluate().isNotEmpty) expect(t.getRect(next.first).bottom, lessThan(640), reason: course.levels[i].id);
        await teardownWidget(t);
      }
    }
  });
}
