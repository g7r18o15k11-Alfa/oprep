// ख) सेल्फ़ स्टडी रूम · ब्रेक ज़ोन · "सिक्के कहाँ लगाएँ" — निदेशक-फ़ीडबैक APK v0.5.0 (19 दिसं 2026)।
// बग: "पढ़ाई शुरू करें" के बाद स्टॉप-वॉच का सेकंड/मिली-सेकंड रुका रहता था, रोकें/शुरू करें का कोई असर नहीं दिखता था।
// असली कारण: कमरे की घड़ी RoomSession.studiedSec दिखाती थी = StudyTracker का पढ़ाई-समय, जो सिर्फ़ तब बढ़ता है जब
// नोट्स/वन-लाइनर/क्विज़ (StudyZone) खुला हो और फ़ोन छुआ जा रहा हो — कमरे के टैब पर (जहाँ घड़ी है) zones = 0, इसलिए
// सेकंड कभी नहीं बढ़ता था, और सौवाँ हिस्सा भी `tracker.counting` पर टिका था। अब घड़ी = RoomSession.clockMs (असली
// बीता समय − रुकावटें − 2 मिनट से लंबा "बाहर")। सिक्के पहले की तरह सिर्फ़ असली पढ़ाई से।
// golden: flutter test --update-goldens test/room_b_test.dart → test/goldens/roomB/
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/screens/coins_hub.dart';
import 'package:oprep/screens/room.dart';
import 'package:oprep/widgets/study_zone.dart';
import 'package:oprep_breakzone/oprep_breakzone.dart' show BreakZoneScreen;

import 'screens_test.dart' show seeded, app, settle, teardown;

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  final mukta = FontLoader('Mukta')
    ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf'));
  await mukta.load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
}

void _phone(WidgetTester t, {double w = 360, double h = 640, bool still = true}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: still);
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
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/roomB/$name.png'));
}

Future<void> _room(WidgetTester t, AppState st) async {
  await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: RoomTab()))));
  await settle(t);
}

/// fake time: ऐप की घड़ी (Clock) और test की घड़ी दोनों साथ आगे
Future<void> _tick(WidgetTester t, AppState st, Duration d) async {
  st.clock.advance(d);
  await t.pump(d);
}

