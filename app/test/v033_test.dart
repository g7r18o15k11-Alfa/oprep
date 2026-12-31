// v0.3.3: चुनौती (logic + service + पूरा खेल-रास्ता, नक़ली cloud), सूचनाएँ (listeners → फ़ोन), FCM token, रिकॉर्डिंग
// (controller + परत), शेयर-कार्ड, पहली बार का मार्गदर्शन (+ आवाज़), CA विषय-टैग। goldens: हिं/EN × 360×800 (कुछ 320)।
// चलाएँ: flutter test test/v033_test.dart   (goldens बदलें: --update-goldens)
// सुरक्षा-नियम: firebase/tests/challenges.test.mjs (emulator)।
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/live_service.dart';
import 'package:oprep/cloud/notify_service.dart';
import 'package:oprep/cloud/push_service.dart';
import 'package:oprep/content/ca_tagger.dart';
import 'package:oprep/content/feeds.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/recorder.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/screens/current_affairs.dart';
import 'package:oprep/screens/game_practice.dart';
import 'package:oprep/screens/settings.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/coach_marks.dart';
import 'package:oprep/core/strings_hi.dart';
import 'package:oprep/core/strings_en.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/record_layer.dart';
import 'package:oprep/widgets/share_card.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime(2026, 12, 2, 10);

