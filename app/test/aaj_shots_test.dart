// "आज" क्षेत्र के proof-शॉट (निदेशक-फ़ीडबैक 19 दिसं 2026): आज का पन्ना, करंट अफ़ेयर्स (+ सब-पन्ने), आज का पेपर।
// hi 360×640, hi 320×640, en 360×640। चलाएँ: flutter test --update-goldens test/aaj_shots_test.dart
// आउटपुट: test/goldens/aaj/
import 'package:oprep_style/oprep_style.dart' show Duo;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/screens/current_affairs.dart';
import 'package:oprep/screens/home.dart';
import 'package:oprep/screens/launchers.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/today/today_tasks.dart' show AajMissionStrip;

import 'aaj_feedback_test.dart' show fonts;
import 'screens_test.dart' show seeded, app, settle, teardown;

void _phone(WidgetTester t, double w, double h) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _shot(WidgetTester t, String name) async {
  await settle(t);
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump();
  expect(t.takeException(), isNull, reason: 'no overflow in $name');
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/aaj/$name.png'));
}

const _sizes = [('hi', 360.0), ('hi', 320.0), ('en', 360.0)];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await fonts();
  });

  for (final (lang, w) in _sizes) {
    final tag = '$lang${w.toInt()}';

    testWidgets('$tag आज', (t) async {
      _phone(t, w, 640);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: TodayTab()))));
      await _shot(t, '${tag}_01_aaj');
      // नीचे: मिशन-सूची पूरी
      await t.drag(find.byType(ListView).first, const Offset(0, -420));
      await _shot(t, '${tag}_02_aaj_missions');
      // मिशन-पट्टियाँ पतली — दूसरा फ़ीडबैक (19 दिसं): ठोस रंग, नाम एक पंक्ति, ऊँचाई 46dp (बड़ा "चलो ▶" 32dp)
      for (final e in find.byType(AajMissionStrip).evaluate()) {
        expect(e.size!.height, lessThanOrEqualTo(60));
      }
      expect(find.byType(AajMissionStrip).evaluate().where((e) => e.size!.height <= AajMissionStrip.height + 6).length, greaterThanOrEqualTo(7));
      await teardown(t);
    });

    testWidgets('$tag करंट अफ़ेयर्स', (t) async {
      _phone(t, w, 640);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, const CurrentAffairsScreen()));
      await _shot(t, '${tag}_03_ca_cards');
      await t.tap(find.byKey(const ValueKey('ca_tab_1')));
      await _shot(t, '${tag}_04_ca_oneliners');
      await t.tap(find.byKey(const ValueKey('ca_tab_2')));
      await _shot(t, '${tag}_05_ca_mcq');
      await teardown(t);
    });

    testWidgets('$tag आज का पेपर', (t) async {
      _phone(t, w, 640);
      final st = await seeded(t, lang: lang);
      TestSpec? spec;
      await t.runAsync(() async => spec = await Launch.dailyPaper(st, 'sipahi'));
      await t.pumpWidget(app(st, TestScreen(spec: spec!)));
      await settle(t);
      t.state<TestScreenState>(find.byType(TestScreen)).select(1);
      await _shot(t, '${tag}_06_paper');
      // विषय: स्लाइड-पट्टी नहीं, ड्रॉप-डाउन (अभी वाला विषय दिखे) → नीचे से विषय-सूची → चुनते ही वहाँ
      final ts = t.state<TestScreenState>(find.byType(TestScreen));
      expect(find.byKey(const ValueKey('sec_0')), findsNothing);
      expect(find.descendant(of: find.byKey(const ValueKey('sec_dd')), matching: find.textContaining(sectionName(st, ts.sections[0].$1))), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('sec_dd')));
      await _shot(t, '${tag}_07_paper_subjects');
      expect(find.byKey(ValueKey('sec_${ts.sections.length - 1}')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('sec_1')));
      await settle(t);
      expect(ts.index, ts.sections[1].$2.first);
      expect(find.descendant(of: find.byKey(const ValueKey('sec_dd')), matching: find.textContaining(sectionName(st, ts.sections[1].$1))), findsOneWidget);
      // नीचे के बटन 44dp
      expect(t.getSize(find.byKey(const ValueKey('q_prev'))).height, Duo.simple ? 36 : 48);
      await teardown(t);
    });
  }
}
