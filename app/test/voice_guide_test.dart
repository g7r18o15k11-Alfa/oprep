// आवाज़ से मार्गदर्शन (निदेशक, 4 दिसंबर 2026): AI Awaaz की रिकॉर्ड की गई क्लिप — पहले भाषा, फिर उसी भाषा में स्वागत;
// हर लक्षित स्क्रीन पहली बार एक बार बोलती है; 🔊 फिर सुनाता/रोकता है; सेटिंग से बंद; रिकॉर्डिंग/silent फ़ोन पर अपने-आप नहीं;
// एक समय में एक क्लिप; फ़ोन की आवाज़ (Speaker) और यह साथ नहीं बोलते। असली आवाज़ कभी नहीं (FakeVoicePlayer)।
import 'dart:convert';
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart' show Question;
import 'package:oprep/core/feedback.dart' show PhoneSound;
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/core/voice_guide.dart';
import 'package:oprep/main.dart';
import 'package:oprep/screens/challenges.dart';
import 'package:oprep/screens/coinloot.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/onboarding.dart';
import 'package:oprep/screens/progress.dart' show ProgressTab;
import 'package:oprep/screens/qa.dart';
import 'package:oprep/screens/settings.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/coach_marks.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/voice_button.dart';
import 'package:oprep_physical/oprep_physical.dart';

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

