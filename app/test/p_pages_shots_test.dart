// दौर 2 (P एजेंट, 20 दिसं 2026) — जाँच-रिपोर्ट #17–21 के "पुराने रूप" वाले पन्ने, नया रूप (proof PNG)।
// यह फ़ाइल पुराने कोड पर भी चलती है (PSHOT_DIR=p_before) ताकि पुराना/नया साथ-साथ दिखे। त्रुटि/ख़ाली के टेस्ट: p_states_test.dart
//
// बग: papers.dart:25, exam_info.dart:66, eligibility.dart:33, oneliners.dart:36, onboarding.dart:827 में
// `if (!snap.hasData) return Loading()` था — त्रुटि की कोई शाखा नहीं (सामग्री न खुले तो चक्र अनंत), और future `build` में
// बनता था (हर rebuild पर दोबारा)। अब साझा `AsyncBody` (widgets/page_kit.dart): लोडिंग / त्रुटि + "दोबारा कोशिश" / ख़ाली।
// ये टेस्ट पुराने कोड पर fail होते: टूटी info.json पर `exam_info_error` नहीं, केवल घूमता चक्र; ख़ाली पेपर/वन-लाइनर पर कोई
// संदेश नहीं (ख़ाली सूची / ख़ाली pager)।
//
// PNG: flutter test --update-goldens test/p_states_test.dart → test/goldens/p/  (PSHOT_DIR=before → goldens/p_before/)
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/screens/eligibility.dart';
import 'package:oprep/screens/exam_info.dart';
import 'package:oprep/screens/onboarding.dart' show ProfileEditScreen;
import 'package:oprep/screens/settings.dart';
import 'package:oprep_physical/oprep_physical.dart' show BmiScreen, PetExam, PetGender, BodyProfile, WeightEntry;
import 'package:oprep/screens/papers.dart';

import 'screens_test.dart' show seeded, app, settle, teardown;
import 'support/test_fonts.dart';

const _dir = String.fromEnvironment('PSHOT_DIR', defaultValue: '');
String get _out => Platform.environment['PSHOT_DIR'] ?? (_dir.isEmpty ? 'p' : _dir);

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
}

void _phone(WidgetTester t, {double w = 360, double h = 640}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _wait(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await settle(t);
  }
}

Future<void> _shot(WidgetTester t, String name) async {
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/$_out/$name.png'));
}

const _sizes = [('hi', 360.0, 'hi360'), ('hi', 320.0, 'hi320'), ('en', 360.0, 'en360')];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });

  // ---- (4) पुराने → नए पन्ने (proof PNG; PSHOT_DIR=p_before से पुराना रूप)
  for (final (lang, w, tag) in _sizes) {
    Future<AppState> full(WidgetTester t) async {
      _phone(t, w: w);
      return seeded(t, lang: lang);
    }

    testWidgets('पन्ने: सेटिंग ($tag)', (t) async {
      final st = await full(t);
      await t.pumpWidget(app(st, const SettingsScreen()));
      await _wait(t, 3);
      await _shot(t, 'settings_$tag');
      expect(t.takeException(), isNull);
      // नीचे तक
      await t.drag(find.byType(Scrollable).first, const Offset(0, -1400));
      await _wait(t, 2);
      await _shot(t, 'settings_bottom_$tag');
      // गोपनीयता (सेटिंग की पंक्ति से)
      final row = find.text(st.s.t('privacy_t'));
      await t.ensureVisible(row.first);
      await t.tap(row.first);
      await _wait(t, 4);
      await _shot(t, 'privacy_$tag');
      expect(t.takeException(), isNull);
      await teardown(t);
    });

    testWidgets('पन्ने: प्रोफ़ाइल-संपादन ($tag)', (t) async {
      final st = await full(t);
      await t.pumpWidget(app(st, const ProfileEditScreen()));
      await _wait(t, 3);
      await _shot(t, 'profile_$tag');
      await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await _wait(t, 2);
      await _shot(t, 'profile_mid_$tag');
      expect(t.takeException(), isNull);
      await teardown(t);
    });

    testWidgets('पन्ने: पेपर / परीक्षा-जानकारी / योग्यता ($tag)', (t) async {
      final st = await full(t);
      for (final (name, w) in [
        ('papers', const PapersScreen(exam: 'sipahi') as Widget),
        ('exam_info', const ExamInfoScreen(exam: 'sipahi')),
        ('elig', const EligibilityScreen()),
      ]) {
        await t.pumpWidget(app(st, w));
        await _wait(t, 3);
        await _shot(t, '${name}_$tag');
        expect(t.takeException(), isNull, reason: name);
        await t.pumpWidget(const SizedBox());
        await t.pump();
      }
      await teardown(t);
    });

    testWidgets('पन्ने: BMI ($tag)', (t) async {
      final st = await full(t);
      await t.pumpWidget(app(
          st,
          BmiScreen(
            exam: PetExam.sipahi,
            gender: PetGender.male,
            lang: lang,
            profile: const BodyProfile(heightCm: 168, ageYears: 21),
            weightLog: [WeightEntry(date: DateTime(2026, 10, 3), kg: 61), WeightEntry(date: DateTime(2026, 11, 4), kg: 60)],
            now: DateTime(2026, 12, 2),
          )));
      await _wait(t, 3);
      await _shot(t, 'bmi_$tag');
      expect(t.takeException(), isNull);
      await teardown(t);
    });
  }
}
