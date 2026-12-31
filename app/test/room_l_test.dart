// L) सेल्फ़ स्टडी रूम, दौर 2 (निदेशक 19 दिसं रात) — नया क्रम (विषय → क्या पढ़ेंगे → स्टॉप-वॉच), स्टार्ट · स्टॉप · एंड,
// ब्रेक ज़ोन/किताब-पंक्ति हटे, और ⚠ "जारी रखने के बाद घड़ी नहीं चलती"।
// असली कारण: कमरे का "स्टॉप/रुकी" हाल केवल कमरे के एक बटन से उलटता था — पर पढ़ने के रास्ते ("वहीं से जारी रखें"
// कड़ी, और रुकी घड़ी के नीचे दिखते नोट्स/वन-लाइनर/MCQ बटन) घड़ी को छूते ही नहीं थे: पढ़ाई "जारी" हो जाती, पर
// रूम की घड़ी (नोट्स के ऊपर भी वही) रुकी/बंद रहती। अब "अभी क्या पढ़ेंगे" का कोई भी बटन घड़ी चलाता है
// (बंद → शुरू, रुकी → फिर से)। नीचे: start → stop → resume → end चारों में समय fake clock से सही, टैब बदलकर और
// background से लौटकर भी।
// proof golden: flutter test --update-goldens test/room_l_test.dart → test/goldens/roomL/
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/main.dart' show OPrepApp;
import 'package:oprep/screens/notes.dart' show NotesScreen;
import 'package:oprep/screens/room.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/study_finder.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/study_zone.dart';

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
  await loadAppFonts(); // समीक्षा 13: सारे ऐप-फ़ॉन्ट (□ न आए)
}

void _phone(WidgetTester t, {double w = 360, double h = 640, bool still = true}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: still);
}

/// fake time: ऐप की घड़ी (Clock) और test की घड़ी साथ आगे
Future<void> _tick(WidgetTester t, AppState st, Duration d) async {
  st.clock.advance(d);
  await t.pump(d);
}

/// किसी घड़ी के अंक 'MM:SS.mmm'
String _clock(WidgetTester t, Finder of) {
  final main = t.widget<Text>(find.descendant(of: of, matching: find.byKey(const ValueKey('study_clock_main')))).data!;
  final cs = t.widget<Text>(find.descendant(of: of, matching: find.byKey(const ValueKey('study_clock_cs')))).data!;
  return '$main$cs';
}

String _room(WidgetTester t) => _clock(t, find.byKey(const ValueKey('room_digits')));

bool _enabled(WidgetTester t, String key) => t.widget<Semantics>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Semantics)).first).properties.enabled!;

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(ValueKey(key)));
  await t.tap(find.byKey(ValueKey(key)));
  await t.pump();
}

void _lifecycle(WidgetTester t, List<AppLifecycleState> states) {
  for (final s in states) {
    t.binding.handleAppLifecycleStateChanged(s);
  }
}

const _bg = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
const _fg = [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed];

/// चुना टॉपिक: sipahi · जीव विज्ञान · bio-1-1 (नोट्स, वन-लाइनर, MCQ तीनों हैं)
void _pickBio(AppState st) => st.setStudyFinder('sipahi', const FinderSel(sub: 'bio', chapter: 'bio-1', topic: 'bio-1-1').toJson());

