// फ़्लैश कार्ड बग (निदेशक, build 24, 21 दिसं): पलटने के बाद भी निचला बटन "उत्तर देखें" रहता था और "याद है / याद नहीं"
// नहीं आते थे। जड़-कारण: एनिमेशन चालू होने पर पलटने के दौरान बाहरी build() नहीं चलता था (केवल कार्ड का AnimatedBuilder)।
// पुराने tests "कम एनिमेशन" में चलते थे, जहाँ setState सीधे होता है — इसलिए बग पकड़ में नहीं आया।
// यहाँ एनिमेशन चालू (disableAnimations=false) रखकर जाँच। चलाएँ: flutter test test/ess_flash_flip_test.dart
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/screens/essentials.dart';

import 'screens_test.dart' show seeded, app, teardown;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
  });

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(360 * 3, 640 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  Future<void> anim(WidgetTester t, [int ms = 700]) async {
    await t.pump();
    await t.pump(Duration(milliseconds: ms));
    await t.pump(const Duration(milliseconds: 50));
  }

  for (final deck in ['science-vitamins']) {
    testWidgets('एनिमेशन चालू: कार्ड छूकर पलटने पर "याद है/याद नहीं" आते हैं, उत्तर देने पर अगला कार्ड ($deck)', (t) async {
      phone(t);
      final st = await seeded(t);
      await t.runAsync(() => st.repo.essentials('sipahi'));
      await t.pumpWidget(app(st, FlashcardScreen(exam: 'sipahi', deckId: deck)));
      await anim(t);
      expect(find.byKey(const ValueKey('ess_show')), findsOneWidget);
      expect(find.byKey(const ValueKey('ess_remembered')), findsNothing);
      await t.tap(find.byKey(const ValueKey('flashcard')));
      await anim(t);
      expect(find.byKey(const ValueKey('ess_show')), findsNothing, reason: 'पलटने के बाद "उत्तर देखें" नहीं रहना चाहिए');
      expect(find.byKey(const ValueKey('ess_remembered')), findsOneWidget);
      expect(find.byKey(const ValueKey('ess_forgot')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('ess_remembered')));
      await anim(t);
      expect(find.text('याद: 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('ess_show')), findsOneWidget, reason: 'अगला कार्ड सीधा-रुख़ (प्रश्न की ओर) होता है');
      await teardown(t);
    });

    testWidgets('एनिमेशन चालू: "उत्तर देखें" बटन से पलटना, फिर "याद नहीं" → अगला कार्ड, ख़त्म होने तक ($deck)', (t) async {
      phone(t);
      final st = await seeded(t);
      await t.runAsync(() => st.repo.essentials('sipahi'));
      await t.pumpWidget(app(st, FlashcardScreen(exam: 'sipahi', deckId: deck)));
      await anim(t);
      var guard = 0;
      while (find.byKey(const ValueKey('ess_show')).evaluate().isNotEmpty && guard++ < 40) {
        await t.tap(find.byKey(const ValueKey('ess_show')));
        await anim(t);
        expect(find.byKey(const ValueKey('ess_forgot')), findsOneWidget, reason: "कार्ड $guard");
        await t.tap(find.byKey(guard.isEven ? const ValueKey('ess_forgot') : const ValueKey('ess_remembered')));
        await anim(t);
      }
      expect(find.byKey(const ValueKey('ess_show')), findsNothing, reason: 'सारे कार्ड निपटे: सार-पन्ना');
      expect(guard, greaterThan(1));
      expect(t.takeException(), isNull);
      await teardown(t);
    });
  }
}
