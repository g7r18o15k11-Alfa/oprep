// निदेशक (27 दिसं 2026): "आज" पन्ना कॉम्पैक्ट, एक ही सुनहरी पट्टी "आज का मिशन"; साइड पैनल चौड़ा, पतली पट्टियाँ, AI टीचर · Study Bot ·
// माइंड मैप एक पट्टी में। असली फ़ोन जैसा: 360×800, ऊपर 28 (घड़ी), नीचे 16 (gesture-पट्टी)।
import 'package:oprep_style/oprep_style.dart' show Duo;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart' show AppState;
import 'package:oprep/engine/mission.dart' show MissionItem;
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/today/today_tasks.dart';

import 'aaj_feedback_test.dart' show fonts;
import 'screens_test.dart' show seeded, app, settle, teardown;

void _phone(WidgetTester t, double w, double h, double font) {
  t.view.physicalSize = Size(w * 2, h * 2);
  t.view.devicePixelRatio = 2;
  t.view.padding = const FakeViewPadding(top: 56, bottom: 32);
  t.platformDispatcher.textScaleFactorTestValue = font;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
}

Finder _k(String k) => find.byKey(ValueKey(k));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await fonts();
  });
  tearDown(() => aajCalm = aajLineFills = true);

  Future<void> shot(WidgetTester t, String name) async {
    await settle(t);
    expect(t.takeException(), isNull, reason: name);
    await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/d27/$name.png'));
  }

  for (final (lang, w, h, font) in const [('hi', 360.0, 800.0, 1.0), ('en', 360.0, 800.0, 1.0), ('hi', 320.0, 640.0, 1.3)]) {
    final tag = '${lang}_${w.toInt()}';
    for (final calm in const [false, true]) {
      testWidgets('आज $tag ${calm ? 'शांत' : 'रंगीन'}', (t) async {
        aajCalm = calm;
        _phone(t, w, h, font);
        final st = await seeded(t, lang: lang);
        await t.pumpWidget(app(st, const HomeShell()));
        await shot(t, 'aaj_${calm ? 'B' : 'A'}_$tag');
        // एक ही सुनहरी पट्टी; शेल का अलग शीर्षक नहीं
        expect(_k('tab_title'), findsNothing);
        expect(_k('home_mission_head'), findsOneWidget);
        final list = t.getRect(_k('mission_list')), head = t.getRect(_k('home_mission_head'));
        expect(list.top - head.bottom, lessThanOrEqualTo(16));
        if (h == 800) {
          // बिना स्क्रोल: पूरी मिशन-सूची और "इस हफ़्ते के काम" की पट्टी
          expect(t.getRect(_k('week_head')).bottom, lessThanOrEqualTo(t.getRect(_k('nav_0')).top));
        }
        await teardown(t);
      });
    }

    for (final fills in const [true, false]) {
      testWidgets('आज, सबसे भरा दिन $tag ${fills ? 'भरती' : 'सादी'} रेखा', (t) async {
      aajLineFills = fills;
      _phone(t, w, h, font);
      final st = await seeded(t, lang: lang);
      AppState.debugMission = [for (final id in const ['news', 'ca', 'fix', 'ess', 'room', 'ol', 'quiz', 'paper']) MissionItem(id, const {'news': 1, 'ca': 1, 'ess': 6, 'ol': 25}[id] ?? 0, id == 'ol' ? 50 : id == 'ess' ? 20 : 1)];
      addTearDown(() => AppState.debugMission = null);
      await t.pumpWidget(app(st, const HomeShell()));
      await shot(t, 'aaj_full_${fills ? 'fill' : 'plain'}_$tag');
      // निदेशक (28 दिसं): रोज़ की सूची में केवल यही 8, कोई सुझाव-पट्टी नहीं
      expect(find.descendant(of: _k('mission_list'), matching: find.byType(AajMissionStrip)), findsNWidgets(8));
      expect(_k('mission_weak'), findsNothing);
      expect(_k('home_mission_count'), findsOneWidget);
      for (final m in AppState.debugMission!) {
        expect(_k('mission_${m.id}'), findsOneWidget, reason: m.id);
      }
      if (h == 800) expect(t.getRect(_k('week_head')).bottom, lessThanOrEqualTo(t.getRect(_k('nav_0')).top));
      await teardown(t);
    });
    }

    testWidgets('साइड पैनल $tag', (t) async {
      _phone(t, w, h, font);
      AppDrawer.resetSections();
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, const HomeShell()));
      await settle(t);
      await t.tap(_k('menu_button'));
      await shot(t, 'drawer_$tag');
      final panel = t.getRect(find.byType(AppDrawer));
      expect(panel.width / w, inInclusiveRange(.87, .91));
      expect(w - panel.right, greaterThanOrEqualTo(32)); // बाहर छूकर बंद करने की जगह
      final parts = [for (final k in ['dr_ai_teacher', 'dr_studybot', 'dr_mindmap']) t.getRect(_k(k))];
      for (final r in parts) {
        expect(r.width, closeTo(parts.first.width, .5));
        expect(r.top, parts.first.top);
        expect(r.height, Duo.simple ? 30 : 44);
      }
      await t.tapAt(Offset(w - 10, 300));
      await settle(t);
      expect(find.byType(AppDrawer), findsNothing);
      await teardown(t);
    });
  }
}
