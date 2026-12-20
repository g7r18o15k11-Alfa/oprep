// खंड H (निदेशक फ़ोन-जाँच, 20 दिसं): "Direct APK में प्रो-ताले कहीं नहीं दिख रहे, सब मुफ़्त है"।
// जड़-कारण: ताला केवल मास्टर-बैंक पर था (और सूची में 🔒 नहीं); पढ़ाई टैब के नोट्स/वन-लाइनर/MCQ, PYQ-अभ्यास, पेपर
// (PaperAccess.trialAllFree हमेशा true) और आर्केड बिना जाँच के। अब एक ही जाँच ProAccess (core/pro_access.dart)।
//
// पुराने कोड पर fail: pageGuard/ProAccess/ProLockStrip/PaymentProviders नहीं थे; Direct में तीसरे टॉपिक के नोट्स सीधे
// खुलते, MCQ-सेटअप सीधे खेल पर जाता, 4था पेपर खुलता (trialAllFree = true), हर खेल खुला।
// PNG: flutter test --update-goldens test/h_locks_test.dart → test/goldens/h_locks/
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/payment.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/core/pro_access.dart';
import 'package:oprep/engine/paper_access.dart';
import 'package:oprep/engine/study_pick.dart';
import 'package:oprep/screens/arcade.dart';
import 'package:oprep/screens/mcq_setup.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/premium_gate.dart';
import 'package:oprep/widgets/topic_picker.dart' show StudyActions;
import 'package:oprep_arcade/oprep_arcade.dart' show ArcadeHome, PracticeStartPage, SilentArcadeSound, kArcadeCatalog;

import 'screens_test.dart' show seeded, app, settle;
import 'support/test_fonts.dart';

void _phone(WidgetTester t, {double w = 360, double h = 800}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> _wait(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await settle(t);
  }
}

Future<void> _shot(WidgetTester t, String name) async {
  await settle(t);
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/h_locks/$name.png'));
}

Future<void> _end(WidgetTester t) async {
  navigatorKey.currentState?.popUntil((r) => r.isFirst);
  for (var i = 0; i < 4; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 400));
  }
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
}

/// Direct flavor + ताले चालू + प्रो नहीं
void _direct({bool paid = false}) {
  Flavor.debugOverride = Flavor.direct;
  ProAccess.debugEnforce = true;
  ProAccess.debugPaid = paid;
  pageGuard = proPageGuard;
}

void _reset() {
  Flavor.debugOverride = null;
  ProAccess.debugEnforce = null;
  ProAccess.debugPaid = null;
  pageGuard = null;
}

Future<Manifest> _manifest(WidgetTester t, AppState st) async {
  late Manifest m;
  await t.runAsync(() async => m = await st.repo.manifest('daroga'));
  return m;
}

