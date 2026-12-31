// साइड पैनल → "ऐप के बारे में" (निदेशक, 30 दिसं 2026)। चलाएँ: flutter test --update-goldens test/app_info_screen_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_info.dart';
import 'package:oprep/core/theme_mode.dart';
import 'package:oprep/core/version.dart';
import 'package:oprep/screens/app_info_screen.dart';
import 'package:oprep/widgets/app_drawer.dart';

import 'screens_test.dart' show seeded, app, settle;
import 'support/test_fonts.dart';

void main() {
  setUpAll(loadAppFonts);

  test('सबसे ऊपर यही संस्करण; Play की नीति के शब्द नहीं', () {
    expect((appLog.first.$1, appLog.first.$2), (appVersion, appBuild), reason: 'app_info.dart में नए संस्करण की पंक्ति जोड़ें');
    final builds = [for (final e in appLog) e.$2];
    expect(builds, [...builds]..sort((a, b) => b - a));
    for (final e in appLog) {
      expect(e.$4, isNotEmpty);
      expect(DateTime.parse(e.$3).year, greaterThan(2025));
    }
    final all = [for (final e in appLog) ...e.$4, for (final f in appFeatures) ...[f.$1, ...f.$3]];
    for (final (hi, en) in all) {
      expect(hi.trim().isNotEmpty && en.trim().isNotEmpty, isTrue);
      expect(RegExp('[\u0900-\u097F]').hasMatch(en), isFalse, reason: en);
      expect(RegExp('apk|razorpay|upi|alfaacademy|download|डाउनलोड|http', caseSensitive: false).hasMatch('$hi $en'), isFalse, reason: hi);
    }
    // शीर्षक के नीचे का रास्ता: संस्करण हाथ से नहीं
    expect(RegExp(r'0\.\d+\.\d+').hasMatch(File('lib/screens/app_info_screen.dart').readAsStringSync()), isFalse);
  });

  for (final (look, lang, w, scale) in [('dark', 'hi', 360.0, 1.0), ('light', 'hi', 360.0, 1.0), ('white', 'en', 360.0, 1.0), ('dark', 'hi', 320.0, 1.3), ('white', 'en', 320.0, 1.3)]) {
    testWidgets('पट्टी से पन्ना: $look $lang $w ×$scale', (t) async {
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      t.view.physicalSize = Size(w * 2, 1500 * 2);
      t.view.devicePixelRatio = 2;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      AppDrawer.resetSections();
      final st = await seeded(t, lang: lang);
      st.setLook(look);
      final sc = GlobalKey<ScaffoldState>();
      await t.pumpWidget(LookScope(st: st, child: app(st, Scaffold(key: sc, drawer: const AppDrawer(), body: const SizedBox()))));
      await settle(t);
      sc.currentState!.openDrawer();
      await settle(t);
      final strip = find.byKey(const ValueKey('dr_appinfo'));
      await t.scrollUntilVisible(strip, 200, scrollable: find.descendant(of: find.byKey(const ValueKey('drawer_list')), matching: find.byType(Scrollable)).first);
      await settle(t);
      expect(find.descendant(of: strip, matching: find.text(appVersion)), findsOneWidget);
      expect(t.getTopLeft(strip).dy, lessThan(t.getTopLeft(find.byKey(const ValueKey('dr_about'))).dy));
      final n = '${look}_${lang}_${w.toInt()}';
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/appinfo/${n}_drawer.png'));
      await t.tap(strip);
      await settle(t);
      expect(find.byType(AppInfoScreen), findsOneWidget);
      expect(find.text(appVersionLabel), findsOneWidget);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/appinfo/${n}_page.png'));
      expect(t.takeException(), isNull);
      await t.binding.handlePopRoute();
      await settle(t);
      expect(find.byType(AppInfoScreen), findsNothing);
      st.setLook('dark');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    });
  }
}
