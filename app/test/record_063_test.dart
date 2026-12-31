// रिकॉर्डिंग 0.6.3 (निदेशक, 27 दिसं 2026): छोटी रील / लंबा वीडियो, कैमरा डिब्बा, रिकॉर्डिंग बंद = खेल रुके (मुक़ाबले में नहीं)।
// चित्र: flutter test --update-goldens test/record_063_test.dart → test/goldens/r063/
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/record_prefs.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/screens/game_practice.dart';
import 'package:oprep/screens/record_flow.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/record_layer.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show SilentArcadeSound;

import 'screens_test.dart' show seeded, teardown;
import 'support/test_fonts.dart';

Finder k(String x) => find.byKey(ValueKey(x));
FakeRecorderPort get port => RecordingController.instance.port as FakeRecorderPort;
RecordingController get rc => RecordingController.instance;

void _phone(WidgetTester t, {double w = 360, double h = 800, double font = 1}) {
  t.view.physicalSize = Size(w * 2, h * 2);
  t.view.devicePixelRatio = 2;
  t.view.padding = const FakeViewPadding(top: 48);
  t.platformDispatcher.textScaleFactorTestValue = font;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(t.view.reset);
}

Widget _app(AppState st, Widget home) => AppScope(
      notifier: st,
      child: Builder(builder: (context) {
        AppScope.of(context);
        return MaterialApp(
          theme: buildTheme(),
          debugShowCheckedModeBanner: false,
          navigatorKey: navigatorKey,
          builder: (c, child) => RecordLayer(child: child!),
          home: home,
        );
      }),
    );

