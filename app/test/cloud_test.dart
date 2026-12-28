// v0.3.0 Firebase चरण 1 — शुद्ध नियम (IST सप्ताह, विलय, सिक्के-धक्का, फ़िल्टर) और CloudService (MemoryDocStore पर)।
// सुरक्षा-नियम अलग से emulator पर: firebase/tests/rules.test.mjs
import 'dart:math';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/cloud/chat_room.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/sync_logic.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime ist(int y, int m, int d, int h, [int min = 0]) => DateTime.utc(y, m, d, h, min).subtract(istOffset);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
  group('IST सप्ताह', () {
    test('रविवार रात 11:59 IST और सोमवार 00:00 IST अलग सप्ताह', () {
      expect(weekKeyIST(ist(2026, 12, 6, 23, 59)), '2026-W49');
      expect(weekKeyIST(ist(2026, 12, 7, 0, 0)), '2026-W50');
      // UTC में अभी रविवार, IST में सोमवार
      expect(weekKeyIST(DateTime.utc(2026, 12, 6, 19, 0)), '2026-W50');
    });
    test('साल की सीमा (ISO)', () {
      expect(weekKeyIST(ist(2026, 12, 31, 12)), '2026-W53');
      expect(weekKeyIST(ist(2027, 1, 4, 12)), '2027-W01');
      expect(weekKeyIST(ist(2027, 1, 1, 12)), '2026-W53');
      expect(previousWeekKey('2027-W01'), '2026-W53');
      expect(previousWeekKey('2026-W50'), '2026-W49');
    });
    test('सप्ताह-शुरू, "अंतिम" = अगले सोमवार 18:00 IST, दिन-सूची', () {
      expect(weekStartIST('2026-W49'), ist(2026, 11, 30, 0));
      expect(weekFinalAt('2026-W49'), ist(2026, 12, 7, 18));
      expect(weekIsFinal('2026-W49', ist(2026, 12, 7, 17, 59)), isFalse);
      expect(weekIsFinal('2026-W49', ist(2026, 12, 7, 18, 0)), isTrue);
      expect(weekDayKeys('2026-W49'), ['2026-11-30', '2026-12-01', '2026-12-02', '2026-12-03', '2026-12-04', '2026-12-05', '2026-12-06']);
      for (var i = 0; i < 400; i++) {
        final t = DateTime.utc(2026, 1, 1).add(Duration(hours: 7 * i));
        final k = weekKeyIST(t);
        expect(weekStartIST(k).isAfter(t), isFalse);
        expect(weekStartIST(k).add(const Duration(days: 7)).isAfter(t), isTrue);
      }
    });
  });

  group('सिक्कों का धक्का (नियम-सीमा के भीतर)', () {
    final now = DateTime.utc(2026, 12, 2, 10);
    test('60 सेकंड से पहले नहीं; बराबर हो तो नहीं', () {
      expect(planCoinPush(serverCoins: 100, dayCoins: 0, dayStart: now, lastAt: now.subtract(const Duration(seconds: 70)), local: 200, now: now), isNull);
      expect(planCoinPush(serverCoins: 100, dayCoins: 0, dayStart: now, lastAt: now.subtract(const Duration(hours: 1)), local: 100, now: now), isNull);
    });
    test('दर: 30/मिनट + 200, एक बार ≤500, दिन ≤3000 — बाकी अगली बार', () {
      final p = planCoinPush(serverCoins: 100, dayCoins: 0, dayStart: now.subtract(const Duration(hours: 2)), lastAt: now.subtract(const Duration(minutes: 5, seconds: 30)), local: 5000, now: now)!;
      expect(p.coins, 100 + 350); // (5 मिनट) × 30 + 200
      final big = planCoinPush(serverCoins: 100, dayCoins: 0, dayStart: now.subtract(const Duration(hours: 2)), lastAt: now.subtract(const Duration(hours: 1)), local: 5000, now: now)!;
      expect(big.coins, 600);
      final cap = planCoinPush(serverCoins: 100, dayCoins: 2900, dayStart: now.subtract(const Duration(hours: 2)), lastAt: now.subtract(const Duration(hours: 1)), local: 5000, now: now)!;
      expect(cap.coins, 200);
      expect(cap.dayCoins, 3000);
      expect(planCoinPush(serverCoins: 100, dayCoins: 3000, dayStart: now.subtract(const Duration(hours: 2)), lastAt: now.subtract(const Duration(hours: 1)), local: 5000, now: now), isNull);
      final nd = planCoinPush(serverCoins: 100, dayCoins: 3000, dayStart: now.subtract(const Duration(hours: 25)), lastAt: now.subtract(const Duration(hours: 1)), local: 400, now: now)!;
      expect(nd.newDay, isTrue);
      expect(nd.coins, 400);
      expect(nd.dayCoins, 300);
    });
    test('बोर्ड: नई साप्ताहिक entry ≤3000; पढ़ाई-मिनट ≤ बीता समय + 5', () {
      expect(planBoardPush(serverCoins: null, serverStudyMin: null, lastAt: null, localCoins: 9000, localStudyMin: 999, now: now, weekly: true)!.coins, 3000);
      final p = planBoardPush(serverCoins: 100, serverStudyMin: 10, lastAt: now.subtract(const Duration(minutes: 10, seconds: 30)), localCoins: 150, localStudyMin: 300, now: now, weekly: true)!;
      expect(p.coins, 150);
      expect(p.studyMin, 10 + 10 + 5);
      expect(planBoardPush(serverCoins: 150, serverStudyMin: 25, lastAt: now.subtract(const Duration(minutes: 30)), localCoins: 150, localStudyMin: 25, now: now, weekly: true), isNull);
    });
  });

  group('backup का विलय — हर key में नया जीतता है', () {
    test('फ़ोन नया/बराबर → upload; server नया → download; फ़ोन ख़ाली → download', () {
      expect(decideKey(localMtime: 200, remoteMtime: 100, localEmpty: false), KeyAction.upload);
      expect(decideKey(localMtime: 100, remoteMtime: 100, localEmpty: false), KeyAction.upload);
      expect(decideKey(localMtime: 100, remoteMtime: 200, localEmpty: false), KeyAction.download);
      expect(decideKey(localMtime: 500, remoteMtime: 200, localEmpty: true), KeyAction.download);
      expect(decideKey(localMtime: null, remoteMtime: null, localEmpty: true), KeyAction.keep);
      final plan = mergePlan({'a': 5, 'b': 1, 'c': 9}, {'a': 3, 'b': 4, 'd': 1}, emptyLocal: {'c'});
      expect(plan, {'a': KeyAction.upload, 'b': KeyAction.download, 'c': KeyAction.keep, 'd': KeyAction.download});
    });
    test('chunk जुड़कर वही पाठ; हर टुकड़ा सीमा में', () {
      final s = String.fromCharCodes(List.generate(1000003, (i) => 0x0905 + i % 40));
      final parts = chunkText(s);
      expect(parts.join(), s);
      expect(parts.every((p) => p.length <= CloudBudget.chunkChars), isTrue);
      expect(parts.length, 4);
    });
  });

  group('संदेश-फ़िल्टर', () {
    test('फ़ोन नंबर/ईमेल/लिंक छिपें', () {
      final m = maskMessage('मेरा नंबर 98765 43210 है, +91-9876543210 पर, a.b@gmail.com, wa.me/919876543210');
      expect(m.phone, isTrue);
      expect(m.text.contains(RegExp(r'\d{5}')), isFalse);
      expect(m.text.contains('@'), isFalse);
      expect(maskMessage('प्रश्न 25 का उत्तर 1947 है').phone, isFalse);
    });
    test('गाली छिपे; मिलते-जुलते सामान्य शब्द नहीं', () {
      final m = maskMessage('तू चुतिया है, fuck off');
      expect(m.abuse, isTrue);
      expect(m.text.contains('चुतिया'), isFalse);
      expect(m.text.toLowerCase().contains('fuck'), isFalse);
      expect(maskMessage('MCQ अभ्यास करो, abc').abuse, isFalse);
      expect(maskMessage('कुत्ते का वैज्ञानिक नाम').abuse, isFalse);
      // 28 दिसं 2026: पढ़ाई की आम बातें न कटें
      for (final t in ['300 BC में मौर्य', 'BC आयोग', '300 bc', 'ब्लंडर मत करो', 'लंडन की संधि']) {
        expect(maskMessage(t).text, t);
      }
    });
    test('नंबर के बचने के रास्ते बंद; साल और गिनती नहीं कटती', () {
      for (final t in ['९८७६५४३२१०', 'मेरा 98765-43210', '9 8 7 6 5 4 3 2 1 0', '987 654 3210', '+91 98765 43210', '09876543210', '9876.543.210', 'chat.whatsapp.com/AbC', 'instagram.com/x']) {
        expect(maskMessage(t).phone, isTrue, reason: t);
        expect(maskMessage(t).text, contains('•'), reason: t);
      }
      for (final t in ['1757 1857 1947 याद रखो', '1857, 1947, 1950', '12 से 35 तक', '0.5 + 1.25 = 1.75', 'पद 19838 हैं', '26-01-1950 और 15-08-1947']) {
        expect(maskMessage(t).text, t);
      }
    });
    test('संदेशों में छिपी 1 s दूरी (कोई इंतज़ार नहीं)', () {
      final t = DateTime(2026, 12, 2, 10);
      expect(secondsUntilNextMessage(null, t), 0);
      // v0.3.8: छिपी दूरी सिर्फ़ 1 s
      expect(secondsUntilNextMessage(t.subtract(const Duration(seconds: 2)), t), 0);
      expect(CloudBudget.messageGap, const Duration(seconds: 1));
    });
    test('username और ग्रुप-code', () {
      expect(usernameError('ab'), 'un_short');
      expect(usernameError('Aarav'), 'un_chars');
      expect(usernameError('aarav_kne'), isNull);
      final c = makeGroupCode(Random(1));
      expect(RegExp(r'^[A-HJ-NP-Z2-9]{6}$').hasMatch(c), isTrue);
    });
  });

  group('CloudService (MemoryDocStore)', () {
    late Clock clock;
    late MemoryDocStore db;
    late MemoryAuth auth;

    Future<AppState> make({String uid = 'u_aarav', DateTime? at}) async {
      SharedPreferences.setMockInitialValues({});
      clock = Clock(at ?? DateTime(2026, 12, 2, 10));
      db = MemoryDocStore(now: clock.now);
      auth = MemoryAuth(nextUid: uid);
      final st = await AppState.create(repo: ContentRepo(const AssetContentSource()), clock: clock, cloud: CloudService(store: db, auth: auth));
      st.profile = Profile()
        ..name = 'Aarav'
        ..dob = '2005-06-15'
        ..exams = ['sipahi']
        ..district = 'Kishanganj';
      st.currentExam = 'sipahi';
      st.onboarded = true; // चलता-फिरता छात्र (ख़ाली/नया फ़ोन onboarding से पहले अपनी फ़ाइलें खाते पर नहीं रखता)
      return st;
    }

    test('बिना Firebase: unavailable, ऐप चलता है', () async {
      SharedPreferences.setMockInitialValues({});
      final st = await AppState.create(repo: ContentRepo(const AssetContentSource()));
      expect(st.cloud.status, CloudStatus.unavailable);
      expect(await st.cloud.signIn(), 'cl_unavailable');
    });

    test('सीधा APK · 13 से कम: login नहीं; 13–18: सहमति के बिना नहीं', () async {
      Flavor.debugOverride = Flavor.direct;
      addTearDown(() => Flavor.debugOverride = null);
      final st = await make();
      st.profile.dob = '2015-01-01';
      expect(await st.cloud.signIn(), 'cl_under13');
      st.profile.dob = '2010-01-01';
      expect(await st.cloud.signIn(), 'cl_need_consent');
      st.profile.guardianConsent = true;
      st.profile.consentDate = '2026-11-28';
      expect(await st.cloud.signIn(), isNull);
      expect(st.cloud.status, CloudStatus.needsUsername);
      expect(await st.cloud.createAccount('riya_1'), isNull);
      final priv = db.docs['users/u_aarav/private/profile']!;
      expect(priv['consentAt'], '2026-11-28');
      expect(priv['consentBy'], 'self-declared');
    });

    test('पहली login: username अनोखा; सार्वजनिक/निजी अलग; सिक्के साथ', () async {
      final st = await make();
      st.coins.earn('study', 640, popup: false);
      db.docs['usernames/taken_1'] = {'uid': 'other'};
      expect(await st.cloud.signIn(), isNull);
      expect(await st.cloud.createAccount('taken_1'), 'un_taken');
      expect(await st.cloud.createAccount('Aa'), 'un_short');
      expect(await st.cloud.createAccount('aarav_kne', district: 'Kishanganj'), isNull);
      expect(st.cloud.status, CloudStatus.signedIn);
      final pub = db.docs['users/u_aarav']!;
      expect(pub['username'], 'aarav_kne');
      expect(pub['earnedCoins'], 640);
      expect(pub.keys.toSet().intersection({'dob', 'category', 'heightCm', 'email', 'name'}), isEmpty);
      expect(db.docs['users/u_aarav/private/profile']!['dob'], '2005-06-15');
      expect(db.docs['usernames/aarav_kne'], {'uid': 'u_aarav'});
      // पहली बार का backup
      expect(db.docs['users/u_aarav/progress/meta']!['n'], greaterThanOrEqualTo(1));
    });

    test('sync: सिक्के और बोर्ड (मॉक-अंक नहीं); दर-सीमा से धीरे-धीरे', () async {
      final st = await make();
      await st.cloud.signIn();
      await st.cloud.createAccount('aarav_kne');
      st.coins.earn('study', 1200, popup: false);
      clock.advance(const Duration(minutes: 11));
      await st.cloud.syncNow(force: true);
      final pub = db.docs['users/u_aarav']!;
      expect(pub['earnedCoins'], 0 + 500); // एक बार में ≤ 500
      final wk = db.docs['boards/sipahi_${weekKeyIST(clock.now())}/entries/u_aarav']!;
      expect(wk['coins'], 1200); // पहली साप्ताहिक entry ≤ 3000
      expect(wk.containsKey('mockScore'), isFalse);
      expect(db.docs['boards/sipahi_all/entries/u_aarav']!['coins'], 1200);
      clock.advance(const Duration(minutes: 11));
      await st.cloud.syncNow(force: true);
      expect(db.docs['users/u_aarav']!['earnedCoins'], 1000);
      clock.advance(const Duration(minutes: 11));
      await st.cloud.syncNow(force: true);
      expect(db.docs['users/u_aarav']!['earnedCoins'], 1200);
      expect((db.docs['users/u_aarav/private/meta']!['boards'] as List), containsAll(['sipahi_all', 'sipahi_${weekKeyIST(clock.now())}']));
    });

    test('लीडरबोर्ड: top-N, मेरी रैंक (count), cache', () async {
      final st = await make();
      await st.cloud.signIn();
      await st.cloud.createAccount('aarav_kne');
      final week = weekKeyIST(clock.now());
      for (var i = 0; i < 30; i++) {
        db.docs['boards/sipahi_$week/entries/x$i'] = {'username': 'u$i', 'coins': 1000 - i * 10, 'studyMin': i, 'at': clock.now()};
      }
      st.coins.earn('study', 755, popup: false);
      clock.advance(const Duration(minutes: 11));
      await st.cloud.syncNow(force: true);
      final b = (await st.cloud.board(exam: 'sipahi', top: 5))!;
      expect(b.rows.length, 5);
      expect(b.rows.first.username, 'u0');
      expect(b.myRank, 26); // 25 लोग 755 से ज़्यादा
      final reads = db.reads;
      await st.cloud.board(exam: 'sipahi', top: 5);
      expect(db.reads, reads); // cache
    });

    test('presence: पढ़ाई-स्क्रीन पर ही; count() विंडो में', () async {
      final st = await make();
      await st.cloud.signIn();
      await st.cloud.createAccount('aarav_kne');
      await st.cloud.tick();
      expect(db.docs['presence/u_aarav'], isNull); // पढ़ाई-स्क्रीन नहीं
      db.docs['presence/x1'] = {'lastActive': clock.now().subtract(const Duration(minutes: 1)), 'studying': true, 'exam': 'sipahi'};
      db.docs['presence/x2'] = {'lastActive': clock.now().subtract(const Duration(minutes: 10)), 'studying': true, 'exam': 'sipahi'};
      expect(await st.cloud.studyingNow(), 1);
    });

    test('ग्रुप: बनाना, code से जुड़ना, लगातार संदेश (कोई इंतज़ार नहीं), नंबर छिपे, छोड़ना', () async {
      final st = await make();
      await st.cloud.signIn();
      await st.cloud.createAccount('aarav_kne');
      expect(await st.cloud.createGroup('पुलिस टीम', topic: 'राजव्यवस्था'), isNull);
      final g = st.cloud.groups.single;
      expect(g.members, ['u_aarav']);
      expect(db.docs['groupCodes/${g.code}']!['gid'], g.id);
      final sub = st.cloud.messages(g).listen((_) {});
      await Future<void>.delayed(Duration.zero);
      expect(await st.cloud.send(g, 'मेरा नंबर 9876543210'), isNull);
      final msg = db.docs.entries.firstWhere((e) => e.key.startsWith('groups/${g.id}/messages/')).value;
      expect((msg['text'] as String).contains('9876543210'), isFalse);
      // v0.3.8: कोई इंतज़ार नहीं — तुरंत दूसरा संदेश भी (ऐप 1 s की छिपी दूरी ख़ुद रखता है)
      expect(await st.cloud.send(g, 'दूसरा'), isNull);
      expect(await st.cloud.send(g, 'तीसरा'), isNull);
      await sub.cancel();
      // कोई दूसरा code से जुड़े
      final other = CloudService(store: db, auth: MemoryAuth(nextUid: 'u_bob'));
      SharedPreferences.setMockInitialValues({});
      final st2 = await AppState.create(repo: ContentRepo(const AssetContentSource()), clock: clock, cloud: other);
      st2.profile = Profile()..dob = '2004-01-01';
      await other.signIn();
      await other.createAccount('bob_99');
      expect(await other.joinByCode('wrong1'), 'gr_code_bad');
      expect(await other.joinByCode(g.code.toLowerCase()), isNull);
      expect((db.docs['groups/${g.id}']!['members'] as List), ['u_aarav', 'u_bob']);
      // मेज़बान छोड़े → मेज़बानी bob को
      await st.cloud.loadGroups();
      expect(await st.cloud.leaveGroup(st.cloud.groups.single), isNull);
      expect(db.docs['groups/${g.id}']!['host'], 'u_bob');
      expect((db.docs['groups/${g.id}']!['members'] as List), ['u_bob']);
    });

    test('ग्रुप-एडमिन: दोस्त ही सीधे जुड़े, हटाने पर कोड बदले, संदेश हटे, पुराने संदेश खुलें', () async {
      final st = await make();
      await st.cloud.signIn();
      await st.cloud.createAccount('aarav_kne');
      db.docs['usernames/bob_99'] = {'uid': 'u_bob'};
      db.docs['usernames/xyz_00'] = {'uid': 'u_xyz'};
      db.docs['friends/u_aarav/list/u_bob'] = {'status': 'ok', 'username': 'bob_99', 'at': clock.now()};
      final (g, e) = await st.cloud.newGroup('टीम', topic: 'गणित', friends: const [FriendRow(uid: 'u_bob', username: 'bob_99', status: 'ok')]);
      expect(e, isNull);
      expect(g!.members, ['u_aarav', 'u_bob']);
      expect(await st.cloud.inviteByUsername(g, 'xyz_00'), 'gc_need_friend');
      expect(await st.cloud.renameGroup(g, 'नई टीम', 'इतिहास'), isNull);
      expect(st.cloud.groups.single.name, 'नई टीम');
      expect(await st.cloud.removeMember(st.cloud.groups.single, 'u_bob'), isNull);
      final now = st.cloud.groups.single;
      expect(now.members, ['u_aarav']);
      expect(now.code, isNot(g.code));
      expect(db.docs['groupCodes/${g.code}'], isNull);
      expect(db.docs['groupCodes/${now.code}']!['gid'], g.id);
      final room = ChatRoom.group(now);
      for (var i = 0; i < 40; i++) {
        db.docs['groups/${g.id}/messages/m$i'] = {'uid': 'u_bob', 'name': 'bob_99', 'text': '$i', 'at': clock.now().subtract(Duration(minutes: 100 - i))};
      }
      final l = await st.cloud.roomMessages(room).first;
      expect((l.length, l.first.text), (CloudBudget.chatPage, '39'));
      final old = (await st.cloud.olderMessages(room, l.last.at!))!;
      expect((old.length, old.first.text), (20, '19'));
      expect(await st.cloud.deleteMessage(room, 'm39'), isNull);
      expect(db.docs['groups/${g.id}/messages/m39'], isNull);
    });

    test('शिक्षक का ग्रुप: वही चैट, नाम batch वाला, घड़ी अलग, केवल शिक्षक लिखे / पैक ख़त्म', () async {
      final st = await make();
      await st.cloud.signIn();
      await st.cloud.createAccount('aarav_kne');
      const all = ChatRoom.batch(id: 'b1', title: 'गणित', owner: 'u_t', myName: 'आरव');
      expect(await st.cloud.sendTo(all, 'नमस्ते सर'), isNull);
      final m = db.docs.entries.singleWhere((e) => e.key.startsWith('batches/b1/messages/')).value;
      expect((m['name'], m['uid']), ('आरव', 'u_aarav'));
      expect(db.docs['batches/b1/clock/u_aarav'], isNotNull);
      expect(await st.cloud.sendTo(const ChatRoom.batch(id: 'b1', title: '', owner: 'u_t', myName: 'आरव', say: 'owner'), 'x'), 'gc_read_only');
      expect(await st.cloud.sendTo(const ChatRoom.batch(id: 'b1', title: '', owner: 'u_aarav', myName: 'आरव', active: false), 'x'), 'gc_read_only');
      expect(all.canDelete('u_t', 'u_aarav'), isTrue);
      expect(all.canDelete('u_z', 'u_aarav'), isFalse);
    });

    test('मित्र: अनुरोध → स्वीकार → दोनों तरफ़ ok', () async {
      final st = await make();
      await st.cloud.signIn();
      await st.cloud.createAccount('aarav_kne');
      db.docs['usernames/bob_99'] = {'uid': 'u_bob'};
      expect(await st.cloud.requestFriend('aarav_kne'), 'fr_self');
      expect(await st.cloud.requestFriend('nobody'), 'un_not_found');
      expect(await st.cloud.requestFriend('Bob_99'), isNull);
      expect(db.docs['friends/u_bob/list/u_aarav']!['status'], 'in');
      final bob = CloudService(store: db, auth: MemoryAuth(nextUid: 'u_bob'));
      SharedPreferences.setMockInitialValues({});
      await AppState.create(repo: ContentRepo(const AssetContentSource()), clock: clock, cloud: bob);
      await bob.signIn();
      await bob.createAccount('bob_99x');
      final req = (await bob.friends()).single;
      expect(req.status, 'in');
      expect(await bob.acceptFriend(req), isTrue);
      expect(db.docs['friends/u_aarav/list/u_bob']!['status'], 'ok');
    });

    test('backup → नए फ़ोन पर restore (server नया जीतता है); फ़िज़िकल का रास्ता कभी नहीं', () async {
      final st = await make();
      await st.cloud.signIn();
      await st.cloud.createAccount('aarav_kne');
      st.coins.earn('study', 333, popup: false);
      st.store.write('oprep_physical_v2', {'runs': [{'route': [1, 2, 3]}]});
      st.store.flush();
      clock.advance(const Duration(minutes: 1));
      expect(await st.cloud.backupNow(), isNull);
      final all = db.docs.entries.where((e) => e.key.startsWith('users/u_aarav/progress/c')).map((e) => e.value['d']).join();
      expect(all.contains('oprep_physical_v2'), isFalse);
      expect(all.contains('route'), isFalse);
      // नया फ़ोन: ख़ाली
      SharedPreferences.setMockInitialValues({});
      final auth2 = MemoryAuth(nextUid: 'u_aarav');
      final st2 = await AppState.create(repo: ContentRepo(const AssetContentSource()), clock: clock, cloud: CloudService(store: db, auth: auth2));
      expect(st2.coins.earned, 0);
      expect(await st2.cloud.signIn(), isNull);
      expect(st2.cloud.status, CloudStatus.signedIn);
      expect(st2.coins.earned, 333);
    });

    test('खाता मिटाना: सारे दस्तावेज़, ग्रुप से बाहर, संदेश गुमनाम, मित्र-कड़ियाँ, Auth user, फ़ोन का डेटा', () async {
      final st = await make();
      await st.cloud.signIn();
      await st.cloud.createAccount('aarav_kne');
      st.coins.earn('study', 300, popup: false);
      clock.advance(const Duration(minutes: 11));
      await st.cloud.syncNow(force: true);
      db.docs['presence/u_aarav'] = {'lastActive': clock.now(), 'studying': true, 'exam': 'sipahi'};
      // दूसरे का ग्रुप जिसमें मैं सदस्य, मेरा एक संदेश
      db.docs['groups/g9'] = {'name': 'टीम', 'host': 'u_bob', 'exam': 'sipahi', 'members': ['u_bob', 'u_aarav'], 'code': 'ABCDEF', 'createdAt': clock.now()};
      db.docs['groups/g9/members/u_aarav'] = {'lastMessageAt': clock.now(), 'joinedAt': clock.now()};
      db.docs['groups/g9/messages/m1'] = {'uid': 'u_aarav', 'name': 'aarav_kne', 'text': 'नमस्ते', 'at': clock.now()};
      db.docs['friends/u_aarav/list/u_bob'] = {'status': 'ok', 'username': 'bob_99', 'at': clock.now()};
      db.docs['friends/u_bob/list/u_aarav'] = {'status': 'ok', 'username': 'aarav_kne', 'at': clock.now()};
      expect(await st.cloud.deleteAccount(), isNull);
      final left = db.docs.keys.where((k) => k.contains('u_aarav') || k == 'usernames/aarav_kne').toList();
      expect(left, isEmpty, reason: '$left');
      expect(db.docs['groups/g9/messages/m1']!['uid'], 'deleted');
      expect(db.docs['groups/g9/messages/m1']!['name'], '');
      expect(db.docs['groups/g9/messages/m1']!['text'], 'नमस्ते');
      expect(auth.deleted, isTrue);
      expect(st.onboarded, isFalse);
      expect(st.coins.earned, 0);
      expect(st.cloud.status, CloudStatus.signedOut);
    });

    test('नेटवर्क/नियम-विफलता: ऐप चलता रहे', () async {
      final st = await make();
      await st.cloud.signIn();
      await st.cloud.createAccount('aarav_kne');
      db.deny.add('users/u_aarav');
      st.coins.earn('study', 100, popup: false);
      clock.advance(const Duration(minutes: 11));
      await st.cloud.syncNow(force: true); // अपवाद नहीं
      expect(st.cloud.lastError, 'cl_denied');
    });
  });

  test('Store: हर key का बदलने-का-समय', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store(await SharedPreferences.getInstance());
    s.write('oprep_coins_v2', {'a': 1});
    expect(s.mtimes['oprep_coins_v2'], isNotNull);
    expect(Store.backupKeys.contains('oprep_physical_v2'), isFalse);
  });
}
