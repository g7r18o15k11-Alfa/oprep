// Play वाले build (flavor oprep) में ख़रीद, ट्रायल या "सीधा APK" का कोई शब्द न दिखे; Direct जैसा था वैसा रहे।
import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/sync_logic.dart' show minAppAge;
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/l10n.dart' show S;
import 'package:oprep/core/storage.dart' show Store;
import 'package:oprep/screens/privacy.dart' show PrivacyScreen, privacyText;
import 'package:oprep/screens/about.dart';
import 'package:oprep/screens/coins_hub.dart';
import 'package:oprep/screens/login_gate.dart';
import 'package:oprep/screens/mind_map.dart' show mindMapShimJs;
import 'package:oprep/screens/papers.dart';
import 'package:oprep/widgets/app_drawer.dart';

import 'screens_test.dart' show seeded, app, teardown;
import 'support/test_fonts.dart';

final _bad = RegExp(r'ट्रायल|प्रीमियम|\bPro\b|\bPRO\b|APK|रिचार्ज|UPI|Razorpay|\btrial\b|\bpremium\b|\brecharge\b', caseSensitive: false);

Iterable<String> _texts(WidgetTester t) => [
  for (final w in t.widgetList<RichText>(find.byType(RichText, skipOffstage: false))) w.text.toPlainText(),
];

Future<void> _pump(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump(const Duration(milliseconds: 120));
  }
}