Future<void> _pump(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _shot(WidgetTester t, String n) async {
  await _pump(t, 4);
  expect(t.takeException(), isNull, reason: n);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/r063/$n.png'));
}

Future<void> _end(WidgetTester t) async {
  navigatorKey.currentState?.popUntil((r) => r.isFirst); // खेल अपने रास्ते से बंद हो, फिर पेड़ हटे
  await _pump(t);
  await teardown(t);
  await t.pump(const Duration(seconds: 12));
  rc.dispose();
}

/// असली MCQ खेल (challenge = दोस्त की चुनौती), रिकॉर्डिंग पहले प्रश्न से पहले चालू
Future<AppState> _game(WidgetTester t, {bool challenge = false, bool long = false, String lang = 'hi'}) async {
  final st = await seeded(t, lang: lang);
  late List<Question> qs;
  await t.runAsync(() async {
    final m = await st.repo.manifest('sipahi');
    qs = (await st.repo.topicQuestions('sipahi', m.topicById['history-1-1']!)).take(6).toList();
  });
  rc.prefs = RecordPrefs()..long = long;
  await t.pumpWidget(_app(st, const Scaffold(body: SizedBox.expand())));
  unawaited(openGamePractice(navigatorKey.currentContext!, TestSpec(kind: 'topic', exam: 'sipahi', title: 'x', questions: qs),
      sound: const SilentArcadeSound(), challenge: challenge, roundSize: challenge ? 6 : null, seed: challenge ? 7 : null));
  for (var i = 0; i < 40 && k('pr_start').evaluate().isEmpty; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await _pump(t, 1);
  }
  await rc.start(mode: RecMode.game, gameAudio: true, long: long);
  await t.tap(k('pr_start'));
  for (var i = 0; i < 80 && k('fall_opt_0').evaluate().isEmpty; i++) {
    await _pump(t, 1);
  }
  expect(k('fall_opt_0'), findsOneWidget);
  return st;
}

Future<Rect> _face(WidgetTester t) async => t.getRect(k('rec_bubble'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DateTime now;
  setUpAll(() async {
    FaceCam.enabled = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
  });
  setUp(() {
    now = DateTime(2026, 12, 27, 10);
    Speaker.instance = FakeSpeaker();
    RecordSession.instance = RecordSession();
    RecordSession.outroWait = (d) => const Duration(milliseconds: 300);
    RecordingController.blocked = false;
    RecordingController.instance = RecordingController(port: FakeRecorderPort(), now: () => now);
  });

  group('छोटी रील / लंबा वीडियो', () {
    test('लंबा: 3 या 10 मिनट पर नहीं रुकता; छोटा 3:00 पर रुकता है', () async {
      await rc.start(long: true);
      expect(port.calls.single, endsWith(':long'));
      now = now.add(const Duration(hours: 2, minutes: 5));
      rc.tick();
      expect((rc.recording, rc.warned, rc.elapsed), (true, false, 7500));
      expect(mmss(rc.elapsed), '2:05:00');
      await rc.stop();
      await Future<void>.delayed(Duration.zero);
      expect(rc.state, RecState.saved);
      rc.dismiss();
      port.calls.clear();
      await rc.start();
      expect(port.calls.single, 'start:mic=true:game=false:180');
      now = now.add(const Duration(seconds: 180));
      rc.tick();
      await Future<void>.delayed(Duration.zero);
      expect(port.calls, contains('stop'));
      rc.dispose();
    });

    test('फ़ोन आए / ऐप पीछे जाए: लंबा केवल रुके और वहीं से चले; छोटा सहेजा जाए', () async {
      await rc.start(long: true);
      now = now.add(const Duration(minutes: 20));
      rc.onAppPaused();
      await Future<void>.delayed(Duration.zero);
      expect((rc.recording, rc.paused, rc.pauseRequests.value), (true, true, true));
      now = now.add(const Duration(minutes: 7));
      await rc.resume();
      expect((rc.elapsed, rc.pauseRequests.value), (20 * 60, false));
      await rc.stop();
      await Future<void>.delayed(Duration.zero);
      rc.dismiss();
      port.calls.clear();
      await rc.start();
      rc.onAppPaused();
      await Future<void>.delayed(Duration.zero);
      expect(port.calls.last, 'stop');
      rc.dispose();
    });

    test('वीडियो अभी न बने पर रिकॉर्डिंग बची हो तो सच बताए', () async {
      await rc.start(long: true);
      port.autoStop(const RecordResult(ok: false, error: 'later', reason: 'error'));
      expect((rc.state, rc.error), (RecState.failed, 'rec_err_later'));
      rc.dispose();
    });

    for (final (lang, w, h, font) in [('hi', 360.0, 800.0, 1.0), ('en', 360.0, 800.0, 1.0), ('hi', 320.0, 640.0, 1.3), ('en', 320.0, 640.0, 1.3)]) {
      testWidgets('$lang ${w.round()}: दोनों चुनाव और उनके अपने विकल्प', (t) async {
        _phone(t, w: w, h: h, font: font);
        final st = await seeded(t, lang: lang);
        await t.pumpWidget(_app(st, const Scaffold(body: SizedBox.expand())));
        final done = prepareRecording(navigatorKey.currentContext!, RecMode.game);
        await _pump(t);
        expect(k('rs_short').hitTestable(), findsOneWidget);
        expect(k('rs_long').hitTestable(), findsOneWidget);
        expect(k('rec_go').hitTestable(), findsOneWidget);
        expect(k('rs_clock'), findsNothing);
        await _shot(t, 'sheet_short_${lang}_${w.round()}');
        await t.tap(k('rs_long'));
        await _pump(t, 3);
        expect(k('rs_clock'), findsOneWidget);
        expect(k('rs_room'), findsOneWidget);
        await _shot(t, 'sheet_long_${lang}_${w.round()}');
        await t.tap(k('rec_go'));
        await _pump(t);
        expect(await done, isTrue);
        expect(RecordStore(st).prefs.long, isTrue, reason: 'अगली बार याद');
        await _end(t);
      });
    }
  });

  for (final lang in ['hi', 'en']) {
    testWidgets('$lang: छूटी आवाज़ शेयर-पन्ने पर लिखी मिले, न छूटी हो तो कुछ नहीं', (t) async {
      _phone(t);
      final st = await seeded(t, lang: lang);
      for (final ms in [0, 4200]) {
        final r = RecordResult.from({'ok': true, 'gallery': 'content://1', 'seconds': 300, 'audioLostMs': ms});
        await t.pumpWidget(_app(st, RecordShareScreen(key: ValueKey(ms), result: r, mode: RecMode.app)));
        await _pump(t);
        expect(k('rs_audio_lost'), ms == 0 ? findsNothing : findsOneWidget);
      }
      expect(find.text(st.s.f('rs_audio_lost', {'n': '4'})), findsOneWidget);
      expect(t.takeException(), isNull);
      await _shot(t, 'share_lost_$lang');
      await _end(t);
    });
  }

  group('रिकॉर्डिंग बंद', () {
    testWidgets('अपना खेल: "बंद करें" छूते ही रुके, शेयर-पन्ने से लौटने पर रुका मिले', (t) async {
      _phone(t);
      await _game(t);
      await _shot(t, 'game_360');
      final f = rc.freeze.value;
      await t.tap(k('rec_stop'));
      await t.pump();
      expect(rc.freeze.value, greaterThan(f));
      expect(k('pause_held'), findsOneWidget);
      await _pump(t, 12);
      expect(k('rec_share_screen'), findsOneWidget);
      navigatorKey.currentState!.pop();
      await _pump(t);
      expect(k('pause_held').hitTestable(), findsOneWidget);
      await _shot(t, 'game_held_360');
      await t.tap(k('pause_go'));
      await _pump(t, 3);
      expect(k('pause_held'), findsNothing);
      await _end(t);
    });

    testWidgets('अपने-आप रुके (जगह कम / 3:00): खेल रुके', (t) async {
      _phone(t);
      await _game(t, long: true);
      port.autoStop(const RecordResult(ok: true, path: '/x.mp4', gallery: 'content://x/1', reason: 'space', seconds: 900));
      await _pump(t);
      navigatorKey.currentState!.pop();
      await _pump(t);
      expect(k('pause_held').hitTestable(), findsOneWidget);
      await _end(t);
    });

    testWidgets('दोस्त की चुनौती: घड़ी न रुके, अंत का पर्दा प्रश्न न ढके, शेयर बाद में', (t) async {
      _phone(t);
      await _game(t, challenge: true);
      await t.tap(k('rec_stop'));
      await t.pump();
      expect(RecordSession.instance.outro, isNull);
      expect(k('rec_outro_overlay'), findsNothing);
      await _pump(t);
      expect(rc.state, RecState.saved);
      expect(k('pause_held'), findsNothing);
      expect(k('fall_opt_0').hitTestable(), findsOneWidget, reason: 'खेल सामने और चालू');
      expect(k('rec_share_screen'), findsNothing);
      navigatorKey.currentState!.popUntil((r) => r.isFirst);
      await _pump(t, 12);
      expect(k('rec_share_screen'), findsOneWidget, reason: 'चुनौती के बाद शेयर मिले');
      await _end(t);
    });

    testWidgets('लाइव मैच / टेस्ट का पन्ना (holdShare): वही नियम', (t) async {
      _phone(t);
      final st = await seeded(t);
      await t.pumpWidget(_app(st, const Scaffold(body: Text('मैच'))));
      rc.holdShare();
      await rc.start(mode: RecMode.app);
      await _pump(t, 2);
      await t.tap(k('rec_stop'));
      await _pump(t, 3);
      expect((rc.state, RecordSession.instance.outro), (RecState.saved, null));
      expect(find.text(st.s.t('rec_share_after')), findsOneWidget);
      expect(k('rec_share_screen'), findsNothing);
      rc.releaseShare();
      await _pump(t);
      expect(k('rec_share_screen'), findsOneWidget);
      await _end(t);
    });
  });

  group('कैमरा डिब्बा', () {
    for (final (w, h, font) in [(360.0, 800.0, 1.0), (320.0, 640.0, 1.3)]) {
      testWidgets('${w.round()}: पट्टी में बैठा = खेल न ढके; एक ही उँगली से बाहर; "बंद करें" और नीचे की पट्टी कभी न ढकें', (t) async {
        _phone(t, w: w, h: h, font: font);
        await _game(t);
        final b0 = t.getRect(k('rec_bar'));
        final bar = Rect.fromLTRB(b0.left, b0.top, w, b0.bottom); // छोटे फ़ोन पर कैमरे की जगह पट्टी के बग़ल में है
        for (final x in ['rec_pause', 'rec_stop']) {
          expect(t.getRect(k(x)).overlaps(await _face(t)), isFalse, reason: x);
        }
        expect(bar.contains((await _face(t)).topLeft) && bar.contains((await _face(t)).bottomRight - const Offset(1, 1)), isTrue);
        expect(t.getRect(k('fall_opt_0')).overlaps(await _face(t)), isFalse);
        if (w == 320) await _shot(t, 'game_320');
        // एक ही उँगली: पट्टी से निकलकर बीच तक
        final g = await t.startGesture((await _face(t)).center);
        for (var i = 0; i < 12; i++) {
          await g.moveBy(Offset(-10, h / 40));
          await t.pump(const Duration(milliseconds: 16));
        }
        expect((await _face(t)).center.dy, greaterThan(h * .3), reason: 'बाहर आते ही उँगली न छूटे');
        await g.up();
        await _pump(t, 2);
        await _shot(t, 'face_free_${w.round()}');
        // सबसे बड़ा आकार, सबसे ऊपर और सबसे नीचे
        rc.scaleFace(faceScaleMax);
        for (final y in [.0, 1.0]) {
          rc.moveBubble(Offset(.9, y));
          await _pump(t, 2);
          final f = await _face(t);
          expect(f.overlaps(t.getRect(k('rec_bar'))), isFalse);
          expect(f.overlaps(t.getRect(k('rec_watermark'))), isFalse);
          expect(k('rec_stop').hitTestable(), findsOneWidget);
        }
        await _end(t);
      });
    }

    testWidgets('छूने पर आकार; ✕ से केवल कैमरा बंद; अगली बार जगह और आकार याद', (t) async {
      _phone(t);
      final st = await _game(t);
      await t.tap(k('rec_bubble'));
      await _pump(t, 2);
      expect(rc.prefs.faceShape, FaceShape.square);
      rc.moveBubble(const Offset(.3, .6));
      await _pump(t, 2);
      await t.tap(k('rec_face_x'));
      await _pump(t, 2);
      expect((rc.recording, rc.cameraOn), (true, false));
      expect(k('rec_bubble'), findsNothing);
      await t.tap(k('rec_stop'));
      await _pump(t, 12);
      final p = RecordStore(st).prefs;
      expect((p.faceShape, p.facePos), (FaceShape.square, (.3, .6)));
      await _end(t);
    });

    testWidgets('पूरे ऐप का वीडियो: कैमरा खोलने-बंद करने पर खिसकाई पट्टी अपनी जगह रहे', (t) async {
      _phone(t);
      final st = await seeded(t);
      await t.pumpWidget(_app(st, const Scaffold(body: SizedBox.expand())));
      await rc.start(mode: RecMode.app, long: true);
      await _pump(t, 2);
      await t.drag(k('rec_float_drag'), const Offset(30, -200));
      await _pump(t, 2);
      final at = t.getTopLeft(k('rec_float_drag'));
      await t.tap(k('rec_face_x'));
      await _pump(t, 2);
      expect(t.getTopLeft(k('rec_float_drag')), at);
      await _end(t);
    });
  });
}