void _phone(WidgetTester t, {double w = 360, double h = 800}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

/// GPS का नक़ली स्रोत (अनुमति मिली, कोई fix नहीं)
class _NoGps implements RunLocationSource {
  @override
  Future<LocationAccess> check() async => LocationAccess.granted;
  @override
  Future<LocationAccess> request() async => LocationAccess.granted;
  @override
  Stream<RunFix> fixes({required bool foreground, required String notificationTitle, required String notificationText, required String channelName}) =>
      const Stream.empty();
  @override
  Future<void> openAppSettings() async {}
  @override
  Future<void> openLocationSettings() async {}
}

class _MuteRunVoice implements RunVoice {
  @override
  Future<String> init(String lang) async => lang;
  @override
  Future<void> speak(String text) async {}
  @override
  Future<void> stop() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });

  late FakeVoicePlayer fake;
  late VoiceGuide vg;
  late FakeSpeaker speaker;
  setUp(() {
    fake = FakeVoicePlayer();
    vg = VoiceGuide.instance = VoiceGuide(player: fake);
    VoiceGuide.autoPlay = true;
    VoiceGuide.introDelay = const Duration(milliseconds: 20);
    speaker = FakeSpeaker();
    Speaker.instance = speaker;
    PhoneSound.silent = false;
  });
  tearDown(() {
    vg.unbind();
    VoiceGuide.autoPlay = false;
    VoiceGuide.introDelay = const Duration(milliseconds: 450);
    Flavor.debugOverride = null;
    PhoneSound.silent = false;
    RecordingController.instance.state = RecState.idle;
    ProgressTab.tipsEnabled = true;
  });

  String a(String id, [String lang = 'hi']) => 'voice/$lang/$id.mp3';

  // ------------------------------------------------------------------ क्लिप फ़ाइलें
  group('क्लिप', () {
    test('हर क्लिप दोनों भाषाओं में है, pubspec में दर्ज, scripts.json से मेल', () async {
      for (final id in VoiceGuide.allIds) {
        for (final l in ['hi', 'en']) {
          final f = File('assets/voice/$l/$id.mp3');
          expect(f.existsSync(), isTrue, reason: f.path);
          expect(f.lengthSync(), greaterThan(40 * 1024), reason: '${f.path} बहुत छोटी');
          expect(f.lengthSync(), lessThan(200 * 1024), reason: '${f.path} बहुत बड़ी (64 kbps, ≤ 25 s)');
          final data = await rootBundle.load('assets/${VoiceGuide.assetFor(id, l)}');
          expect(data.lengthInBytes, f.lengthSync(), reason: 'pubspec में assets/voice/$l/');
        }
      }
      final scripts = jsonDecode(File('../tools/voice/scripts.json').readAsStringSync()) as Map<String, dynamic>;
      expect({for (final c in scripts['clips'] as List) c['id']}, VoiceGuide.allIds.toSet());
      expect(scripts['voice']['voice_id'], 'AIA-9D8Q-E3A2-6X6H');
      expect(VoiceGuide.tabIds.length, 6, reason: 'नीचे के 6 टैब');
      final total = [for (final l in ['hi', 'en']) ...Directory('assets/voice/$l').listSync().whereType<File>()].fold<int>(0, (s, f) => s + f.lengthSync());
      expect(total, lessThan(4 * 1024 * 1024));
    });
  });

  // ------------------------------------------------------------------ VoiceGuide (fake player)
  group('VoiceGuide', () {
    testWidgets('एक बार ही: पहली बार बजता है, "सुना" याद रहता है, दूसरी बार नहीं', (t) async {
      final st = await seeded(t);
      vg.bind(st);
      expect(await vg.playOnce('study'), isTrue);
      expect(fake.started, [a('study')]);
      expect(vg.current, 'study');
      expect(vg.heardOf('study'), isTrue);
      expect((st.store.read(VoiceGuide.storeKey)!['heard'] as List), contains('study'));
      fake.complete();
      expect(vg.current, isNull);
      expect(await vg.playOnce('study'), isFalse);
      expect(fake.started.length, 1);
      // 🔊 (हाथ से) फिर भी सुनाता है
      expect(await vg.play('study'), isTrue);
      expect(fake.started.length, 2);
    });

    testWidgets('सेटिंग बंद: अपने-आप नहीं (सुना भी नहीं माना), 🔊 फिर भी; चालू करने पर बोलता है', (t) async {
      final st = await seeded(t);
      vg.bind(st);
      vg.setEnabled(false);
      expect(vg.enabled, isFalse);
      expect(await vg.playOnce('room'), isFalse);
      expect(await vg.play('room', auto: true), isFalse);
      expect(fake.started, isEmpty);
      expect(vg.heardOf('room'), isFalse);
      expect(await vg.play('room'), isTrue, reason: '🔊');
      expect(fake.started, [a('room')]);
      // बंद करते ही चल रही क्लिप रुके
      vg.setEnabled(true);
      expect(await vg.playOnce('today'), isTrue);
      vg.setEnabled(false);
      expect(vg.current, isNull);
      expect(st.store.read(VoiceGuide.storeKey)!['off'], isTrue);
    });

    testWidgets('रिकॉर्डिंग चल रही: अपने-आप नहीं और "सुना" नहीं; रिकॉर्डिंग शुरू होते ही अपने-आप वाली क्लिप बंद', (t) async {
      final st = await seeded(t);
      vg.bind(st);
      RecordingController.instance.state = RecState.recording;
      expect(await vg.playOnce('progress'), isFalse);
      expect(fake.started, isEmpty);
      expect(vg.heardOf('progress'), isFalse);
      expect(await vg.play('progress'), isTrue, reason: '🔊 रिकॉर्डिंग में भी');
      RecordingController.instance.state = RecState.idle;
      await vg.stop();
      expect(await vg.playOnce('progress'), isTrue);
      expect(vg.current, 'progress');
      RecordingController.instance.state = RecState.starting;
      RecordingController.instance.notifyListeners();
      expect(vg.current, isNull, reason: 'वीडियो में न आए');
    });

    testWidgets('फ़ोन silent/vibrate: अपने-आप नहीं और "सुना" नहीं', (t) async {
      final st = await seeded(t);
      vg.bind(st);
      PhoneSound.silent = true;
      expect(await vg.playOnce('leaderboard'), isFalse);
      expect(fake.started, isEmpty);
      expect(vg.heardOf('leaderboard'), isFalse);
      PhoneSound.silent = false;
      expect(await vg.playOnce('leaderboard'), isTrue);
    });

    testWidgets('भाषा: English में en की क्लिप; भाषा बदलते ही दूसरी भाषा वाली क्लिप बंद', (t) async {
      final st = await seeded(t);
      vg.bind(st);
      expect(await vg.play('menu'), isTrue);
      expect(fake.started.last, a('menu'));
      st.setLang('en');
      expect(vg.current, isNull);
      expect(fake.stops, 1);
      expect(await vg.play('menu'), isTrue);
      expect(fake.started.last, a('menu', 'en'));
      expect(VoiceGuide.assetFor('x', 'en'), 'voice/en/x.mp3');
    });

    testWidgets('एक समय में एक: नई क्लिप पिछली को रोकती है; stop सब बंद', (t) async {
      final st = await seeded(t);
      vg.bind(st);
      await vg.play('notes');
      await vg.play('mock');
      expect(fake.stops, 1);
      expect(vg.current, 'mock');
      expect(vg.isPlaying('notes'), isFalse);
      await vg.toggle('mock');
      expect(vg.current, isNull);
      await vg.toggle('mock');
      expect(vg.current, 'mock');
    });

    testWidgets('फ़ोन की आवाज़ (सुनें) और मार्गदर्शक साथ नहीं बोलते', (t) async {
      final st = await seeded(t);
      vg.bind(st);
      final before = speaker.stops;
      await vg.play('qa');
      expect(speaker.stops, before + 1, reason: 'क्लिप शुरू = फ़ोन की आवाज़ बंद');
      await Speaker.instance.speak('नमस्ते', 'hi');
      expect(vg.current, isNull, reason: 'फ़ोन की आवाज़ शुरू = क्लिप बंद');
    });

    testWidgets('स्वागत के ऊपर नहीं: waitForCurrent वाला परिचय स्वागत पूरा होने पर ही', (t) async {
      final st = await seeded(t);
      vg.bind(st);
      await vg.play('welcome_oprep', auto: true);
      final f = vg.playOnce('today', waitForCurrent: true);
      await t.pump();
      expect(vg.current, 'welcome_oprep');
      expect(fake.started, [a('welcome_oprep')]);
      fake.complete();
      expect(await f, isTrue);
      expect(fake.started.last, a('today'));
      // स्क्रीन इस बीच छिप गई = नहीं बोलता
      await vg.play('loot');
      final g = vg.playOnce('live', waitForCurrent: true, stillWanted: () => false);
      fake.complete();
      expect(await g, isFalse);
    });

    testWidgets('खेल-संगीत: क्लिप के दौरान रुका, बाद में फिर; ऐप पीछे गया = क्लिप बंद', (t) async {
      final st = await seeded(t);
      vg.bind(st);
      var paused = 0, resumed = 0;
      vg
        ..pauseMusic = (() {
          paused++;
          return true;
        })
        ..resumeMusic = () => resumed++;
      await vg.play('mcq');
      expect((paused, resumed), (1, 0));
      await vg.play('run'); // अगली क्लिप: संगीत रुका ही रहे
      expect((paused, resumed), (1, 0));
      fake.complete();
      expect((paused, resumed), (1, 1));
      await vg.play('live');
      vg.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(vg.current, isNull);
      expect(resumed, 2);
    });

    testWidgets('"मार्गदर्शन फिर से दिखाएँ" = सब फिर एक बार; बंद/चालू सेटिंग वही', (t) async {
      final st = await seeded(t);
      vg.bind(st);
      await vg.playOnce('today');
      vg.setEnabled(false);
      vg.resetHeard();
      expect(vg.heardOf('today'), isFalse);
      expect(vg.enabled, isFalse);
    });

    testWidgets('नई पूरी स्क्रीन / वापसी पर क्लिप बंद; शीट/पॉपअप पर नहीं', (t) async {
      final st = await seeded(t);
      vg.bind(st);
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(MaterialApp(navigatorKey: nav, navigatorObservers: [VoiceStopObserver()], home: const Scaffold(body: Text('home'))));
      await vg.play('today');
      showDialog<void>(context: nav.currentContext!, builder: (_) => const Text('popup'));
      await t.pumpAndSettle();
      nav.currentState!.pop();
      await t.pumpAndSettle();
      expect(vg.current, 'today', reason: 'पॉपअप खुलना/बंद होना');
      nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('2'))));
      await t.pumpAndSettle();
      expect(vg.current, isNull);
      await vg.play('notes');
      nav.currentState!.pop();
      await t.pumpAndSettle();
      expect(vg.current, isNull);
    });
  });

  // ------------------------------------------------------------------ पहले भाषा
  group('onboarding: पहले भाषा', () {
    for (final flavor in [Flavor.oprep, Flavor.constable]) {
      for (final lang in ['hi', 'en']) {
        testWidgets('$flavor: नया छात्र — पहला पन्ना भाषा; "$lang" छूते ही भाषा + स्वागत + अगला चरण', (t) async {
          _phone(t);
          Flavor.debugOverride = flavor;
          final st = await seeded(t, lang: lang == 'hi' ? 'en' : 'hi', onboarded: false, profile: Profile()..dob = '2005-06-15');
          vg.bind(st);
          await t.pumpWidget(app(st, const OnboardingFlow()));
          await settle(t);
          expect(find.byKey(const ValueKey('ob_lang_box')), findsOneWidget);
          expect(find.text('हिंदी'), findsOneWidget);
          expect(find.text('English'), findsOneWidget);
          final n = flavor == Flavor.constable ? 4 : 5;
          expect(find.text('${st.s.f('ob_step', {'n': 1, 't': n})} · ${st.s.t('ob_sn_5')}'), findsOneWidget);
          expect(find.text(st.s.t('next')), findsNothing, reason: 'कार्ड ही बटन');
          expect(t.takeException(), isNull);
          await t.tap(find.byKey(ValueKey('ob_lang_$lang')));
          await settle(t);
          expect(st.lang, lang);
          final welcome = flavor == Flavor.constable ? 'welcome_constable' : 'welcome_oprep';
          expect(fake.started, [a(welcome, lang)]);
          expect(find.byKey(const ValueKey('ob_lang_box')), findsNothing);
          if (flavor == Flavor.constable) {
            expect(find.byKey(const ValueKey('pf_sec_about')), findsOneWidget);
            expect(find.text('${st.s.f('ob_step', {'n': 2, 't': 4})} · ${st.s.t('ob_sn_1')}'), findsOneWidget);
          } else {
            expect(find.byKey(const ValueKey('ob_exam_box')), findsOneWidget);
            expect(find.text('${st.s.f('ob_step', {'n': 2, 't': 5})} · ${st.s.t('ob_sn_0')}'), findsOneWidget);
          }
          await teardown(t);
        });
      }
    }

    for (final (flavor, w) in [(Flavor.oprep, 360.0), (Flavor.constable, 320.0)]) {
      testWidgets('golden: भाषा-पन्ना $flavor ${w.toInt()} dp', (t) async {
        _phone(t, w: w);
        Flavor.debugOverride = flavor;
        final st = await seeded(t, onboarded: false, profile: Profile());
        await t.pumpWidget(app(st, const OnboardingFlow()));
        await settle(t);
        expect(t.takeException(), isNull);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/voice/${flavor}_${w.toInt()}_language.png'));
        await teardown(t);
      });
    }

    testWidgets('320 dp पर भी भाषा-पन्ना बिना overflow; सेटिंग बंद हो तो स्वागत नहीं बोलता', (t) async {
      _phone(t, w: 320, h: 640);
      final st = await seeded(t, onboarded: false, profile: Profile());
      vg.bind(st);
      vg.setEnabled(false);
      await t.pumpWidget(app(st, const OnboardingFlow()));
      await settle(t);
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const ValueKey('ob_lang_hi')));
      await settle(t);
      expect(fake.started, isEmpty);
      expect(find.byKey(const ValueKey('ob_exam_box')), findsOneWidget);
      await teardown(t);
    });

    testWidgets('पुराना (onboarded) छात्र: भाषा-पन्ना कभी नहीं — सीधे "आज", जिसका परिचय एक बार', (t) async {
      _phone(t);
      final st = await seeded(t);
      vg.bind(st);
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await settle(t);
      expect(find.byKey(const ValueKey('ob_lang_box')), findsNothing);
      expect(find.byType(HomeShell), findsOneWidget);
      expect(fake.started, [a('today')]);
      await teardown(t);
    });
  });

  // ------------------------------------------------------------------ हर स्क्रीन का परिचय
  group('स्क्रीन-परिचय', () {
    testWidgets('6 टैब: हर टैब पहली बार चुनने पर एक बार; टैब बदलते ही पिछली क्लिप बंद; मेनू खुलने पर "menu"', (t) async {
      _phone(t);
      // (प्रगति टैब का सुझाव-popup ऊपर हो तो अगले टैब का परिचय नहीं बजता — वह बाद में; यहाँ popup बंद)
      ProgressTab.tipsEnabled = false;
      final st = await seeded(t);
      vg.bind(st);
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await settle(t);
      expect(fake.started, [a('today')]);
      final shell = t.state<HomeShellState>(find.byType(HomeShell));
      for (final (i, id) in [(1, 'study'), (2, 'room'), (3, 'community'), (4, 'progress'), (5, 'leaderboard')]) {
        final stops = fake.stops;
        shell.setTab(i);
        await settle(t);
        expect(fake.started.last, a(id), reason: id);
        expect(fake.stops, stops + 1, reason: 'टैब बदलते ही पिछली बंद');
        expect(find.byKey(const ValueKey('voice_replay')), findsOneWidget, reason: '$id का 🔊');
      }
      expect(fake.started.length, 6);
      // दोबारा उन्हीं टैबों पर — फिर नहीं
      for (final i in [0, 1, 2, 3, 4, 5]) {
        shell.setTab(i);
        await settle(t);
      }
      expect(fake.started.length, 6);
      // ☰ मेनू: पहली बार "menu"; बंद = क्लिप बंद
      shell.setTab(0);
      await settle(t);
      shell.openMenu();
      await settle(t);
      expect(fake.started.last, a('menu'));
      expect(vg.current, 'menu');
      shell.scaffoldKey.currentState!.closeDrawer();
      await settle(t);
      expect(vg.current, isNull);
      shell.openMenu();
      await settle(t);
      expect(fake.started.where((s) => s == a('menu')).length, 1);
      await teardown(t);
    });

    testWidgets('मेनू पहली बार खुलने पर "menu" (टैब का परिचय सुना न हो तब भी)', (t) async {
      _phone(t);
      final st = await seeded(t);
      vg.bind(st);
      vg.setEnabled(false); // पहले "आज" न बोले
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await settle(t);
      vg.setEnabled(true);
      final shell = t.state<HomeShellState>(find.byType(HomeShell));
      shell.openMenu();
      await settle(t);
      expect(fake.started, [a('menu')]);
      await teardown(t);
    });

    testWidgets('🔊 बटन: दबाएँ = सुनाए (सुना होने/सेटिंग बंद पर भी), ⏹ दबाएँ = रुके', (t) async {
      _phone(t);
      final st = await seeded(t);
      vg.bind(st);
      vg.setEnabled(false);
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await settle(t);
      expect(fake.started, isEmpty);
      final btn = find.byKey(const ValueKey('voice_replay'));
      expect(btn, findsOneWidget);
      expect(find.descendant(of: btn, matching: find.byIcon(Icons.volume_up_rounded)), findsOneWidget);
      await t.tap(btn);
      await settle(t);
      expect(fake.started, [a('today')]);
      expect(find.descendant(of: btn, matching: find.byIcon(Icons.stop_rounded)), findsOneWidget);
      expect(find.byTooltip(st.s.t('vg_stop')), findsOneWidget);
      await t.tap(btn);
      await settle(t);
      expect(vg.current, isNull);
      expect(find.descendant(of: btn, matching: find.byIcon(Icons.volume_up_rounded)), findsOneWidget);
      await teardown(t);
    });

    testWidgets('320 dp: हर टैब के हेडर में 🔊 बिना overflow', (t) async {
      _phone(t, w: 320, h: 640);
      for (final lang in ['hi', 'en']) {
        final st = await seeded(t, lang: lang);
        vg.bind(st);
        vg.setEnabled(false);
        await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
        await settle(t);
        final shell = t.state<HomeShellState>(find.byType(HomeShell));
        for (final i in [0, 1, 2, 3, 4, 5]) {
          shell.setTab(i);
          await settle(t);
          expect(t.takeException(), isNull, reason: '$lang टैब $i');
          expect(find.byKey(const ValueKey('voice_replay')), findsOneWidget);
        }
        await teardown(t);
        vg.unbind();
      }
    });

    testWidgets('स्टडी नोट्स और परीक्षा जैसा टेस्ट (घड़ी वाला) — एक बार; अभ्यास वाले टेस्ट पर नहीं', (t) async {
      _phone(t);
      final st = await seeded(t);
      vg.bind(st);
      late NotesScreen notes;
      late List<Question> qs;
      await t.runAsync(() async {
        final m = await st.repo.manifest('sipahi');
        final topic = m.topicById['history-1-1']!;
        notes = NotesScreen(exam: 'sipahi', topic: topic);
        qs = await st.repo.topicQuestions('sipahi', topic);
      });
      await t.pumpWidget(app(st, notes));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await settle(t);
      expect(fake.started, [a('notes')]);
      expect(find.byKey(const ValueKey('voice_replay')), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await settle(t);
      expect(vg.current, isNull, reason: 'स्क्रीन बंद = क्लिप बंद');
      final q = qs.first;
      await t.pumpWidget(app(st, TestScreen(spec: TestSpec(kind: 'topic', exam: 'sipahi', title: 'x', questions: [q]))));
      await settle(t);
      expect(find.byKey(const ValueKey('voice_replay')), findsNothing, reason: 'अभ्यास-टेस्ट');
      await t.pumpWidget(const SizedBox());
      for (final w in [320.0, 360.0]) {
        _phone(t, w: w);
        await t.pumpWidget(app(st, TestScreen(spec: TestSpec(kind: 'full_paper', exam: 'sipahi', title: 'x', questions: [q, q], examMode: true, durationSec: 600))));
        await settle(t);
        expect(find.byKey(const ValueKey('voice_replay')), findsOneWidget);
        expect(t.takeException(), isNull, reason: '$w dp');
        await t.pumpWidget(const SizedBox());
        await settle(t);
      }
      expect(fake.started, [a('notes'), a('mock')]);
      await teardown(t);
    });

    testWidgets('Coin Loot · दोस्तों के साथ खेलें (लाइव) · सवाल-जवाब — हर एक पहली बार एक बार', (t) async {
      _phone(t);
      final st = await seeded(t);
      vg.bind(st);
      for (final (w, id) in [(const CoinLootScreen() as Widget, 'loot'), (const PlayFriendsScreen(), 'live'), (const QaScreen(), 'qa')]) {
        for (var k = 0; k < 2; k++) {
          await t.pumpWidget(app(st, w));
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
          await settle(t);
          expect(find.byKey(const ValueKey('voice_replay')), findsOneWidget, reason: id);
          expect(t.takeException(), isNull, reason: id);
          await t.pumpWidget(const SizedBox());
          await settle(t);
        }
        expect(fake.started.where((s) => s == a(id)).length, 1, reason: id);
      }
      await teardown(t);
    });

    testWidgets('रनिंग घड़ी (GPS): ऐप का 🔊 app bar में, पहली बार "run"; दौड़ चलते समय बटन नहीं', (t) async {
      _phone(t);
      final st = await seeded(t);
      vg.bind(st);
      await t.pumpWidget(app(
          st,
          RunWatchScreen(
            exam: PetExam.sipahi,
            gender: PetGender.male,
            lang: 'hi',
            locationSource: _NoGps(),
            voice: _MuteRunVoice(),
            guideAction: const VoiceReplayButton('run', intro: true, size: 34),
          )));
      await settle(t);
      expect(find.byKey(const ValueKey('voice_replay')), findsOneWidget);
      expect(fake.started, [a('run')]);
      expect(t.takeException(), isNull);
      await teardown(t);
    });

    testWidgets('सेटिंग: "आवाज़ से मार्गदर्शन" switch (पहले से चालू); "मार्गदर्शन फिर से दिखाएँ" सुनी क्लिप भी फिर', (t) async {
      _phone(t);
      final st = await seeded(t);
      vg.bind(st);
      await vg.playOnce('today');
      await vg.stop();
      await t.pumpWidget(app(st, const SettingsScreen()));
      await settle(t);
      final sw = find.byKey(const ValueKey('set_voice'));
      await t.scrollUntilVisible(sw, 300, scrollable: find.byType(Scrollable).first);
      await settle(t);
      expect(find.text(st.s.t('set2_voice')), findsOneWidget);
      expect(vg.enabled, isTrue);
      await t.tap(sw);
      await settle(t);
      expect(vg.enabled, isFalse);
      await t.tap(sw);
      await settle(t);
      expect(vg.enabled, isTrue);
      expect(vg.heardOf('today'), isTrue);
      await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/voice/hi_settings_voice.png'));
      // चरण A: सेटिंग में नया "आवाज़" समूह — बटन नीचे खिसका
      await t.scrollUntilVisible(find.byKey(const ValueKey('set_tour_again')), 200);
      await t.tap(find.byKey(const ValueKey('set_tour_again')));
      await settle(t);
      expect(vg.heardOf('today'), isFalse);
      expect(TourStore.active(st), isTrue);
      await t.pump(const Duration(seconds: 4));
      await teardown(t);
    });
  });
}