/// Firebase चालू, खाता अभी नहीं जुड़ा, आयु बता दी (ताकि असली login पन्ना दिखे)
Future<AppState> _signedOut(WidgetTester t, String lang) async {
  final st = await seeded(t, lang: lang, cloud: (c) => CloudService(store: MemoryDocStore(now: c.now), auth: MemoryAuth(nextUid: 'u_aarav')));
  st.answerAdult(true);
  return st;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (c) async => c.method == 'simCountry' ? 'in' : null);
    await loadAppFonts();
  });
  tearDown(() {
    Flavor.debugOverride = null;
    Flavor.debugPlayPay = null;
  });

  /// लंबा पर्दा, ताकि सूची की सारी पंक्तियाँ बनें
  void tall(WidgetTester t) {
    t.view
      ..physicalSize = const Size(400, 6000)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  final pages = <String, Widget Function()>{
    'login': () => const Scaffold(body: LoginGate()),
    'drawer': () => const Scaffold(body: SizedBox(width: 304, child: AppDrawer())),
    'about': () => const AboutScreen(),
    'coins': () => const CoinsHubScreen(),
    'papers': () => const PapersScreen(exam: 'sipahi'),
  };

  for (final lang in ['hi', 'en']) {
    for (final e in pages.entries) {
      testWidgets('Play में ${e.key} ($lang): ख़रीद/ट्रायल/APK का शब्द नहीं', (t) async {
        tall(t);
        Flavor.debugOverride = Flavor.oprep;
        final st = await _signedOut(t, lang);
        late List<MockMeta> all;
        await t.runAsync(() async => all = await st.repo.mocks('sipahi'));
        expect(all, isNotEmpty);
        await t.pumpWidget(app(st, e.value()));
        await _pump(t, 40);
        if (e.key == 'papers') {
          for (final k in const ['mt_mock_row', 'mt_pyq_row']) {
            final row = find.byKey(ValueKey(k));
            if (row.evaluate().isEmpty) continue;
            await t.tap(row);
            await _pump(t);
          }
        }
        if (e.key == 'login') expect(find.byKey(const ValueKey('google_login')), findsOneWidget);
        if (e.key == 'papers') expect(find.text(all.firstWhere((m) => m.isPyq).title(lang)), findsWidgets);
        if (e.key == 'drawer') expect(_texts(t), contains(st.s.t('dr2_g_coins_p')));
        expect(_texts(t).length, greaterThan(3), reason: 'पन्ना सच में खुला');
        expect(_texts(t).where(_bad.hasMatch).toList(), isEmpty);
        await teardown(t);
      });

      // भुगतान चालू (OPREP_PLAY_PAY): PRO का नाम आ सकता है, पर Google के बाहर के भुगतान या सीधे APK का इशारा कभी नहीं
      testWidgets('Play में भुगतान चालू, ${e.key} ($lang): बाहर के भुगतान या APK का शब्द नहीं', (t) async {
        tall(t);
        Flavor.debugOverride = Flavor.oprep;
        Flavor.debugPlayPay = true;
        final st = await _signedOut(t, lang);
        await t.pumpWidget(app(st, e.value()));
        await _pump(t, 40);
        expect(_texts(t).length, greaterThan(3), reason: 'पन्ना सच में खुला');
        expect(_texts(t).where(RegExp(r'APK|Razorpay|UPI ID|@axl|अनलॉक कोड|unlock code|ट्रायल|\btrial\b', caseSensitive: false).hasMatch).toList(), isEmpty);
        if (e.key == 'drawer') expect(find.byKey(const ValueKey('dr_pro')), findsOneWidget);
        await teardown(t);
      });
    }
  }

  testWidgets('Direct में login पन्ने की "दोनों में एक ही खाता" पंक्ति बनी रहे', (t) async {
    tall(t);
    Flavor.debugOverride = Flavor.direct;
    final st = await _signedOut(t, 'hi');
    await t.pumpWidget(app(st, const Scaffold(body: LoginGate())));
    await _pump(t);
    expect(find.text(st.s.t('lg_p2')), findsOneWidget);
    await teardown(t);
  });

  test('माइंड मैप: Play में "प्रीमियम चालू" छिपा, Direct में दिखता; "OPrep जल्द" दोनों में नहीं', () {
    final play = mindMapShimJs(pro: true, shop: false), direct = mindMapShimJs(pro: true, shop: true);
    expect(play, contains('.prem-ok,.dr-i[data-act="unlock"]{display:none!important}'));
    expect(direct, isNot(contains('.prem-ok')));
    for (final j in [play, direct]) {
      expect(j, contains('.ab-r.dim{display:none!important}'));
    }
  });

  test('निजता का वादा: Android का Google backup बंद; ऐप का पाठ login और माइक के बारे में सच', () {
    final m = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(m, allOf(contains('android:allowBackup="false"'), contains('@xml/data_extraction_rules')));
    expect(Store.backupKeys, isNot(contains('oprep_physical_v2')), reason: 'पाठ कहता है: फ़िज़िकल का रिकॉर्ड सर्वर पर नहीं');
    for (final lang in ['hi', 'en']) {
      final x = privacyText(S(lang));
      expect(x, isNot(anyOf(contains('बिना लॉग-इन'), contains('Without signing in'))));
      expect(x, contains(lang == 'hi' ? 'आवाज़-पहचान सेवा' : 'speech service'));
    }
  });

  for (final lang in ['hi', 'en']) {
    testWidgets('निजता पन्ना ($lang, 320 चौड़ाई, अक्षर 1.3): कोई पंक्ति "…" से न कटे', (t) async {
      t.view
        ..physicalSize = const Size(320, 6000)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearAllTestValues);
      final st = await _signedOut(t, lang);
      await t.pumpWidget(app(st, const PrivacyScreen()));
      await _pump(t);
      final n = privacyText(st.s).split('\n').length;
      for (var i = 0; i < n; i++) {
        final row = find.byKey(ValueKey('privacy_line_$i'));
        expect(row, findsOneWidget);
        for (final p in t.renderObjectList<RenderParagraph>(find.descendant(of: row, matching: find.byType(RichText)))) {
          expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
        }
      }
      await teardown(t);
    });
  }

  // ------------------------------------------------ Play केवल 18+ (निदेशक, 28 दिसं 2026)
  testWidgets('Play: "नहीं" पर ऐप वहीं रुकता है, login बटन नहीं; ग़लती हो तो सवाल फिर से', (t) async {
    for (final lang in ['hi', 'en']) {
      t.view
        ..physicalSize = const Size(320, 568)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final st = await _signedOut(t, lang);
      st.profile.dob = null;
      st.adult = null;
      await t.pumpWidget(app(st, const LoginGate()));
      await _pump(t);
      expect(find.text(st.s.t('lg_age_s_p')), findsOneWidget);
      expect(find.text(st.s.t('lg_age_s')), findsNothing);
      await t.tap(find.byKey(const ValueKey('lg_age_no')));
      await _pump(t);
      expect(find.byKey(const ValueKey('lg_age_stop')), findsOneWidget);
      expect(find.byKey(const ValueKey('google_login')), findsNothing);
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const ValueKey('lg_age_again')));
      await _pump(t);
      await t.tap(find.byKey(const ValueKey('lg_age_yes')));
      await _pump(t);
      expect(find.byKey(const ValueKey('google_login')), findsOneWidget);
      await teardown(t);
    }
  });

  testWidgets('Play: 18 से कम जन्मतिथि पर login मना और गेट बंद; Direct पहले जैसा (13+)', (t) async {
    final st = await seeded(t, cloud: (c) => CloudService(store: MemoryDocStore(now: c.now), auth: MemoryAuth(nextUid: 'u_aarav'), requireLogin: true));
    String born(int age) => '${st.now.year - age}-01-01';
    st.adult = true;
    st.profile
      ..dob = born(16)
      ..guardianConsent = true;
    expect(st.ageStop, isTrue);
    expect(await st.cloud.signIn(), 'cl_under18');
    Flavor.debugOverride = Flavor.direct;
    expect(st.ageStop, isFalse);
    expect(minAppAge, 13);
    st.profile.dob = born(11);
    expect(await st.cloud.signIn(), 'cl_under13');
    Flavor.debugOverride = null;
    st.profile.dob = born(19);
    expect(st.ageStop, isFalse);
    st.profile.dob = null;
    expect(st.ageStop, isFalse, reason: '"हाँ" कहा है');
    st.adult = null;
    expect(st.ageStop, isTrue, reason: 'आयु बताई ही नहीं');
    await teardown(t);
  });

  testWidgets('Play: फ़ोन की जन्मतिथि हटाकर 18 से कम वाला उसी खाते से अंदर नहीं आता; खाते की जन्मतिथि बची रहती है', (t) async {
    final db = MemoryDocStore();
    final st = await seeded(t, cloud: (c) => CloudService(store: db, auth: MemoryAuth(nextUid: 'u_aarav'), requireLogin: true));
    await t.runAsync(() async {
      // पहले से बना खाता (सीधे APK के दिनों का), जन्मतिथि 16 वर्ष की
      st.adult = true;
      st.profile.dob = null;
      expect(await st.cloud.signIn(), isNull);
      expect(await st.cloud.createAccount('aarav_kne'), isNull);
      final kid = '${st.now.year - 16}-01-01';
      st.profile.dob = kid;
      await st.cloud.pushProfile();
      await st.cloud.signOut();
      expect(st.ageStop, isTrue);
      st.askAdultAgain();
      st.answerAdult(true);
      expect(st.ageStop, isFalse, reason: 'login से पहले पता नहीं');
      db.failCode = 'unavailable';
      db.failPaths.add('users/u_aarav/private/profile');
      expect(await st.cloud.signIn(), 'cl_offline');
      expect(st.cloud.gateOpen, isFalse);
      db.failCode = null;
      expect(await st.cloud.signIn(), isNull);
      expect(st.profile.dob, kid);
      expect(st.ageStop, isTrue);
      await st.cloud.pushProfile();
      expect(db.docs['users/u_aarav/private/profile']!['dob'], kid);
      // दूसरे खाते से login का रास्ता खुला रहे
      expect(await st.cloud.signOut(wipe: true), isNull);
      expect(st.profile.dob, isNull);
      st.askAdultAgain();
      expect(st.ageStop, isTrue, reason: 'नए छात्र जैसा: पहले आयु पूछो');
      st.answerAdult(true);
      expect(st.ageStop, isFalse);
    });
    await teardown(t);
  });

  testWidgets('Direct: "नहीं" पर login खुला रहता है (पहले जैसा)', (t) async {
    Flavor.debugOverride = Flavor.direct;
    final st = await _signedOut(t, 'hi');
    st.profile.dob = null;
    st.adult = false;
    await t.pumpWidget(app(st, const LoginGate()));
    await _pump(t);
    expect(find.byKey(const ValueKey('lg_age_stop')), findsNothing);
    expect(find.byKey(const ValueKey('google_login')), findsOneWidget);
    await teardown(t);
  });
}