Future<AppState> _user(MemoryDocStore db, String uid, String name, {String lang = 'hi', bool sign = true}) async {
  SharedPreferences.setMockInitialValues({});
  final st = await AppState.create(
      repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400), clock: Clock(_now), cloud: CloudService(store: db, auth: MemoryAuth(nextUid: uid)));
  st.lang = lang;
  st.onboarded = true;
  st.profile = Profile()
    ..name = name
    ..dob = '2005-06-15'
    ..gender = 'M'
    ..domicile = 'BR'
    ..exams = ['sipahi']
    ..createdAt = '2026-11-28';
  st.currentExam = 'sipahi';
  await st.repo.manifest('sipahi');
  if (sign) {
    expect(await st.cloud.signIn(), isNull);
    expect(await st.cloud.createAccount(name), isNull);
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

/// नक़ली खेल: पहले [right] प्रश्न सही (3 s), बाकी ग़लत; ऐप के hooks भी बुलाता है (प्रगति/सिक्के वही रास्ता)
class _Game {
  int right = 7, ms = 3000;
  final calls = <(PracticeRequest, ArcadeConfig)>[];
  Future<PracticeOutcome?> open(BuildContext context, {required ArcadeConfig config, required PracticeRequest request, Future<void> Function()? openExamRunner}) async {
    calls.add((request, config));
    final out = <DrillQuestionResult>[];
    for (final (i, q) in request.questions.indexed) {
      final it = q.toDrillItem(config.lang)!;
      final ok = i < right;
      final r = DrillQuestionResult(itemId: it.id, ref: it.ref, correct: ok, chosenIndex: ok ? it.correctIndex : (it.correctIndex + 1) % it.options.length, ms: ms, allottedMs: 10000);
      out.add(r);
      config.hooks.onQuestionResult?.call(r);
    }
    return PracticeOutcome(results: out, rounds: 1, bestScore: 0, seconds: request.questions.length * ms ~/ 1000);
  }
}

Map<String, dynamic> _liveDoc() => {
      'a': 'u_a', 'b': 'u_b', 'an': 'aarav_kne', 'bn': 'rahul_bpsc', 'kind': 'math', 'title': 'गुणा · पहाड़े 2–10', 'exam': '', 'ref': 'mr.mul.0', 'att': 'lv-7',
      'seed': 7, 'n': 10, 'items': [for (var i = 0; i < 10; i++) {'p': '$i × 7 = ?', 'o': ['${i * 7}', '${i * 7 + 1}', '${i * 7 + 2}', '${i * 7 + 3}'], 'a': 0, 's': 'math'}],
      'state': 'invite', 'at': _now.subtract(const Duration(seconds: 20)),
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Game game;
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async {
      if (call.method == 'simCountry') return 'in';
      if (call.method == 'notifStatus') return 'granted';
      return true;
    });
    RecordingController.instance = RecordingController(port: FakeRecorderPort());
    FaceCam.enabled = false;
  });
  setUp(() {
    game = _Game();
    GamePractice.opener = game.open;
    Speaker.instance = FakeSpeaker();
    NotifyService.port = FakeNotifyPort();
    NotifyService.foreground = () => false;
    LiveService.localNowOverride = () => _now.millisecondsSinceEpoch;
  });
  tearDown(() {
    GamePractice.opener = ArcadePractice.open;
  });

  // ================================================================ सूचनाएँ
  group('NotifyService + PushService', () {
    test('listeners → फ़ोन की सूचना (नई, हाल की, प्रकार चालू) — एक ही बार; बंद प्रकार नहीं', () async {
      final port = FakeNotifyPort();
      NotifyService.port = port;
      final db = MemoryDocStore(now: () => _now);
      final b = await _user(db, 'u_b', 'rahul_bpsc');
      final n = NotifyService.of(b);
      n.start();
      expect(n.listening, isTrue);
      db.docs['duel/u_a_u_b'] = _liveDoc();
      await db.commit([WriteOp.merge('friends/u_b/list/u_x', {'status': 'in', 'username': 'neha_2026', 'at': _now, 'ch': true})]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(port.posted.map((p) => p.$1).toSet(), {'challenge', 'friend'});
      expect(port.posted.firstWhere((p) => p.$1 == 'challenge').$3, b.s.f('nt_lv_new', {'u': 'aarav_kne'}));
      // लाइव चैलेंज: "स्वीकार करें" बटन वाली सूचना, tag = FCM वाला
      final live = port.lives[port.posted.indexWhere((p) => p.$1 == 'challenge')]!;
      expect(live.matchId, 'u_a_u_b');
      expect(live.acceptLabel, b.s.t('lv_accept'));
      expect(port.posted.firstWhere((p) => p.$1 == 'challenge').$2, 'lv:u_a_u_b:${_now.subtract(const Duration(seconds: 20)).millisecondsSinceEpoch}');
      expect(port.posted.firstWhere((p) => p.$1 == 'friend').$3, b.s.f('nt_fr_ch', {'u': 'neha_2026'}));
      final before = port.posted.length;
      await db.commit([WriteOp.merge('presence/u_b', {'x': 1})]); // कोई भी बदलाव → फिर snapshot
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(port.posted.length, before); // दोबारा नहीं
      n.setEnabled('loot', false);
      await db.commit([WriteOp.set('lootInv/u_b/list/r1', {'from': 'u_x', 'name': 'neha_2026', 'at': _now})]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(port.posted.where((p) => p.$1 == 'loot'), isEmpty);
      // 2 मिनट से पुराना न्योता — सूचना नहीं
      db.docs['duel/u_q_u_b'] = {..._liveDoc(), 'a': 'u_q', 'at': _now.subtract(const Duration(minutes: 3))};
      await db.commit([WriteOp.merge('presence/u_b', {'x': 2})]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(port.posted.where((p) => p.$2.contains('u_q_u_b')), isEmpty);
      n.stop();
      expect(n.listening, isFalse);
    });
    test('Android 13 अनुमति: पहले पूछा नहीं + "ask" = पूछें; एक बार बाद नहीं', () async {
      final port = FakeNotifyPort()..perm = 'ask';
      NotifyService.port = port;
      final st = await _user(MemoryDocStore(now: () => _now), 'u_a', 'aarav_kne', sign: false);
      final n = NotifyService.of(st);
      expect(await n.shouldAsk(), isTrue);
      await n.request();
      expect(port.requests, 1);
      expect(await n.shouldAsk(), isFalse);
    });
    test('FCM token: login पर निजी doc में (भाषा, बंद प्रकार), logout पर हटे और फ़ोन से भी मिटे', () async {
      final db = MemoryDocStore(now: () => _now);
      final fake = _FakePush();
      PushService.instance.port = fake;
      await PushService.instance.register(db, 'u_a', lang: 'en', off: ['loot']);
      expect(db.docs['users/u_a/private/push']?['t'], ['tok-1']);
      expect(db.docs['users/u_a/private/push']?['lang'], 'en');
      expect(db.docs['users/u_a/private/push']?['off'], ['loot']);
      fake.refresh.add('tok-2');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(db.docs['users/u_a/private/push']?['t'], ['tok-1', 'tok-2']);
      await PushService.instance.signOut();
      expect(db.docs['users/u_a/private/push']?['t'], ['tok-1']);
      expect(fake.deleted, 1);
      PushService.instance.port = null;
    });
  });

  // ================================================================ रिकॉर्डिंग (v0.3.4 में नया pipeline — परत/goldens v034_test.dart में)
  group('रिकॉर्डिंग (Dart हिस्सा)', () {
    test('शुरू → चल रही → रुकी → गैलरी; अनुमति न मिले तो कैमरा/माइक बंद; Android की अनुमति मना', () async {
      final port = FakeRecorderPort()..grant = {'camera': false, 'mic': true, 'storage': true};
      var t = DateTime(2026, 12, 2, 10);
      final rc = RecordingController(port: port, now: () => t);
      await rc.askPermissions();
      expect(rc.cameraOn, isFalse);
      expect(rc.micOn, isTrue);
      expect(port.calls.first, 'perm:camera,mic'); // Android 10+: storage नहीं पूछते
      expect(await rc.start(), isTrue);
      expect(port.calls.last, 'start:mic=true:game=false:180');
      expect(rc.state, RecState.recording);
      t = t.add(const Duration(seconds: 65));
      expect(mmss(rc.elapsed), '1:05');
      await rc.stop();
      await Future<void>.delayed(Duration.zero);
      expect(rc.state, RecState.saved);
      expect(rc.last!.inGallery, isTrue);
      rc.dismiss();
      expect(rc.state, RecState.idle);
      port.startResult = const StartResult(false, error: 'denied');
      expect(await rc.start(), isFalse);
      expect(rc.error, 'rec_err_denied');
      expect(rc.state, RecState.idle);
      rc.dispose();
    });
    test('Android 9: storage भी पूछें; 3 मिनट/सिस्टम से अपने-आप रुकी; ऐप पीछे गया → रुके; खेल बंद → रुके', () async {
      final port = FakeRecorderPort()..sdkInt = 28;
      final rc = RecordingController(port: port);
      await rc.askPermissions();
      expect(port.calls.first, 'perm:camera,mic,storage');
      await rc.start();
      port.autoStop(const RecordResult(ok: true, path: '/c/x.mp4', gallery: '/sdcard/Movies/OPrep/x.mp4', seconds: 180, reason: 'max'));
      expect(rc.state, RecState.saved);
      expect(rc.last!.reason, 'max');
      rc.dismiss();
      await rc.start();
      rc.onAppPaused();
      await Future<void>.delayed(Duration.zero);
      expect(port.calls.where((c) => c == 'stop').length, 1);
      rc.dismiss();
      rc.enterGame();
      await rc.start();
      rc.exitGame();
      await Future<void>.delayed(Duration.zero);
      expect(port.calls.where((c) => c == 'stop').length, 2);
      // ख़ाली/बहुत छोटी
      rc.dismiss();
      await rc.start();
      port.autoStop(const RecordResult(ok: false, error: 'empty'));
      expect(rc.state, RecState.failed);
      expect(rc.error, 'rec_err_empty');
      rc.dispose();
    });
  });

  // ================================================================ शेयर-कार्ड
  group('शेयर-कार्ड', () {
    setUpAll(_fonts);
    final cards = {
      'win': ShareAch.gameWin(title: 'गुणा · पहाड़े 2–10', score: 112, other: 'rahul_bpsc'),
      'level': ShareAch.levelUp(level: 'Gold'),
      'badge': ShareAch.badge(name: '7 दिन लगातार'),
      'streak': ShareAch.streak(days: 30),
      'rank': ShareAch.rank(rank: 3, exam: 'बिहार पुलिस सिपाही'),
    };
    for (final lang in ['hi', 'en']) {
      for (final e in cards.entries) {
        for (final z in ShareSize.values) {
          testWidgets('$lang ${e.key} ${z.name}', (t) async {
            final sz = logicalSize(z);
            t.view.physicalSize = Size(sz.width * sharePixelRatio, sz.height * sharePixelRatio);
            t.view.devicePixelRatio = sharePixelRatio;
            late AppState st;
            await t.runAsync(() async => st = await _user(MemoryDocStore(now: () => _now), 'u_a', 'aarav_kne', lang: lang, sign: false));
            st.profile.name = 'Aarav Kumar Singh'; // असली नाम — कार्ड पर कभी नहीं
            await t.pumpWidget(AppScope(
                notifier: st,
                child: MaterialApp(
                    theme: buildTheme(),
                    debugShowCheckedModeBanner: false,
                    home: Center(child: ShareCard(ach: e.value, size: z, username: 'aarav_kne', level: 4, equipped: const [])))));
            await t.pump();
            // निजता: असली नाम नहीं
            expect(find.textContaining(st.profile.name), findsNothing);
            expect(find.text('oprep.in'), findsOneWidget);
            expect(find.text('OPrep · ALFA Academy'), findsOneWidget);
            // सिर्फ़ कुछ ही goldens (बाकी सिर्फ़ layout-जाँच)
            if ((lang == 'hi' && (e.key == 'win' || e.key == 'streak')) || (lang == 'en' && (e.key == 'level' || e.key == 'rank' || e.key == 'badge'))) {
              await expectLater(find.byType(ShareCard), matchesGoldenFile('goldens/v33/share_${lang}_${e.key}_${z.name}.png'));
            }
          });
        }
      }
    }
    testWidgets('शेयर-स्क्रीन: PNG 1080×1350 / 1080×1920 बनती है, share sheet को फ़ाइल', (t) async {
      _phone(t);
      late AppState st;
      await t.runAsync(() async => st = await _user(MemoryDocStore(now: () => _now), 'u_a', 'aarav_kne', sign: false));
      final shared = <List<XFile>>[];
      shareFiles = (f, text) async => shared.add(f);
      await t.pumpWidget(_app(st, ShareCardScreen(ach: ShareAch.streak(days: 30))));
      await t.pump();
      final s = t.state<ShareCardScreenState>(find.byType(ShareCardScreen));
      List<int>? png;
      await t.runAsync(() async => png = await s.capture());
      final img = await t.runAsync(() => decodeImageFromList(png! is Uint8List ? png! as Uint8List : Uint8List.fromList(png!)));
      expect((img!.width, img.height), (1080, 1350));
      await t.tap(find.text(st.s.t('sc_story')));
      await t.pump();
      await t.runAsync(() async => png = await s.capture());
      final img2 = await t.runAsync(() => decodeImageFromList(Uint8List.fromList(png!)));
      expect((img2!.width, img2.height), (1080, 1920));
    });
  });

  // ================================================================ मार्गदर्शन
  group('पहली बार का मार्गदर्शन', () {
    for (final lang in ['hi', 'en']) {
      testWidgets('$lang नया छात्र (v0.3.7): आज टैब पर 2 छोटे क़दम, हल्का परदा, कोई आवाज़ नहीं; छोड़ें; फिर नहीं', (t) async {
        _phone(t);
        await t.runAsync(_fonts);
        late AppState st;
        await t.runAsync(() async => st = await _user(MemoryDocStore(now: () => _now), 'u_a', 'aarav_kne', lang: lang, sign: false));
        st.store.write(TourStore.key, {'new': true, 'seen': <String>[]});
        final sp = FakeSpeaker();
        Speaker.instance = sp;
        await t.pumpWidget(_app(st, const HomeShell()));
        await t.pump(const Duration(milliseconds: 100));
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(milliseconds: 100));
        expect(find.byKey(const ValueKey('tour_bubble')), findsOneWidget);
        expect(find.text(st.s.f('tour_step', {'i': 1, 'n': 2})), findsOneWidget);
        expect(find.text(st.s.t('t7_tour_today_1')), findsOneWidget);
        expect(find.byKey(const ValueKey('tour_voice')), findsNothing);
        expect(sp.said, isEmpty);
        // परदा गहरा (सिर्फ़ लक्ष्य रोशन, बाकी डिम) · बुलबुला छोटा
        expect(SpotlightPainter.dimColor.a, greaterThan(.6));
        expect(t.getSize(find.byKey(const ValueKey('tour_bubble'))).width, lessThanOrEqualTo(300));
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v33/${lang}_tour_today_1.png'));
        await t.tap(find.byKey(const ValueKey('tour_next')));
        await t.pump();
        expect(find.text(st.s.t('t7_tour_today_2')), findsOneWidget);
        expect(sp.said, isEmpty);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v33/${lang}_tour_today_2.png'));
        await t.tap(find.byKey(const ValueKey('tour_skip')));
        await t.pump();
        expect(find.byKey(const ValueKey('tour_bubble')), findsNothing);
        expect(TourStore.seen(st, 'today'), isTrue);
        // पढ़ाई टैब पर उसका अपना (2 क़दम); साथी टैब पर अब कोई नहीं
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(3);
        await t.pump(const Duration(milliseconds: 100));
        await t.pump(const Duration(milliseconds: 500));
        await t.pump();
        await t.pump();
        expect(find.byKey(const ValueKey('tour_bubble')), findsNothing);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 1));
      });
    }
    testWidgets('पुराना छात्र (v0.3.3 से पहले onboarded) — कभी नहीं; "फिर से दिखाएँ" के बाद हाँ', (t) async {
      _phone(t);
      late AppState st;
      await t.runAsync(() async => st = await _user(MemoryDocStore(now: () => _now), 'u_a', 'aarav_kne', sign: false));
      TourStore.init(st); // onboarded = true → new: false
      expect(TourStore.active(st), isFalse);
      await t.pumpWidget(_app(st, const HomeShell()));
      await t.pump(const Duration(milliseconds: 700));
      expect(find.byKey(const ValueKey('tour_bubble')), findsNothing);
      TourStore.restart(st);
      expect(TourStore.active(st), isTrue);
      expect(TourStore.seen(st, 'today'), isFalse);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
    test('v0.3.7: सिर्फ़ आज / पढ़ाई / सेल्फ़ स्टडी रूम, हर एक पर अधिकतम 2 क़दम, strings दोनों भाषाओं में', () {
      expect(tours.keys.toSet(), {'today', 'study', 'room'});
      for (final e in tours.entries) {
        expect(e.value.length, inInclusiveRange(1, 2), reason: e.key);
        for (final step in e.value) {
          expect(stringsHi.containsKey(step.text) && stringsEn.containsKey(step.text), isTrue, reason: step.text);
        }
      }
    });
  });

  // ================================================================ CA विषय-टैग
  group('करंट अफ़ेयर्स विषय-टैग', () {
    CaBundle bundle() {
      final j = jsonDecode(File('test/fixtures/ca11-cards.json').readAsStringSync()) as Map<String, dynamic>;
      final cards = parseCaCards(j)!;
      final prac = parseCaPractice(jsonDecode(File('test/fixtures/ca11-practice.json').readAsStringSync()));
      final issue = CaIssue(id: '${j['id']}', ank: j['ank'] as int, from: DateTime.parse('${j['from']}'), to: DateTime.parse('${j['to']}'), label: '${j['title']}', cards: 'ca-cards.json');
      return CaBundle(issue, cards, prac, live: false);
    }

    test('बंडल वाला अंक: हर वन-लाइनर/MCQ पर अंक का अपना विषय; चुना विषय = सिर्फ़ उसी के', () {
      final b = bundle();
      final tags = {for (final t in caTags(b)) t.$1};
      expect(tags, containsAll(['बिहार', 'राष्ट्रीय', 'अर्थव्यवस्था', 'अंतरराष्ट्रीय', 'विज्ञान', 'खेल व अन्य']));
      expect(b.practice!.olTags.every((t) => t != null && tags.contains(t)), isTrue);
      expect(b.practice!.mcq.every((m) => m.tag != null && tags.contains(m.tag)), isTrue);
      final all = caOneLiners(b, null).length;
      var sum = 0;
      for (final t in tags) {
        final ol = caOneLiners(b, t);
        expect(ol.length, lessThan(all));
        sum += ol.length;
        final qs = caQuestions(b, tag: t);
        expect(qs.every((q) => b.practice!.mcq[int.parse(q.id.split('-').last)].tag == t), isTrue);
      }
      expect(sum, all); // हर पंक्ति ठीक एक विषय में
      // बिहार वाला एक जाना-पहचाना: "नीतीश सेतु" वाला MCQ बिहार में ही
      final bihar = caQuestions(b, tag: 'बिहार').map((q) => q.qHi).join('\n');
      expect(bihar.contains('नीतीश सेतु'), isTrue);
      expect(caQuestions(b, tag: 'खेल व अन्य').map((q) => q.qHi).join('\n').contains('नीतीश सेतु'), isFalse);
    });
    test('वेबसाइट का नया अंक (बिना टैग): ऐप ख़ुद हर पंक्ति को विषय देता है; जाँचे विषयों से 80%+ मेल', () {
      final b = bundle();
      final raw = jsonDecode(File('test/fixtures/ca11-practice.json').readAsStringSync()) as Map;
      final bare = {
        'ol': [for (final r in raw['ol'] as List) (r as List).take(2).toList()],
        'mcq': [for (final r in raw['mcq'] as List) (r as List).take(4).toList()],
      };
      final p = parseCaPractice(withCaTags(bare, b.cards, const {}))!, good = b.practice!;
      expect(p.oneLiners, good.oneLiners);
      expect([for (final m in p.mcq) m.q], [for (final m in good.mcq) m.q]);
      final got = [...p.olTags, ...p.mcq.map((m) => m.tag)], want = [...good.olTags, ...good.mcq.map((m) => m.tag)];
      expect(got.every(caTagOrder.contains), isTrue);
      final same = [for (var i = 0; i < got.length; i++) if (got[i] == want[i]) i].length;
      expect(same / got.length, greaterThan(.8), reason: '$same / ${got.length}');
    });
  });

  // ================================================================ सेटिंग: सूचनाएँ + मार्गदर्शन (goldens)
  group('सेटिंग', () {
    for (final lang in ['hi', 'en']) {
      testWidgets('$lang सूचना-switch और मार्गदर्शन', (t) async {
        _phone(t);
        await t.runAsync(_fonts);
        late AppState st;
        await t.runAsync(() async => st = await _user(MemoryDocStore(now: () => _now), 'u_a', 'aarav_kne', lang: lang, sign: false));
        (NotifyService.port as FakeNotifyPort).perm = 'ask';
        await t.pumpWidget(_app(st, const SettingsScreen()));
        await _settle(t, 4);
        await t.scrollUntilVisible(find.byKey(const ValueKey('set_nt_loot')), 300);
        await t.pump();
        expect(find.byKey(const ValueKey('set_nt_allow')), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/v33/${lang}_settings_notify.png'));
        await t.tap(find.byKey(const ValueKey('set_nt_loot')));
        await t.pump();
        expect(NotifyService.of(st).enabled('loot'), isFalse);
        await t.scrollUntilVisible(find.byKey(const ValueKey('set_tour_again')), 200);
        await t.tap(find.byKey(const ValueKey('set_tour_again')));
        await t.pump();
        expect(TourStore.active(st), isTrue);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 1));
      });
    }
  });
}

class _FakePush implements PushPort {
  final refresh = StreamController<String>.broadcast();
  int deleted = 0;
  @override
  Future<String?> token() async => 'tok-1';
  @override
  Stream<String> get onRefresh => refresh.stream;
  @override
  Future<void> deleteToken() async => deleted++;
}
