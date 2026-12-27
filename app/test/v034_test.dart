// v0.3.4: खेल-रिकॉर्डिंग (popup, customise sheet, intro/outro, पट्टी, pause, शेयर), ऐप-वीडियो (floating controller,
// स्पर्श-घेरे, 10 मिनट), निजता (Sensitive), promo allowlist, संगीत/आवाज़ की सेटिंग, ALFA ब्रांडिंग, नया drawer।
// goldens: हिं/EN × 360×800 (drawer 320 भी)। चलाएँ: flutter test test/v034_test.dart  (goldens बदलें: --update-goldens)
// promo-hash जाँच (असली ईमेल repo में नहीं): OPREP_PROMO_EMAILS="a@x,b@y" flutter test test/v034_test.dart
import 'dart:async';
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/l10n.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/promo.dart';
import 'package:oprep/core/record_prefs.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/core/strings_en.dart';
import 'package:oprep/core/strings_hi.dart';
import 'package:oprep/engine/paper_access.dart';
import 'package:oprep/screens/arcade.dart' show appGameMusic, musicPortOverride, resetGameMusic;
import 'package:oprep/screens/onboarding.dart' show ProfileEditScreen;
import 'package:oprep/screens/record_flow.dart';
import 'package:oprep/screens/settings.dart';
import 'package:oprep/widgets/app_drawer.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/rec_visuals.dart';
import 'package:oprep/widgets/record_layer.dart';
import 'package:oprep/widgets/sensitive.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime(2026, 12, 2, 10);

Future<AppState> _user({String lang = 'hi', bool sign = true, String email = 'student@example.com', String exam = 'sipahi'}) async {
  SharedPreferences.setMockInitialValues({});
  final st = await AppState.create(
      repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400),
      clock: Clock(_now),
      cloud: CloudService(store: MemoryDocStore(now: () => _now), auth: MemoryAuth(nextUid: 'u_a', nextEmail: email)));
  st.lang = lang;
  st.onboarded = true;
  st.profile = Profile()
    ..name = 'Aarav Kumar'
    ..dob = '2005-06-15'
    ..gender = 'M'
    ..domicile = 'BR'
    ..district = lang == 'en' ? 'Kishanganj' : 'किशनगंज'
    ..exams = [exam]
    ..createdAt = '2026-11-28';
  st.currentExam = exam;
  await st.repo.manifest(exam);
  if (sign) {
    expect(await st.cloud.signIn(), isNull);
    expect(await st.cloud.createAccount('aarav_kne'), isNull);
  }
  return st;
}

