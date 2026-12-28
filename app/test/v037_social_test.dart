// v0.3.7 साथी-हिस्सा: लाइव चैलेंज का production-कारण (न-मौजूद duel पढ़ना मना) और debug-पंक्ति, साथ पढ़ें (दोनों फ़ोन पर
// वही नोट्स), घंटी + ऊपर का पत्ता (ग्रुप-संदेश, दोस्ती, नए सवाल), Coin Loot (आते ही तैयार, कोई भी शुरू करे, 4 में 2,
// फिर याद दिलाएँ), "अभी क्या हो रहा" (नाम-छिपाव का सम्मान), दोस्तों वाली फ़ोटो, "+N सिक्के" — और goldens (हिं/EN × 360/320)।
// चलाएँ: flutter test test/v037_social_test.dart   (goldens: --update-goldens)
import 'dart:io';
import 'support/test_fonts.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/coinloot_logic.dart';
import 'package:oprep/cloud/coinloot_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/inbox_service.dart';
import 'package:oprep/cloud/live_logic.dart';
import 'package:oprep/cloud/live_service.dart';
import 'package:oprep/cloud/notify_service.dart';
import 'package:oprep/cloud/photo_service.dart';
import 'package:oprep/cloud/qa_service.dart';
import 'package:oprep/cloud/sync_logic.dart';
import 'package:oprep/cloud/ticker_service.dart';
import 'package:oprep/cloud/together_service.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/engine/progress.dart';
import 'package:oprep/screens/cloud_ui.dart';
import 'package:oprep/screens/coinloot.dart';
import 'package:oprep/screens/inbox.dart';
import 'package:oprep/screens/invite_popups.dart';
import 'package:oprep/screens/leaderboard.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/qa.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/attention_popup.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/top_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _t0 = DateTime(2026, 12, 2, 10);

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

Future<AppState> _user(DocStore db, String uid, String name, Clock clock, {String lang = 'hi', bool fresh = true}) async {
  if (fresh) SharedPreferences.setMockInitialValues({});
  final st = await AppState.create(
      repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 400), clock: clock, cloud: CloudService(store: db, auth: MemoryAuth(nextUid: uid)));
  st.lang = lang;
  st.onboarded = true;
  st.profile = Profile()
    ..name = lang == 'hi' ? 'आरव कुमार सिंह' : 'Aarav Kumar Singh'
    ..dob = '2005-06-15'
    ..gender = 'M'
    ..domicile = 'BR'
    ..district = lang == 'hi' ? 'किशनगंज' : 'Kishanganj'
    ..exams = ['sipahi', 'daroga']
    ..createdAt = '2026-11-28';
  st.currentExam = 'sipahi';
  await st.repo.manifest('sipahi');
  expect(await st.cloud.signIn(), isNull);
  expect(await st.cloud.createAccount(name), isNull);
  return st;
}

void _befriend(Map<String, Map<String, dynamic>> docs, String a, String an, String b, String bn) {
  docs['friends/$a/list/$b'] = {'status': 'ok', 'username': bn, 'at': _t0, 'ch': true};
  docs['friends/$b/list/$a'] = {'status': 'ok', 'username': an, 'at': _t0, 'ch': true};
}

LiveMatch _mathDraft({int n = 5, int seed = 7}) => LiveMatch(
      id: '', a: '', b: '', an: '', bn: '', kind: LiveKind.math, title: 'गुणा', seed: seed, n: n, ref: 'mr.mul.0',
      items: [for (var i = 0; i < n; i++) LiveItem(prompt: '$i × 7 = ?', options: ['${i * 7}', '1', '2', '3'], answer: 0)],
    );

Widget _app(AppState st, Widget home, {bool layer = false}) => AppScope(
      notifier: st,
      child: Builder(builder: (context) {
        AppScope.of(context);
        return MaterialApp(
          theme: buildTheme(),
          debugShowCheckedModeBanner: false,
          navigatorKey: navigatorKey,
          builder: layer ? (c, child) => AttentionHost(navigatorKey: navigatorKey, child: FriendInviteBridge(child: child!)) : null,
          home: home,
        );
      }),
    );