Future<void> _tapGo(WidgetTester t, AppState st, Future<void> Function(BuildContext) go) async {
  await t.pumpWidget(app(st, Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => go(c), child: const Text('go')))))));
  await t.tap(find.text('go'));
  await _wait(t, 8);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
    await loadEmojiFonts();
  });
  tearDown(_reset);

  group('ProAccess — एक ही जाँच', () {
    test('Play build (असली हिसाब): कोई ताला नहीं, "प्रो" भी नहीं', () {
      expect(ProAccess.enforced, isFalse, reason: 'secret के बिना/Play flavor में Premium.enabled = false');
      expect(ProAccess.unlocked, isTrue);
      expect(ProAccess.paid, isFalse);
      expect(ProAccess.gameOpen('math_dash'), isTrue);
      expect(PaperAccess.canOpen(9), isTrue, reason: 'Play में पेपर पहले जैसे खुले');
      expect(kDirectProLocks, isTrue, reason: '⚑ डिफ़ॉल्ट: Direct में ताले चालू');
    });

    test('Direct + ताले: पहले 2 टॉपिक/विषय मुफ़्त, 3 मुफ़्त खेल, पहले 3 पेपर; प्रो पर सब खुला', () {
      final s = Subject('h', 'इतिहास', 'History', 0, 0, 0, 0);
      final c1 = Chapter('c1', 'भाग 1', null, false, 0, s), c2 = Chapter('c2', 'भाग 2', null, false, 0, s);
      s.chapters.addAll([c1, c2]);
      Topic tp(String id, Chapter c) => Topic(id, id, null, true, 1, 1, const [], c);
      final a = tp('a', c1), b = tp('b', c1), x = tp('x', c2), y = tp('y', c2);
      c1.topics.addAll([a, b]);
      c2.topics.addAll([x, y]);
      _direct();
      expect([for (final t in [a, b, x, y]) ProAccess.topicRank(t)], [0, 1, 2, 3]);
      expect([for (final t in [a, b, x, y]) ProAccess.topicOpen(t)], [true, true, false, false]);
      expect(ProAccess.chapterOpen(c1), isTrue, reason: 'भाग 1 के सारे टॉपिक मुफ़्त');
      expect(ProAccess.chapterOpen(c2), isFalse);
      expect(ProAccess.subjectOpen(s), isFalse);
      expect(pickOpen(StudyPick(subject: s, chapter: c2, topic: x, scope: PickScope.topic, tab: 0)), isFalse);
      expect(pickOpen(StudyPick(subject: s, chapter: c1, scope: PickScope.chapter, tab: 2)), isTrue);
      expect({for (final g in kArcadeCatalog) g.id: ProAccess.gameOpen(g.id)}.entries.where((e) => e.value).map((e) => e.key).toSet(), kFreeArcadeGames);
      expect(PaperAccess.trialAllFree, isFalse, reason: 'ताले चालू = ट्रायल बंद');
      expect(PaperAccess.canOpen(2, isPro: ProAccess.paid), isTrue);
      expect(PaperAccess.canOpen(3, isPro: ProAccess.paid), isFalse);
      ProAccess.debugPaid = true;
      expect(ProAccess.topicOpen(y) && ProAccess.subjectOpen(s) && ProAccess.gameOpen('math_dash'), isTrue);
      expect(PaperAccess.canOpen(3, isPro: ProAccess.paid), isTrue);
      expect(ProAccess.lockedGames(kArcadeCatalog.map((g) => g.id)), isEmpty);
    });

    test('भुगतान-परत: Play पर कोई प्रदाता नहीं; Direct = UPI-कोड (रकम + ऐप-ID भरा) + Razorpay', () {
      Flavor.debugOverride = Flavor.oprep;
      expect(PaymentProviders.available, isEmpty);
      expect(PaymentProviders.canBuyInApp, isFalse);
      expect(const UpiCodeProvider().startUri(kProPlans[0], 'ABCD-EFGH'), isNull);
      Flavor.debugOverride = Flavor.constable;
      expect(PaymentProviders.canBuyInApp, isFalse);
      Flavor.debugOverride = Flavor.direct;
      expect(PaymentProviders.available.map((p) => p.id), ['upi_code', 'razorpay']);
      final u = const UpiCodeProvider().startUri(kProPlans[2], 'ABCD-EFGH')!;
      expect(u.scheme, 'upi');
      expect(u.queryParameters['pa'], '8899582096@axl');
      expect(u.queryParameters['am'], '500');
      expect(u.queryParameters['tn'], contains('ABCD-EFGH'));
      expect(const RazorpayProvider().available, isTrue, reason: 'Direct + Test key-id = Razorpay चालू (निदेशक 20 दिसं)');
      expect([for (final p in kProPlans) p.rupees], [50, 250, 500, 1000]);
    });
  });

  group('Direct: बंद टॉपिक पर ताले-पन्ना (हर रास्ते से)', () {
    testWidgets('तीसरे टॉपिक के नोट्स / भाग-वन-लाइनर → ताले-पन्ना; पहला टॉपिक सीधे खुलता', (t) async {
      _phone(t);
      final st = await seeded(t);
      final m = await _manifest(t, st);
      final sub = m.subject('history')!;
      final topics = sub.topics.toList();
      _direct();
      expect(proPageGuard(NotesScreen(exam: 'daroga', topic: topics[0])), isNull);
      expect(proPageGuard(NotesScreen(exam: 'daroga', topic: topics[2])), isA<PremiumScreen>());
      expect(proPageGuard(OneLinersScreen(exam: 'daroga', subject: sub)), isA<PremiumScreen>(), reason: 'पूरे विषय के वन-लाइनर = प्रो');
      await _tapGo(t, st, (c) => Navigator.push(c, page(NotesScreen(exam: 'daroga', topic: topics[2]))));
      expect(find.byKey(const ValueKey('pro_lock_screen')), findsOneWidget);
      expect(find.byType(NotesScreen), findsNothing);
      await _end(t);
    });

    testWidgets('MCQ-सेटअप: बंद टॉपिक → ताले-पन्ना (खेल नहीं); ग़लतियाँ हमेशा खुली', (t) async {
      _phone(t);
      final st = await seeded(t);
      final m = await _manifest(t, st);
      final sub = m.subject('history')!;
      final t3 = sub.topics.elementAt(2);
      _direct();
      expect(mcqSetupOpen(McqSetup.mistakes('daroga')), isTrue);
      expect(mcqSetupOpen(McqSetup.pyq('daroga')), isFalse);
      await _tapGo(t, st, (c) => openMcqSetup(c, McqSetup.scope('daroga', StudyPick(subject: sub, chapter: t3.chapter, topic: t3, scope: PickScope.topic, tab: 2))));
      expect(find.byKey(const ValueKey('pro_lock_screen')), findsOneWidget);
      expect(find.byType(PracticeStartPage), findsNothing);
      await _end(t);
    });
  });

  group('ताले-पन्ना: Direct में ख़रीद, Play में केवल जानकारी', () {
    for (final (lang, w, h, tag) in [('hi', 360.0, 800.0, 'hi360'), ('hi', 320.0, 640.0, 'hi320'), ('en', 360.0, 800.0, 'en360')]) {
      testWidgets('Direct ताले-पन्ना $tag', (t) async {
        _phone(t, w: w, h: h);
        final st = await seeded(t, lang: lang);
        await t.runAsync(() => Premium.instance.init(st.store.prefs, deviceIdForTest: 'device-123'));
        _direct();
        await t.pumpWidget(app(st, PremiumScreen(what: (l) => l == 'en' ? 'Revolt of 1857' : '1857 का विद्रोह')));
        await settle(t);
        expect(find.byKey(const ValueKey('prl_hero')), findsOneWidget);
        expect(find.byKey(const ValueKey('prl_plan_y1')), findsOneWidget);
        await _shot(t, 'lock_direct_$tag');
        final list = find.byType(Scrollable).first;
        await t.scrollUntilVisible(find.byKey(const ValueKey('premium_unlock')), 150, scrollable: list);
        await settle(t);
        for (final k in ['prl_upi', 'prl_wa', 'premium_code', 'premium_unlock', 'prl_appid']) {
          expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
        }
        expect(find.textContaining(Premium.instance.appIdShown), findsWidgets);
        await _shot(t, 'lock_direct_${tag}_bottom');
        // योजना बदलें → UPI बटन की रकम बदले
        await t.scrollUntilVisible(find.byKey(const ValueKey('prl_plan_m1')), -150, scrollable: list);
        await t.tap(find.byKey(const ValueKey('prl_plan_m1')));
        await settle(t);
        expect(find.textContaining('₹50'), findsWidgets);
        expect(t.takeException(), isNull, reason: 'overflow नहीं');
        await _end(t);
      });
    }

    testWidgets('Play flavor: ताले-पन्ना खुले भी तो कोई UPI/WhatsApp/कोड नहीं', (t) async {
      _phone(t);
      final st = await seeded(t);
      Flavor.debugOverride = Flavor.oprep;
      ProAccess.debugEnforce = true;
      await t.pumpWidget(app(st, const PremiumScreen()));
      await settle(t);
      await t.scrollUntilVisible(find.byKey(const ValueKey('prl_play_info')), 150, scrollable: find.byType(Scrollable).first);
      await settle(t);
      for (final k in ['prl_upi', 'prl_wa', 'premium_code', 'premium_unlock', 'prl_upi_id', 'prl_appid']) {
        expect(find.byKey(ValueKey(k)), findsNothing, reason: 'Play नीति: $k');
      }
      expect(find.textContaining('8899582096'), findsNothing);
      expect(find.byKey(const ValueKey('prl_plan_y1')), findsNothing, reason: 'Play पर दाम भी नहीं');
      await _shot(t, 'lock_play_hi360');
      await _end(t);
    });
  });

  group('बंद चीज़ें दिखें (छिपें नहीं)', () {
    for (final (lang, tag) in [('hi', 'hi360'), ('en', 'en360')]) {
      testWidgets('पढ़ाई STEP 2: बंद टॉपिक पर 🔒 पट्टी + ताले वाले बटन $tag', (t) async {
        _phone(t);
        final st = await seeded(t, lang: lang);
        final m = await _manifest(t, st);
        final sub = m.subject('history')!;
        final t3 = sub.topics.elementAt(2);
        _direct();
        await t.pumpWidget(app(
            st,
            Scaffold(
                backgroundColor: const Color(0xFF07090F),
                body: ListView(padding: const EdgeInsets.all(12), children: [
                  StudyActions(exam: 'daroga', pick: StudyPick(subject: sub, chapter: t3.chapter, topic: t3, scope: PickScope.topic, tab: 0)),
                  const SizedBox(height: 20),
                  StudyActions(exam: 'daroga', heading: false, pick: StudyPick(subject: sub, chapter: sub.topics.first.chapter, topic: sub.topics.first, scope: PickScope.topic, tab: 0)),
                ]))));
        await settle(t);
        expect(find.byKey(const ValueKey('prl_strip')), findsOneWidget, reason: 'केवल बंद टॉपिक पर');
        await _shot(t, 'study_actions_$tag');
        await t.tap(find.byKey(const ValueKey('prl_strip')));
        await _wait(t, 4);
        expect(find.byKey(const ValueKey('pro_lock_screen')), findsOneWidget);
        await _end(t);
      });
    }

    testWidgets('आर्केड: मुफ़्त 3 खेल खुले, बाकी "PRO में खुलेगा"; छूने पर ताले-पन्ना', (t) async {
      _phone(t, h: 1400);
      final st = await seeded(t);
      _direct();
      await t.pumpWidget(app(st, const ArcadeScreen(sound: SilentArcadeSound())));
      await _wait(t, 6);
      expect(t.widget<ArcadeHome>(find.byType(ArcadeHome)).proLocked, {for (final g in kArcadeCatalog) if (!kFreeArcadeGames.contains(g.id)) g.id});
      expect(find.text('PRO में खुलेगा'), findsWidgets);
      expect(find.text('अभी सीमित समय के लिए सब मुफ़्त'), findsNothing, reason: 'ताले चालू हों तो "सब मुफ़्त" झूठ');
      await _shot(t, 'arcade_hi360');
      await t.tap(find.byKey(const ValueKey('arc_strip_math_rain')));
      await _wait(t, 4);
      expect(find.byKey(const ValueKey('pro_lock_screen')), findsOneWidget);
      await _end(t);
    });
  });
}
