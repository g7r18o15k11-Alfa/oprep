// v0.5.1 proof (क्षेत्र ग): OP Essentials का पूरा रास्ता — किट-सूची (शुरुआत-योजना "दिन 1–3…"), किट, डेक के तीन काम,
// पहाड़ा-तालिका, फ़्लैश कार्ड आगे/पीछे — hi 360, hi 320, en 360।
// चलाएँ: flutter test --update-goldens test/v051_ess_shots_test.dart   (PNG: test/goldens/v051/, gitignored)
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/essentials.dart';
import 'package:oprep/engine/leitner.dart';
import 'package:oprep/engine/qfilter.dart';
import 'package:oprep/screens/essentials.dart';

import 'screens_test.dart' show seeded, app, settle, teardown;
import 'support/test_fonts.dart';

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });

  for (final (tag, lang, w) in [('hi360', 'hi', 360.0), ('hi320', 'hi', 320.0), ('en360', 'en', 360.0)]) {
    testWidgets('$tag essentials', (t) async {
      t.view.physicalSize = Size(w * 3, 640 * 3);
      t.view.devicePixelRatio = 3;
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final st = await seeded(t, lang: lang);
      st.profile.level = StudentLevel.beginner.name;
      await t.runAsync(() => st.repo.essentials('sipahi'));
      final cat = st.repo.essentialsIfLoaded('sipahi');
      for (final d in cat.decksOf('maths').where((d) => d.level == KitLevel.beginner)) {
        for (final c in d.cards) {
          st.ess.cards[c.id] = const CardState(box: 2, streak: 2, due: 0, pakka: true, coined: true, seen: 2);
        }
      }
      Future<void> snap(String name, Widget w) async {
        await t.pumpWidget(app(st, w));
        await settle(t);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/v051/${tag}_$name.png'));
        expect(t.takeException(), isNull, reason: name);
      }

      await snap('20_OP_Essentials', const EssentialsScreen(exam: 'sipahi'));
      await t.drag(find.byType(ListView).first, const Offset(0, -900));
      await settle(t);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/v051/${tag}_21_OP_Essentials_नीचे.png'));
      await snap('22_किट_गणित', const KitScreen(exam: 'sipahi', kitId: 'maths'));
      await snap('23_डेक_1_से_10', const DeckScreen(exam: 'sipahi', deckId: 'maths-tables-1-10'));
      await snap('24_पहाड़े_तालिका', const LearnScreen(exam: 'sipahi', deckId: 'maths-tables-1-10'));
      await snap('25_फ़्लैश_कार्ड', const FlashcardScreen(exam: 'sipahi', deckId: 'maths-tables-1-10'));
      t.state<FlashcardScreenState>(find.byType(FlashcardScreen)).flip();
      await settle(t);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/v051/${tag}_26_फ़्लैश_कार्ड_पलटा.png'));
      await teardown(t);
    });
  }
}
