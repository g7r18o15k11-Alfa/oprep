// प्रोग्रेस रिपोर्ट के चार्ट (निदेशक, 27 दिसं 2026): असली मान, छूने पर सही संख्या, ग़लतियाँ विषय → टॉपिक, घंटे-वार नाप,
// नया छात्र (शून्य डेटा), बहुत बड़ी संख्या, 320/360 चौड़ाई, 1.3 अक्षर, हिंदी और English, छोटे बटन और अक्षर।
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/coins.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/core/study_time.dart';
import 'package:oprep/engine/progress.dart';
import 'package:oprep/screens/mcq_setup.dart';
import 'package:oprep/screens/progress.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/gfx/game.dart' show GameBtn, GoldCoin;
import 'package:oprep/widgets/progress/details.dart';
import 'package:oprep/widgets/progress/pg_charts.dart';

import 'progress_fx_test.dart' show makeState, Level, dk, testNow;
import 'screens_test.dart' show app, settle, teardown;
import 'support/test_fonts.dart';

Finder _k(String k) => find.byKey(ValueKey(k));
String _cap(WidgetTester t, String id) => t.widget<Text>(_k('pgcap_$id')).data!;

Future<void> touch(WidgetTester t, Finder f) async {
  final list = find.descendant(of: find.byType(ProgressTab), matching: find.byType(Scrollable)).first;
  if (f.evaluate().isEmpty) {
    t.state<ScrollableState>(list).position.jumpTo(0);
    await t.pump();
    if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 150, scrollable: list);
  }
  await t.ensureVisible(f);
  await settle(t);
  await t.tap(f);
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await settle(t);
}

Future<AppState> open(WidgetTester t, {String lang = 'hi', double w = 360, double font = 1, Level level = Level.adv, void Function(AppState)? seed}) async {
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  t.view.physicalSize = Size(w * 2, 1600);
  t.view.devicePixelRatio = 2;
  t.platformDispatcher.textScaleFactorTestValue = font;
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  ProgressTab.tipsEnabled = false;
  addTearDown(() => ProgressTab.tipsEnabled = true);
  final st = await makeState(t, lang: lang, level: level);
  st.streakCelebrated = 1000000;
  await t.runAsync(() => st.repo.manifest(st.exam));
  seed?.call(st);
  await t.pumpWidget(app(st, const HomeShell()));
  await settle(t);
  t.takeException(); // "आज" पन्ने का अपना कुछ हो तो वह उसी के टेस्ट में; यहाँ केवल प्रगति पन्ना
  t.state<HomeShellState>(find.byType(HomeShell)).setTab(4);
  await settle(t);
  await t.pump(const Duration(seconds: 9));
  await settle(t);
  return st;
}

