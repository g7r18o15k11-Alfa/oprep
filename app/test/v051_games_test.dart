// v0.5.1 (निदेशक, APK v0.5.0 फ़ीडबैक, क्षेत्र ग — खेल): OP Essentials का फ़्लैश कार्ड संगीत + इफ़ेक्ट, तेज़ परीक्षा का
// तेज़ संगीत, डेक के तीन कम-ऊँचे कार्ड। चलाएँ: flutter test test/v051_games_test.dart
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/screens/arcade.dart' show gameTune;
import 'package:oprep/screens/arcade.dart' show musicPortOverride, resetGameMusic;
import 'package:oprep/screens/essentials.dart';
import 'package:oprep/screens/game_practice.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

import 'screens_test.dart' show seeded, app, settle, teardown;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
  });

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(360 * 3, 640 * 3);
    t.view.devicePixelRatio = 3;
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  testWidgets('फ़्लैश कार्ड: खुलते ही शांत एकाग्रता-संगीत, 🎵 से बंद (याद रहता है), पन्ना छोड़ते ही बंद', (t) async {
    phone(t);
    final st = await seeded(t);
    await t.runAsync(() => st.repo.essentials('sipahi'));
    final port = FakeMusicPort()..loaded.add(gameTune);
    musicPortOverride = port;
    resetGameMusic();
    addTearDown(() {
      musicPortOverride = null;
      resetGameMusic();
    });
    await t.pumpWidget(app(st, const FlashcardScreen(exam: 'sipahi', deckId: 'science-vitamins')));
    await settle(t);
    expect(port.calls.where((c) => c.startsWith('play:$gameTune')), isNotEmpty, reason: 'पहले फ़्लैश कार्ड में कोई संगीत नहीं था');
    await t.tap(find.byKey(const ValueKey('ess_music')));
    await t.pump();
    expect(port.calls.last, 'stop');
    expect(st.arcade.progress.studyMusicOn, isFalse);
    await t.tap(find.byKey(const ValueKey('ess_music')));
    await settle(t);
    expect(port.calls.where((c) => c.startsWith('play:$gameTune')).length, 2);
    await t.pumpWidget(const SizedBox());
    expect(port.calls.last, 'stop', reason: 'पन्ना छोड़ते ही रुके');
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('फ़्लैश कार्ड: पलटना, याद था → लड़ी, गिनती', (t) async {
    phone(t);
    final st = await seeded(t);
    await t.runAsync(() => st.repo.essentials('sipahi'));
    await t.pumpWidget(app(st, const FlashcardScreen(exam: 'sipahi', deckId: 'science-vitamins')));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('flashcard')));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('ess_remembered')));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('flashcard')));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('ess_remembered')));
    await settle(t);
    expect(find.text('लगातार 2'), findsOneWidget);
    expect(find.text('याद: 2'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('डेक: तीनों काम पतले कार्ड (≤ 64dp); "तेज़ परीक्षा" तेज़ संगीत (chase) के साथ खुलती है', (t) async {
    phone(t);
    final st = await seeded(t);
    await t.runAsync(() => st.repo.essentials('sipahi'));
    await t.pumpWidget(app(st, const DeckScreen(exam: 'sipahi', deckId: 'maths-tables-1-10')));
    await settle(t);
    for (final k in ['learn', 'flash', 'test']) {
      final h = t.getSize(find.byKey(ValueKey('deck_step_$k'))).height;
      expect(h, lessThanOrEqualTo(64), reason: '$k: कार्ड की ऊँचाई कम (पहले ≈ 70+)');
    }
    PracticeRequest? got;
    GamePractice.opener = (c, {required config, required request, openExamRunner}) async {
      got = request;
      return null;
    };
    addTearDown(() => GamePractice.opener = ArcadePractice.open);
    await t.tap(find.byKey(const ValueKey('deck_step_test')));
    await settle(t);
    expect(got?.musicStyle, MusicStyle.chase, reason: 'पहले तेज़ परीक्षा का संगीत skin-default था');
    await teardown(t);
  });
}
