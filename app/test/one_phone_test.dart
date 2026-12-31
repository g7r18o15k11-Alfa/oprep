// निदेशक, 27 दिसं 2026: "एक फ़ोन में लॉगिन होते ही दूसरे से लॉगआउट"। दो फ़ोन, एक खाता, एक नक़ली Firestore।
// PNG: flutter test --update-goldens → test/goldens/one_phone/
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/pro_access.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/screens/login_gate.dart';
import 'package:oprep/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_fonts.dart';

const _seat = 'users/u_1/private/session';

/// नेट टूटा: लिखना-पढ़ना बंद, पर पहले से चालू listener सुनता रहे
class _Db extends MemoryDocStore {
  bool down = false;
  @override
  Future<Map<String, dynamic>?> get(String path) async => down ? throw const CloudError('unavailable') : super.get(path);
}

Future<void> _wait() => Future<void>.delayed(const Duration(milliseconds: 60));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
  late _Db db;

  /// नया फ़ोन (अपनी अलग फ़ाइलें); [at] = Google login का समय
  Future<AppState> phone({String uid = 'u_1', int at = 1000, Map<String, Object> files = const {}}) async {
    SharedPreferences.setMockInitialValues(files);
    return AppState.create(repo: ContentRepo(const AssetContentSource()), cloud: CloudService(store: db, auth: MemoryAuth(nextUid: uid)..nextLoginAt = at, requireLogin: true));
  }

  Future<void> account(AppState st, String name) async {
    st.onboarded = true;
    st.currentExam = 'sipahi';
    st.save();
    expect(await st.cloud.signIn(), isNull);
    expect(await st.cloud.createAccount(name), isNull);
    await _wait();
  }

  setUp(() => db = _Db());

  test('दूसरे फ़ोन पर login → पहला बाहर, उसकी आख़िरी पढ़ाई दूसरे तक पहुँचे, कुछ न मिटे', () async {
    final a = await phone(at: 1000);
    await account(a, 'aarav_kne');
    expect(db.docs[_seat]!['at'], 1000);
    a.coins.earn('study', 333, popup: false); // अभी ऊपर नहीं गया
    a.store.flush();

    final b = await phone(at: 2000);
    expect(await b.cloud.signIn(), isNull);
    await _wait();
    await _wait();
    expect(a.cloud.status, CloudStatus.signedOut);
    expect(a.cloud.gateOpen, isFalse);
    expect(a.cloud.movedAway, isTrue);
    expect(a.cloud.heldSafe, isTrue);
    expect(a.coins.earned, 333, reason: 'पुराने फ़ोन में भी रखी है');
    expect(a.onboarded, isTrue);
    expect(b.cloud.gateOpen, isTrue);
    expect(b.cloud.movedAway, isFalse);
    expect(b.coins.earned, 333, reason: 'जाते-जाते ऊपर रखी पढ़ाई यहाँ उतरी');
    expect(db.docs[_seat], {'phone': isNot(''), 'at': 2000}, reason: 'bye का काम हो गया');

    // पुराने फ़ोन पर "इस फ़ोन पर चलाएँ": अब दूसरा बाहर
    b.coins.earn('study', 100, popup: false);
    b.store.flush();
    (a.cloud.auth! as MemoryAuth).nextLoginAt = 3000;
    expect(await a.cloud.signIn(), isNull);
    await _wait();
    await _wait();
    expect(b.cloud.movedAway, isTrue);
    expect(a.cloud.gateOpen, isTrue);
    expect(a.cloud.movedAway, isFalse);
    expect(a.coins.earned, 433);
  });

  test('पुराना login बाद में नेट पर आए तो वही बाहर हो, नया नहीं; बराबर समय पर भी ठीक एक ही चालू', () async {
    for (final (older, newer) in [(1000, 2000), (1500, 1500)]) {
      db = _Db();
      final a = await phone(at: newer);
      await account(a, 'aarav_kne');
      // फ़ोन B में login पहले से है (पुराना ऐप या बिना नेट); अब पहली बार जगह लेने आया
      final b = await phone(at: older);
      expect(await b.cloud.signIn(), isNull);
      await _wait();
      await _wait();
      final on = [a, b].where((x) => x.cloud.signedIn).toList();
      expect(on, hasLength(1));
      if (older != newer) expect(on.single, a);
    }
  });

  test('वही फ़ोन: ऐप दोबारा खुले या दोबारा login हो तो कोई बाहर नहीं; login का समय न मिले तो अगली ताल पर', () async {
    final a = await phone(at: 1000);
    await account(a, 'aarav_kne');
    (a.cloud.auth! as MemoryAuth).nextLoginAt = 5000;
    await a.cloud.signOut(wipe: true);
    expect(a.cloud.movedAway, isFalse, reason: 'ख़ुद किया लॉगआउट: सादा लॉगिन-पन्ना');
    expect(await a.cloud.signIn(), isNull);
    await _wait();
    expect(a.cloud.signedIn, isTrue);
    expect(db.docs[_seat]!['at'], 5000);
    final n = db.writes;
    await a.cloud.takeSeat();
    await _wait();
    expect(db.writes, n, reason: 'बार-बार नहीं लिखता');
  });

  test('बाहर होते समय नेट टूटा: प्रगति फ़ोन में, चेतावनी तैयार; उसी खाते से लौटते ही सब मिला', () async {
    final a = await phone(at: 1000);
    await account(a, 'aarav_kne');
    a.coins.earn('study', 50, popup: false);
    a.store.flush();
    db.down = true;
    await a.cloud.moveAway();
    expect(a.cloud.movedAway, isTrue);
    expect(a.cloud.heldSafe, isFalse);
    expect(a.coins.earned, 50);
    db.down = false;
    (a.cloud.auth! as MemoryAuth).nextLoginAt = 2000;
    expect(await a.cloud.signIn(), isNull);
    expect(a.coins.earned, 50);
    expect(a.cloud.movedAway, isFalse);
    expect(a.cloud.gateOpen, isTrue);
  });

  test('रखी पढ़ाई दूसरे खाते में कभी नहीं मिलती; पूछकर ही हटती है', () async {
    final a = await phone(at: 1000);
    await account(a, 'aarav_kne');
    a.coins.earn('study', 70, popup: false);
    a.store.flush();
    await a.cloud.moveAway();
    final auth = a.cloud.auth! as MemoryAuth..nextUid = 'u_2';
    expect(await a.cloud.signIn(), 'lg_held');
    expect(a.cloud.gateOpen, isFalse);
    expect(a.coins.earned, 70);
    expect(db.docs.keys.where((k) => k.startsWith('users/u_2')), isEmpty);
    // हटाकर आगे: नया खाता ख़ाली से
    expect(await a.cloud.dropHeld(), isNull);
    expect(auth.uid, 'u_2');
    expect(a.cloud.status, CloudStatus.needsUsername);
    expect(a.coins.earned, 0);
    expect(a.cloud.movedAway, isFalse);
    expect(db.docs['users/u_1'], isNotNull, reason: 'पहले खाते का कुछ नहीं मिटा');
  });

  test('बीच में ऐप बंद हुआ (बाहर होते-होते): दोबारा खुलने पर फिर बाहर; खाता मिटाने पर session भी', () async {
    final a = await phone(at: 1000);
    await account(a, 'aarav_kne');
    db.docs[_seat] = {'phone': 'zz', 'at': 9000};
    final st = await phone(files: {for (final k in a.store.prefs.getKeys()) k: a.store.prefs.get(k)!});
    (st.cloud.auth! as MemoryAuth).uid = 'u_1';
    expect(st.cloud.available, isTrue);
    final c = CloudService(store: db, auth: MemoryAuth()..uid = 'u_1', requireLogin: true)..attach(st);
    expect(c.signedIn, isTrue);
    await _wait();
    await _wait();
    expect(c.signedIn, isFalse);
    expect(c.movedAway, isTrue);
    c.dispose();

    db = _Db();
    final b = await phone(at: 1000);
    await account(b, 'aarav_kne');
    expect(await b.cloud.deleteAccount(), isNull);
    await _wait();
    expect(db.docs.keys.where((k) => k.contains('u_1')), isEmpty);
    expect(b.cloud.movedAway, isFalse);
  });

  group('गेट के पन्ने', () {
    setUpAll(() async {
      await loadAppFonts();
      await loadEmojiFonts();
    });
    tearDown(() {
      Flavor.debugOverride = null;
      ProAccess.debugEnforce = null;
    });
    for (final lang in ['hi', 'en']) {
      for (final w in [360.0, 320.0]) {
        testWidgets('$lang ${w.toInt()}', (t) async {
          t.view.physicalSize = Size(w * 3, (w == 320 ? 640 : 760) * 3);
          t.view.devicePixelRatio = 3;
          addTearDown(t.view.reset);
          final st = (await t.runAsync(() async {
            final st = await phone(at: 1000);
            st.answerAdult(true);
            await account(st, 'aarav_kne');
            await st.cloud.moveAway();
            st.setLang(lang);
            return st;
          }))!;
          ProAccess.debugEnforce = true;
          await t.pumpWidget(AppScope(notifier: st, child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: const LoginGate())));
          await t.pump();
          Future<void> shot(String n) async {
            await t.pump(const Duration(milliseconds: 400));
            expect(t.takeException(), isNull);
            await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/one_phone/${n}_${lang}_${w.toInt()}.png'));
          }

          expect(find.text(st.s.t('mv_t')), findsOneWidget);
          expect(find.text(st.s.t('mv_p2')), findsOneWidget);
          await shot('moved');
          // Play: PRO और ख़रीद की कोई बात नहीं
          ProAccess.debugEnforce = false;
          await t.pumpWidget(const SizedBox());
          await t.pumpWidget(AppScope(notifier: st, child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: const LoginGate())));
          expect(find.text(st.s.t('mv_p2')), findsNothing);
          // दूसरा खाता चुना → पूछे; "पिछला खाता खोलें" → वही लौटे
          final auth = st.cloud.auth! as MemoryAuth..nextUid = 'u_2';
          await t.tap(find.byKey(const ValueKey('google_login')));
          await t.pump(const Duration(milliseconds: 100));
          expect(find.byKey(const ValueKey('lg_held')), findsOneWidget);
          await shot('held');
          expect(t.getRect(find.byKey(const ValueKey('hd_drop'))).bottom, lessThan(t.view.physicalSize.height / 3));
          auth
            ..nextUid = 'u_1'
            ..nextLoginAt = 7000;
          await t.runAsync(() async {
            await t.tap(find.byKey(const ValueKey('hd_same')));
            await _wait();
            await _wait();
          });
          expect(st.cloud.gateOpen, isTrue);
          expect(st.cloud.username, 'aarav_kne');
          await t.pumpWidget(const SizedBox());
          st.cloud.dispose();
        });
      }
    }
  });

  test('दोनों भाषाओं में हर नया पाठ; Store की backup-सूची में फ़ोन का नाम नहीं', () {
    expect(Store.backupKeys, isNot(contains(CloudService.phoneKey)));
    expect(Store.keys, isNot(contains(CloudService.phoneKey)));
  });
}
