import 'dart:convert';
// v0.3.1 UI/UX redesign: तर्क के unit tests + 360×800 (और 320) goldens, हिंदी और English।
// चलाएँ: flutter test --update-goldens test/ui_v031_test.dart
import 'dart:io';
import 'support/test_fonts.dart';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/sync_logic.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/engine/builder.dart';
import 'package:oprep/widgets/rewards.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/coins.dart';
import 'package:oprep/core/feedback.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/core/tts.dart';
import 'package:oprep/engine/study_pick.dart';
import 'package:oprep/main.dart';
import 'package:oprep/screens/cloud_ui.dart';
import 'package:oprep/widgets/paged_reader.dart';
import 'package:oprep/screens/notes.dart';
import 'package:oprep/screens/oneliners.dart';
import 'package:oprep/screens/room.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/screens/study.dart';
import 'package:oprep/screens/study_finder.dart';
import 'package:oprep/screens/test_runner.dart';
import 'package:oprep/widgets/common.dart';

import 'screens_test.dart' show seeded, app, settle, teardown, testNow;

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

/// 360×800 (DPR 3); [w] = 320 के spot-checks
void phone(WidgetTester t, {double w = 360, double h = 800}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3.0;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
}

Future<void> shot(WidgetTester t, String name) async {
  await settle(t);
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump();
  await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/v31/$name.png'));
}