void _phone(WidgetTester t, double w) {
  t.view.physicalSize = Size(w * 3, 800 * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _shot(WidgetTester t, String name) async {
  await _settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/v37/$name.png'));
}

Future<void> _teardown(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 3));
  TopBanners.instance.reset();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
    LiveService.autoTimers = false;
    NotifyService.port = FakeNotifyPort();
    NotifyService.foreground = () => true;
    expect(TopBanners.hold, greaterThanOrEqualTo(const Duration(seconds: 2)), reason: 'निदेशक: पत्ता कम-से-कम 2 s');
    TopBanners.hold = const Duration(milliseconds: 1500);
  });

  // ============================================================== 1. लाइव चैलेंज: production का कारण
  group('लाइव चैलेंज — पहली बार भेजना (production में "सर्वर ने अनुमति नहीं दी")', () {
    testWidgets('न-मौजूद duel पढ़ना मना हो (production जैसा) तब भी भेजना ठीक; दोस्त को न्योता मिलता है', (t) async {
      await t.runAsync(() async {
        final clock = Clock(_t0);
        final db = MemoryDocStore(now: clock.now);
        expect(db.denyMissingGet, contains('duel'));
        // पुष्टि: पढ़ना सच में मना है
        await expectLater(db.get('duel/x_y'), throwsA(isA<CloudError>().having((e) => e.code, 'code', 'permission-denied')));
        final a = await _user(db, 'u_a', 'aarav_kne', clock);
        _befriend(db.docs, 'u_a', 'aarav_kne', 'u_b', 'rahul_bpsc');
        final la = LiveService.of(a.cloud);
        final e = await la.send(f: const FriendRow(uid: 'u_b', username: 'rahul_bpsc', status: 'ok'), draft: _mathDraft());
        expect(e, isNull, reason: la.lastErrorDetail);
        expect(db.docs['duel/u_a_u_b']?['state'], 'invite');
        expect(db.docs['duel/u_a_u_b/p/u_a'], isNotNull);
        await la.close();
      });
    });

    testWidgets('असली इनकार पर: छात्र को सादा संदेश, हमारे लिए विफल path की पंक्ति', (t) async {
      await t.runAsync(() async {
        final clock = Clock(_t0);
        final db = MemoryDocStore(now: clock.now);
        final a = await _user(db, 'u_a', 'aarav_kne', clock);
        db.deny.add('duel/u_a_u_b');
        final la = LiveService.of(a.cloud);
        final e = await la.send(f: const FriendRow(uid: 'u_b', username: 'rahul_bpsc', status: 'ok'), draft: _mathDraft());
        expect(e, 'cl_rules');
        expect(la.lastErrorDetail, allOf(contains('live.send'), contains('commit set duel/u_a_u_b'), contains('permission-denied')));
      });
    });
  });

  // ============================================================== 2. साथ पढ़ें
  group('साथ पढ़ें — स्वीकार करते ही दोनों फ़ोन पर वही नोट्स', () {
    testWidgets('दोस्त: popup के "जुड़ें" से सीधे टॉपिक के नोट्स; मेज़बान: onLive', (t) async {
      _phone(t, 360);
      late AppState host, guest;
      late MemoryDocStore db;
      late String topicId;
      final lives = <TogetherSession>[];
      await t.runAsync(() async {
        final clock = Clock(_t0);
        db = MemoryDocStore(now: clock.now);
        host = await _user(db, 'u_h', 'neha_2026', clock);
        guest = await _user(db, 'u_g', 'aarav_kne', clock, fresh: false);
        _befriend(db.docs, 'u_h', 'neha_2026', 'u_g', 'aarav_kne');
        final m = host.repo.manifestIfLoaded('sipahi')!;
        final topic = m.topicById.values.first;
        topicId = topic.id;
        final th = TogetherService.of(host.cloud);
        expect(await th.start(const FriendRow(uid: 'u_g', username: 'aarav_kne', status: 'ok'), topic: topic.name('hi'), topicId: topic.id, exam: 'sipahi'), isNull);
        expect(th.session?.state, 'invited');
        await guest.cloud.loadGroups();
        await TogetherService.of(guest.cloud).checkInbox();
        expect(TogetherService.of(guest.cloud).invites, hasLength(1));
      });
      TogetherService.onLive = lives.add;
      await t.pumpWidget(_app(guest, const Scaffold(body: SizedBox()), layer: true));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await _settle(t);
      // बाद में bridge onLive को अपने हाथ में लेता है — टेस्ट का संग्रह फिर लगाएँ
      TogetherService.onLive = lives.add;
      expect(find.byType(AttentionPopup), findsOneWidget);
      await t.tap(find.text(guest.s.t('tg_join')));
      for (var i = 0; i < 10; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.byType(NotesScreen), findsOneWidget, reason: 'मेहमान के फ़ोन पर नोट्स खुले');
      expect(db.docs['groups/${TogetherService.of(guest.cloud).session!.gid}/together/s']?['state'], 'live');
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      expect(lives.map((s) => s.topicId), [topicId], reason: 'मेज़बान के फ़ोन को पता चला → वही नोट्स');
      await _teardown(t);
      TogetherService.onLive = null;
    });
  });

  // ============================================================== 3. घंटी, पत्ता, ग्रुप-संदेश, नए सवाल
  group('घंटी 🔔 और ऊपर का पत्ता', () {
    testWidgets('दोस्त का ग्रुप-संदेश → घंटी + पत्ता (चैट खुली हो तो नहीं); दोबारा नहीं; पढ़ा', (t) async {
      late AppState a, b;
      late MemoryDocStore db;
      final banners = <InboxItem>[];
      await t.runAsync(() async {
        final clock = Clock(_t0);
        db = MemoryDocStore(now: clock.now);
        a = await _user(db, 'u_a', 'aarav_kne', clock);
        b = await _user(db, 'u_b', 'rahul_bpsc', clock, fresh: false);
        expect(await a.cloud.createGroup('सिपाही टीम', topic: ''), isNull);
        for (final (x, y) in [(a, b), (b, a)]) {
          db.docs['friends/${x.cloud.uid}/list/${y.cloud.uid}'] = {'status': 'ok', 'username': y.cloud.username, 'at': DateTime(2026)};
        }
        final g = a.cloud.groups.single;
        expect(await a.cloud.inviteByUsername(g, 'rahul_bpsc'), isNull);
        InboxService.onBanner = banners.add;
        NotifyService.of(a).start();
        await Future<void>.delayed(const Duration(milliseconds: 30));
        // b लिखे
        await b.cloud.loadGroups();
        // चैट खुलते ही सदस्य-दस्तावेज़ बनता है (ऐप जैसा)
        await a.cloud.messages(a.cloud.groups.single).first;
        await b.cloud.messages(b.cloud.groups.single).first;
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(await b.cloud.send(b.cloud.groups.single, 'कल 6 बजे टेस्ट करेंगे'), isNull);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        final inbox = InboxService.of(a);
        final gm = inbox.items.where((i) => i.kind == InboxKind.group && i.id.startsWith('gm:')).toList();
        expect(gm, hasLength(1));
        // v0.3.8: पत्ते पर सिर्फ़ "@username: संदेश"
        expect(gm.single.title, '@rahul_bpsc: कल 6 बजे टेस्ट करेंगे');
        expect(gm.single.body, 'सिपाही टीम');
        expect(gm.single.go, {'open': 'group', 'gid': g.id});
        expect(banners.where((x) => x.id == gm.single.id), hasLength(1));
        // अपना संदेश: कुछ नहीं · v0.3.8: लगातार कई संदेश, कोई इंतज़ार नहीं
        expect(await a.cloud.send(a.cloud.groups.single, 'ठीक है'), isNull);
        expect(await a.cloud.send(a.cloud.groups.single, 'मैं भी आऊँगा'), isNull);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(inbox.items.where((i) => i.id.startsWith('gm:')), hasLength(1));
        // चैट खुली: पत्ता नहीं, पढ़ी हुई
        NotifyService.openChatGid = g.id;
        clock.advance(const Duration(seconds: 5)); // नक़ली घड़ी: अलग समय ताकि "सबसे नया" साफ़ हो
        expect(await b.cloud.send(b.cloud.groups.single, 'दूसरा संदेश'), isNull);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        final two = inbox.items.where((i) => i.id.startsWith('gm:')).toList();
        expect(two, hasLength(2));
        expect(two.first.read, isTrue);
        expect(banners.where((x) => x.id.startsWith('gm:')), hasLength(1));
        NotifyService.openChatGid = null;
        expect(inbox.unread, greaterThanOrEqualTo(1));
        inbox.markAllRead();
        expect(inbox.unread, 0);
        NotifyService.of(a).stop();
        InboxService.onBanner = null;
      });
    });

    testWidgets('नए सवाल: सिर्फ़ योग्य छात्र को, कई हों तो एक पंक्ति; पहली बार आधार', (t) async {
      await t.runAsync(() async {
        final clock = Clock(_t0);
        final db = MemoryDocStore(now: clock.now);
        final a = await _user(db, 'u_a', 'aarav_kne', clock);
        final ns = NotifyService.of(a);
        final inbox = InboxService.of(a);
        void q(String id, int minAgo, {String uid = 'x'}) => db.docs['qa/$id'] = {
              'uid': uid, 'name': 'priya', 'exam': 'sipahi', 'subj': 'polity', 'text': 'अनुच्छेद 21 क्या है? $id', 'img': false,
              'at': clock.now().subtract(Duration(minutes: minAgo)), 'ans': 0, 'ok': false, 'reports': 0, 'hidden': false,
            };
        q('q1', 30);
        // योग्य नहीं: कुछ नहीं
        expect(QaService.of(a.cloud).eligible, isFalse);
        expect(await ns.pollQa(force: true), 0);
        for (var i = 0; i < 140; i++) {
          a.progress.qa['q$i'] = QStat(1, i % 10 < 7 ? 1 : 0, i % 10 < 7);
        }
        a.coins.earn('quiz', 500, popup: false);
        expect(QaService.of(a.cloud).eligible, isTrue);
        expect(await ns.pollQa(force: true), 0); // आधार
        clock.advance(const Duration(minutes: 11));
        q('q2', 2);
        q('q3', 1);
        q('mine', 1, uid: 'u_a');
        expect(await ns.pollQa(force: true), 2);
        final qa = inbox.items.where((i) => i.kind == InboxKind.qa).toList();
        expect(qa, hasLength(1));
        expect(qa.single.title, a.s.f('s7_qa_new', {'n': 2, 'e': a.examName('sipahi')}));
      });
    });
  });

  // ============================================================== 4. Coin Loot
  group('Coin Loot — आते ही तैयार, कोई भी शुरू करे, 4 में 2, फिर याद दिलाएँ', () {
    testWidgets('दोस्त सीधे जुड़ा (कोड अपने-आप), दोनों तैयार, दोस्त भी "चालू करें" दबा सके', (t) async {
      await t.runAsync(() async {
        final clock = Clock(_t0);
        final db = MemoryDocStore(now: clock.now);
        final a = await _user(db, 'u_a', 'aarav_kne', clock);
        final b = await _user(db, 'u_b', 'rahul_bpsc', clock, fresh: false);
        _befriend(db.docs, 'u_a', 'aarav_kne', 'u_b', 'rahul_bpsc');
        for (final s in [a, b]) {
          s.coins.earn('study5', 600, popup: false);
        }
        final la = CoinLootService.of(a.cloud)..autoDrive = false;
        final lb = CoinLootService.of(b.cloud)..autoDrive = false;
        expect(await la.create(mode: LootMode.qa, size: 4, entry: 20, nq: 10, subj: 'mix', sname: 'मिश्रित'), isNull);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        final rid = la.rid!;
        expect(db.docs['loot/$rid/lootP/u_a']!['ready'], isTrue, reason: 'host आते ही तैयार');
        expect(la.startBlock, 'wait');
        expect(await la.invite('u_b', name: 'rahul_bpsc'), isNull);
        expect(la.waitingFor, {'u_b': 'rahul_bpsc'});
        // "फिर याद दिलाएँ" = वही न्योता, नया समय
        clock.advance(const Duration(seconds: 30));
        expect(await la.remind('u_b', 'rahul_bpsc'), isNull);
        expect(db.docs['lootInv/u_b/list/$rid']!['at'], clock.now());
        // b: popup → सीधे (कोड अपने-आप)
        final r = await lb.peek(db.docs['loot/$rid']!['code'] as String);
        expect(await lb.joinRoom(r!), isNull);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(db.docs['loot/$rid/lootP/u_b']!['team'], 'B', reason: '4 वाले कमरे में भी आमने-सामने');
        expect(db.docs['loot/$rid/lootP/u_b']!['ready'], isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(la.waitingFor, isEmpty);
        expect(lb.startBlock, isNull);
        expect(lb.canStart, isTrue);
        expect(await lb.start(), isNull, reason: 'host नहीं, फिर भी शुरू');
        expect(db.docs['loot/$rid']!['state'], 'live');
        await la.close();
        await lb.close();
      });
    });
  });

  // ============================================================== 5. "अभी क्या हो रहा" (ticker)
  group('"अभी क्या हो रहा" — username, नाम-छिपाव का सम्मान', () {
    testWidgets('नाम दिखाना बंद = न लिखूँ; दूसरे का नाम तभी जब उसकी बोर्ड-entry हो; अपनी घटना पत्ते में नहीं', (t) async {
      await t.runAsync(() async {
        final clock = Clock(_t0);
        final db = MemoryDocStore(now: clock.now);
        final a = await _user(db, 'u_a', 'aarav_kne', clock);
        final b = await _user(db, 'u_b', 'rahul_bpsc', clock, fresh: false);
        final ta = TickerService.of(a.cloud);
        await ta.post('grp', otherUid: 'u_c', otherName: 'chandan');
        expect(db.docs['ticker/u_a_grp']!['b'], isNull, reason: 'chandan बोर्ड पर नहीं (नाम छिपाया)');
        db.docs['boards/sipahi_all/entries/u_c'] = {'username': 'chandan', 'coins': 10, 'studyMin': 1, 'at': _t0};
        clock.advance(const Duration(minutes: 6));
        await ta.post('grp', otherUid: 'u_c', otherName: 'chandan');
        expect(db.docs['ticker/u_a_grp']!['b'], 'chandan');
        expect(db.docs['ticker/u_a_grp']!['a'], 'aarav_kne');
        a.setBoardVisible(false);
        await ta.post('win');
        expect(db.docs['ticker/u_a_win'], isNull);
        final shown = <TickerEvent>[];
        TickerService.of(b.cloud).onEvent = shown.add;
        final e = await TickerService.of(b.cloud).poll(force: true);
        expect(e?.a, 'aarav_kne');
        expect(b.s.f(e!.key, {'a': e.a, 'b': e.b ?? ''}), '@aarav_kne ने @chandan को स्टडी ग्रुप में बुलाया');
        expect(await ta.poll(force: true), isNull, reason: 'अपनी घटना नहीं');
        await TickerService.purge(db, 'u_a');
        expect(db.docs.keys.where((k) => k.startsWith('ticker/u_a_')), isEmpty);
      });
    });
  });

  // ============================================================== 6. दोस्तों वाली फ़ोटो
  group('दोस्तों वाली फ़ोटो', () {
    test('256 px चौकोर, ≤ 60 KB', () {
      final im = img.Image(width: 1200, height: 800);
      for (final p in im) {
        p
          ..r = (p.x * 7) % 255
          ..g = (p.y * 3) % 255
          ..b = (p.x ^ p.y) % 255;
      }
      final out = compressAvatar(Uint8List.fromList(img.encodeJpg(im, quality: 95)))!;
      expect(out.length, lessThanOrEqualTo(PhotoRules.maxBytes));
      final d = img.decodeJpg(out)!;
      expect((d.width, d.height), (256, 256));
    });
    testWidgets('लगाना/हटाना, दोस्त की फ़ोटो की शिकायत = छिपे + reports/', (t) async {
      await t.runAsync(() async {
        final clock = Clock(_t0);
        final db = MemoryDocStore(now: clock.now);
        final a = await _user(db, 'u_a', 'aarav_kne', clock);
        final pa = PhotoService.of(a.cloud);
        expect(await pa.setMine(Uint8List.fromList(List.filled(1000, 7))), isNull);
        expect(db.docs['photo/u_a'], isNotNull);
        expect(pa.mine, hasLength(1000));
        db.docs['photo/u_b'] = {'b': Uint8List.fromList(List.filled(10, 1)), 'at': _t0};
        expect(await pa.photoOf('u_b'), hasLength(10));
        await pa.reportAndHide('u_b', 'rahul_bpsc');
        expect(await pa.photoOf('u_b'), isNull);
        expect(db.docs.entries.where((e) => e.key.startsWith('reports/') && e.value['kind'] == 'photo'), hasLength(1));
        expect(await pa.removeMine(), isNull);
        expect(db.docs['photo/u_a'], isNull);
        expect(pa.mine, isNull);
      });
    });
  });

  // ============================================================== goldens
  for (final lang in ['hi', 'en']) {
    for (final w in [360.0, 320.0]) {
      final tag = '${lang}_${w.toInt()}';
      Future<(AppState, MemoryDocStore)> me(WidgetTester t) async {
        late AppState st;
        late MemoryDocStore db;
        await t.runAsync(() async {
          final clock = Clock(_t0);
          db = MemoryDocStore(now: clock.now);
          st = await _user(db, 'u_me', 'aarav_kne', clock, lang: lang);
          for (var i = 0; i < 140; i++) {
            st.progress.qa['q$i'] = QStat(1, i % 10 < 5 ? 1 : 0, i % 10 < 5);
          }
          st.coins.earn('study5', 1400, popup: false);
          await st.repo.manifest('daroga');
        });
        return (st, db);
      }

      testWidgets('$tag coin loot create + lobby', (t) async {
        _phone(t, w);
        final (st, db) = await me(t);
        await t.pumpWidget(_app(st, const CreateLootScreen()));
        await _settle(t);
        // "चैलेंज बनाएँ" बिना scroll दिखे
        final go = t.getRect(find.byKey(const ValueKey('lt_create_go')));
        expect(go.bottom, lessThanOrEqualTo(800));
        await _shot(t, '${tag}_loot_create');
        late String rid;
        await t.runAsync(() async {
          final svc = CoinLootService.of(st.cloud)..autoDrive = false;
          await svc.create(mode: LootMode.fff, size: 2, entry: 40, nq: 20, subj: 'polity', sname: lang == 'hi' ? 'राजव्यवस्था' : 'Polity');
          rid = svc.rid!;
          db.docs['loot/$rid'] = {...db.docs['loot/$rid']!, 'code': 'K7Q2ZP'};
          _befriend(db.docs, 'u_me', 'aarav_kne', 'u_b', 'priya_sipahi');
          await svc.invite('u_b', name: 'priya_sipahi');
        });
        await t.pumpWidget(_app(st, LootRoomScreen(rid: rid)));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await _settle(t);
        expect(find.text('K7Q2ZP'), findsOneWidget);
        expect(find.byKey(const ValueKey('lt_remind_u_b')), findsOneWidget);
        await _shot(t, '${tag}_loot_lobby');
        expect(t.takeException(), isNull);
        await _teardown(t);
      });

      testWidgets('$tag qa one screen + answer rule', (t) async {
        _phone(t, w);
        final (st, _) = await me(t);
        final qs = [
          QaQuestion(id: 'q1', uid: 'x1', name: 'priya_sipahi', exam: 'sipahi', subj: 'polity', text: lang == 'hi' ? 'अनुच्छेद 21 और 21A में क्या अंतर है?' : 'What is the difference between Article 21 and 21A?', at: _t0.subtract(const Duration(minutes: 12)), ans: 3, ok: true),
        ];
        await t.pumpWidget(_app(st, QaScreen(initial: qs)));
        await _shot(t, '${tag}_qa_screen');
        expect(find.byKey(const ValueKey('qa_text')), findsOneWidget);
        expect(find.byKey(const ValueKey('qa_gallery')), findsOneWidget);
        expect(find.byKey(const ValueKey('qa_camera')), findsOneWidget);
        expect(find.byKey(const ValueKey('qa_ask_fab')), findsNothing);
        await t.pumpWidget(_app(st, QaQuestionScreen(q: qs.first, initialAnswers: const [])));
        await _settle(t);
        expect(QaService.of(st.cloud).eligible, isFalse);
        expect(find.byKey(const ValueKey('qa_rule60')), findsOneWidget);
        expect(find.text(st.s.f('s7_qa_rule60', {'p': QaService.of(st.cloud).stats.pct})), findsOneWidget);
        await _shot(t, '${tag}_qa_rule');
        await _teardown(t);
      });

      testWidgets('$tag shell: header bell + 6 tabs, inbox, banner, leaderboard', (t) async {
        _phone(t, w);
        final (st, db) = await me(t);
        final week = weekKeyIST(st.now);
        const names = ['priya_sipahi', 'rohit_bpsc', 'neha_2026', 'amit_kne', 'sana_br', 'vikas_99', 'ritu_ssc', 'manoj_k', 'pooja_s', 'arjun_x', 'kiran_y'];
        for (var i = 0; i < names.length; i++) {
          db.docs['boards/sipahi_$week/entries/x$i'] = {'username': names[i], 'district': i.isEven ? 'किशनगंज' : 'पटना', 'level': 6 - i ~/ 2, 'coins': 2600 - i * 170, 'studyMin': 600, 'at': st.now};
        }
        db.docs['boards/sipahi_$week/entries/u_me'] = {'username': 'aarav_kne', 'level': 3, 'coins': 700, 'studyMin': 420, 'at': st.now};
        final inbox = InboxService.of(st);
        final now = st.now.millisecondsSinceEpoch;
        inbox.add(InboxItem(id: 'gm:g1:m1', kind: InboxKind.group, title: st.s.f('s8_gm_line', {'u': 'rahul_bpsc', 't': 'कल 6 बजे टेस्ट करेंगे'}), body: 'सिपाही टीम', atMs: now - 60000, go: const {'open': 'group', 'gid': 'g1'}), banner: false);
        inbox.add(InboxItem(id: 'fr:x:in:1', kind: InboxKind.friend, title: st.s.f('nt_fr_new', {'u': 'neha_2026'}), body: st.s.t('s7_in_fr_b'), atMs: now - 3600000, go: const {'open': 'friends'}), banner: false);
        inbox.add(InboxItem(id: 'qa:sipahi:1', kind: InboxKind.qa, title: st.s.f('s7_qa_new', {'n': 3, 'e': st.examName('sipahi')}), body: 'अनुच्छेद 21 क्या है?', atMs: now - 7200000, read: true, go: const {'open': 'qa'}), banner: false);
        await t.pumpWidget(_app(st, const HomeShell(), layer: true));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await _settle(t);
        // नई-भर्ती popup (feed से) इस जाँच का हिस्सा नहीं
        for (final i in AttentionQueue.instance.items) {
          AttentionQueue.instance.remove(i.id);
        }
        await _settle(t);
        expect(find.byKey(const ValueKey('home_username')), findsOneWidget);
        expect(find.byKey(const ValueKey('notify_bell')), findsWidgets);
        for (final i in [0, 1, 2, 3, 4, HomeShellState.hasPhysical(st) ? HomeShellState.physicalTab : 5]) {
          expect(find.byKey(ValueKey('nav_$i')), findsOneWidget);
        }
        await _shot(t, '${tag}_home');
        // ऊपर का पत्ता + "+N सिक्के"
        CoinGainLayer.immediate = true;
        TopBanners.instance.show(TopBanner(text: st.s.f('s7_tk_grp', {'a': 'neha_2026', 'b': 'rohit_bpsc'}), icon: Icons.groups_rounded, color: C.goldLight));
        st.coins.earn('quiz', 10, popup: false);
        await t.pump(const Duration(milliseconds: 50));
        await t.pump(const Duration(milliseconds: 100));
        await t.pump(const Duration(milliseconds: 250));
        expect(find.byKey(const ValueKey('top_banner')), findsOneWidget);
        expect(TopBanners.instance.visible, isTrue);
        expect(t.getRect(find.byKey(const ValueKey('top_banner'))).top, lessThan(120), reason: '${t.getRect(find.byKey(const ValueKey('top_banner')))}');
        expect(find.byKey(const ValueKey('coin_gain_0')), findsOneWidget);
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/v37/${tag}_banner.png'));
        await t.pump(const Duration(seconds: 2));
        CoinGainLayer.immediate = false;
        // घंटी की सूची
        await t.tap(find.byKey(const ValueKey('notify_bell')).hitTestable().first);
        await _settle(t);
        expect(find.byType(InboxPanel), findsOneWidget);
        await _shot(t, '${tag}_inbox');
        await t.tap(find.byKey(const ValueKey('inbox_all_read')));
        await _settle(t);
        expect(inbox.unread, 0);
        Navigator.of(t.element(find.byType(InboxPanel))).pop();
        await _settle(t);
        // लीडरबोर्ड (दौड़ वाली परीक्षा में नीचे फ़िज़िकल है, रैंक प्रगति के भीतर से)
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(5);
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
        await _settle(t);
        expect(find.byType(LeaderboardTab), findsOneWidget);
        expect(find.byKey(const ValueKey('rank_1')), findsOneWidget);
        expect(find.byKey(const ValueKey('lb_me')), findsOneWidget);
        await _shot(t, '${tag}_leaderboard');
        expect(t.takeException(), isNull);
        await _teardown(t);
      });

      if (w == 360) {
        testWidgets('$tag username privacy hint', (t) async {
          _phone(t, w);
          final (st, _) = await me(t);
          await t.pumpWidget(_app(st, const Scaffold(body: SafeArea(child: SingleChildScrollView(child: UsernameSheet())))));
          await _settle(t);
          expect(find.byKey(const ValueKey('un_privacy')), findsOneWidget);
          await _shot(t, '${tag}_username');
          await _teardown(t);
        });
      }
    }
  }
}
