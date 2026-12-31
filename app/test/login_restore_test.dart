// v0.5.2 — Google login अनिवार्य (LoginGate) + खाते की सारी जानकारी/प्रगति दूसरे फ़ोन/बिल्ड पर बहाल।
// जड़-बग: नए फ़ोन पर onboarding/भाषा-चुनाव से बनी ताज़ा (ख़ाली पर "ज़्यादा नई") फ़ाइलें login पर खाते की असली प्रगति को दबा देती थीं।
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/sync_logic.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/screens/login_gate.dart';
import 'package:oprep/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);

  // यहाँ की आयु-जाँच सीधे APK वाली (13+) है; Play का 18+ play_words_test में
  setUp(() => Flavor.debugOverride = Flavor.direct);
  tearDown(() => Flavor.debugOverride = null);

  group('प्रगति का वज़न और विलय-नियम (शुद्ध)', () {
    test('वज़न: सिक्के = कमाए (ख़र्च से नहीं घटता); पढ़ाई = कुल सेकंड; बाकी = गिनती', () {
      expect(progressScore('oprep_coins_v2', jsonEncode({'earned': 900, 'spent': 800})), 900);
      expect(progressScore('oprep_study_v2', jsonEncode({'days': {'2026-12-01': 600, '2026-12-02': 60}})), 660);
      expect(progressScore('oprep_progress_v2', jsonEncode({'qa': {'a': 1, 'b': 2}, 'nr': {'x': 'd'}, 'tests': []})), 3);
      expect(progressScore('oprep_arcade_v1', jsonEncode({'unlocked': ['g1'], 'mst': ['q1', 'q2'], 'rev': {}})), 3);
      expect(progressScore('oprep_state_v2', jsonEncode({'onboarded': true})), isNull);
      expect(progressScore('oprep_coins_v2', 'not json'), isNull);
      expect(progressScore('oprep_coins_v2', null), isNull);
    });

    test('नया/ख़ाली फ़ोन: खाते की हर key उतरे, चाहे फ़ोन की घड़ी नई हो', () {
      final a = decideRestoreKey('oprep_coins_v2',
          fresh: true, localRaw: jsonEncode({'earned': 0}), localMtime: 9999, remoteRaw: jsonEncode({'earned': 500}), remoteMtime: 10);
      expect(a, KeyAction.download);
    });

    test('चलता फ़ोन: जो ज़्यादा आगे वही जीते (पुरानी घड़ी हो तब भी); बराबर पर नया; खाते में नहीं तो ऊपर', () {
      KeyAction d(int le, int lt, int re, int rt) => decideRestoreKey('oprep_coins_v2',
          fresh: false, localRaw: jsonEncode({'earned': le}), localMtime: lt, remoteRaw: jsonEncode({'earned': re}), remoteMtime: rt);
      expect(d(100, 999, 500, 10), KeyAction.download); // खाता आगे, फ़ोन की घड़ी नई
      expect(d(900, 10, 500, 999), KeyAction.upload); // फ़ोन आगे
      expect(d(500, 20, 500, 10), KeyAction.upload); // बराबर → नया (फ़ोन)
      expect(d(500, 10, 500, 20), KeyAction.download);
      expect(decideRestoreKey('oprep_state_v2', fresh: false, localRaw: '{}', localMtime: 5, remoteRaw: '{}', remoteMtime: 9), KeyAction.download); // सेटिंग: समय से
      expect(decideRestoreKey('oprep_coins_v2', fresh: false, localRaw: '{"earned":1}', localMtime: 5, remoteRaw: null, remoteMtime: null), KeyAction.upload);
      expect(decideRestoreKey('oprep_coins_v2', fresh: true, localRaw: null, localMtime: null, remoteRaw: null, remoteMtime: null), KeyAction.keep);
    });
  });

  group('CloudService: दूसरा फ़ोन/बिल्ड', () {
    late MemoryDocStore db;
    late Clock clock;

    Future<AppState> device({bool onboarded = false, bool require = true, String uid = 'u_aarav'}) async {
      final st = await AppState.create(
        repo: ContentRepo(const AssetContentSource()),
        clock: clock,
        cloud: CloudService(store: db, auth: MemoryAuth(nextUid: uid), requireLogin: require),
      );
      if (onboarded) {
        st.profile = Profile()
          ..name = 'Aarav'
          ..dob = '2005-06-15'
          ..exams = ['sipahi']
          ..district = 'Kishanganj';
        st.currentExam = 'sipahi';
        st.onboarded = true;
        st.save();
      }
      return st;
    }

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      clock = Clock(DateTime(2026, 12, 19, 10));
      db = MemoryDocStore(now: clock.now);
    });

    Future<AppState> phoneA() async {
      final a = await device(onboarded: true);
      await a.cloud.signIn();
      await a.cloud.createAccount('aarav_kne');
      a.coins.earn('study', 333, popup: false);
      a.setLang('en');
      a.store.flush();
      clock.advance(const Duration(minutes: 1));
      expect(await a.cloud.backupNow(), isNull);
      return a;
    }

    test('गेट: login अनिवार्य हो तो login+खाता+बहाली तक बंद; बिना requireLogin हमेशा खुला', () async {
      final st = await device();
      expect(st.cloud.gateOpen, isFalse);
      final open = await device(require: false);
      expect(open.cloud.gateOpen, isTrue);
      expect(await st.cloud.signIn(), isNull);
      expect(st.cloud.status, CloudStatus.needsUsername);
      expect(st.cloud.gateOpen, isFalse); // username बाकी
      expect(await st.cloud.createAccount('aarav_kne'), isNull);
      expect(st.cloud.gateOpen, isTrue);
    });

    test('नया फ़ोन (भाषा चुनकर ताज़ा फ़ाइलें बन चुकी): login पर खाते की सारी जानकारी और प्रगति लौटे', () async {
      await phoneA();
      SharedPreferences.setMockInitialValues({});
      final b = await device();
      b.setLang('hi'); // ताज़ा state फ़ाइल — पहले यही खाते की प्रगति को दबा देती थी
      b.store.write('oprep_coins_v2', {'earned': 0, 'spent': 0});
      expect(b.onboarded, isFalse);
      expect(await b.cloud.signIn(), isNull);
      expect(b.cloud.status, CloudStatus.signedIn);
      expect(b.cloud.username, 'aarav_kne');
      expect(b.cloud.gateOpen, isTrue);
      expect(b.coins.earned, 333);
      expect(b.onboarded, isTrue); // onboarding दोबारा नहीं
      expect(b.profile.name, 'Aarav');
      expect(b.profile.exams, ['sipahi']);
      expect(b.profile.district, 'Kishanganj');
      expect(b.lang, 'hi'); // इस फ़ोन पर चुनी भाषा जीते (खाते में en थी)
      expect(b.currentExam, 'sipahi');
      // दूसरे फ़ोन ने खाते की प्रगति को ख़ाली से दबाया नहीं
      final saved = jsonDecode((db.docs.entries.where((e) => e.key.startsWith('users/u_aarav/progress/c')).map((e) => e.value['d']).join())) as Map;
      expect(jsonDecode((saved['oprep_coins_v2'] as Map)['v'] as String)['earned'], 333);
    });

    test('ख़ाली नया फ़ोन अपनी फ़ाइलें खाते पर कभी नहीं रखता (onboarding से पहले backup नहीं)', () async {
      final b = await device();
      await b.cloud.signIn();
      await b.cloud.createAccount('newkid_1');
      expect(await b.cloud.backupNow(), isNull);
      expect(db.docs['users/u_aarav/progress/meta'], isNull);
      b.completeOnboarding(Profile()
        ..name = 'Kid'
        ..dob = '2005-01-01'
        ..exams = ['sipahi']);
      await Future<void>.delayed(Duration.zero);
      await b.cloud.pushProfile();
      expect(db.docs['users/u_aarav/progress/meta'], isNotNull);
      expect(db.docs['users/u_aarav/private/profile']!['exams'], ['sipahi']);
    });

    test('बहाली असफल (इंटरनेट टूटा): गेट बंद रहे और कुछ ऊपर न लिखा जाए', () async {
      await phoneA();
      SharedPreferences.setMockInitialValues({});
      final b = await device();
      db.failCode = 'unavailable';
      db.failPaths.add('users/u_aarav/progress');
      expect(await b.cloud.signIn(), 'cl_offline');
      expect(b.cloud.gateOpen, isFalse);
      expect(b.cloud.status, CloudStatus.signedOut);
      db.failCode = null;
      expect(await b.cloud.signIn(), isNull);
      expect(b.coins.earned, 333);
      expect(b.cloud.gateOpen, isTrue);
    });

    test('पुराना चलता फ़ोन (कम प्रगति, घड़ी नई) बनाम खाते की ज़्यादा प्रगति: खाता जीते', () async {
      await phoneA();
      SharedPreferences.setMockInitialValues({});
      clock.advance(const Duration(hours: 2));
      final b = await device(onboarded: true);
      b.coins.earn('study', 20, popup: false);
      b.store.flush();
      await b.cloud.signIn();
      expect(b.cloud.status, CloudStatus.signedIn);
      expect(b.coins.earned, 333);
    });

    test('ज़्यादा प्रगति वाला फ़ोन खाते को आगे बढ़ाए; दूसरा फ़ोन backup पर पहले खाते की नई चीज़ें उतारे', () async {
      final a = await phoneA();
      SharedPreferences.setMockInitialValues({});
      final b = await device();
      await b.cloud.signIn();
      expect(b.coins.earned, 333);
      // A आगे बढ़ा
      a.coins.earn('study', 700, popup: false);
      a.store.flush();
      clock.advance(const Duration(minutes: 20));
      expect(await a.cloud.backupNow(), isNull);
      // B (पुरानी 333 पर) backup करे → खाते की 1033 उसे नहीं दबाती
      b.coins.earn('study', 10, popup: false);
      b.store.flush();
      clock.advance(const Duration(minutes: 20));
      expect(await b.cloud.backupNow(), isNull);
      expect(b.coins.earned, 1033);
      final saved = jsonDecode((db.docs.entries.where((e) => e.key.startsWith('users/u_aarav/progress/c')).map((e) => e.value['d']).join())) as Map;
      expect(jsonDecode((saved['oprep_coins_v2'] as Map)['v'] as String)['earned'], 1033);
    });

    test('पहले से चलता (onboarded) छात्र पहली बार login: खाता बने, मौजूदा प्रगति ऊपर', () async {
      final a = await device(onboarded: true);
      a.coins.earn('study', 250, popup: false);
      a.store.flush();
      await a.cloud.signIn();
      expect(a.cloud.gateOpen, isFalse);
      expect(await a.cloud.createAccount('old_user'), isNull);
      expect(a.cloud.gateOpen, isTrue);
      expect(db.docs['users/u_aarav']!['earnedCoins'], 250);
      expect(db.docs['users/u_aarav/progress/meta'], isNotNull);
    });

    test('बदलाव हो तभी अपने-आप backup (15 मिनट में एक बार)', () async {
      final a = await phoneA();
      expect(a.cloud.backupDirty, isFalse);
      a.coins.earn('study', 5, popup: false);
      a.store.flush();
      expect(a.cloud.backupDirty, isTrue);
    });

    test('logout (wipe): पहले backup, फिर फ़ोन का डेटा हटे; इंटरनेट न हो तो बाहर नहीं निकलते', () async {
      final a = await phoneA();
      a.coins.earn('study', 50, popup: false);
      a.store.flush();
      db.failCode = 'unavailable';
      expect(await a.cloud.signOut(wipe: true), 'cl_signout_offline');
      expect(a.cloud.status, CloudStatus.signedIn);
      expect(a.coins.earned, 383);
      db.failCode = null;
      expect(await a.cloud.signOut(wipe: true), isNull);
      expect(a.cloud.gateOpen, isFalse);
      expect(a.coins.earned, 0);
      expect(a.onboarded, isFalse);
      // वही खाता लौटे तो 383
      expect(await a.cloud.signIn(), isNull);
      expect(a.coins.earned, 383);
      expect(a.onboarded, isTrue);
    });
  });

  test('न्यूनतम आयु 13: 13 से कम का login नहीं', () async {
    SharedPreferences.setMockInitialValues({});
    final db = MemoryDocStore();
    final st = await AppState.create(
        repo: ContentRepo(const AssetContentSource()), cloud: CloudService(store: db, auth: MemoryAuth(), requireLogin: true));
    expect(minAppAge, 13);
    st.profile.dob = '${st.now.year - 11}-01-01';
    expect(await st.cloud.signIn(), 'cl_under13');
  });

  test('18 से कम: चैट/दोस्ती/साथ खेलना बंद, 18+ पर नहीं; लीडरबोर्ड-प्रदर्शन अछूता', () async {
    SharedPreferences.setMockInitialValues({});
    final st = await AppState.create(
        repo: ContentRepo(const AssetContentSource()), cloud: CloudService(store: MemoryDocStore(), auth: MemoryAuth(), requireLogin: true));
    expect(st.adult, isNull);
    st.answerAdult(false);
    expect(st.isMinor, isTrue);
    expect(st.cloud.social, isFalse);
    expect(await st.cloud.joinByCode('ABCDEF'), 'cl_minor');
    expect(await st.cloud.createGroup('g'), 'cl_minor');
    expect(await st.cloud.friends(), isEmpty); // सामाजिक बंद, पर दोस्ती-सूची पढ़ी जा सकती है (अपने आयु-वर्ग में)
    // DOB भरी हो तो वही निर्णायक: 20 वर्ष → वयस्क, भले "नहीं" कहा हो
    st.profile.dob = '${st.now.year - 20}-01-01';
    expect(st.isMinor, isFalse);
    st.profile.dob = null;
    st.answerAdult(true);
    expect(st.isMinor, isFalse);
    expect(await st.cloud.requestFriend('riya'), isNot('cl_minor'));
  });

  group('LoginGate (UI)', () {
    testWidgets('कोई "छोड़ें" नहीं; बटन एक ही; login के बाद username का चरण', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final clock = Clock(DateTime(2026, 12, 19, 10));
      final db = MemoryDocStore(now: clock.now);
      final st = await tester.runAsync(() => AppState.create(
            repo: ContentRepo(const AssetContentSource()),
            clock: clock,
            cloud: CloudService(store: db, auth: MemoryAuth(nextUid: 'u_new'), requireLogin: true),
          ));
      await tester.pumpWidget(AppScope(
        notifier: st!,
        child: MaterialApp(theme: buildTheme(), home: const LoginGate()),
      ));
      await tester.pump();
      // पहली स्क्रीन: "क्या आप 18+ हैं?" — सीधे APK में दोनों उत्तर आगे login पर ले जाते हैं
      expect(find.byKey(const ValueKey('lg_age_yes')), findsOneWidget);
      expect(find.byKey(const ValueKey('google_login')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('lg_age_no')));
      await tester.pump();
      expect(st.adult, isFalse);
      expect(find.byKey(const ValueKey('google_login')), findsOneWidget);
      for (final w in ['छोड़ें', 'Skip', 'बाद में', 'Later']) {
        expect(find.textContaining(w), findsNothing);
      }
      await tester.tap(find.byKey(const ValueKey('google_login')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(st.cloud.status, CloudStatus.needsUsername);
      expect(find.byKey(const ValueKey('un_field')), findsOneWidget);
      expect(find.byKey(const ValueKey('google_login')), findsNothing);
    });

    testWidgets('sign-in विफल: त्रुटि + "फिर कोशिश करें" बटन, कोई गतिरोध नहीं', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final st = await tester.runAsync(() => AppState.create(repo: ContentRepo(const AssetContentSource()), cloud: CloudService(store: MemoryDocStore(), auth: MemoryAuth(), requireLogin: true)));
      st!.answerAdult(true);
      st.profile.dob = '${st.now.year - 11}-01-01'; // 13 से कम → signIn त्रुटि लौटाता है
      await tester.pumpWidget(AppScope(notifier: st, child: MaterialApp(theme: buildTheme(), home: const LoginGate())));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('google_login')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('lg_err')), findsOneWidget);
      expect(find.text(st.s.t('lg_retry')), findsOneWidget);
      expect(find.byKey(const ValueKey('google_login')), findsOneWidget);
    });

    testWidgets('Firebase शुरू न हो तो भी कोई रास्ता नहीं: संदेश', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final st = await tester.runAsync(() => AppState.create(repo: ContentRepo(const AssetContentSource()), cloud: CloudService(requireLogin: true)));
      expect(st!.cloud.gateOpen, isFalse);
      st.answerAdult(true);
      await tester.pumpWidget(AppScope(notifier: st, child: MaterialApp(theme: buildTheme(), home: const LoginGate())));
      await tester.pump();
      expect(find.byKey(const ValueKey('google_login')), findsNothing);
      expect(find.text(st.s.t('lg_unavailable')), findsOneWidget);
    });
  });
}
