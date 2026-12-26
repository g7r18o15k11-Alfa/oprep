// निदेशक, 25 दिसं 2026: "1 महीने तक सब कुछ फ्री… 1 महीने के बाद प्रीमियम और प्रो वाला हो जाएगा।"
// (क) स्विच बंद = कुछ नहीं बदलता  (ख) महीना किस दिन से, घड़ी/नेट/दूसरा Gmail/logout  (ग) महीने बाद के ताले  (घ) तस्वीरें
// PNG: flutter test --update-goldens test/trial_month_test.dart → test/goldens/trial/
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/live_service.dart';
import 'package:oprep/content/essentials.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/core/trial.dart';
import 'package:oprep/engine/paper_access.dart';
import 'package:oprep/engine/progress.dart';
import 'package:oprep/screens/challenges.dart';
import 'package:oprep/screens/launchers.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/common.dart';
import 'package:oprep/widgets/premium_gate.dart';
import 'package:oprep/widgets/today/today_tasks.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show app, seeded, settle;
import 'support/test_fonts.dart';

class _Acc implements AccountClock {
  _Acc(this.accountCreatedAt, this.server);
  @override
  DateTime? accountCreatedAt;
  DateTime? server; // null = नेट नहीं
  @override
  Future<DateTime?> serverNow() async => server;
}

DateTime _wall = DateTime.utc(2027, 1, 10, 6);
Duration _mono = Duration.zero;
final _t = Trial.instance;

/// भारत का समय
DateTime ist(int y, int m, int d, [int h = 12, int min = 0]) => DateTime.utc(y, m, d, h, min).subtract(const Duration(hours: 5, minutes: 30));

Future<SharedPreferences> _fresh() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

void _set(DateTime now) => _wall = now;

void _direct({bool on = true, bool? month}) {
  Flavor.debugOverride = Flavor.direct;
  ProAccess.debugEnforce = true;
  ProAccess.debugPaid = false;
  ProAccess.debugTrial = month;
  Trial.debugOn = on;
  pageGuard = proPageGuard;
}

