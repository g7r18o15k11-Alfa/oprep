// निदेशक (27 दिसं 2026): "फ़िज़िकल वाला पार्ट हमने एकदम दबा दिया … या तो हम इसके लिए अलग टैब बना दें नीचे"
// दौड़ वाली परीक्षा: नीचे "रैंक" की जगह "फ़िज़िकल"; रैंक प्रगति पन्ने में सबसे ऊपर। बाकी परीक्षा: जैसा था वैसा।
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/integrations.dart';
import 'package:oprep/screens/leaderboard.dart';
import 'package:oprep/screens/progress.dart';
import 'package:oprep/screens/shell.dart';

import 'screens_test.dart' show seeded, app, settle, teardown, loadImages;
import 'support/test_fonts.dart';

Finder _k(String k) => find.byKey(ValueKey(k));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('oprep/device'), (c) async => c.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
  });

  Future<AppState> open(WidgetTester t, {String exam = 'sipahi', String lang = 'hi', double w = 360, double font = 1}) async {
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    t.view.physicalSize = Size(w * 2, 1440);
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = font;
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    ProgressTab.tipsEnabled = false;
    addTearDown(() => ProgressTab.tipsEnabled = true);
    final st = await seeded(t, lang: lang);
    st.streakCelebrated = 1000;
    st.profile.exams = ['sipahi', 'ntpc'];
    st.currentExam = exam;
    await t.pumpWidget(app(st, const HomeShell()));
    await settle(t);
    return st;
  }

  Finder nav(String text) => find.descendant(of: find.byType(GameNavBar), matching: find.text(text));

  for (final (lang, w, font) in [('hi', 360.0, 1.0), ('hi', 320.0, 1.3), ('en', 320.0, 1.3)]) {
    testWidgets('$lang ${w.toInt()} x$font: दौड़ वाली परीक्षा में फ़िज़िकल टैब', (t) async {
      final st = await open(t, lang: lang, w: w, font: font);
      expect(nav(st.s.t('s7_nav_physical')), findsOneWidget);
      expect(nav(st.s.t('s7_nav_rank')), findsNothing);
      expect(find.byType(PhysicalScreen, skipOffstage: false), findsNothing, reason: 'छूने से पहले बनता नहीं');
      await t.tap(nav(st.s.t('s7_nav_physical')));
      await settle(t);
      expect(find.byType(PhysicalScreen), findsOneWidget);
      expect(t.takeException(), isNull);
      await loadImages(t);
      await settle(t);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/d27/physical_tab_${lang}_${w.toInt()}.png'));
      await teardown(t);
    });
  }

  testWidgets('रैंक प्रगति के सबसे ऊपर से; पीछे जाने पर प्रगति; नीचे "प्रगति" चुना', (t) async {
    final st = await open(t);
    final shell = t.state<HomeShellState>(find.byType(HomeShell));
    shell.setTab(4);
    await settle(t);
    await t.pump(const Duration(seconds: 9));
    await settle(t);
    await t.tap(_k('tile_rank'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await settle(t);
    await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/d27/physical_rank_row.png'));
    await t.tap(_k('pgd_go_rankrow'));
    await settle(t);
    expect(shell.index, 5);
    expect(find.byType(LeaderboardTab), findsOneWidget);
    expect(t.widget<GameNavBar>(find.byType(GameNavBar)).index, 4);
    await t.binding.handlePopRoute();
    await settle(t);
    expect(shell.index, 4);
    // परीक्षा बदली, जिसमें दौड़ नहीं: फ़िज़िकल खुला था तो "आज" पर
    shell.setTab(HomeShellState.physicalTab);
    await settle(t);
    st.setExam('ntpc');
    await settle(t);
    expect(shell.index, 0);
    expect(nav(st.s.t('s7_nav_rank')), findsOneWidget);
    expect(nav(st.s.t('s7_nav_physical')), findsNothing);
    expect(t.takeException(), isNull);
    await teardown(t);
  });
}