Manifest _m(AppState st) => st.repo.manifestIfLoaded('sipahi')!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await _fonts();
  });

  // ================================================================== तर्क (unit)
  group('study picker logic (एक टॉपिक, तीन तरीक़े)', () {
    late Manifest m;
    late Manifest ntpc;
    late Manifest daroga;
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      final st = await AppState.create(repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder), clock: Clock(testNow));
      m = await st.repo.manifest('sipahi');
      ntpc = await st.repo.manifest('ntpc');
      daroga = await st.repo.manifest('daroga');
    });

    test('defaults: first subject, first part, first topic; parts are the real chapter names', () {
      final p = resolvePick(m);
      expect(p.subject, m.subjects.first);
      expect(p.scope, PickScope.topic);
      expect(p.topic, p.chapter!.topics.first);
      final h = resolvePick(m, sub: 'history');
      expect([for (final c in h.subject.chapters) c.hi], ['प्राचीन भारत', 'मध्यकालीन भारत', 'आधुनिक भारत', 'स्वतंत्रता आंदोलन', 'विश्व इतिहास']);
      expect(h.hidePart, isFalse);
    });

    test('broken ids fall back safely; topic outside the part is replaced', () {
      final p = resolvePick(m, sub: 'nope', chapter: 'x', topic: 'y');
      expect(p.subject, m.subjects.first);
      final q = resolvePick(m, sub: 'history', chapter: 'history-2', topic: 'history-1-1');
      expect(q.chapter!.id, 'history-2');
      expect(q.topic!.chapter.id, 'history-2');
    });

    test('"पूरा भाग" scope: notes tab closed with a reason, MCQ uses chapter (unlinked questions too)', () {
      final p = resolvePick(m, sub: 'history', chapter: 'history-1', topic: wholePart, kind: 'notes');
      expect(p.scope, PickScope.chapter);
      expect(enabledTabs(p), isNot(contains(0)));
      // खंड K: "पूरा भाग" पर नोट्स बटन धुँधला नहीं — भाग के पहले नोट्स वाले टॉपिक के नोट्स (fallbackTabs)
      expect(fallbackTabs(p)[0]?.nearTopic?.chapter, p.chapter);
      expect(p.tab, 0);
      expect(disabledReasonKey(p, 0), 'pk_no_notes_part');
      expect(p.chapter!.q, greaterThanOrEqualTo(p.chapter!.topics.fold<int>(0, (a, t) => a + t.q)));
    });

    test('tabs follow the topic content; missing content = disabled with a plain reason', () {
      final t = m.topicById['history-1-1']!;
      final p = resolvePick(m, sub: 'history', chapter: 'history-1', topic: t.id, kind: 'ol');
      expect(enabledTabs(p), {0, 1, 2});
      expect(p.tab, 1);
      // 26 दिसं से हर परीक्षा के हर टॉपिक में नोट है; इसलिए दरोगा के पहले टॉपिक से नोट हटाकर जाँच
      final j = jsonDecode(utf8.decode(gzip.decode(File('assets/content/daroga/manifest.json.gz').readAsBytesSync()))) as Map<String, dynamic>;
      ((((j['subjects'] as List).first as Map)['chapters'] as List).first as Map)['topics'][0]
        ..['notes'] = false
        ..remove('nk');
      final bare = Manifest.fromJson(j);
      final noNotes = bare.subjects.first.topics.first;
      expect(noNotes.hasNotes, isFalse);
      final p2 = resolvePick(bare, sub: noNotes.chapter.subject.id, chapter: noNotes.chapter.id, topic: noNotes.id, kind: 'notes');
      expect(enabledTabs(p2).contains(0), isFalse);
      // v0.3.2 (H): बिना नोट्स वाले टॉपिक का नोट्स-टैब खुलता है तभी जब पास के टॉपिक के नोट्स हों
      // ("इस टॉपिक के नोट्स अभी नहीं" + उसका लिंक) — नहीं तो बंद
      expect(p2.tab != 0 || fallbackTabs(p2).containsKey(0), isTrue);
      expect(disabledReasonKey(p2, 0), 'pk_no_notes');
    });

    // खंड K (20 दिसं): NTPC के विषयों में अब मास्टर-बैंक पेड़ से भाग/टॉपिक (exam_coverage.py) — पहले 0 अध्याय था और
    // चुनाव विषय पर रुककर केवल MCQ खुलता था (निदेशक: "नोट्स/वन-लाइनर धुँधले")
    test('NTPC: subject → part → topic filled from master tree; notes + one-liners open', () {
      final p = resolvePick(ntpc, kind: 'notes');
      expect(p.noChapters, isFalse);
      expect(p.scope, PickScope.topic);
      expect(p.topic!.mt, isNotNull);
      expect(enabledTabs(p).contains(0), isTrue, reason: 'NCERT मास्टर नोट्स');
      expect(enabledTabs(p).contains(1) || fallbackTabs(p).containsKey(1), isTrue);
      expect(p.tab, 0);
    });

    test('single-part subjects hide the part dropdown (daroga)', () {
      final one = daroga.subjects.firstWhere((s) => s.chapters.length == 1);
      expect(resolvePick(daroga, sub: one.id).hidePart, isTrue);
    });

    test('🎯 important only: topic basis sorts by rank and offers "all parts"; none basis = no switch', () {
      final topicBasis = m.subjects.firstWhere((s) => s.recBasis == 'topic');
      final p = resolvePick(m, sub: topicBasis.id, chapter: allParts, recOnly: true);
      expect(p.allPartsView, isTrue);
      final list = topicsFor(p.subject, null, recOnly: true);
      expect(list, isNotEmpty);
      expect([for (final t in list) t.rec], orderedEquals([for (final t in list) t.rec]..sort()));
      final none = m.subjects.where((s) => s.recBasis == 'none');
      if (none.isNotEmpty) expect(recAvailable(none.first), isFalse);
      final chBasis = [...m.subjects, ...daroga.subjects].where((s) => s.recBasis == 'chapter');
      if (chBasis.isNotEmpty) {
        final cs = chaptersFor(chBasis.first, recOnly: true);
        expect(cs.first.rec, isNotNull);
      }
    });

    test('FinderSel JSON: v0.3.0 shape still loads; v0.3.1 adds part/topic', () {
      final old = FinderSel.fromJson({'sub': 'bio', 'kind': 'mcq', 'lvl': 2, 'mode': 'rec'});
      expect(old.sub, 'bio');
      expect(old.chapter, isNull);
      expect(old.recOnly, isTrue);
      const v = FinderSel(sub: 'history', chapter: 'history-1', topic: 'history-1-3', kind: 'ol', lvl: 1);
      expect(FinderSel.fromJson(v.toJson()).toJson(), v.toJson());
      final p = v.resolve(m);
      expect(FinderSel.of(p).topic, 'history-1-3');
    });

    test('next topic in the part; the last one suggests the boss challenge', () {
      final c = m.chapterById['history-1']!;
      expect(nextTopicInChapter(c.topics[0]), c.topics[1]);
      expect(nextTopicInChapter(c.topics.last), isNull);
      expect(nextChapter(c)!.id, 'history-2');
    });
  });

  group('notes completion rule (REPORT §6.2)', () {
    test('needs the end marker AND 40% of the estimated reading time, clamped 60 s–6 min', () {
      expect(notesMinSeconds(50), 60); // छोटे नोट्स: कम-से-कम 60 सेकंड
      expect(notesMinSeconds(1200), 240); // 1200 शब्द ÷ 120 = 10 मिनट × 40%
      expect(notesMinSeconds(100000), 360); // ज़्यादा-से-ज़्यादा 6 मिनट
      expect(notesComplete(scrolled: 1, activeSeconds: 59, words: 50), isFalse);
      expect(notesComplete(scrolled: .94, activeSeconds: 999, words: 50), isFalse);
      expect(notesComplete(scrolled: .95, activeSeconds: 60, words: 50), isTrue);
      expect(notesComplete(scrolled: 1, activeSeconds: 239, words: 1200), isFalse);
      expect(notesComplete(scrolled: 1, activeSeconds: 240, words: 1200), isTrue);
      expect(readMinutes(1200), 10);
      expect(wordCount('## शीर्षक\n- **एक** दो | तीन |'), 4);
    });
  });

  group('combo (fixed-step bonus, no penalty)', () {
    test('3 → +5, 5 → +10, 10 → +20, then every 5 → +20; a wrong answer only resets', () {
      final c = ComboCounter();
      final got = <int>[];
      for (var i = 0; i < 15; i++) {
        got.add(c.hit(true, bonusFor: CoinRules.comboBonus));
      }
      expect(got, [0, 0, 5, 0, 10, 0, 0, 0, 0, 20, 0, 0, 0, 0, 20]);
      expect(c.bonus, 55);
      expect(c.tier, 3);
      expect(c.hit(false), 0);
      expect(c.streak, 0);
      expect(c.bonus, 55); // कुछ कटा नहीं
      expect(c.best, 15);
      expect(c.hit(true), 0); // bonusFor नहीं (परीक्षा-मोड/feed) = कोई बोनस नहीं
    });

    testWidgets('practice: combo bonus goes to the bonus ledger on submit (not rank); exam mode never', (t) async {
      phone(t);
      final st = await seeded(t);
      late List<Question> qs;
      await t.runAsync(() async => qs = (await st.repo.topicQuestions('sipahi', _m(st).topicById['bio-1-2']!)).sublist(0, 4));
      final rank0 = st.coins.rankEarned, bonus0 = st.coins.bonusEarned, earned0 = st.coins.earned;
      await t.pumpWidget(app(st, TestScreen(spec: TestSpec(kind: 'topic', exam: 'sipahi', title: 'x', questions: qs, ref: 'bio-1-2'))));
      await settle(t);
      final ts = t.state<TestScreenState>(find.byType(TestScreen));
      for (var i = 0; i < 4; i++) {
        ts.select(ts.qs[i].answer);
        await t.pump();
        if (i == 2) expect(find.byKey(const ValueKey('combo_banner')), findsOneWidget);
        if (i < 3) {
          ts.goTo(ts.index + 1);
          await t.pump();
        }
      }
      expect(find.byKey(const ValueKey('combo_badge')), findsOneWidget);
      ts.submit();
      await settle(t);
      expect(st.coins.bonusEarned - bonus0, CoinRules.comboBonus(3));
      // बोनस बटुए में जुड़ा, पर रैंक/लेवल में नहीं
      expect((st.coins.earned - earned0) - (st.coins.rankEarned - rank0), CoinRules.comboBonus(3));
      expect(st.coins.rankEarned - rank0, greaterThanOrEqualTo(4 * CoinRules.quizCorrect));
      await teardown(t);
    });
  });

  group('rewards and limits', () {
    testWidgets('Study Room summary: minutes, coins between start/end, topics; surprise chest only after ≥25 real minutes, once a day', (t) async {
      phone(t);
      final st = await seeded(t);
      st.room.start(30 * 60);
      st.room.noteTopic('sipahi|bio-1-1');
      st.room.noteTopic('sipahi|bio-1-1');
      st.room.noteTopic('sipahi|history-1-1');
      st.tracker.totalSeconds += 10 * 60; // 10 असली मिनट
      st.coins.earn('study', 20, popup: false);
      st.clock.advance(const Duration(minutes: 10)); // 19 दिसं 2026: सार के मिनट = कमरे की स्टॉप-वॉच (असली बीता समय)
      var sum = st.finishRoom(rnd: math.Random(1))!;
      expect(sum.studiedSec, 600);
      expect(sum.topics, ['sipahi|bio-1-1', 'sipahi|history-1-1']);
      expect(sum.surprise, 0); // 25 मिनट से कम
      expect(st.coinsBetween(sum.startMs, sum.endMs), greaterThanOrEqualTo(20));
      // 26 मिनट, संभावना पक्की (Random जिसकी पहली संख्या < 0.5)
      final r = _LowRandom();
      st.room.start(40 * 60);
      st.tracker.totalSeconds += 26 * 60;
      final b0 = st.coins.bonusEarned;
      sum = st.finishRoom(rnd: r)!;
      expect(sum.surprise, inInclusiveRange(CoinRules.surpriseMin, CoinRules.surpriseMax));
      expect(st.coins.bonusEarned - b0, sum.surprise);
      // उसी दिन दूसरी बार नहीं
      st.room.start(40 * 60);
      st.tracker.totalSeconds += 30 * 60;
      expect(st.finishRoom(rnd: _LowRandom())!.surprise, 0);
      await teardown(t);
    });

    test('leaderboard gap → minutes at 2 coins/min', () {
      expect(boardGapMinutes(40), 20);
      expect(boardGapMinutes(41), 21);
      expect(boardGapMinutes(0), 1);
    });

    test('compact coins for long numbers (REPORT H8)', () {
      expect(compactCoins(99999, 'hi'), '99999');
      expect(compactCoins(1234500, 'hi'), '12.3 लाख');
      expect(compactCoins(1234500, 'en'), '1.2M');
    });
  });

  // ================================================================== TTS (नक़ली आवाज़)
  group('one-liner text-to-speech', () {
    late FakeSpeaker fake;
    setUp(() => Speaker.instance = fake = FakeSpeaker());

    testWidgets('दौर 2: वन-लाइनर पर कोई 🔊/क्रम-संख्या/"सब सुनें" नहीं — कुछ भी मशीनी आवाज़ में नहीं बोला जाता', (t) async {
      phone(t);
      final st = await seeded(t);
      final m = _m(st);
      await t.runAsync(() => st.repo.oneliners('sipahi', 'history'));
      await t.pumpWidget(app(st, OneLinersScreen(exam: 'sipahi', subject: m.subject('history')!, topic: m.topicById['history-1-1']!)));
      await settle(t);
      final first = find.byKey(const ValueKey('ol_0'));
      expect(first, findsOneWidget);
      expect(find.descendant(of: first, matching: find.byIcon(Icons.volume_up_rounded)), findsNothing);
      expect(find.byIcon(Icons.volume_up_rounded), findsNothing);
      expect(find.byKey(const ValueKey('ol_listen_all')), findsNothing);
      // क्रम-संख्या "1" बॉक्स में नहीं
      expect(find.descendant(of: first, matching: find.text('1')), findsNothing);
      // प्रश्न और उत्तर: एक ही आकार/प्रकार/मोटाई, अलग रंग
      final q = find.descendant(of: find.byKey(const ValueKey('ol_0')), matching: find.byKey(const ValueKey('ol_q')));
      final a = find.descendant(of: find.byKey(const ValueKey('ol_0')), matching: find.byKey(const ValueKey('ol_a')));
      if (q.evaluate().isNotEmpty) {
        final qs = t.widget<Text>(q).style!, as = t.widget<Text>(a).style!;
        expect(as.fontSize, qs.fontSize);
        expect(as.fontFamily, qs.fontFamily);
        expect(as.fontWeight, qs.fontWeight);
        expect(as.color, isNot(qs.color));
      }
      await t.tap(first);
      await settle(t);
      expect(fake.said, isEmpty);
      await teardown(t);
    });

    testWidgets('tapping a one-liner opens connected facts (दौर 2: बिना 🔊), plus "read in notes"', (t) async {
      phone(t);
      final st = await seeded(t);
      final m = _m(st);
      late List<OneLiner> ols;
      await t.runAsync(() async => ols = (await st.repo.oneliners('sipahi', 'history')).where((o) => o.topic == 'history-1-1').toList());
      final withFacts = ols.indexWhere((o) => o.facts.isNotEmpty);
      expect(withFacts, greaterThanOrEqualTo(0), reason: 'build.py जुड़े तथ्य');
      await t.pumpWidget(app(st, OneLinerPager(exam: 'sipahi', title: 'x', items: [OneLinerItem.ol(ols[withFacts])], topic: m.topicById['history-1-1'])));
      await settle(t);
      await t.tap(find.byKey(const ValueKey('ol_0')));
      await settle(t);
      expect(find.descendant(of: find.byType(BottomSheet), matching: find.text(st.s.t('related_facts'))), findsOneWidget);
      expect(find.byIcon(Icons.volume_up_rounded), findsNothing);
      for (final f in ols[withFacts].facts) {
        expect(find.descendant(of: find.byType(BottomSheet), matching: find.text(f)), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('facts_notes')), findsOneWidget);
      await teardown(t);
    });
  });

  // ================================================================== मेनू + back
  group('glass side drawer', () {
    testWidgets('☰ opens the drawer; back closes it (never the app, no exit dialog)', (t) async {
      phone(t);
      final calls = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        calls.add(c.method);
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final st = await seeded(t);
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await settle(t);
      final shell = t.state<HomeShellState>(find.byType(HomeShell));
      for (final tab in [0, 1, 2]) {
        shell.setTab(tab);
        await settle(t);
        await t.tap(find.byKey(const ValueKey('menu_button')).hitTestable().first);
        await settle(t);
        expect(shell.menuOpen, isTrue, reason: 'tab $tab');
        await t.binding.handlePopRoute();
        await settle(t);
        expect(shell.menuOpen, isFalse);
        expect(find.text(st.s.t('exit_q')), findsNothing);
        expect(shell.index, tab);
      }
      expect(calls, isNot(contains('SystemNavigator.pop')));
      await teardown(t);
    });
  });

  // ================================================================== fit: आम MCQ एक स्क्रीन में
  testWidgets('typical MCQ fits 360×800 without scrolling (last option above the submit button)', (t) async {
    phone(t);
    final st = await seeded(t);
    late Question q;
    await t.runAsync(() async {
      final all = await st.repo.topicQuestions('sipahi', _m(st).topicById['history-1-1']!);
      q = all.firstWhere((x) => x.qt == 'simple' && (x.oHi?.length ?? 0) == 4 && x.text('hi').length < 120 && x.img == null);
    });
    await t.pumpWidget(app(st, TestScreen(spec: TestSpec(kind: 'topic', exam: 'sipahi', title: 'x', questions: [q], ref: 'history-1-1'))));
    await settle(t);
    final last = t.getRect(find.byKey(const ValueKey('opt_3')));
    final submit = t.getRect(find.byKey(const ValueKey('q_next')));
    expect(last.bottom, lessThanOrEqualTo(submit.top));
    expect(t.getRect(find.byKey(const ValueKey('opt_0'))).height, inInclusiveRange(44, 50)); // ~46 dp
    expect(t.getRect(find.byKey(const ValueKey('opt_1'))).top - t.getRect(find.byKey(const ValueKey('opt_0'))).bottom, closeTo(6, .5));
    expect(submit.height, inInclusiveRange(44, 56)); // 25 दिसं (निदेशक): दिखता 41, छूने की जगह 44
    final sp = find.byKey(const ValueKey('q_scroll'));
    expect(t.state<ScrollableState>(find.descendant(of: sp, matching: find.byType(Scrollable)).first).position.maxScrollExtent, 0);
    await teardown(t);
  });

  // ================================================================== goldens (360×800 + 320)
  for (final lang in ['hi', 'en']) {
    String n(String s) => '${lang}_$s';

    Future<AppState> study(WidgetTester t, {String kind = 'notes', String topic = 'history-1-1'}) async {
      final st = await seeded(t, lang: lang);
      await t.runAsync(() async {
        await st.repo.note('sipahi', topic);
        await st.repo.oneliners('sipahi', 'history');
        await st.repo.essentials('sipahi');
      });
      st.studyFinder['sipahi'] = FinderSel(sub: 'history', chapter: 'history-1', topic: topic, kind: kind).toJson();
      return st;
    }

    testWidgets('$lang v31 home', (t) async {
      phone(t);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await shot(t, n('01_home'));
      await t.drag(find.byType(Scrollable).first, const Offset(0, -700));
      await shot(t, n('01_home_2'));
      await teardown(t);
    });

    testWidgets('$lang v31 study tab (picker + topic tabs) + topic sheet', (t) async {
      phone(t);
      final st = await study(t);
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await settle(t);
      t.state<HomeShellState>(find.byType(HomeShell)).setTab(1);
      await shot(t, n('02_study'));
      Finder sc() => find.descendant(of: find.byType(StudyTab), matching: find.byType(Scrollable)).first;
      await t.drag(sc(), const Offset(0, -300));
      await shot(t, n('02_study_notes_tab'));
      st.setStudyFinder('sipahi', FinderSel(sub: 'history', chapter: 'history-1', topic: 'history-1-1', kind: 'mcq').toJson());
      await shot(t, n('02_study_mcq_tab'));
      await t.drag(sc(), const Offset(0, -500));
      await shot(t, n('02_study_take_exam'));
      await t.drag(sc(), const Offset(0, 900));
      await settle(t);
      await t.tap(find.byKey(const ValueKey('finder_topic')).hitTestable());
      await shot(t, n('03_topic_sheet'));
      await teardown(t);
    });

    testWidgets('$lang v31 notes (sticky bar) + completion popup', (t) async {
      phone(t);
      final st = await study(t);
      final tp = _m(st).topicById['history-1-1']!;
      await t.pumpWidget(app(st, NotesScreen(exam: 'sipahi', topic: tp)));
      await shot(t, n('04_notes'));
      final ns = t.state<NotesScreenState>(find.byType(NotesScreen));
      ns.activeSec = 10000;
      // किताब जैसे पन्ने: आख़िरी पन्ने पर जाएँ
      final rd = t.state<PagedReaderState>(find.byType(PagedReader));
      rd.goTo(rd.pages - 1, animate: false);
      await settle(t);
      ns.check();
      await settle(t);
      expect(find.byKey(const ValueKey('rw_topic_read')), findsOneWidget);
      await shot(t, n('05_notes_complete'));
      await teardown(t);
    });

    testWidgets('$lang v31 one-liners + facts sheet', (t) async {
      phone(t);
      Speaker.instance = FakeSpeaker();
      final st = await study(t, kind: 'ol');
      final m = _m(st);
      await t.pumpWidget(app(st, OneLinersScreen(exam: 'sipahi', subject: m.subject('history')!, topic: m.topicById['history-1-1']!)));
      await shot(t, n('06_oneliners'));
      final ols = t.state<OneLinerPagerState>(find.byType(OneLinerPager)).widget.items.take(8).toList();
      final i = ols.indexWhere((o) => (o.oneLiner?.facts.length ?? 0) >= 1);
      await t.tap(find.byKey(ValueKey('ol_$i')));
      await shot(t, n('07_ol_facts'));
      await teardown(t);
    });

    Future<Question> qById(WidgetTester t, AppState st, String exam, String id) async {
      late Question q;
      await t.runAsync(() async {
        final m = await st.repo.manifest(exam);
        for (final sub in m.subjects) {
          final hit = (await st.repo.subjectQuestions(exam, sub)).where((x) => x.id == id);
          if (hit.isNotEmpty) {
            q = hit.first;
            return;
          }
        }
      });
      return q;
    }

    for (final w in [360.0, 320.0]) {
      testWidgets('$lang v31 MCQ simple + match (${w.toInt()})', (t) async {
        phone(t, w: w);
        final st = await seeded(t, lang: lang);
        st.setMcqLang('sipahi', lang);
        late List<Question> qs;
        await t.runAsync(() async => qs = (await st.repo.topicQuestions('sipahi', _m(st).topicById['history-1-1']!))
            .where((x) => x.qt == 'simple' && (x.oHi?.length ?? 0) == 4 && x.img == null && x.hasText(lang))
            .take(4)
            .toList());
        await t.pumpWidget(app(st, TestScreen(spec: TestSpec(kind: 'topic', exam: 'sipahi', title: 'x', questions: qs, ref: 'history-1-1'))));
        await settle(t);
        await shot(t, n('08_mcq_${w.toInt()}'));
        // combo: 3 सही लगातार
        final ts = t.state<TestScreenState>(find.byType(TestScreen));
        for (var i = 0; i < 3; i++) {
          ts.select(ts.qs[i].answer);
          await t.pump();
          if (i < 2) ts.goTo(ts.index + 1);
        }
        await shot(t, n('09_mcq_combo_${w.toInt()}'));
        // सुमेलन
        final q = await qById(t, st, 'sipahi', 'sipahi-q-007259');
        await t.pumpWidget(app(st, TestScreen(key: ValueKey('m$w'), spec: TestSpec(kind: 'topic', exam: 'sipahi', title: 'x', questions: [q]))));
        await settle(t);
        await shot(t, n('10_match_${w.toInt()}'));
        final ms = t.state<TestScreenState>(find.byType(TestScreen));
        ms.select((ms.qs[0].answer + 1) % 4);
        await settle(t);
        await shot(t, n('11_match_answered_${w.toInt()}'));
        expect(t.takeException(), isNull);
        await teardown(t);
      });
    }

    testWidgets('$lang v31 exam mode + result', (t) async {
      phone(t);
      final st = await seeded(t, lang: lang);
      late List<Question> qs;
      await t.runAsync(() async => qs = (await st.repo.topicQuestions('sipahi', _m(st).topicById['bio-1-1']!)).sublist(0, 10));
      await t.pumpWidget(app(st, TestScreen(spec: TestSpec(kind: 'full_paper', exam: 'sipahi', title: 'PRAHAR A-1002', questions: qs, examMode: true, durationSec: 600, perWrong: .25))));
      await shot(t, n('12_exam_mode'));
      expect(find.text(st.s.t('next_unanswered')), findsOneWidget);
      expect(find.text(st.s.t('skip')), findsNothing);
      final ts = t.state<TestScreenState>(find.byType(TestScreen));
      for (var i = 0; i < 10; i++) {
        ts.answers[i] = i < 6 ? ts.qs[i].answer : (ts.qs[i].answer + 1) % 4;
      }
      ts.submit();
      await settle(t);
      await shot(t, n('13_result'));
      expect(find.byKey(const ValueKey('fix_mistakes')), findsOneWidget);
      await teardown(t);
    });

    testWidgets('$lang v31 study room setup + summary', (t) async {
      phone(t);
      final st = await study(t);
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await settle(t);
      t.state<HomeShellState>(find.byType(HomeShell)).setTab(2);
      await shot(t, n('14_room'));
      await t.drag(find.descendant(of: find.byType(RoomTab), matching: find.byType(Scrollable)).first, const Offset(0, -420));
      await shot(t, n('14_room_2'));
      st.clock.advance(const Duration(seconds: 5)); // fixture के सिक्के टाइमर से पहले के
      st.room.start(50 * 60);
      st.room.noteTopic('sipahi|history-1-1');
      st.room.noteTopic('sipahi|history-1-2');
      st.tracker.totalSeconds += 50 * 60;
      st.clock.advance(const Duration(minutes: 50));
      st.coins.earn('study', 96, popup: false);
      await t.pump();
      await settle(t);
      await shot(t, n('15_room_summary'));
      await teardown(t);
    });

    testWidgets('$lang v31 drawer', (t) async {
      phone(t);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await settle(t);
      t.state<HomeShellState>(find.byType(HomeShell)).openMenu();
      await shot(t, n('16_drawer'));
      await t.drag(find.byKey(const ValueKey('drawer_list')), const Offset(0, -700));
      await shot(t, n('16_drawer_2'));
      await teardown(t);
    });

    for (final w in [360.0, 320.0]) {
      testWidgets('$lang v31 leaderboard (${w.toInt()})', (t) async {
        phone(t, w: w);
        late MemoryDocStore db;
        final st = await seeded(t, lang: lang, cloud: (clock) {
          db = MemoryDocStore(now: clock.now);
          return CloudService(store: db, auth: MemoryAuth(nextUid: 'u_me', nextEmail: 'a@b.c'));
        });
        await t.runAsync(() async {
          await st.cloud.signIn();
          await st.cloud.createAccount('aarav_kne', district: lang == 'hi' ? 'किशनगंज' : 'Kishanganj');
          final week = weekKeyIST(st.now);
          const names = ['priya_sipahi', 'rohit_bpsc', 'neha_2026', 'amit_kne', 'sana_patna', 'vikas_gaya', 'pooja_ara', 'raj_purnia', 'meena_bhagalpur', 'kunal_saharsa', 'ritu_siwan', 'arjun_chapra', 'zoya_katihar'];
          const dist = ['पटना', 'गया', 'दरभंगा', 'किशनगंज', 'पटना', 'गया', 'भोजपुर', 'पूर्णिया', 'भागलपुर', 'सहरसा', 'सीवान', 'छपरा', 'कटिहार'];
          const dEn = ['Patna', 'Gaya', 'Darbhanga', 'Kishanganj', 'Patna', 'Gaya', 'Bhojpur', 'Purnia', 'Bhagalpur', 'Saharsa', 'Siwan', 'Chhapra', 'Katihar'];
          for (var i = 0; i < names.length; i++) {
            db.docs['boards/sipahi_$week/entries/x$i'] = {
              'username': names[i], 'district': lang == 'hi' ? dist[i] : dEn[i], 'level': 6 - i ~/ 2, 'coins': 2400 - i * 100, 'studyMin': 600 - i * 30, 'at': st.now,
            };
          }
          db.docs['boards/sipahi_$week/entries/u_me'] = {'username': 'aarav_kne', 'level': 3, 'coins': 1100, 'studyMin': 420, 'at': st.now};
          db.docs['boards/sipahi_${previousWeekKey(week)}/entries/u_me'] = {'username': 'aarav_kne', 'level': 3, 'coins': 900, 'studyMin': 300, 'at': st.now};
          db.docs['boards/sipahi_${previousWeekKey(week)}/entries/zz'] = {'username': 'old', 'coins': 2000, 'studyMin': 1, 'at': st.now};
        });
        await t.pumpWidget(app(st, const LeaderboardScreen()));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await shot(t, n('17_leaderboard_${w.toInt()}'));
        await t.drag(find.byType(Scrollable).first, const Offset(0, -500));
        await shot(t, n('17_leaderboard_rows_${w.toInt()}'));
        expect(find.byKey(const ValueKey('lb_me')), findsOneWidget);
        expect(find.text(st.s.f('lb_gap', {'r': 13, 'n': 100, 'm': 50})), findsOneWidget);
        await t.pumpWidget(app(st, const Scaffold(body: SingleChildScrollView(padding: EdgeInsets.all(16), child: LeaderboardCard()))));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await shot(t, n('18_leaderboard_home_${w.toInt()}'));
        expect(t.takeException(), isNull);
        await teardown(t);
      });
    }

    testWidgets('$lang v31 home + study at 320', (t) async {
      phone(t, w: 320);
      final st = await study(t);
      await t.pumpWidget(AppScope(notifier: st, child: const OPrepApp()));
      await shot(t, n('19_home_320'));
      t.state<HomeShellState>(find.byType(HomeShell)).setTab(1);
      await shot(t, n('19_study_320'));
      expect(t.takeException(), isNull);
      await teardown(t);
    });

    testWidgets('$lang v31 streak celebration', (t) async {
      phone(t);
      final st = await seeded(t, lang: lang);
      await t.pumpWidget(app(st, Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => showStreakCelebration(c, 7), child: const Text('go')))))));
      await t.tap(find.text('go'));
      await shot(t, n('20_streak_7'));
      expect(find.byKey(const ValueKey('streak_ms')), findsOneWidget);
      await teardown(t);
    });
  }
}

/// पहली संख्या छोटी (सरप्राइज़ बक्सा पक्का), फिर 0
class _LowRandom implements math.Random {
  @override
  double nextDouble() => 0.1;
  @override
  int nextInt(int max) => max ~/ 2;
  @override
  bool nextBool() => true;
}