Future<void> _shot(WidgetTester t, String name) async {
  await settle(t);
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump();
  expect(t.takeException(), isNull, reason: 'no overflow in $name');
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/roomL/$name.png'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });

  group('स्टॉप-वॉच: स्टार्ट → स्टॉप → फिर स्टार्ट (resume) → एंड', () {
    for (final still in [false, true]) {
      testWidgets('चारों क़दम पर समय सही, एंड = सार + घड़ी शून्य (कम-एनिमेशन: $still)', (t) async {
        _phone(t, h: 1200, still: still);
        final st = await seeded(t);
        st.progress.doneByDay.clear();
        await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: RoomTab()))));
        await settle(t);
        expect(_room(t), '00:00.000');
        expect(_enabled(t, 'room_start'), isTrue);
        expect(_enabled(t, 'room_pause'), isFalse, reason: 'बंद घड़ी: स्टॉप बेअसर');
        expect(_enabled(t, 'room_finish'), isFalse);
        expect(find.byKey(const ValueKey('room_reset')), findsNothing, reason: 'रीसेट बटन नहीं');

        // 1. स्टार्ट
        await _tap(t, 'room_start');
        expect(st.room.active, isTrue);
        expect(find.byType(NotesScreen), findsNothing, reason: 'स्टार्ट सिर्फ़ घड़ी चलाता है');
        await _tick(t, st, const Duration(seconds: 7, milliseconds: 250));
        expect(_room(t), '00:07.250');
        expect(_enabled(t, 'room_start'), isFalse);

        // 2. स्टॉप — अंक जमे
        await _tap(t, 'room_pause');
        expect(st.room.paused, isTrue);
        await _tick(t, st, const Duration(seconds: 5));
        expect(_room(t), '00:07.250', reason: 'रुकी घड़ी नहीं बढ़ती');
        expect(_enabled(t, 'room_start'), isTrue);

        // 3. फिर स्टार्ट (resume) — वहीं से चले, रुका समय नहीं जुड़ा
        await _tap(t, 'room_start');
        expect(st.room.paused, isFalse);
        await _tick(t, st, const Duration(seconds: 3, milliseconds: 500));
        expect(_room(t), '00:10.750', reason: 'resume के बाद घड़ी चलती है');
        await _tick(t, st, const Duration(milliseconds: 133));
        expect(_room(t), '00:10.883', reason: 'मिली-सेकंड भी');

        // 4. एंड — सार (10 सेकंड), फिर घड़ी अपने-आप शून्य
        await _tap(t, 'room_finish');
        await settle(t);
        expect(find.byKey(const ValueKey('room_summary')), findsOneWidget);
        expect(st.room.active, isFalse);
        expect(st.room.lastSummary?.studiedSec ?? 10, 10);
        await t.tap(find.byKey(const ValueKey('room_next')));
        await settle(t);
        expect(_room(t), '00:00.000', reason: 'एंड के बाद अपने-आप रीसेट');
        expect(st.room.lastSummary, isNull);
        expect(_enabled(t, 'room_start'), isTrue);
        await teardown(t);
      });
    }

    testWidgets('टैब बदलकर लौटने और background से लौटने पर भी (चलती और रुकी दोनों)', (t) async {
      _phone(t, h: 1400);
      final st = await seeded(t);
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await settle(t);
      final shell = t.state<HomeShellState>(find.byType(HomeShell));
      shell.setTab(2);
      await settle(t);
      await _tap(t, 'room_start');
      await _tick(t, st, const Duration(seconds: 3));
      // दूसरा टैब 4 सेकंड → लौटे: घड़ी चलती रही
      shell.setTab(0);
      await _tick(t, st, const Duration(seconds: 4));
      shell.setTab(2);
      await _tick(t, st, const Duration(milliseconds: 500));
      expect(_room(t), '00:07.500');
      // चलती घड़ी, 1 मिनट background (≤2 मिनट = पूरा गिना)
      _lifecycle(t, _bg);
      st.clock.advance(const Duration(minutes: 1));
      _lifecycle(t, _fg);
      await _tick(t, st, const Duration(milliseconds: 500));
      expect(_room(t), '01:08.000');
      // स्टॉप → 10 मिनट background → लौटे: अब भी रुकी, सत्र ख़त्म नहीं हुआ
      await _tap(t, 'room_pause');
      _lifecycle(t, _bg);
      st.clock.advance(const Duration(minutes: 10));
      _lifecycle(t, _fg);
      await _tick(t, st, const Duration(seconds: 1));
      expect(st.room.active, isTrue);
      expect(st.room.paused, isTrue);
      expect(_room(t), '01:08.000');
      // रुकी हालत में टैब बदला, लौटे, फिर स्टार्ट
      shell.setTab(4);
      await _tick(t, st, const Duration(seconds: 2));
      shell.setTab(2);
      await settle(t);
      st.clock.advance(const Duration(milliseconds: 720)); // settle का समय नहीं गिनना — सिर्फ़ ऐप-घड़ी
      await _tap(t, 'room_start');
      await _tick(t, st, const Duration(seconds: 2, milliseconds: 250));
      expect(st.room.clockMs, 68000 + 2250);
      expect(_room(t), '01:10.250');
      // एंड
      await _tap(t, 'room_finish');
      await settle(t);
      expect(find.byKey(const ValueKey('room_summary')), findsOneWidget);
      expect(st.room.active, isFalse);
      await teardown(t);
    });
  });

  group('बग का असली कारण: पढ़ने का रास्ता रुकी/बंद घड़ी को नहीं चलाता था', () {
    testWidgets('रुकी घड़ी + "नोट्स पढ़ें" → घड़ी फिर चलती है, नोट्स के ऊपर भी', (t) async {
      _phone(t, h: 1400);
      final st = await seeded(t);
      _pickBio(st);
      await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: RoomTab()))));
      await settle(t);
      await _tap(t, 'room_start');
      await _tick(t, st, const Duration(seconds: 5));
      await _tap(t, 'room_pause');
      expect(st.room.paused, isTrue);
      await _tick(t, st, const Duration(seconds: 30));
      // पढ़ाई "जारी" — कमरे के "अभी क्या पढ़ेंगे" से नोट्स (पहले: घड़ी रुकी ही रहती थी)
      await t.tap(find.descendant(of: find.byKey(const ValueKey('room_actions')), matching: find.byKey(const ValueKey('study_go_notes'))));
      await settle(t);
      expect(find.byType(NotesScreen), findsOneWidget);
      expect(st.room.paused, isFalse, reason: 'पढ़ने गए = घड़ी फिर चली');
      final before = st.room.clockMs;
      expect(before, inInclusiveRange(5000, 5800), reason: 'रुका आधा मिनट नहीं जुड़ा');
      await _tick(t, st, const Duration(seconds: 3));
      expect(st.room.clockMs - before, 3000);
      expect(_clock(t, find.byKey(const ValueKey('room_banner'))), StudyClock.full(st.room.clockMs));
      await teardown(t);
    });

    testWidgets('बंद घड़ी + "वन-लाइनर दोहराएँ" → घड़ी अपने-आप शुरू (चुने लक्ष्य से)', (t) async {
      _phone(t, h: 1400);
      final st = await seeded(t);
      _pickBio(st);
      await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: RoomTab()))));
      await settle(t);
      expect(st.room.active, isFalse);
      await t.tap(find.descendant(of: find.byKey(const ValueKey('room_actions')), matching: find.byKey(const ValueKey('study_go_ol'))));
      await settle(t);
      expect(st.room.active, isTrue);
      expect(st.room.goalSec, 50 * 60);
      expect(st.studyFinder['sipahi']?['kind'], 'ol');
      await teardown(t);
    });
  });

  testWidgets('लक्ष्य पंक्ति छूकर बदलें (बंद घड़ी), चलती में नहीं; ब्रेक ज़ोन / किताब-पंक्ति नहीं', (t) async {
    _phone(t, h: 1400);
    final st = await seeded(t);
    await t.pumpWidget(app(st, const Scaffold(body: SafeArea(child: RoomTab()))));
    await settle(t);
    for (final k in ['room_break', 'room_self_row', 'room_reset', 'room_choice']) {
      expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
    }
    await _tap(t, 'room_goal');
    await settle(t);
    await t.tap(find.byKey(const ValueKey('room_min_25')));
    await settle(t);
    expect(find.text(st.s.f('rmL_goal', {'t': fmtHM(st, 25 * 60), 'p': 0})), findsOneWidget);
    await _tap(t, 'room_start');
    expect(st.room.goalSec, 25 * 60);
    await _tap(t, 'room_goal');
    await settle(t);
    expect(find.byKey(const ValueKey('room_min_25')), findsNothing, reason: 'चलती घड़ी का लक्ष्य नहीं बदलता');
    await teardown(t);
  });

  // ------------------------------------------------------------------ proof (360×640, 320×640, en 360, 360×800)
  for (final (lang, w, h) in [('hi', 360.0, 640.0), ('hi', 320.0, 640.0), ('en', 360.0, 640.0), ('hi', 360.0, 800.0)]) {
    final tag = '${lang}_${w.toInt()}x${h.toInt()}';
    testWidgets('$tag proof: शुरुआत · टॉपिक चुना · चलती · रुकी · एंड-सार', (t) async {
      _phone(t, w: w, h: h);
      final st = await seeded(t, lang: lang);
      st.setStudyFinder('sipahi', const FinderSel().toJson());
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await settle(t);
      t.state<HomeShellState>(find.byType(HomeShell)).setTab(2);
      await _shot(t, '${tag}_1_start');
      final list = find.descendant(of: find.byType(RoomTab), matching: find.byType(Scrollable)).first;
      _pickBio(st);
      await settle(t);
      await t.drag(list, const Offset(0, -160));
      await _shot(t, '${tag}_2_topic');
      st.clock.advance(const Duration(seconds: 5)); // fixture के सिक्के घड़ी से पहले के (सार में न गिनें)
      st.room.start(50 * 60);
      await settle(t);
      await _tick(t, st, const Duration(minutes: 12, seconds: 34, milliseconds: 567));
      await t.drag(list, const Offset(0, -600));
      await _shot(t, '${tag}_3_running');
      await t.tap(find.byKey(const ValueKey('room_pause')));
      await _shot(t, '${tag}_4_paused');
      st.coins.earn('study', 24, popup: false);
      await t.tap(find.byKey(const ValueKey('room_finish')));
      await _shot(t, '${tag}_5_end');
      await t.tap(find.byKey(const ValueKey('room_next')));
      await _shot(t, '${tag}_6_reset');
      await teardown(t);
    });
  }
}