Future<void> _fonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  await (FontLoader('Mukta')
        ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await (FontLoader('MaterialIcons')..addFont(file('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  await loadEmojiFonts();
}

Widget _app(AppState st, Widget home, {bool layer = false}) => AppScope(
      notifier: st,
      child: Builder(builder: (context) {
        AppScope.of(context);
        return MaterialApp(
          theme: buildTheme(),
          debugShowCheckedModeBanner: false,
          navigatorKey: navigatorKey,
          builder: layer ? (c, child) => RecordLayer(child: child!) : null,
          home: home,
        );
      }),
    );

void _phone(WidgetTester t, {double w = 360, double h = 800}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _settle(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

const _summary = ArcadePlaySummary(
  // (v0.3.8: 'practice' की MCQ-खिड़की पर popup नहीं — popup वाले टेस्ट दूसरे खेल से)
  info: ArcadePlayInfo(gameId: 'math_rain', titleHi: 'गणित-बारिश', titleEn: 'Math Rain'),
  points: 1840,
  correct: 9,
  answered: 10,
  seconds: 48,
  bestStreak: 7,
);

/// रिकॉर्डिंग चालू करके (intro के बिना) परत की हालत जाँचने के लिए
Future<RecordingController> _recording(RecMode mode, {RecordPrefs? prefs}) async {
  final rc = RecordingController(port: FakeRecorderPort(), now: () => _now);
  RecordingController.instance = rc;
  rc.prefs = prefs ?? RecordPrefs();
  rc.cameraOn = rc.prefs.face;
  await rc.start(mode: mode, gameAudio: true);
  return rc;
}

/// टेस्ट का अंत: चालू रिकॉर्डिंग का 1-सेकंड timer बंद, पेड़ ख़ाली
Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 100));
  RecordingController.instance.dispose();
  await t.pump(const Duration(seconds: 3)); // 2 सेकंड बाद सहेजना भी पूरा
}

void main() {
  // गेम-रूप: मेनू के हिस्से खुलते-बंद होते हैं — इन टेस्टों में सारे खुले (हर पंक्ति ढूँढी जा सके)
  setUp(AppDrawer.openAll);
  TestWidgetsFlutterBinding.ensureInitialized();
  final clip = <String>[];
  setUpAll(() {
    FaceCam.enabled = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clip.add('${(call.arguments as Map)['text']}');
      return null;
    });
  });
  setUp(() {
    RecordSession.instance = RecordSession();
    RecordSession.introWait = const Duration(milliseconds: 300);
    RecordSession.outroWait = (d) => const Duration(milliseconds: 300);
    RecordingController.instance = RecordingController(port: FakeRecorderPort(), now: () => _now);
    RecordingController.blocked = false;
    clip.clear();
  });

  // ================================================================ शुद्ध तर्क
  group('popup आवृत्ति', () {
    test('पहले 3 खेल → popup; चौथा नहीं; बड़ी उपलब्धि → अगला एक; "दोबारा न दिखाएँ" → कभी नहीं', () {
      final g = PopupGate();
      for (var i = 0; i < 3; i++) {
        expect(g.next(), PopupKind.first);
        g.noteStart(g.next());
      }
      expect(g.next(), PopupKind.none);
      g.noteStart(PopupKind.none);
      g.noteBig();
      expect(g.next(), PopupKind.big);
      g.noteStart(PopupKind.big);
      expect(g.next(), PopupKind.none, reason: 'सिर्फ़ अगला एक खेल');
      final j = PopupGate.fromJson(g.toJson().cast<String, dynamic>());
      expect((j.starts, j.bigPending, j.never), (5, false, false));
      g.never = true;
      g.noteBig();
      expect(g.next(), PopupKind.none);
    });

    test('बड़ी उपलब्धि: नया रिकॉर्ड / 10 लगातार / लेवल-अप', () {
      ArcadePlaySummary sum({bool best = false, int streak = 3, bool up = false}) =>
          ArcadePlaySummary(info: _summary.info, points: 1, correct: 1, answered: 1, seconds: 1, bestStreak: streak, newBest: best, levelUp: up);
      expect(sum().big, isFalse);
      expect(sum(best: true).big, isTrue);
      expect(sum(streak: 10).big, isTrue);
      expect(sum(up: true).big, isTrue);
    });
  });

  group('पसंद + पंक्ति + कैप्शन', () {
    test('सब पहले से चुना; सहेजना/पढ़ना; ग़लत JSON = default', () {
      final p = RecordPrefs();
      expect([p.showName, p.showDistrict, p.face, p.mic, p.gameSounds, p.music, p.touches, p.strip], everyElement(isTrue));
      expect((p.theme, p.lineKey, p.promo), (RecTheme.gold, 'rl_today', false));
      p
        ..theme = RecTheme.police
        ..lineKey = null
        ..customLine = 'आज 20 सवाल'
        ..faceShape = FaceShape.tall
        ..faceScale = 1.4
        ..ring = 3
        ..long = true
        ..music = false;
      final q = RecordPrefs.fromJson(p.toJson().cast<String, dynamic>());
      expect((q.theme, q.lineKey, q.customLine, q.faceShape, q.faceScale, q.ring, q.long, q.music), (RecTheme.police, null, 'आज 20 सवाल', FaceShape.tall, 1.4, 3, true, false));
      final bad = RecordPrefs.fromJson({'th': 'xyz', 'rg': 99, 'fs': 1, 'fz': 99});
      expect((bad.theme, bad.ring, bad.faceShape, bad.faceScale), (RecTheme.gold, ringColors.length - 1, FaceShape.circle, faceScaleMax));
    });

    test('अपनी पंक्ति: 40 अक्षर, फ़ोन/लिंक/गाली छिपे', () {
      expect(cleanIntroLine('मेरा नंबर 9876543210 है'), isNot(contains('9876543210')));
      expect(cleanIntroLine('देखो www.example.com'), isNot(contains('example')));
      expect(cleanIntroLine('tu chutiya hai'), isNot(contains('chutiya')));
      expect(cleanIntroLine('क' * 60).runes.length, introLineMax);
      expect(cleanIntroLine('  दरोगा   बनूँगा  '), 'दरोगा बनूँगा');
    });

    test('तैयार पंक्तियाँ परीक्षा के हिसाब से', () {
      expect(introLinePresets('daroga'), contains('rl_daroga'));
      expect(introLinePresets('daroga'), isNot(contains('rl_uniform')));
      expect(introLinePresets('sipahi'), contains('rl_uniform'));
      expect(introLinePresets('ntpc'), contains('rl_ntpc'));
      final p = RecordPrefs()..lineKey = 'rl_daroga';
      expect(p.line(const S('hi'), 'sipahi'), 'मेरी आज की तैयारी', reason: 'इस परीक्षा पर नहीं → पहली');
      expect(p.line(const S('hi'), 'daroga'), 'दरोगा बनकर रहूँगा');
    });

    test('तारीफ़ कमाई हुई (सटीकता से) — दोनों भाषाओं में', () {
      expect(praiseKey(.95), 'ro_praise_90');
      expect(praiseKey(.9), 'ro_praise_90');
      expect(praiseKey(.75), 'ro_praise_70');
      expect(praiseKey(.5), 'ro_praise_50');
      expect(praiseKey(.2), 'ro_praise_0');
      for (final k in ['ro_praise_90', 'ro_praise_70', 'ro_praise_50', 'ro_praise_0']) {
        expect(stringsHi[k], isNotNull);
        expect(stringsEn[k], isNotNull);
      }
    });

    test('कैप्शन: स्कोर + परीक्षा के hashtags + oprep.in; असली नाम नहीं', () {
      final c = buildCaption(const S('hi'), exam: 'sipahi', correct: 9, total: 10, seconds: 48);
      expect(c, 'मैंने 48 सेकंड में 9/10 सही किए! क्या आप मुझे हरा सकते हैं? #OPrep #BiharPolice #पढ़ाईचैलेंज oprep.in');
      expect(buildCaption(const S('en'), exam: 'ntpc', correct: 3, total: 5, seconds: 20), contains('#RRBNTPC'));
      expect(buildCaption(const S('hi'), exam: 'daroga'), startsWith('देखिए OPrep पर मेरी तैयारी! #OPrep #BiharDaroga'));
    });
  });

  group('ALFA ब्रांडिंग', () {
    test('Enquiry नंबर दोनों भाषाओं में ठीक "9955150786"; "ALFA" बड़े अक्षर', () {
      expect(alfaEnquiryNumber, '9955150786');
      expect(alfaLine, 'Powered by ALFA Academy · Enquiry: 9955150786');
      for (final m in [stringsHi, stringsEn]) {
        expect(RegExp(r'\d{10}').firstMatch(m['dr_alfa_line']!)!.group(0), '9955150786');
        expect(m['dr_alfa_line'], contains('ALFA Academy'));
      }
      for (final f in ['lib/core/strings_hi.dart', 'lib/core/strings_en.dart', 'lib/widgets/rec_visuals.dart', 'lib/widgets/app_drawer.dart', 'lib/core/record_prefs.dart']) {
        final src = File(f).readAsStringSync();
        expect(RegExp(r'\b(Alfa|Alpha) Academy').hasMatch(src), isFalse, reason: f);
      }
    });
  });

  group('promo allowlist (सिर्फ़ hash)', () {
    test('hash = SHA-256(lower-case, trim); constant + config/promo; ग़लत आकार अनदेखा', () {
      expect(promoHashes.length, 2);
      for (final h in promoHashes) {
        expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(h), isTrue);
      }
      const fake = 'Promo.Tester@Example.com ';
      final h = emailHash(fake);
      expect(h, emailHash('promo.tester@example.com'));
      expect(promoAllowed(fake), isFalse);
      expect(promoAllowed(fake, remote: [h]), isTrue);
      expect(promoAllowed(null, remote: [h]), isFalse);
      expect(remotePromoHashes({'h': [h, 'nope', 5]}), [h]);
      expect(remotePromoHashes({'h': 'x'}), isEmpty);
    });

    test('ऐप में कोई सादा ईमेल नहीं (lib/ में @gmail.com नहीं)', () {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        expect(f.readAsStringSync().contains('@gmail.com'), isFalse, reason: f.path);
      }
    });

    test('निदेशक के ईमेल (env OPREP_PROMO_EMAILS — repo में नहीं) allowlist में', () {
      final env = Platform.environment['OPREP_PROMO_EMAILS'];
      if (env == null || env.trim().isEmpty) {
        markTestSkipped('OPREP_PROMO_EMAILS नहीं दिया');
        return;
      }
      for (final e in env.split(',')) {
        expect(promoHashes.contains(emailHash(e)), isTrue);
      }
    });

    testWidgets('promo-खाता: config/promo का hash मिले तो sheet में promo switch', (t) async {
      late AppState st;
      await t.runAsync(() async {
        st = await _user(email: 'promo.tester@example.com');
        RecordSession.remotePromo = null;
        (st.cloud.store! as MemoryDocStore).docs['config/promo'] = {'h': [emailHash('promo.tester@example.com')]};
        expect(await promoForCurrentUser(st), isTrue);
        RecordSession.remotePromo = null;
        (st.cloud.store! as MemoryDocStore).docs['config/promo'] = {'h': <String>[]};
        expect(await promoForCurrentUser(st), isFalse);
        RecordSession.remotePromo = null;
      });
    });
  });

  // ================================================================ controller: pause, सीमा, channel
  group('रिकॉर्डर: रोकें/फिर शुरू, सीमा, native channel', () {
    test('रोकें = वीडियो + खेल (pauseRequests); रुका समय नहीं गिनता; खेल का अपना ⏸ भी', () async {
      final port = FakeRecorderPort();
      var t = _now;
      final rc = RecordingController(port: port, now: () => t);
      expect(await rc.start(gameAudio: true), isTrue);
      expect(port.calls.last, 'start:mic=true:game=true:180');
      expect(rc.audio, 'both');
      t = t.add(const Duration(seconds: 20));
      await rc.pause();
      expect((rc.paused, rc.pauseRequests.value, port.calls.last), (true, true, 'pause'));
      t = t.add(const Duration(seconds: 90));
      expect(rc.elapsed, 20, reason: 'रुका समय नहीं गिनता');
      await rc.resume();
      expect((rc.paused, rc.pauseRequests.value, port.calls.last), (false, false, 'resume'));
      t = t.add(const Duration(seconds: 5));
      expect(rc.elapsed, 25);
      rc.onGamePause(true);
      await Future<void>.delayed(Duration.zero);
      expect(rc.paused, isTrue);
      rc.onGamePause(false);
      await Future<void>.delayed(Duration.zero);
      expect(rc.paused, isFalse);
      // intro/outro के दौरान रोकना नहीं
      rc.setPhase(RecPhase.outro);
      await rc.pause();
      expect(rc.paused, isFalse);
      rc.dispose();
    });

    test('खेल: 3 मिनट, 2:45 पर चेतावनी; ऐप: 10 मिनट, 9:30 पर; रुका समय सीमा में नहीं', () async {
      expect((maxSecondsFor(RecMode.game), warnSecondsFor(RecMode.game)), (180, 165));
      expect((maxSecondsFor(RecMode.app), warnSecondsFor(RecMode.app)), (600, 570));
      expect(maxSecondsFor(RecMode.promo), 600);
      final port = FakeRecorderPort();
      var t = _now;
      final rc = RecordingController(port: port, now: () => t);
      await rc.start(mode: RecMode.app);
      expect(port.calls.last, 'start:mic=true:game=false:600');
      t = t.add(const Duration(seconds: 300));
      await rc.pause();
      t = t.add(const Duration(seconds: 400)); // रुका
      await rc.resume();
      rc.tick();
      expect(rc.warned, isFalse);
      expect(rc.state, RecState.recording, reason: '300 s सक्रिय — अभी 10 मिनट नहीं');
      t = t.add(const Duration(seconds: 271));
      rc.tick();
      expect(rc.warned, isTrue);
      t = t.add(const Duration(seconds: 30));
      rc.tick();
      await Future<void>.delayed(Duration.zero);
      expect(port.calls, contains('stop'));
      rc.dispose();
    });

    test('promo: 1080p वाला start (promo flag); Pro-पेपर switch बंद = रिकॉर्डिंग चालू', () async {
      final port = FakeRecorderPort();
      final rc = RecordingController(port: port);
      await rc.start(mode: RecMode.promo);
      expect(port.calls.last, 'start:mic=true:game=false:600:promo');
      rc.dispose();
      expect(PaperAccess.recordingBlocked, isFalse);
      expect(PaperAccess.blocksRecording(10), isFalse);
      PaperAccess.recordingBlocked = true;
      expect(PaperAccess.blocksRecording(10), isTrue);
      expect(PaperAccess.blocksRecording(1), isFalse, reason: 'मुफ़्त पेपर कभी नहीं');
      PaperAccess.recordingBlocked = false;
      RecordingController.blocked = true;
      final rc2 = RecordingController(port: FakeRecorderPort());
      expect(await rc2.start(), isFalse);
      expect(rc2.error, 'rec_err_blocked');
      RecordingController.blocked = false;
      rc2.dispose();
    });

    test('ChannelRecorderPort: start/pause/resume/share के तर्क native तक (नक़ली channel)', () async {
      final seen = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('oprep/recorder'), (call) async {
        seen.add(call);
        return switch (call.method) {
          'start' => {'ok': true, 'audio': 'game', 'w': 720, 'h': 1600},
          'pause' || 'resume' => true,
          'share' => 'missing',
          _ => null,
        };
      });
      final p = ChannelRecorderPort();
      final r = await p.start(mic: false, game: true, maxSec: 600, promo: true);
      expect((r.ok, r.audio), (true, 'game'));
      expect(seen.last.arguments, {'mic': false, 'game': true, 'maxSec': 600, 'promo': true});
      expect(await p.pause(), isTrue);
      expect(await p.resume(), isTrue);
      expect(await p.share('content://x', pkg: 'com.whatsapp', text: 'hi'), 'missing');
      expect(seen.last.arguments, {'uri': 'content://x', 'pkg': 'com.whatsapp', 'text': 'hi'});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('oprep/recorder'), null);
    });
  });

  // ================================================================ संगीत + सेटिंग
  group('संगीत और आवाज़ की सेटिंग', () {
    testWidgets('खेल का संगीत: सेटिंग बंद = चुप; रिकॉर्डिंग में sheet का "पृष्ठभूमि संगीत" भी माना जाता है', (t) async {
      late AppState st;
      await t.runAsync(() async => st = await _user(sign: false));
      final port = FakeMusicPort();
      musicPortOverride = port;
      resetGameMusic();
      final m = appGameMusic(st);
      expect(m.enabled(), isTrue);
      st.setMusic(false);
      expect(m.enabled(), isFalse);
      expect(st.store.read('oprep_state_v2')?['fx']?['mus'], isFalse, reason: 'सहेजा गया');
      st.setMusic(true);
      final rc = await _recording(RecMode.game, prefs: RecordPrefs()..music = false);
      expect(m.enabled(), isFalse);
      rc.prefs.music = true;
      expect(m.enabled(), isTrue);
      musicPortOverride = null;
      resetGameMusic();
      rc.dispose();
    });

    for (final lang in ['hi', 'en']) {
      testWidgets('$lang सेटिंग: "खेल का संगीत" + "आवाज़ें (सही/ग़लत)" + "वीडियो बनाएँ"', (t) async {
        _phone(t);
        await t.runAsync(_fonts);
        late AppState st;
        await t.runAsync(() async => st = await _user(lang: lang, sign: false));
        await t.pumpWidget(_app(st, const SettingsScreen()));
        await _settle(t, 4);
        await t.scrollUntilVisible(find.byKey(const ValueKey('set_music')), 150, scrollable: find.byType(Scrollable).first);
        await t.pump();
        expect(find.text(st.s.t('set2_music')), findsOneWidget);
        expect(find.text(st.s.t('set2_sound')), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('set_music')));
        await t.pump();
        expect(st.musicOn, isFalse);
        await t.tap(find.byKey(const ValueKey('set_music')));
        await t.pump();
        expect(st.musicOn, isTrue);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_settings_sound.png'));
        await t.scrollUntilVisible(find.text(st.s.t('set_video')), 200, scrollable: find.byType(Scrollable).first);
        expect(find.text(st.s.t('set_video')), findsOneWidget);
        await _end(t);
      });
    }
  });

  // ================================================================ निजता: Sensitive
  group('Sensitive (रिकॉर्डिंग में निजी जानकारी धुंधली)', () {
    testWidgets('रिकॉर्डिंग नहीं = साफ़; रिकॉर्डिंग = धुंधला; सहेजने के बाद फिर साफ़', (t) async {
      late AppState st;
      await t.runAsync(() async => st = await _user(sign: false));
      final rc = RecordingController(port: FakeRecorderPort());
      RecordingController.instance = rc;
      await t.pumpWidget(_app(st, const Scaffold(body: Sensitive(child: Text('Aarav Kumar')))));
      expect(find.byKey(const ValueKey('sensitive_masked')), findsNothing);
      await rc.start();
      await t.pump();
      expect(find.byKey(const ValueKey('sensitive_masked')), findsOneWidget);
      await rc.stop();
      await t.pump();
      await t.pump();
      expect(rc.state, RecState.saved);
      expect(find.byKey(const ValueKey('sensitive_masked')), findsNothing);
      await _end(t);
    });

    for (final lang in ['hi', 'en']) {
      testWidgets('$lang प्रोफ़ाइल (नाम + जन्मतिथि) और सेटिंग (ईमेल) रिकॉर्डिंग में धुंधले — golden', (t) async {
        _phone(t);
        await t.runAsync(_fonts);
        late AppState st;
        await t.runAsync(() async => st = await _user(lang: lang));
        await _recording(RecMode.app);
        await t.pumpWidget(_app(st, const ProfileEditScreen(), layer: true));
        await _settle(t, 4);
        await t.scrollUntilVisible(find.byKey(const ValueKey('pf_name')), 200, scrollable: find.byType(Scrollable).first);
        await t.drag(find.byType(Scrollable).first, const Offset(0, -120));
        await _settle(t, 3);
        expect(find.byKey(const ValueKey('sensitive_masked')), findsWidgets);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_profile_masked.png'));
        await t.pumpWidget(_app(st, const SettingsScreen(), layer: true));
        await _settle(t, 4);
        final email = find.byKey(const ValueKey('acct_email'));
        expect(email, findsOneWidget);
        expect(find.ancestor(of: email, matching: find.byKey(const ValueKey('sensitive_masked'))), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_settings_masked.png'));
        await _end(t);
      });
    }
  });

  // ================================================================ popup + sheet + पूरा खेल-रास्ता
  group('popup और customise sheet', () {
    for (final lang in ['hi', 'en']) {
      testWidgets('$lang popup (पहली बार / उपलब्धि के बाद) — goldens', (t) async {
        _phone(t);
        await t.runAsync(_fonts);
        late AppState st;
        await t.runAsync(() async => st = await _user(lang: lang, sign: false));
        await t.pumpWidget(_app(st, const Scaffold(body: SizedBox())));
        final ctx = navigatorKey.currentContext!;
        PopupChoice? got;
        unawaited(showRecordPopup(ctx).then((v) => got = v));
        await _settle(t, 4);
        expect(find.text(st.s.t('rp_title')), findsOneWidget);
        expect(find.byKey(const ValueKey('rp_never')), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_popup.png'));
        await t.tap(find.byKey(const ValueKey('rp_play')));
        await _settle(t, 3);
        expect(got, PopupChoice.play);
        unawaited(showRecordPopup(ctx, big: true));
        await _settle(t, 4);
        expect(find.byKey(const ValueKey('rec_popup_big')), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_popup_big.png'));
        await _end(t);
      });

      testWidgets('$lang customise sheet: खेल / ऐप / promo — सब पहले से चुना, याद रहता है', (t) async {
        _phone(t);
        await t.runAsync(_fonts);
        late AppState st;
        await t.runAsync(() async => st = await _user(lang: lang, sign: false));
        await t.pumpWidget(_app(st, const Scaffold(body: SizedBox())));
        final ctx = navigatorKey.currentContext!;
        final store = RecordStore(st)..seen = true;
        store.save();
        Future<bool>? done = prepareRecording(ctx, RecMode.game);
        await _settle(t, 6);
        expect(find.byKey(const ValueKey('rec_setup')), findsOneWidget);
        // v0.3.8: थीम और शुरू की पंक्ति का चुनाव नहीं — एक ही (सुनहरा) रूप
        expect(find.text(st.s.t('rl_uniform')), findsNothing);
        expect(find.byKey(const ValueKey('rs_theme_fire')), findsNothing);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_setup_game.png'));
        await t.ensureVisible(find.byKey(const ValueKey('rs_moreset')));
        await _settle(t, 2);
        await t.tap(find.byKey(const ValueKey('rs_moreset')));
        await _settle(t, 2);
        await t.ensureVisible(find.byKey(const ValueKey('rs_who_name')));
        await _settle(t, 2);
        await t.tap(find.byKey(const ValueKey('rs_who_name')));
        await t.pump();
        await t.tap(find.byKey(const ValueKey('rec_go')));
        await _settle(t, 4);
        expect(await done, isTrue);
        expect(RecordStore(st).prefs.showRealName, isTrue, reason: 'अगली बार के लिए याद');
        expect(RecordingController.instance.prefs.theme, RecTheme.gold);
        done = prepareRecording(ctx, RecMode.app);
        await _settle(t, 6);
        await t.tap(find.byKey(const ValueKey('rs_moreset')));
        await _settle(t, 2);
        expect(find.byKey(const ValueKey('rs_touch')), findsOneWidget);
        expect(find.byKey(const ValueKey('rs_promo')), findsNothing, reason: 'आम खाते पर promo नहीं');
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_setup_app.png'));
        Navigator.pop(navigatorKey.currentContext!);
        await _settle(t, 4);
        expect(await done, isFalse);
        // promo वाला रूप (allowlist खाते पर दिखता है)
        unawaited(showModalBottomSheet<bool>(
            context: ctx, isScrollControlled: true, showDragHandle: true, builder: (c) => RecordSetupSheet(prefs: RecordPrefs()..promo = true, mode: RecMode.app, promoAllowed: true)));
        await _settle(t, 6);
        expect(find.byKey(const ValueKey('rs_promo')), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_setup_promo.png'));
        await _end(t);
      });
    }

    testWidgets('झटपट सवाल: डेक खोलते ही popup नहीं (समीक्षा 08 — ऊपर 🎥 बटन ही काफ़ी)', (t) async {
      _phone(t);
      await t.runAsync(_fonts);
      late AppState st;
      await t.runAsync(() async => st = await _user());
      RecordingController.instance = RecordingController(port: FakeRecorderPort(), now: () => _now);
      final hooks = gameRecordHooks(st);
      await t.pumpWidget(_app(st, const Scaffold(body: Center(child: Text('game'))), layer: true));
      final f = hooks.beforePlay!(navigatorKey.currentContext!, const ArcadePlayInfo(gameId: 'fast_fire', titleHi: 'झटपट सवाल', titleEn: 'Fast Fire'));
      await _settle(t, 4);
      expect(find.byKey(const ValueKey('rec_popup')), findsNothing);
      await f;
      await _end(t);
    });

    testWidgets('खेल: popup → (पहली बार) समझाना → sheet → Android अनुमति → intro → खेल → outro → रुककर शेयर-स्क्रीन', (t) async {
      _phone(t);
      await t.runAsync(_fonts);
      late AppState st;
      await t.runAsync(() async => st = await _user());
      final port = FakeRecorderPort();
      final rc = RecordingController(port: port, now: () => _now);
      RecordingController.instance = rc;
      final hooks = gameRecordHooks(st);
      await t.pumpWidget(_app(st, const Scaffold(body: Center(child: Text('game'))), layer: true));
      final ctx = navigatorKey.currentContext!;
      final before = hooks.beforePlay!(ctx, _summary.info);
      await _settle(t, 4);
      expect(find.byKey(const ValueKey('rec_popup')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('rp_record')));
      await _settle(t, 4);
      // v0.3.8: पहली बार की सलाह उसी शीट के ऊपर (अलग पन्ना नहीं)
      expect(find.byKey(const ValueKey('rec_setup')), findsOneWidget);
      expect(find.byKey(const ValueKey('rec_safety')), findsOneWidget, reason: 'पहली बार सुरक्षा-सलाह');
      expect(find.byKey(const ValueKey('rec_next')), findsNothing);
      await t.tap(find.byKey(const ValueKey('rec_go')));
      await _settle(t, 2);
      expect(port.calls.any((c) => c.startsWith('start:mic=true:game=true:180')), isTrue);
      expect(find.byKey(const ValueKey('rec_intro_overlay')), findsOneWidget);
      expect(find.text('@aarav_kne'), findsOneWidget);
      await _settle(t, 5);
      await before;
      expect(find.byKey(const ValueKey('rec_intro_overlay')), findsNothing);
      expect(find.byKey(const ValueKey('rec_bar')), findsOneWidget);
      expect(find.byKey(const ValueKey('rec_watermark')), findsOneWidget);
      // v0.3.7: पहली पंक्ति पहचान · ज़िला · oprep.in, दूसरी "Powered by ALFA Academy"; पूरे पर्दे पर सुनहरा किनारा
      expect(find.text('@aarav_kne · किशनगंज · oprep.in'), findsOneWidget);
      expect(find.text(alfaPowered), findsOneWidget);
      expect(find.byKey(const ValueKey('rec_frame')), findsOneWidget);
      // पट्टी से रोकें = खेल भी (pauseRequests)
      await t.tap(find.byKey(const ValueKey('rec_pause')));
      await t.pump();
      expect(rc.pauseRequests.value, isTrue);
      expect(find.text(st.s.t('rec_resume')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('rec_pause')));
      await t.pump();
      expect(rc.pauseRequests.value, isFalse);
      // खेल ख़त्म → outro → stop → शेयर-स्क्रीन
      hooks.onPlayEnd!(_summary);
      await t.pump();
      await t.pump();
      expect(find.byKey(const ValueKey('rec_outro_overlay')), findsOneWidget);
      expect(find.text(st.s.t('ro_praise_90')), findsOneWidget);
      await _settle(t, 6);
      expect(port.calls, contains('stop'));
      expect(find.byKey(const ValueKey('rec_share_screen')), findsOneWidget);
      expect(clip.last, contains('9/10'));
      // popup-गिनती: 1 खेल
      expect(RecordStore(st).gate.starts, 1);
      await _end(t);
    });

    testWidgets('start-screen बटन: sheet → "रिकॉर्डिंग तैयार" → अगला खेल सीधे intro (popup नहीं); बड़ी उपलब्धि → अगले खेल पर popup', (t) async {
      _phone(t);
      await t.runAsync(_fonts);
      late AppState st;
      await t.runAsync(() async => st = await _user());
      RecordStore(st)
        ..seen = true
        ..gate.starts = 5
        ..save();
      final port = FakeRecorderPort();
      RecordingController.instance = RecordingController(port: port, now: () => _now);
      final hooks = gameRecordHooks(st);
      await t.pumpWidget(_app(st, Scaffold(appBar: AppBar(actions: [Builder(builder: (c) => hooks.button!(c, _summary.info))])), layer: true));
      await t.tap(find.byKey(const ValueKey('rec_start_btn')));
      await _settle(t, 5);
      await t.tap(find.byKey(const ValueKey('rec_go')));
      await _settle(t, 3);
      expect(RecordSession.instance.armed, isTrue);
      expect(find.text(st.s.t('rec_armed')), findsOneWidget);
      final f = hooks.beforePlay!(navigatorKey.currentContext!, _summary.info);
      await _settle(t, 2);
      expect(find.byKey(const ValueKey('rec_popup')), findsNothing);
      expect(port.calls.where((c) => c.startsWith('start:')).length, 1);
      await _settle(t, 5);
      await f;
      // छोड़ा (back) = रुककर सहेजा
      hooks.onPlayLeave!();
      await _settle(t, 3);
      expect(port.calls, contains('stop'));
      Navigator.of(navigatorKey.currentContext!).popUntil((r) => r.isFirst);
      await _settle(t, 3);
      // बड़ी उपलब्धि (रिकॉर्ड नहीं) → अगले खेल पर "यह कमाल…"
      hooks.onPlayEnd!(const ArcadePlaySummary(info: ArcadePlayInfo(gameId: 'x', titleHi: 'x', titleEn: 'x'), points: 1, correct: 10, answered: 10, seconds: 9, bestStreak: 10));
      expect(RecordStore(st).gate.bigPending, isTrue);
      unawaited(hooks.beforePlay!(navigatorKey.currentContext!, _summary.info));
      await _settle(t, 4);
      expect(find.byKey(const ValueKey('rec_popup_big')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('rp_never')));
      await _settle(t, 3);
      expect(RecordStore(st).gate.never, isTrue);
      await _end(t);
    });
  });

  // ================================================================ intro / outro / पट्टी goldens
  group('intro / outro (सब themes, हिं + EN)', () {
    for (final lang in ['hi', 'en']) {
      for (final th in RecTheme.values) {
        testWidgets('$lang intro + outro: ${th.name}', (t) async {
          _phone(t);
          await t.runAsync(_fonts);
          late AppState st;
          await t.runAsync(() async => st = await _user(lang: lang, sign: false));
          final s = st.s;
          final intro = RecIntroData(
            mode: RecMode.game,
            theme: th,
            username: 'aarav_kne',
            place: placeLine(s, st.profile.district!, 'BR'),
            examGame: examGameLine(st.examName('sipahi'), lang == 'en' ? 'Question Rain' : 'प्रश्न-बारिश'),
            line: s.t('rl_uniform'),
          );
          await t.pumpWidget(_app(st, RecIntro(data: intro, t: 1)));
          await t.pump();
          expect(find.text('@aarav_kne'), findsOneWidget);
          expect(find.byKey(const ValueKey('ri_place')), findsOneWidget);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_intro_${th.name}.png'));
          final out = RecOutroData(mode: RecMode.game, theme: th, points: 1840, correct: 9, total: 10, seconds: 48, bestStreak: 7);
          await t.pumpWidget(_app(st, RecOutro(data: out, t: .2)));
          await t.pump();
          expect(find.text(s.t('ro_praise_90')), findsOneWidget);
          expect(find.text('9/10'), findsOneWidget);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_outro_result_${th.name}.png'));
          if (th == RecTheme.gold || th == RecTheme.police) {
            await t.pumpWidget(const SizedBox());
            await t.pumpWidget(_app(st, RecOutro(data: out, t: .8)));
            await t.pump(const Duration(milliseconds: 400));
            expect(find.byKey(const ValueKey('rec_qr')), findsOneWidget);
            expect(find.text(alfaLine), findsOneWidget, reason: 'निदेशक: outro पर ALFA पंक्ति');
            expect(find.text(s.t('ro_beat_me')), findsOneWidget);
            await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_outro_cta_${th.name}.png'));
          }
          await _end(t);
        });
      }

      testWidgets('$lang तारीफ़ के स्तर + ऐप/promo intro-outro', (t) async {
        _phone(t);
        await t.runAsync(_fonts);
        late AppState st;
        await t.runAsync(() async => st = await _user(lang: lang, sign: false));
        final s = st.s;
        for (final (c, k) in [(9, 'ro_praise_90'), (7, 'ro_praise_70'), (5, 'ro_praise_50'), (2, 'ro_praise_0')]) {
          await t.pumpWidget(_app(st, RecOutro(data: RecOutroData(mode: RecMode.game, theme: RecTheme.neon, points: 100, correct: c, total: 10, seconds: 30, bestStreak: 2), t: .1)));
          await t.pump();
          expect(find.text(s.t(k)), findsOneWidget);
        }
        await t.pumpWidget(_app(st, RecIntro(data: RecIntroData(mode: RecMode.app, theme: RecTheme.neon, username: 'aarav_kne', line: s.t('rl_today')), t: 1)));
        await t.pump();
        expect(find.text(s.f('ri_app_by', {'u': '@aarav_kne'})), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_intro_app.png'));
        await t.pumpWidget(_app(st, RecIntro(data: const RecIntroData(mode: RecMode.promo, theme: RecTheme.gold), t: 1)));
        await t.pump();
        expect(find.text(alfaPowered), findsOneWidget);
        expect(find.text(alfaEnquiry), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_intro_promo.png'));
        await t.pumpWidget(_app(st, RecOutro(data: const RecOutroData(mode: RecMode.app, theme: RecTheme.gold), t: .5)));
        await t.pump();
        expect(find.byKey(const ValueKey('ro_result')), findsNothing, reason: 'ऐप-वीडियो: नतीजा नहीं');
        expect(find.text(alfaLine), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_outro_app.png'));
        await t.pumpWidget(_app(st, RecOutro(data: const RecOutroData(mode: RecMode.promo, theme: RecTheme.gold), t: .5)));
        await t.pump();
        expect(find.byKey(const ValueKey('ro_powered')), findsOneWidget);
        expect(find.text(alfaEnquiry), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_outro_promo.png'));
        await _end(t);
      });

      testWidgets('$lang ऊपर की पट्टी (लंबे खेल-शीर्षक के साथ) + नीचे की पट्टी + चेहरे का गोला — golden', (t) async {
        _phone(t);
        await t.runAsync(_fonts);
        late AppState st;
        await t.runAsync(() async => st = await _user(lang: lang));
        await _recording(RecMode.game);
        await t.pumpWidget(_app(
            st,
            Scaffold(
              appBar: AppBar(title: const Text('बिहार पुलिस सिपाही · भारतीय राज्य-व्यवस्था और संविधान · प्रश्न-बारिश', maxLines: 1, overflow: TextOverflow.ellipsis)),
              body: const Center(child: Text('खेल')),
            ),
            layer: true));
        await _settle(t, 3);
        expect(find.byKey(const ValueKey('rec_bar')), findsOneWidget);
        expect(find.byKey(const ValueKey('rec_bubble')), findsOneWidget);
        // पट्टी शीर्षक को नहीं ढकती: AppBar पट्टी के नीचे से शुरू
        final bar = t.getRect(find.byKey(const ValueKey('rec_bar')));
        final title = t.getRect(find.textContaining('भारतीय राज्य-व्यवस्था'));
        expect(title.top, greaterThanOrEqualTo(bar.bottom - 0.5), reason: 'शीर्षक पट्टी के नीचे — ढका नहीं');
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_topbar.png'));
        await t.tap(find.byKey(const ValueKey('rec_pause')));
        await t.pump();
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_topbar_paused.png'));
        await _end(t);
      });
    }
  });

  // ================================================================ ऐप-वीडियो
  group('ऐप-वीडियो: drawer → floating controller, स्पर्श-घेरे, promo पट्टी', () {
    for (final lang in ['hi', 'en']) {
      testWidgets('$lang drawer की "वीडियो बनाएँ" → sheet → controller (खिसके) → स्पर्श-घेरा → बंद करें → CTA outro → शेयर', (t) async {
        _phone(t);
        await t.runAsync(_fonts);
        late AppState st;
        await t.runAsync(() async => st = await _user(lang: lang));
        RecordStore(st)
          ..seen = true
          ..save();
        final port = FakeRecorderPort();
        RecordingController.instance = RecordingController(port: port, now: () => _now);
        await t.pumpWidget(_app(st, const Scaffold(drawer: SizedBox(width: 288, child: AppDrawer()), body: Center(child: Text('home'))), layer: true));
        final sc = t.state<ScaffoldState>(find.byType(Scaffold).first);
        sc.openDrawer();
        await _settle(t, 4);
        await t.scrollUntilVisible(find.byKey(const ValueKey('dr_video')), 200, scrollable: find.byType(Scrollable).first);
        // v0.3.6: मेनू में नए खंड — item किनारे पर न रहे
        await t.drag(find.byType(Scrollable).first, const Offset(0, -160));
        await _settle(t, 2);
        await t.tap(find.byKey(const ValueKey('dr_video')));
        await _settle(t, 6);
        expect(find.byKey(const ValueKey('rec_setup')), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('rec_go')));
        await _settle(t, 2);
        expect(port.calls.last, 'start:mic=true:game=true:600');
        await _settle(t, 5);
        expect(find.byKey(const ValueKey('rec_float')), findsOneWidget);
        expect(find.byKey(const ValueKey('rec_bar')), findsNothing);
        expect(find.text('@aarav_kne · oprep.in'), findsOneWidget, reason: 'ऐप-वीडियो में ज़िला नहीं');
        final p0 = t.getTopLeft(find.byKey(const ValueKey('rec_float')));
        await t.drag(find.byKey(const ValueKey('rec_float_drag')), const Offset(40, 300));
        await t.pump();
        expect(t.getTopLeft(find.byKey(const ValueKey('rec_float'))), isNot(p0));
        await t.tapAt(const Offset(180, 420));
        await t.pump(const Duration(milliseconds: 80));
        expect(find.byKey(const ValueKey('touch_rings')), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_app_recording.png'));
        await _settle(t, 8);
        await t.tap(find.byKey(const ValueKey('rec_stop')));
        await t.pump();
        await t.pump();
        expect(find.byKey(const ValueKey('rec_outro_overlay')), findsOneWidget);
        expect(find.byKey(const ValueKey('ro_result')), findsNothing);
        await _settle(t, 6);
        expect(find.byKey(const ValueKey('rec_share_screen')), findsOneWidget);
        expect(find.byKey(const ValueKey('rs_again')), findsNothing, reason: 'ऐप-वीडियो में "फिर से खेलें" नहीं');
        await _end(t);
      });
    }

    testWidgets('promo: username-पट्टी नहीं, ALFA badge (Powered by + Enquiry) पूरी रिकॉर्डिंग में', (t) async {
      _phone(t);
      await t.runAsync(_fonts);
      late AppState st;
      await t.runAsync(() async => st = await _user(lang: 'hi'));
      await _recording(RecMode.promo, prefs: RecordPrefs()..face = false);
      await t.pumpWidget(_app(st, const Scaffold(body: Center(child: Text('OPrep'))), layer: true));
      await _settle(t, 2);
      expect(find.byKey(const ValueKey('rec_strip_promo')), findsOneWidget);
      expect(find.text(alfaPowered), findsOneWidget);
      expect(find.text(alfaEnquiry), findsOneWidget);
      expect(find.textContaining('@aarav_kne'), findsNothing);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/hi_promo_recording.png'));
      await _end(t);
    });

    testWidgets('स्पर्श-घेरे: खेल-मोड में बंद', (t) async {
      late AppState st;
      await t.runAsync(() async => st = await _user(sign: false));
      await _recording(RecMode.game);
      await t.pumpWidget(_app(st, const Scaffold(body: SizedBox.expand()), layer: true));
      await t.pump();
      await t.tapAt(const Offset(100, 300));
      await t.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const ValueKey('touch_rings')), findsNothing);
      await _end(t);
    });

    testWidgets('दूसरों के संदेश वाली स्क्रीन: रिकॉर्डिंग शुरू होते ही एक बार सूचना', (t) async {
      late AppState st;
      await t.runAsync(() async => st = await _user(sign: false));
      final rc = RecordingController(port: FakeRecorderPort(), now: () => _now);
      RecordingController.instance = rc;
      await t.pumpWidget(_app(st, const Scaffold(body: OthersMessagesNotice(child: Text('chat')))));
      await t.pump();
      expect(find.text(st.s.t('rec_others_notice')), findsNothing);
      await rc.start(mode: RecMode.app);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(st.s.t('rec_others_notice')), findsOneWidget);
      await _end(t);
    });
  });

  // ================================================================ शेयर-स्क्रीन
  group('शेयर-स्क्रीन', () {
    for (final lang in ['hi', 'en']) {
      testWidgets('$lang कैप्शन अपने-आप copy; WhatsApp सीधे; Instagram न हो → सूचना + system sheet; गैलरी; फिर से खेलें — golden', (t) async {
        _phone(t);
        await t.runAsync(_fonts);
        late AppState st;
        await t.runAsync(() async => st = await _user(lang: lang));
        final port = FakeRecorderPort();
        RecordingController.instance = RecordingController(port: port);
        await t.pumpWidget(_app(st, RecordShareScreen(result: port.stopResult, mode: RecMode.game, summary: _summary)));
        await _settle(t, 3);
        expect(clip.single, buildCaption(st.s, exam: 'sipahi', correct: 9, total: 10, seconds: 48));
        expect(find.byKey(const ValueKey('rs_copied')), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_share.png'));
        await t.tap(find.byKey(const ValueKey('rs_share_wa')));
        await t.pump();
        expect(port.calls.last, 'share:com.whatsapp');
        await t.tap(find.byKey(const ValueKey('rs_share_ig')));
        await t.pump();
        expect(port.calls.sublist(port.calls.length - 2), ['share:com.instagram.android', 'share:sheet']);
        expect(find.text(st.s.f('rs_missing', {'a': 'Instagram'})), findsOneWidget);
        await t.scrollUntilVisible(find.byKey(const ValueKey('rs_gallery')), 200);
        await t.tap(find.byKey(const ValueKey('rs_gallery')));
        await t.pump();
        expect(port.calls.last, 'view');
        await _end(t);
      });
    }
  });

  // ================================================================ drawer (J)
  group('drawer का नया रूप', () {
    for (final lang in ['hi', 'en']) {
      for (final w in [360.0, 320.0]) {
        testWidgets('$lang ${w.toInt()} drawer: सुनहरी पट्टियाँ, item-रेखाएँ, "वीडियो बनाएँ", आख़िर में ALFA कार्ड + पंक्ति', (t) async {
          _phone(t, w: w);
          await t.runAsync(_fonts);
          late AppState st;
          await t.runAsync(() async => st = await _user(lang: lang));
          final dw = w * .8 > 320 ? 320.0 : w * .8;
          await t.pumpWidget(_app(st, Scaffold(drawer: SizedBox(width: dw, child: const AppDrawer()), body: const SizedBox())));
          t.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
          await _settle(t, 5);
          expect(find.byKey(ValueKey('dr_band_${st.s.t('dr_g_material')}')), findsOneWidget);
          expect(find.byKey(const ValueKey('drawer_glow')), findsOneWidget);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_${w.toInt()}_drawer_1.png'));
          await t.scrollUntilVisible(find.byKey(const ValueKey('dr_alfa_line')), 300, scrollable: find.byType(Scrollable).first);
          await _settle(t, 2);
          expect(find.byKey(const ValueKey('dr_about')), findsOneWidget);
          expect(find.byKey(ValueKey('dr_band_${st.s.t('dr_g_help')}')), findsOneWidget);
          expect(find.text(alfaLine), findsOneWidget);
          expect(find.text(st.s.t('dr_video')), findsOneWidget);
          // About एक ही बार (बीच से हटाकर आख़िर में)
          expect(find.text(st.s.t('about')), findsNothing, reason: 'ALFA कार्ड में "ALFA" अलग चमकता है');
          // आख़िरी item ALFA कार्ड ही
          final about = t.getRect(find.byKey(const ValueKey('dr_about')));
          final privacy = t.getRect(find.byKey(const ValueKey('dr_privacy')));
          expect(about.top, greaterThan(privacy.bottom));
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v34/${lang}_${w.toInt()}_drawer_2.png'));
          await _end(t);
        });
      }
    }
  });
}