/// ग़लतियाँ: इतिहास 7 (पहला टॉपिक 4, दूसरा 2, बिना टॉपिक 1), राजव्यवस्था 3
void _mistakes(AppState st) {
  final m = st.repo.manifestIfLoaded(st.exam)!;
  final h = m.subject('history')!.topics.toList(), p = m.subject('polity')!.topics.toList();
  st.progress.mistakes.clear();
  var n = 0;
  void add(String sub, String? topic, int k) {
    for (var i = 0; i < k; i++) {
      final id = 'c${n++}';
      st.progress.mistakes[id] = Mistake(id, 'sipahi', sub, topic, dk(2), dk(0));
    }
  }

  add('history', h[0].id, 4);
  add('history', h[1].id, 2);
  add('history', null, 1);
  add('polity', p[0].id, 3);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('oprep/device'), (c) async => c.method == 'simCountry' ? 'in' : true);
    await loadAppFonts();
  });

  group('घंटे-वार नाप', () {
    testWidgets('समय अपने असली घंटे में; घंटा बदले तो बँटे; आधी रात से पहले का समय आज में न खोए; सहेजे और मिटे', (t) async {
      final st = await makeState(t, level: Level.fresh);
      final clock = Clock(DateTime(2026, 12, 2, 10, 5));
      final a = StudyTracker(st.store, clock, st.coins);
      a.creditStudy(15 * 60, 'notes');
      var h = a.hoursByDay['2026-12-02']!;
      expect((h[9], h[10]), (600, 300));
      expect(h.fold(0, (x, y) => x + y), a.secondsByDay['2026-12-02'], reason: 'घंटों का जोड़ = दिन का समय');
      final b = StudyTracker(st.store, Clock(DateTime(2026, 12, 3, 0, 1)), st.coins)..creditStudy(300, 'notes');
      expect(b.hoursByDay['2026-12-03']![0], 300);
      // b ने आख़िर में लिखा, इसलिए फिर a से (writeLater)
      a.creditStudy(60, 'notes');
      await t.runAsync(() async => st.store.flush());
      final c = StudyTracker(st.store, clock, st.coins)..load();
      expect(c.hoursByDay['2026-12-02'], a.hoursByDay['2026-12-02']);
      c.reset();
      expect(c.hoursByDay, isEmpty);
      await teardown(t);
    });

    testWidgets('पुराने छात्र का घंटे-वार डेटा नहीं: साफ़ वाक्य, नकली डंडी नहीं; आधा हो तो बताए', (t) async {
      final st = await open(t);
      await touch(t, _k('tile_today'));
      expect(_k('pgc_hours_none'), findsOneWidget);
      expect(_k('pgcols_hours'), findsNothing);
      st.tracker.hoursByDay[st.today] = [for (var i = 0; i < 24; i++) i == 7 ? 1800 : 0];
      await touch(t, _k('tile_today'));
      await touch(t, _k('tile_today'));
      expect(_k('pgcols_hours'), findsOneWidget);
      expect(_k('pgc_hours_part'), findsOneWidget);
      expect(_cap(t, 'hours'), contains('सुबह 7–8 बजे, 30 मिनट'));
      final r = t.getRect(_k('pgcols_hours'));
      await t.tapAt(Offset(r.left + r.width * 20.5 / 24, r.center.dy));
      await t.pump();
      expect(_cap(t, 'hours'), 'रात 8–9 बजे: 0 मिनट');
      await teardown(t);
    });
  });

  testWidgets('इस हफ़्ते: डंडी छूने पर उस दिन और पिछले हफ़्ते का सही समय; पूरा और "इसी दिन तक" दोनों', (t) async {
    final st = await open(t);
    await touch(t, _k('tile_week'));
    final r = t.getRect(_k('pgcols_week'));
    await t.tapAt(Offset(r.left + r.width / 14, r.center.dy)); // सोमवार = 2 दिन पहले
    await t.pump();
    final sec = st.tracker.secondsByDay;
    String hm(int x) => x >= 3600 ? '${x ~/ 3600} घं ${x % 3600 ~/ 60} मि' : '${x ~/ 60} मिनट';
    expect(_cap(t, 'week'), 'सोमवार: ${hm(sec[dk(2)] ?? 0)} (पिछले हफ़्ते ${hm(sec[dk(9)] ?? 0)})');
    final now = [0, 1, 2].fold(0, (a, d) => a + (sec[dk(d)] ?? 0)), old = [7, 8, 9].fold(0, (a, d) => a + (sec[dk(d)] ?? 0));
    expect(now, greaterThan(old));
    expect(find.text('पिछले हफ़्ते इसी दिन तक से ${hm((now ~/ 60 - old ~/ 60) * 60)} ज़्यादा'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('MCQ: सही, ग़लत; छोड़े केवल आज के पूरे पेपर से', (t) async {
    final st = await open(t);
    await touch(t, _k('tile_q'));
    List<PgPart> parts() => t.widget<PgDonut>(find.byType(PgDonut)).parts;
    expect([for (final p in parts()) p.value], [29, 5]);
    TestRecord rec(String id, String kind) => TestRecord(id: id, kind: kind, exam: 'sipahi', title: 'पेपर', ts: testNow.millisecondsSinceEpoch, n: 20, correct: 10, wrong: 3, score: 10, max: 20, durationSec: 60);
    st.progress.addTest(rec('p', 'full_paper'));
    st.progress.addTest(rec('t', 'topic'));
    await touch(t, _k('tile_q'));
    await touch(t, _k('tile_q'));
    expect([for (final p in parts()) p.value], [29, 5, 7]);
    await touch(t, _k('pgpart_q_2'));
    expect(find.descendant(of: _k('pgdonut_q'), matching: find.text('7')), findsOneWidget, reason: 'छूने पर बीच में सही संख्या');
    await teardown(t);
  });

  testWidgets('ग़लतियाँ: विषय छूते ही टॉपिक वहीं, टॉपिक छूते ही बटन उसी का; सेट में केवल उसी की ग़लतियाँ', (t) async {
    final st = await open(t, seed: _mistakes);
    final m = st.repo.manifestIfLoaded(st.exam)!;
    final h = m.subject('history')!.topics.toList();
    await touch(t, _k('tile_mistakes'));
    expect(t.widget<PgGo>(_k('pgd_go_mistakes')).label, st.s.f('pgx_fix', {'n': 10}));
    await touch(t, _k('pgbar_bad_history'));
    expect(find.byType(PgDetail), findsOneWidget, reason: 'पन्ना वही');
    expect(_k('pgbar_bad_history_${h[0].id}'), findsOneWidget);
    expect(_k('pgbar_bad_history_none'), findsOneWidget, reason: 'बिना टॉपिक वाली भी गिनी');
    expect(t.widget<PgGo>(_k('pgd_go_mistakes')).label, contains('7'));
    await touch(t, _k('pgbar_bad_history_${h[0].id}'));
    expect(t.widget<PgGo>(_k('pgd_go_mistakes')).label, st.s.f('pgc_fix_one', {'t': h[0].name('hi'), 'n': 4}));
    await touch(t, _k('pgbar_bad_polity'));
    expect(_k('pgbar_bad_history_${h[0].id}'), findsNothing, reason: 'एक समय में एक विषय');
    // सेट: विषय, टॉपिक, बिना टॉपिक
    final all = st.progress.openMistakes('sipahi');
    int n({String? s, String? tp}) => McqSetup.mistakes('sipahi', subject: s, topic: tp).mistakesOf(all).length;
    expect([n(), n(s: 'history'), n(s: 'history', tp: h[0].id), n(s: 'history', tp: ''), n(s: 'polity')], [10, 7, 4, 1, 3]);
    await teardown(t);
  });

  testWidgets('सिक्के: हिस्सों का जोड़ = आज की असली गिनती; चुनौती की जीत नहीं; बाकी "अन्य"', (t) async {
    final st = await open(t, seed: (st) {
      CoinEntry e(String r, int a) => CoinEntry(testNow.millisecondsSinceEpoch, r, a);
      st.coins.recent = [e('quiz', 300), e('study', 200), e('challenge', 5000), e('coinloot+', 900), e('shop', -50)];
      st.coins.byDay[dk(0)] = 612;
    });
    await touch(t, _k('tile_coins'));
    final parts = t.widget<PgStack>(find.byType(PgStack)).parts;
    expect([for (final p in parts) p.value].take(2), [300, 200]);
    expect(parts.any((p) => p.value == 5000 || p.value == 900), isFalse);
    expect(parts.last.label, st.s.t('pgc_other'));
    expect(parts.fold(0, (a, p) => a + p.value), st.coins.earnedOn(st.today));
    // निदेशक (27 दिसं): सिक्कों की हर बात के साथ सुनहरा सिक्का; आज और कल दोनों डंडियाँ
    expect(find.descendant(of: find.byType(PgDetail), matching: find.byType(GoldCoin)).evaluate().length, greaterThanOrEqualTo(6));
    expect(find.descendant(of: _k('tile_coins'), matching: find.byType(GoldCoin)), findsOneWidget);
    expect(_k('pgbar_cmp_coins_now'), findsOneWidget);
    expect(_k('pgbar_cmp_coins_old'), findsOneWidget);
    await touch(t, _k('tile_rank'));
    expect(find.descendant(of: _k('tile_rank'), matching: find.byType(GoldCoin)), findsOneWidget);
    expect(find.descendant(of: find.byType(PgDetail), matching: find.byType(GoldCoin)), findsWidgets);
    expect(_k('pgbar_cmp_rank_old'), findsOneWidget);
    await teardown(t);
  });

  test('पास की रेखा केवल वहाँ जहाँ info.json में 30% लिखा है', () {
    expect(ProgressTabState.passPct, {'sipahi': 30, 'daroga': 30});
    for (final e in ProgressTabState.passPct.entries) {
      final j = File('../content/${e.key}/info.json').readAsStringSync();
      jsonDecode(j);
      expect(RegExp('${e.value}% से कम').hasMatch(j), isTrue, reason: e.key);
    }
  });

  testWidgets('टेस्ट: बिंदु छूने पर उस टेस्ट का पूरा हाल', (t) async {
    await open(t);
    await touch(t, _k('tile_tests'));
    final r = t.getRect(_k('pgtrend_tests'));
    await t.tapAt(r.centerLeft + const Offset(6, 0));
    await t.pump();
    expect(_cap(t, 'tests'), contains('सही 48, ग़लत 18, छोड़े 34 · 48%'));
    await teardown(t);
  });

  for (final (lang, w, font, level, big) in [
    ('hi', 320.0, 1.3, Level.adv, true),
    ('en', 320.0, 1.3, Level.adv, true),
    ('hi', 360.0, 1.0, Level.fresh, false),
    ('en', 320.0, 1.3, Level.fresh, false),
  ]) {
    testWidgets('$lang ${w.toInt()} ×$font ${level.name}${big ? ' बहुत बड़ी संख्या' : ''}: हर पट्टी बिना कटे; बटन छोटे; अक्षर एक-से', (t) async {
      await open(t, lang: lang, w: w, font: font, level: level, seed: !big
          ? null
          : (st) {
              _mistakes(st);
              final p = st.progress, m = st.repo.manifestIfLoaded(st.exam)!;
              var n = 0;
              for (final sub in m.subjects) {
                for (final tp in sub.topics.take(5)) {
                  for (var i = 0; i < 200; i++) {
                    p.mistakes['b${n++}'] = Mistake('b$n', 'sipahi', sub.id, tp.id, dk(2), dk(0));
                  }
                }
              }
              p.dfByDay[dk(0)] = [99999, 88888, 99999, 5, 99999, 0];
              for (var d = 0; d < 20; d++) {
                st.coins.byDay[dk(d)] = 9999999;
                st.coins.rankByDay[dk(d)] = 9999999;
                st.tracker.secondsByDay[dk(d)] = 86340;
              }
              st.tracker.hoursByDay[dk(0)] = List.filled(24, 3597);
            });
      for (final id in ['tile_today', 'tile_week', 'tile_q', 'tile_coins', 'tile_mistakes', 'tile_tests', 'pg_streak', 'tile_rank', 'pg_badge', 'pg_sec_study', 'pg_sec_mock', 'pg_sec_pet', 'pg_sec_subjects']) {
        await touch(t, _k(id));
        expect(t.takeException(), isNull, reason: id);
        if (big && id == 'tile_mistakes') {
          await touch(t, _k('pgbar_bad_history'));
          expect(t.takeException(), isNull, reason: 'इतिहास के टॉपिक');
        }
        for (final b in find.byType(PgGo).evaluate()) {
          final box = find.descendant(of: find.byWidget(b.widget), matching: find.byWidgetPredicate((x) => x is Container && x.decoration is ShapeDecoration));
          expect(t.getSize(box.first).height, lessThanOrEqualTo(28), reason: id);
          expect(t.getSize(find.byWidget(b.widget)).height, greaterThanOrEqualTo(GameBtn.touch), reason: '$id: छूने की जगह');
        }
        if (find.byType(PgDetail).evaluate().isNotEmpty) {
          final r = t.getRect(find.byType(PgDetail));
          expect(r.left >= 0 && r.right <= w, isTrue, reason: id);
          for (final x in t.widgetList<Text>(find.descendant(of: find.byType(PgDetail), matching: find.byType(Text)))) {
            expect(x.style?.fontSize ?? 12, lessThanOrEqualTo(15), reason: '$id: "${x.data}"');
          }
        }
      }
      await teardown(t);
    });
  }
}
