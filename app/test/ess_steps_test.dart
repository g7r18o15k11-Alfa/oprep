// निदेशक 20 दिसं: Essential Kit — तीन काम (सीखें / फ़्लैश कार्ड / तेज़ परीक्षा) पूरे होने पर डेक अपने-आप हरा,
// प्रगति पहली बार करते ही दिखे, Day 1/2/3 खुलने-बंद होने वाले।
// चलाएँ: flutter test --update-goldens test/ess_steps_test.dart   (PNG: test/goldens/ess_steps/, gitignored)
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/essentials.dart';
import 'package:oprep/core/essentials_store.dart';
import 'package:oprep/engine/qfilter.dart' show StudentLevel;
import 'package:oprep/screens/essentials.dart';

import 'screens_test.dart' show seeded, app, settle;
import 'support/test_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
  });

  testWidgets('स्टोर: हर काम की गिनती, तीनों पर "पूरा", दोबारा लोड पर भी', (t) async {
    final st = await seeded(t);
    await t.runAsync(() => st.repo.essentials('sipahi'));
    final d = st.repo.essentialsIfLoaded('sipahi').decks.values.first;
    expect(st.ess.deckProgress(d.id), 0);
    st.ess.markStep(d.id, EssentialsStore.stepLearn);
    expect(st.ess.deckProgress(d.id), closeTo(1 / 3, 1e-9));
    expect(st.ess.deckComplete(d.id), isFalse);
    st.ess.markStep(d.id, EssentialsStore.stepLearn); // दोहराने पर कुछ नहीं बदलता
    expect(st.ess.stepsDone(d.id), 1);
    st.ess.markStep(d.id, EssentialsStore.stepFlash);
    st.ess.markStep(d.id, EssentialsStore.stepTest);
    expect(st.ess.deckComplete(d.id), isTrue);
    expect(st.ess.deckProgress(d.id), 1);
    expect(st.ess.kitProgress([d]), 1);
    st.ess.reset();
    expect(st.ess.deckComplete(d.id), isFalse);
  });

  for (final (tag, lang, w) in [('hi360', 'hi', 360.0), ('hi320', 'hi', 320.0), ('en360', 'en', 360.0)]) {
    testWidgets('$tag किट-पन्ना, Day खुलना-बंद, हरा डेक', (t) async {
      t.view.physicalSize = Size(w * 3, 800 * 3);
      t.view.devicePixelRatio = 3;
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final st = await seeded(t, lang: lang);
      st.profile.level = StudentLevel.beginner.name;
      await t.runAsync(() => st.repo.essentials('sipahi'));
      final cat = st.repo.essentialsIfLoaded('sipahi');
      final day1 = cat.plan.first.deckIds.map(cat.deck).whereType<EssDeck>().toList();
      expect(day1.length, greaterThanOrEqualTo(2));
      // पहला डेक पूरा, दूसरे के 1 काम
      for (final b in [1, 2, 4]) {
        st.ess.markStep(day1[0].id, b);
      }
      st.ess.markStep(day1[1].id, EssentialsStore.stepFlash);

      await t.pumpWidget(app(st, const EssentialsScreen(exam: 'sipahi')));
      await settle(t);
      expect(find.byKey(ValueKey('plan_day_${cat.plan.first.days}')), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsWidgets); // पूरे डेक की हरी ✔
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ess_steps/${tag}_plan_open.png'));
      // Day 1 का शीर्षक छूकर बंद → उसके डेक-चिप ग़ायब
      final chip = find.text(day1[0].title(lang));
      expect(chip, findsOneWidget);
      await t.tap(find.descendant(of: find.byKey(ValueKey('plan_day_${cat.plan.first.days}')), matching: find.byType(GestureDetector)).first);
      await settle(t);
      expect(chip, findsNothing);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ess_steps/${tag}_plan_closed.png'));

      await t.pumpWidget(app(st, KitScreen(exam: 'sipahi', kitId: day1[0].kit)));
      await settle(t);
      expect(find.byKey(ValueKey('deck_dot_${day1[0].id}')), findsOneWidget);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ess_steps/${tag}_kit.png'));

      await t.pumpWidget(app(st, DeckScreen(exam: 'sipahi', deckId: day1[1].id)));
      await settle(t);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/ess_steps/${tag}_deck_partial.png'));
      expect(t.takeException(), isNull);
    });
  }
}