void _phone(WidgetTester t, {double w = 360, double h = 800}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<Manifest> _man(WidgetTester t, AppState st) async => (await t.runAsync(() => st.repo.manifest('daroga')))!;

TestRecord _rec(AppState st, String kind, int n) => TestRecord(
    id: '$kind$n', kind: kind, exam: 'daroga', title: kind, ts: st.now.millisecondsSinceEpoch, n: n, correct: 0, wrong: n, score: 0, max: n.toDouble(), durationSec: 9);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
    await loadEmojiFonts();
  });
  setUp(() {
    Trial.debugWall = () => _wall;
    Trial.debugMono = () => _mono;
    _mono = Duration.zero;
  });
  tearDown(() {
    Flavor.debugOverride = null;
    ProAccess.debugEnforce = ProAccess.debugPaid = ProAccess.debugTrial = null;
    Trial.debugOn = null;
    Trial.debugWall = null;
    Trial.debugMono = null;
    pageGuard = null;
  });

  group('स्विच बंद (डिफ़ॉल्ट) = कुछ नहीं बदलता', () {
    test('डिफ़ॉल्ट बंद; कुछ लिखता नहीं; ताले और Essential पहले जैसे', () async {
      final p = await _fresh();
      _set(ist(2027, 1, 5));
      expect(kTrialSwitch, isFalse, reason: '⚑ निदेशक की हाँ के बिना चालू न हो');
      _t.init(p);
      await _t.sync(_Acc(ist(2027, 1, 1), ist(2027, 1, 5)));
      _t.touch();
      expect(p.getKeys(), isEmpty);
      expect(_t.active, isFalse);
      for (final paid in [false, true]) {
        ProAccess.debugEnforce = true;
        ProAccess.debugPaid = paid;
        expect((ProAccess.inTrial, ProAccess.strict, ProAccess.unlocked), (false, false, paid));
        expect(PaperAccess.canOpen(3, isPro: paid), paid);
        expect(KitPrices.trialAllFree, isTrue);
      }
    });

    testWidgets('पट्टी शून्य ऊँचाई; महीने वाले पाठ नहीं; startTest की नई जाँच नहीं चलती', (t) async {
      _phone(t);
      final st = await seeded(t);
      _direct(on: false);
      await t.pumpWidget(app(st, const Scaffold(body: Column(children: [TrialStrip(padding: EdgeInsets.all(12))]))));
      await settle(t);
      expect(t.getSize(find.byType(TrialStrip)).height, 0);
      expect(find.byKey(const ValueKey('trial_strip')), findsNothing);
      await t.pumpWidget(app(st, const PremiumScreen()));
      await settle(t);
      expect(find.byKey(const ValueKey('tri_safe')), findsNothing);
      expect(find.byKey(const ValueKey('pay_box_pro')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(seconds: 20));
      } // असली नेट-पूछताछ की समय-सीमा
    });
  });

  group('महीना किस दिन से', () {
    test('नया छात्र: खाता बनने का दिन + 30; आख़िरी दिन रात 12 तक खुला, अगले दिन ताला', () async {
      final p = await _fresh();
      _direct();
      _set(ist(2027, 1, 10, 23, 50));
      _t.init(p);
      final a = _Acc(ist(2027, 1, 10, 23, 40), ist(2027, 1, 10, 23, 50));
      await _t.sync(a);
      expect(_t.daysLeft, 30);
      expect(_t.lastDay, DateTime.utc(2027, 2, 9));
      expect(ProAccess.unlocked, isTrue);
      expect(PaperAccess.canOpen(50, isPro: ProAccess.paid), isTrue);
      for (final (now, left, open) in [(ist(2027, 2, 9, 23, 59), 0, true), (ist(2027, 2, 10, 0, 1), -1, false)]) {
        _set(now);
        a.server = now;
        await _t.sync(a, force: true);
        expect((_t.daysLeft, ProAccess.unlocked, ProAccess.strict), (left, open, !open));
      }
      ProAccess.debugPaid = true;
      expect((ProAccess.unlocked, ProAccess.strict), (true, false));
    });

    test('पुराना छात्र: रिलीज़ के दिन (epoch) से पूरा महीना', () async {
      final p = await _fresh();
      _direct();
      _set(ist(2026, 12, 27));
      _t.init(p);
      await _t.sync(_Acc(ist(2026, 12, 2), ist(2026, 12, 27)));
      expect(_t.start, Trial.epoch);
      expect(_t.lastDay, DateTime.utc(2027, 1, 25));
      expect(_t.daysLeft, 29);
    });

    test('नया फ़ोन / दोबारा इंस्टॉल, वही Gmail: महीना नया नहीं', () async {
      _direct();
      final p = await _fresh(); // ख़ाली फ़ोन
      _set(ist(2027, 3, 1));
      _t.init(p);
      await _t.sync(_Acc(ist(2027, 1, 10), ist(2027, 3, 1)));
      expect(ProAccess.strict, isTrue);
      // नेट न हो तब भी (खाते की तारीख़ फ़ोन में ही रहती है)
      _t.init(await _fresh());
      await _t.sync(_Acc(ist(2027, 1, 10), null));
      expect(ProAccess.strict, isTrue);
    });

    test('उसी फ़ोन पर दूसरा Gmail, logout के बाद भी: वही पुराना महीना', () async {
      _direct();
      final p = await _fresh();
      _set(ist(2027, 1, 10));
      _t.init(p);
      await _t.sync(_Acc(ist(2027, 1, 10), ist(2027, 1, 10)));
      _set(ist(2027, 2, 20));
      _t.init(p);
      await _t.sync(_Acc(ist(2027, 2, 20), ist(2027, 2, 20)));
      expect(_t.lastDay, DateTime.utc(2027, 2, 9));
      expect(ProAccess.strict, isTrue);
    });

    testWidgets('logout का "सब मिटाओ" महीने का निशान नहीं मिटाता', (t) async {
      final st = await seeded(t);
      _direct();
      _set(ist(2027, 1, 10));
      _t.init(st.store.prefs);
      await t.runAsync(() async {
        await _t.sync(_Acc(ist(2027, 1, 10), ist(2027, 1, 10)));
        await st.resetAll();
      });
      expect(st.store.prefs.getString(Trial.key), contains('"d"'));
    });
  });

  group('घड़ी और नेट', () {
    test('बिना नेट फ़ोन की तारीख़ पीछे करने से दिन नहीं बढ़ते (ऐप चलते हुए और दोबारा खोलकर)', () async {
      _direct();
      final p = await _fresh();
      _set(ist(2027, 1, 10));
      _t.init(p);
      final a = _Acc(ist(2027, 1, 10), ist(2027, 1, 10));
      await _t.sync(a);
      a.server = null;
      _set(ist(2027, 2, 20));
      _mono = const Duration(days: 41);
      expect(ProAccess.strict, isTrue);
      _t.touch();
      _set(ist(2027, 1, 12));
      expect(ProAccess.strict, isTrue);
      _t.init(p);
      await _t.sync(a);
      expect(ProAccess.strict, isTrue, reason: 'दोबारा खोलने पर भी आख़िरी देखा समय याद');
    });

    test('ईमानदार छात्र: घड़ी ग़लती से साल भर आगे → नेट मिलते ही महीना लौटता है', () async {
      _direct();
      final p = await _fresh();
      _set(ist(2028, 1, 10));
      _t.init(p);
      final a = _Acc(ist(2027, 1, 10), null);
      await _t.sync(a);
      expect(ProAccess.strict, isTrue);
      a.server = ist(2027, 1, 15);
      await _t.sync(a);
      expect(_t.daysLeft, 25);
      _set(ist(2027, 1, 16));
      _t.init(p);
      await _t.sync(a);
      expect(ProAccess.unlocked, isTrue);
    });

    test('ऐप लंबा खुला रहे तो भी दिन ख़ुद घटते हैं; login से पहले झूठा ताला नहीं', () async {
      _direct();
      _set(ist(2027, 1, 10));
      _t.init(await _fresh());
      expect(ProAccess.unlocked, isTrue);
      await _t.sync(_Acc(ist(2027, 1, 10), ist(2027, 1, 10)));
      _set(ist(2027, 1, 13));
      expect(_t.daysLeft, 27);
    });

    test('रोज़ की गिनती (FreeQuota): सीमा, अगले दिन नई, घड़ी पीछे करने से नहीं', () async {
      _direct();
      final p = await _fresh();
      _set(ist(2027, 3, 1));
      _t.init(p);
      const q = FreeQuota('x', 2);
      expect([await q.take(p), await q.take(p), await q.take(p)], [true, true, false]);
      _t.touch();
      _set(ist(2027, 2, 25));
      expect(q.left(p), 0);
      _set(ist(2027, 3, 2));
      expect(q.left(p), 2);
    });
  });

  group('महीने के बाद', () {
    testWidgets('startTest: बॉस, बंद टॉपिक, रोज़ की गिनती, छूटा मॉक; ग़लतियाँ और खुले टॉपिक चलते हैं', (t) async {
      _phone(t);
      final st = await seeded(t);
      final m = await _man(t, st);
      final sub = m.subject('history')!;
      final open = sub.topics.first, shut = sub.topics.elementAt(2);
      _direct(month: false);
      Future<bool> blocked(TestSpec? s) async => (await t.runAsync(() => freeGate(st, s!)))!.block != null;
      TestSpec spec(String kind, {String? ref, bool late = false, List<Question> qs = const []}) =>
          TestSpec(kind: kind, exam: 'daroga', title: kind, questions: qs, ref: ref, late: late);
      expect(await blocked(spec('topic', ref: open.id)), isFalse);
      expect(await blocked(spec('topic', ref: shut.id)), isTrue);
      expect(await blocked(spec('boss', ref: shut.chapter.id)), ProAccess.chapterOpen(shut.chapter) ? isFalse : isTrue);
      expect(await blocked(spec('mistakes')), isFalse);
      expect(await blocked(spec('weekly_mock')), isFalse, reason: 'इस रविवार का मॉक खुला');
      expect(await blocked(spec('weekly_mock', late: true)), isTrue);
      expect(await blocked(spec('daily_paper')), isFalse);
      expect(await blocked(spec('daily_quiz')), isFalse);
      st.progress.addTest(_rec(st, 'daily_paper', 100));
      st.progress.addTest(_rec(st, 'daily_quiz', 12));
      expect(await blocked(spec('daily_paper')), isTrue, reason: 'दिन में 1');
      expect(await blocked(spec('daily_quiz')), isFalse, reason: 'मिशन के 20 अभी पूरे नहीं');
      st.progress.addTest(_rec(st, 'daily_quiz', 8));
      expect(await blocked(spec('daily_quiz')), isTrue);
      // बंद कमज़ोर टॉपिक: केवल अपनी ग़लतियाँ
      final qs = (await t.runAsync(() => st.repo.topicQuestions('daroga', shut)))!.take(5).toList();
      final own = {for (final x in st.progress.openMistakes('daroga')) x.qid};
      final fresh = [for (final q in qs) if (!own.contains(q.id)) q];
      expect(await blocked(spec('weak', ref: shut.id, qs: fresh)), isTrue);
      st.progress.answer('daroga', fresh.first, false);
      final g = (await t.runAsync(() => freeGate(st, spec('weak', ref: shut.id, qs: fresh))))!;
      expect(g.block, isNull);
      expect([for (final q in g.spec.questions) q.id], [fresh.first.id]);
    });

    testWidgets('startTest से सचमुच ताले-पन्ना खुलता है; महीना चलते हुए नहीं', (t) async {
      _phone(t);
      final st = await seeded(t);
      final m = await _man(t, st);
      final shut = m.subject('history')!.topics.elementAt(2);
      for (final month in [false, true]) {
        _direct(month: month);
        await t.pumpWidget(app(st, Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => startTest(c, () => Launch.boss(st, 'daroga', shut.chapter)), child: const Text('go'))))));
        await t.tap(find.text('go'));
        for (var i = 0; i < 8; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
          await settle(t);
        }
        expect(find.byKey(const ValueKey('pro_lock_screen')), month ? findsNothing : findsOneWidget);
        expect(find.byType(TestScreen), month ? findsOneWidget : findsNothing);
        navigatorKey.currentState?.popUntil((r) => r.isFirst);
        await settle(t);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 10));
      }
    });

    testWidgets('मिशन के नोट्स खुले टॉपिक से; सब पढ़ लेने पर भी रोज़ 2 मिलते हैं', (t) async {
      final st = await seeded(t);
      final m = await _man(t, st);
      _direct(month: false);
      final free = [for (final s in m.subjects) for (final x in s.topics) if (x.hasNotes && ProAccess.topicOpen(x)) x];
      expect(free, isNotEmpty);
      for (final x in free) {
        final n = nextUnreadTopic(st, 'daroga', m);
        expect(n == null || ProAccess.topicOpen(n), isTrue);
        if (x != free.last) st.progress.notesRead['daroga|${x.id}'] = '2026-11-01';
      }
      st.progress.notesRead['daroga|${free.last.id}'] = '2026-11-01';
      expect(nextUnreadTopic(st, 'daroga', m), isNull);
      final a = freeNotesToday(st, 'daroga', m)!;
      st.progress.markNoteRead('daroga', a);
      final b = freeNotesToday(st, 'daroga', m)!;
      expect(b.id, isNot(a.id));
      expect(proPageGuard(NotesScreen(exam: 'daroga', topic: b)), isNull);
    });

    testWidgets('चैलेंज: पूरा विषय = केवल खुले टॉपिक के प्रश्न; Essential बीच वाला स्तर सिक्कों से', (t) async {
      final st = await seeded(t);
      st.currentExam = 'daroga';
      final m = await _man(t, st);
      final sub = m.subject('history')!;
      _direct(month: false);
      final d = (await t.runAsync(() => buildLiveDraft(st, LiveChoice(subject: sub.id), 7)))!;
      final ok = <String>{};
      await t.runAsync(() async {
        for (final x in sub.topics.where(ProAccess.topicOpen)) {
          ok.addAll([for (final q in await st.repo.topicQuestions('daroga', x)) '${q.subject}|${q.id}']);
        }
      });
      expect(d.ids, isNotEmpty);
      expect(d.ids.where((x) => !ok.contains(x)), isEmpty);
      expect(st.ess.canOpen('maths', KitLevel.beginner), isTrue);
      expect(st.ess.canOpen('maths', KitLevel.intermediate), isFalse);
      ProAccess.debugTrial = true;
      expect(st.ess.canOpen('maths', KitLevel.intermediate), isTrue);
    });
  });

  group('तस्वीरें', () {
    for (final (lang, w, scale) in [('hi', 360.0, 1.0), ('hi', 320.0, 1.3), ('en', 320.0, 1.3)]) {
      testWidgets('पट्टी + ताले-पन्ना $lang ${w.toInt()} ×$scale', (t) async {
        _phone(t, w: w, h: 640);
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final st = await seeded(t, lang: lang);
        await t.runAsync(() => Premium.instance.init(st.store.prefs, deviceIdForTest: 'device-123'));
        _direct();
        final tag = '${lang}_${w.toInt()}';
        for (final (name, now) in [('d24', ist(2027, 1, 16)), ('d3', ist(2027, 2, 6)), ('d0', ist(2027, 2, 9)), ('over', ist(2027, 2, 11))]) {
          _set(now);
          _t.init(st.store.prefs);
          await t.runAsync(() => _t.sync(_Acc(ist(2027, 1, 10), now), force: true));
          await t.pumpWidget(app(st, Scaffold(backgroundColor: const Color(0xFF07090F), body: Column(children: const [TrialStrip(padding: EdgeInsets.all(12))]))));
          await settle(t);
          expect(find.byKey(const ValueKey('trial_strip')), findsOneWidget);
          expect(t.takeException(), isNull);
          await expectLater(find.byType(TrialStrip), matchesGoldenFile('goldens/trial/strip_${tag}_$name.png'));
          if (name == 'd24' || name == 'over') {
            await t.pumpWidget(app(st, const PremiumScreen()));
            await settle(t);
            expect(t.takeException(), isNull);
            await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/trial/pro_${tag}_$name.png'));
          }
        }
        _set(ist(2027, 2, 13));
        _t.init(st.store.prefs);
        await t.runAsync(() => _t.sync(_Acc(ist(2027, 1, 10), ist(2027, 2, 13)), force: true));
        await t.pumpWidget(app(st, const Scaffold(body: Column(children: [TrialStrip()]))));
        await settle(t);
        expect(find.byKey(const ValueKey('trial_strip')), findsNothing, reason: '3 दिन बाद पट्टी चुप');
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 10));
      });
    }

    testWidgets('Play build: महीना ख़त्म हो तब भी न पट्टी, न ताला', (t) async {
      final st = await seeded(t);
      Flavor.debugOverride = Flavor.oprep;
      Trial.debugOn = true;
      ProAccess.debugTrial = false;
      await t.pumpWidget(app(st, const Scaffold(body: Column(children: [TrialStrip()]))));
      await settle(t);
      expect(find.byKey(const ValueKey('trial_strip')), findsNothing);
      expect((ProAccess.unlocked, ProAccess.strict), (true, false));
    });
  });
}