String _main(WidgetTester t) => t.widget<Text>(find.descendant(of: find.byKey(const ValueKey('room_digits')), matching: find.byKey(const ValueKey('study_clock_main')))).data!;
String _cs(WidgetTester t) => t.widget<Text>(find.descendant(of: find.byKey(const ValueKey('room_digits')), matching: find.byKey(const ValueKey('study_clock_cs')))).data!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });

  group('बग: स्टॉप-वॉच चलती है, रोकें पर रुकती है, फिर चलती है (कमरे के टैब पर, बिना नोट्स खोले)', () {
    for (final still in [false, true]) {
      testWidgets('सेकंड + सौवाँ हिस्सा (कम-एनिमेशन: $still)', (t) async {
        _phone(t, h: 1200, still: still);
        final st = await seeded(t);
        await _room(t, st);
        expect(_main(t), '00:00');
        // "पढ़ाई शुरू करें" दबाया — कोई पढ़ाई-स्क्रीन खुली हो तो लौट आएँ (बग वाली हालत: घड़ी कमरे में, StudyZone बंद)
        await t.tap(find.byKey(const ValueKey('room_start')));
        await settle(t);
        final nav = t.state<NavigatorState>(find.byType(Navigator).first);
        if (nav.canPop()) {
          nav.pop();
          await settle(t);
        }
        expect(st.room.active, isTrue);
        expect(st.tracker.inZone, isFalse, reason: 'कमरे के टैब पर कोई StudyZone नहीं');
        final s0 = st.room.clockSec;
        final studied0 = st.room.studiedSec;
        await _tick(t, st, const Duration(milliseconds: 250));
        final csA = _cs(t);
        await _tick(t, st, const Duration(milliseconds: 330));
        expect(_cs(t), isNot(csA), reason: 'सौवाँ हिस्सा चलता है');
        await _tick(t, st, const Duration(seconds: 3));
        expect(st.room.clockSec, greaterThanOrEqualTo(s0 + 3));
        expect(_main(t), StudyClock.ms(st.room.clockSec), reason: 'सेकंड बढ़ा और दिखा');
        expect(st.room.studiedSec, studied0, reason: 'सिक्कों वाला पढ़ाई-समय नहीं बढ़ा (नोट्स नहीं खुले)');
        // रोकें → अंक जमे
        await t.ensureVisible(find.byKey(const ValueKey('room_pause')));
        await t.tap(find.byKey(const ValueKey('room_pause')));
        await t.pump();
        expect(st.room.paused, isTrue);
        final frozen = '${_main(t)}${_cs(t)}';
        await _tick(t, st, const Duration(seconds: 5));
        expect('${_main(t)}${_cs(t)}', frozen, reason: 'रुकी घड़ी नहीं बढ़ती');
        // जारी रखें → फिर चले, रुका समय नहीं जुड़ा
        final before = st.room.clockMs;
        await t.tap(find.byKey(const ValueKey('room_start')));
        await t.pump();
        expect(st.room.paused, isFalse);
        await _tick(t, st, const Duration(seconds: 2, milliseconds: 120));
        expect(st.room.clockMs - before, inInclusiveRange(2100, 2200));
        expect(_main(t), StudyClock.ms(st.room.clockSec));
        await teardown(t);
      });
    }

    testWidgets('लक्ष्य पूरा → tickClock से सार + मिशन; बाहर 3 मिनट घड़ी में नहीं', (t) async {
      _phone(t);
      final st = await seeded(t);
      st.progress.doneByDay.clear();
      st.room.start(25 * 60);
      st.clock.advance(const Duration(minutes: 10));
      st.room.markAway();
      st.clock.advance(const Duration(minutes: 3));
      st.room.returned();
      expect(st.room.clockSec, 10 * 60, reason: '3 मिनट बाहर (🟡) घड़ी में नहीं');
      st.clock.advance(const Duration(seconds: 90));
      st.room.markAway();
      st.room.returned(); // 0 सेकंड बाहर
      expect(st.room.clockSec, 11 * 60 + 30);
      st.clock.advance(const Duration(minutes: 14));
      st.room.tickClock();
      expect(st.room.active, isFalse, reason: 'लक्ष्य पूरा → AppState ने सार बनाया');
      expect(st.room.lastSummary!.studiedSec, greaterThanOrEqualTo(25 * 60));
      expect(st.room.lastSummary!.reached, isTrue);
      expect(st.progress.doneToday('room'), isTrue);
      await teardown(t);
    });
  });

  testWidgets('पढ़ाई-स्क्रीन की हरी पट्टी = वही स्टॉप-वॉच (MM:SS.cc / लक्ष्य)', (t) async {
    _phone(t);
    final st = await seeded(t);
    st.room.start(50 * 60);
    await t.pumpWidget(app(st, const Scaffold(body: StudyZone(kind: 'notes', child: SizedBox.expand()))));
    await _tick(t, st, const Duration(seconds: 65));
    final banner = find.byKey(const ValueKey('room_banner'));
    expect(banner, findsOneWidget);
    expect(find.descendant(of: banner, matching: find.text('01:05')), findsOneWidget);
    expect(find.descendant(of: banner, matching: find.text('/ 50:00')), findsOneWidget);
    await teardown(t);
  });

  // ------------------------------------------------------------------ proof golden: hi360 · hi320 · en360
  for (final (lang, w) in [('hi', 360.0), ('hi', 320.0), ('en', 360.0)]) {
    final tag = '${lang}_${w.toInt()}';
    testWidgets('$tag रूम: चुनाव · चलती · रुकी', (t) async {
      _phone(t, w: w);
      final st = await seeded(t, lang: lang);
      await _room(t, st);
      expect(find.byKey(const ValueKey('room_step1')), findsOneWidget);
      expect(find.text(st.s.t('rmB_pick_h')), findsOneWidget);
      await _shot(t, '${tag}_room_pick');
      st.room.start(50 * 60);
      await settle(t);
      await _tick(t, st, const Duration(minutes: 12, seconds: 34, milliseconds: 560));
      await _shot(t, '${tag}_room_running');
      await t.tap(find.byKey(const ValueKey('room_pause')));
      await _shot(t, '${tag}_room_paused');
      await t.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await _shot(t, '${tag}_room_bottom');
      await teardown(t);
    });

    testWidgets('$tag ब्रेक ज़ोन (कोई संगीत नहीं)', (t) async {
      _phone(t, w: w);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, BreakZoneScreen(lang: lang, onBackToStudy: () {}, seed: 4))); // seed: हर बार वही पहेली (golden)
      await _shot(t, '${tag}_break');
      expect(find.byType(Slider), findsNothing);
      await teardown(t);
    });

    testWidgets('$tag सिक्के कहाँ लगाएँ', (t) async {
      _phone(t, w: w);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, const CoinsHubScreen()));
      await _shot(t, '${tag}_hub');
      await t.drag(find.byType(Scrollable).first, const Offset(0, -520));
      await _shot(t, '${tag}_hub_2');
      await teardown(t);
    });
  }
}
