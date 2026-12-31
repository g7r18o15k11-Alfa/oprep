// इंजन के unit tests: महारत, अंतराल-दोहराव, रोज़ का पेपर, negative marking, सिक्के, लेवल,
// पढ़ाई-समय (idle stop), स्टडी रूम नियम, योग्यता, साप्ताहिक चक्र, भाषा-फ़ाइलें।
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/models.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/coins.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/room.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/core/strings_en.dart';
import 'package:oprep/core/strings_hi.dart';
import 'package:oprep/core/study_time.dart';
import 'package:oprep/engine/builder.dart';
import 'package:oprep/engine/eligibility.dart';
import 'package:oprep/engine/mission.dart';
import 'package:oprep/engine/paper.dart';
import 'package:oprep/engine/progress.dart';
import 'package:oprep/engine/schedule.dart';
import 'package:oprep_physical/oprep_physical.dart' show PStrings;
import 'package:shared_preferences/shared_preferences.dart';

Question q(String id, {String s = 'bio', String? t, String? c, int a = 0}) =>
    Question(id: id, subject: s, topic: t, chapter: c, qHi: 'प्रश्न $id', oHi: const ['क', 'ख', 'ग', 'घ'], answer: a);

Future<Store> store() async {
  SharedPreferences.setMockInitialValues({});
  return Store(await SharedPreferences.getInstance());
}

Map<String, dynamic> info(String exam) =>
    jsonDecode(utf8.decode(gzip.decode(File('assets/content/$exam/info.json.gz').readAsBytesSync()))) as Map<String, dynamic>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('coins & levels', () {
    test('levels come from the avatar package table, from EARNED coins only', () async {
      final clock = Clock(DateTime(2026, 12, 2, 10));
      final c = CoinLedger(await store(), clock);
      expect(Levels.names.first, 'Bronze');
      expect(Levels.names.last, 'OP Legend');
      expect(Levels.names.length, 8);
      expect(Levels.thresholds.first, 0);
      for (var i = 1; i < Levels.thresholds.length; i++) {
        expect(Levels.thresholds[i] > Levels.thresholds[i - 1], true);
      }
      c.earn('study5', Levels.thresholds[1]);
      expect(c.levelIndex, 1);
      // ख़र्च करने पर लेवल नहीं घटता
      final before = c.levelIndex;
      expect(c.spend('headband', 150), true);
      expect(c.levelIndex, before);
      expect(c.balance, Levels.thresholds[1] - 150);
    });

    test('2x bonus coins are spendable but excluded from rank/level', () async {
      final c = CoinLedger(await store(), Clock(DateTime(2026, 12, 2)));
      c.earn('quiz', 100);
      c.earn(CoinLedger.bonusReason, 100);
      expect(c.balance, 200);
      expect(c.rankEarned, 100);
    });

    test('coin rules table matches constants and is study-only', () {
      expect(CoinRules.studyPerMin, 2);
      expect(CoinRules.studyPerMin * 3600 ~/ StudyTracker.coinBlock, 120); // दर वही: 120 सिक्के/घंटा
      expect(CoinRules.quizCorrect, 2);
      expect(CoinRules.noteRead, 10);
      expect(CoinRules.table.every((r) => r.$2 > 0), true);
    });

    test('power-ups: bought into counts; 2x boost lasts 30 minutes', () async {
      final clock = Clock(DateTime(2026, 12, 2, 10));
      final c = CoinLedger(await store(), clock);
      c.earn('study5', 5000);
      expect(c.spend('pu_coins_2x_30m', 50), true);
      expect(c.powerUps['pu_coins_2x_30m'], 1);
      expect(c.usePowerUp('pu_coins_2x_30m'), true);
      expect(c.boostActive(clock.now()), true);
      clock.advance(const Duration(minutes: 31));
      expect(c.boostActive(clock.now()), false);
    });
  });

  group('progress', () {
    test('topic mastery = last-attempt-correct / distinct attempted; weak below 60% after 5', () async {
      final clock = Clock(DateTime(2026, 12, 2, 10));
      final s = await store();
      final p = Progress(s, clock, CoinLedger(s, clock));
      for (var i = 0; i < 5; i++) {
        p.answer('sipahi', q('x$i', t: 'bio-1-1', c: 'bio-1'), i < 2);
      }
      expect(p.topicMastery('sipahi', 'bio-1-1'), closeTo(.4, 1e-9));
      expect(p.isWeak('sipahi', 'bio-1-1'), true);
      expect(p.weakTopics(exam: 'sipahi').single.$2, 'bio-1-1');
      // उसी प्रश्न को फिर सही करने से आँकड़ा सुधरता है, attempted नहीं बढ़ता
      p.answer('sipahi', q('x4', t: 'bio-1-1', c: 'bio-1'), true);
      expect(p.topicAttempted('sipahi', 'bio-1-1'), 5);
      expect(p.topicMastery('sipahi', 'bio-1-1'), closeTo(.6, 1e-9));
      expect(p.isWeak('sipahi', 'bio-1-1'), false);
      expect(p.subjectMastery('sipahi', 'bio'), closeTo(.6, 1e-9));
    });

    test('spaced repetition 1 → 3 → 7 days, पक्का after 2 consecutive correct reviews', () async {
      final clock = Clock(DateTime(2026, 12, 1, 9));
      final s = await store();
      final coins = CoinLedger(s, clock);
      final p = Progress(s, clock, coins);
      final x = q('m1', t: 'bio-1-1');
      p.answer('sipahi', x, false);
      expect(p.mistakes['m1']!.due, '2026-12-02');
      expect(p.dueMistakes('sipahi'), isEmpty);
      // दोहराने के दिन से पहले सही — गिनती नहीं
      p.answer('sipahi', x, true);
      expect(p.mistakes['m1']!.streak, 0);
      clock.set(DateTime(2026, 12, 2, 9));
      expect(p.dueMistakes('sipahi').length, 1);
      p.answer('sipahi', x, false); // review 1 ग़लत → 3 दिन
      expect(p.mistakes['m1']!.due, '2026-12-05');
      clock.set(DateTime(2026, 12, 5, 9));
      p.answer('sipahi', x, true); // review 2 सही → 7 दिन
      expect(p.mistakes['m1']!.due, '2026-12-12');
      expect(p.mistakes['m1']!.pakka, false);
      clock.set(DateTime(2026, 12, 12, 9));
      final before = coins.earned;
      p.answer('sipahi', x, true); // लगातार 2 सही → पक्का
      expect(p.mistakes['m1']!.pakka, true);
      expect(coins.earned - before, CoinRules.mistakeFixed);
      expect(p.openMistakes('sipahi'), isEmpty);
    });

    test('stars: notes 1, one-liners 2, quiz 80% 3 — coins once per star', () async {
      final clock = Clock(DateTime(2026, 12, 2, 10));
      final s = await store();
      final coins = CoinLedger(s, clock);
      final p = Progress(s, clock, coins);
      final subj = Subject('bio', 'जीव', 'Bio', 10, 10, 1, 0);
      final ch = Chapter('bio-1', 'मानव', null, false, 10, subj);
      final t = Topic('bio-1-1', 'रक्त', null, true, 30, 10, const [0], ch);
      p.markNoteRead('sipahi', t);
      p.markNoteRead('sipahi', t); // दिन में दोबारा — सिक्के नहीं
      expect(coins.byReason['note'], CoinRules.noteRead);
      p.markOneLiners(30, exam: 'sipahi', topic: t, highWater: 30);
      p.recordTopicQuiz('sipahi', t, 79);
      expect(p.stars('sipahi', t), 2);
      p.recordTopicQuiz('sipahi', t, 85);
      expect(p.stars('sipahi', t), 3);
      expect(coins.byReason['star'], 3 * CoinRules.star);
      expect(coins.byReason['ol'], CoinRules.oneliners25); // 30 देखे → एक 25-खंड
    });

    test('mission: tasks + full-mission bonus once', () async {
      final clock = Clock(DateTime(2026, 12, 2, 10)); // बुधवार — PET नहीं
      final s = await store();
      final coins = CoinLedger(s, clock);
      final p = Progress(s, clock, coins);
      var items = buildMission(clock.now(), p);
      const six = ['ca', 'ess', 'room', 'ol', 'quiz', 'paper'];
      expect(items.map((i) => i.id), six, reason: 'निदेशक के 6, इसी क्रम में (28 दिसं)');
      expect(items.where((i) => i.optional).map((i) => i.id), ['ca', 'ess'], reason: 'सामग्री अभी खुली नहीं = बोनस नहीं रुकता');
      items = buildMission(clock.now(), p, caReady: true, essentialsToday: 7);
      expect(items.map((i) => i.id), six);
      expect(items.any((i) => i.optional), false);
      expect(items[1].progress, 7);
      p.markTask('quiz');
      p.readByDay['2026-12-02'] = ['sipahi|a', 'sipahi|b'];
      p.olByDay['2026-12-02'] = 50;
      items = buildMission(clock.now(), p);
      expect(items.singleWhere((i) => i.id == 'room').done, true, reason: '2 नोट्स = स्टडी नोट्स वाला मिशन पूरा');
      settleMission(items, p);
      expect(coins.byReason['mission'], null, reason: 'मॉक टेस्ट बाकी = सब पूरे नहीं');
      p.markTask('paper');
      items = buildMission(clock.now(), p);
      settleMission(items, p);
      settleMission(items, p);
      expect(coins.byReason['mission'], CoinRules.missionAll);
      // हफ़्ते के केवल 3; ग़लती न हो तो तीसरा इनाम नहीं रोकता; Coin Loot = मैच + वीडियो शेयर
      var week = buildWeek(p, loot: true, hasMistakes: true);
      expect(week.map((i) => i.id), ['pyq', 'loot', 'wfix']);
      expect(buildWeek(p, loot: false, hasMistakes: true).map((i) => i.id), ['pyq', 'wfix'], reason: '18 से कम: दोस्ती बंद');
      final c0 = coins.earned;
      expect(p.markWeek('loot', lootMatch, target: weekLootSteps), false);
      expect(p.markWeek('loot', lootMatch, target: weekLootSteps), false, reason: 'दूसरा मैच शेयर की जगह नहीं लेता');
      expect(p.markWeek('loot', lootShare, target: weekLootSteps), true);
      expect(coins.earned, c0 + CoinRules.weekTask);
      p.markWeek('pyq', 'x');
      settleWeek(buildWeek(p, loot: true, hasMistakes: true), p);
      expect(p.weeksWon, 0);
      week = buildWeek(p, loot: true, hasMistakes: false);
      settleWeek(week, p);
      settleWeek(week, p);
      expect(p.weeksWon, 1);
    });
  });

  group('paper', () {
    test('negative marking', () {
      final qs = [for (var i = 0; i < 10; i++) q('p$i', a: 1)];
      final ans = {0: 1, 1: 1, 2: 1, 3: 1, 4: 0, 5: 2}; // 4 सही, 2 ग़लत, 4 छोड़े
      final r = scoreTest(qs, ans, perCorrect: 2, perWrong: 0.2);
      expect(r.correct, 4);
      expect(r.wrong, 2);
      expect(r.skipped, 4);
      expect(r.score, closeTo(7.6, 1e-9));
      expect(r.max, 20);
      final n = scoreTest(qs, ans, perCorrect: 1, perWrong: 1 / 3);
      expect(n.score, closeTo(4 - 2 / 3, 1e-4));
      expect(scoreTest(qs, ans, perCorrect: 1, perWrong: 0).score, 4);
    });

    test('composePaper follows blueprint counts and fills a short subject from others', () {
      final pools = {
        'a': [for (var i = 0; i < 50; i++) q('a$i', s: 'a')],
        'b': [for (var i = 0; i < 3; i++) q('b$i', s: 'b')],
        'c': [for (var i = 0; i < 50; i++) q('c$i', s: 'c')],
      };
      final out = composePaper({'a': 10, 'b': 5, 'c': 5}, pools, 42);
      expect(out.length, 20);
      expect(out.where((x) => x.subject == 'b').length, 3);
      expect(out.map((x) => x.id).toSet().length, 20);
      // वही seed → वही पेपर
      expect(composePaper({'a': 10, 'b': 5, 'c': 5}, pools, 42).map((x) => x.id).toList(), out.map((x) => x.id).toList());
      expect(scaleCounts({'a': 40, 'b': 30, 'c': 30}, 45).values.fold(0, (s, v) => s + v), 45);
    });

    test('daily paper from real sipahi content uses blueprint ratio and info.json rules', () async {
      final clock = Clock(DateTime(2026, 12, 2, 10));
      SharedPreferences.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('oprep/device'), (c) async => 'in');
      final st = await AppState.create(repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder), clock: clock);
      final bp = (await st.repo.blueprint('sipahi'))!;
      expect(bp.totalQ, 100);
      expect(bp.durationMin, 120);
      expect(bp.negative, 0); // विज्ञापन में negative marking का उल्लेख नहीं
      final paper = await st.builder.dailyPaper('sipahi', clock.now(), 'hi');
      expect(paper.length, 100);
      for (final e in bp.counts.entries) {
        final n = paper.where((x) => x.subject == e.key).length;
        expect(n >= e.value || e.key == 'reasoning', true, reason: '${e.key}: $n < ${e.value}');
      }
      final daroga = (await st.repo.info('daroga')).written!;
      expect(daroga['negative'], 0.2);
      expect(daroga['marks_per_q'], 2);
      final ntpc = (await st.repo.blueprint('ntpc'))!;
      expect(ntpc.negative, closeTo(1 / 3, 1e-9));
      expect(ntpc.durationMin, 90);
      // दैनिक क्विज़ 45, ग़लती-डायरी पहले
      final quiz = await st.builder.dailyQuiz('sipahi', clock.now(), 'hi');
      expect(quiz.length, StudyBuilder.dailyQuizSize);
    });
  });

  group('study time', () {
    test('counts only inside study screens and stops after 3 idle minutes', () async {
      final clock = Clock(DateTime(2026, 12, 2, 10));
      final s = await store();
      final coins = CoinLedger(s, clock);
      final t = StudyTracker(s, clock, coins);
      t.tick(); // कोई study screen नहीं
      expect(t.todaySeconds, 0);
      t.enter('notes');
      for (var i = 0; i < 400; i++) {
        clock.advance(const Duration(seconds: 1));
        t.tick();
      }
      // आख़िरी टच enter पर — 180 सेकंड बाद गिनती रुकती है
      expect(t.todaySeconds, 180);
      t.touch();
      for (var i = 0; i < 300; i++) {
        clock.advance(const Duration(seconds: 1));
        t.touch();
        t.tick();
      }
      expect(t.todaySeconds, 480);
      expect(coins.byReason['study'], 8 * CoinRules.studyPerMin); // 480 सेकंड = 8 पूरे मिनट
      t.exit('notes');
      t.touch();
      t.tick();
      expect(t.todaySeconds, 480);
      t.addSelfStudy(30, 'किताब');
      expect(t.todaySeconds, 480); // self-study अलग
      expect(t.selfToday, 30);
      t.dispose();
    });

    test('study room 2-minute rule: green / yellow / red', () async {
      final clock = Clock(DateTime(2026, 12, 2, 10));
      final s = await store();
      final t = StudyTracker(s, clock, CoinLedger(s, clock));
      final r = RoomSession(s, clock, t);
      r.start(3600);
      r.markAway();
      clock.advance(const Duration(seconds: 90));
      r.returned();
      expect(r.status, RoomStatus.green);
      r.markAway();
      clock.advance(const Duration(minutes: 3));
      r.returned();
      expect(r.status, RoomStatus.yellow);
      expect(r.active, true);
      r.markAway();
      clock.advance(const Duration(minutes: 6));
      r.returned();
      expect(r.status, RoomStatus.red);
      expect(r.active, false);
    });
  });

  group('eligibility (real info.json rules)', () {
    List<Map<String, dynamic>> rules(String e) =>
        [for (final r in (info(e)['rules']['eligibility'] as List)) r as Map<String, dynamic>];

    test('sipahi: 12th pass male UR, 20 years, 168 cm → eligible; 160 cm → not', () {
      final p = Profile()
        ..dob = '2005-06-15'
        ..gender = 'M'
        ..category = 'UR'
        ..education = '12'
        ..heightCm = 168
        ..chestCm = 82;
      expect(evaluateRule(rules('sipahi').single, p).eligible, true);
      p.heightCm = 160;
      expect(evaluateRule(rules('sipahi').single, p).failed, true);
      p.category = 'SC';
      p.chestCm = 80;
      expect(evaluateRule(rules('sipahi').single, p).eligible, true); // SC: 160 / 79
      p.domicile = 'UP'; // बाहर के आरक्षित → UR नियम
      expect(evaluateRule(rules('sipahi').single, p).failed, true);
    });

    test('daroga needs graduation; ntpc grad vs ug; agniveer male only', () {
      final p = Profile()
        ..dob = '2004-01-10'
        ..gender = 'F'
        ..category = 'BC'
        ..education = '12'
        ..heightCm = 156
        ..weightKg = 50;
      expect(evaluateRule(rules('daroga').single, p).failed, true);
      final ntpc = rules('ntpc');
      expect(ntpc.length, 2);
      final grad = evaluateRule(ntpc.firstWhere((r) => r['id'] == 'ntpc_grad'), p);
      final ug = evaluateRule(ntpc.firstWhere((r) => r['id'] == 'ntpc_ug'), p);
      expect(grad.failed, true);
      expect(ug.eligible, true);
      expect(ug.secondary, true);
      expect(evaluateRule(rules('agniveer').single, p).failed, true);
    });

    test('missing measurements → incomplete, not failed', () {
      final p = Profile()
        ..dob = '2006-03-01'
        ..gender = 'M'
        ..education = '12';
      final r = evaluateRule(rules('sipahi').single, p);
      expect(r.failed, false);
      expect(r.incomplete, true);
    });
  });

  group('weekly schedule', () {
    test('mock window Sunday till 23:00, leaderboard Monday 18:00, missed mocks', () {
      expect(Schedule.mockWindowOpen(DateTime(2026, 12, 6, 22, 59)), true);
      expect(Schedule.mockWindowOpen(DateTime(2026, 12, 6, 23, 0)), false);
      expect(Schedule.mockWindowOpen(DateTime(2026, 12, 5, 12)), false);
      expect(Schedule.isPetDay(DateTime(2026, 11, 30)), true);
      expect(Schedule.isRestDay(DateTime(2026, 12, 6)), true);
      expect(Schedule.nextLeaderboardRefresh(DateTime(2026, 12, 2, 9)), DateTime(2026, 12, 7, 18));
      expect(Schedule.nextLeaderboardRefresh(DateTime(2026, 11, 30, 17)), DateTime(2026, 11, 30, 18));
      expect(Schedule.nextLeaderboardRefresh(DateTime(2026, 11, 30, 18, 1)), DateTime(2026, 12, 7, 18));
      expect(Schedule.weekKey(DateTime(2026, 12, 2)), '2026-12-06');
      final missed = Schedule.missedSundays(DateTime(2026, 12, 16), DateTime(2026, 11, 28), (wk) => wk == '2026-12-06');
      expect(missed.map(dayKey).toList(), ['2026-12-13', '2026-11-29']);
    });
  });

  group('l10n', () {
    test('Hindi and English maps have exactly the same keys', () {
      expect(stringsHi.keys.toSet().difference(stringsEn.keys.toSet()), isEmpty);
      expect(stringsEn.keys.toSet().difference(stringsHi.keys.toSet()), isEmpty);
    });

    test('every static key used in lib/ exists', () {
      final re = RegExp(r"""\.(?:t|f|has)\('([a-z0-9_]+)'""");
      final missing = <String>{};
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        for (final m in re.allMatches(f.readAsStringSync())) {
          final k = m.group(1)!;
          // lib/physical फ़िज़िकल पैकेज के पाठ (PStrings) भी लेता है; वहाँ न मिली key ख़ुद लौटती है
          final inPhysical = f.path.contains('/physical/') && const PStrings('hi').t(k) != k;
          if (!stringsHi.containsKey(k) && !inPhysical) missing.add('$k (${f.path})');
        }
      }
      // गतिशील keys
      for (final k in [
        for (final e in allExams) ...['exam_$e', 'exam_${e}_sub'],
        for (final id in ['notes', 'ol', 'quiz', 'paper', 'room', 'arcade', 'ess', 'pet']) ...['m_$id', 'm_${id}_sub'],
        for (final t in ['simple', 'statement', 'negative', 'match', 'assertion', 'sequence', 'numeric']) 'qt_$t',
        for (var i = 1; i <= 3; i++) 'df_$i',
        for (final l in ['beginner', 'intermediate', 'advanced']) ...['lv_$l', 'lv_${l}_s', 'lv_${l}_short'],
        for (final k in ['exams', 'name', 'dob', 'gender', 'category', 'domicile', 'education', 'height', 'chest', 'weight']) ...['f_$k', 'why_$k'],
        for (final r in ['week_task', 'week', 'study5', 'study', 'note', 'ol', 'quiz', 'paper', 'mock', 'mistake', 'task', 'mission', 'star', 'boss', 'bonus2x', 'physical', 'arcade_unlock', 'arcade_energy', 'ess_card', 'ess_deck', 'ess_unlock']) 'coin_r_$r',
        for (final g in genders) 'g_$g',
        for (final c in categories) 'cat_$c',
        for (final d in domicileStates) 'st_$d',
        for (final e in educationLevels) 'edu_$e',
        for (final r in CoinRules.table) r.$1,
        for (var i = 1; i <= 12; i++) 'mo_$i',
        for (var i = 1; i <= 7; i++) ...['wd_$i', 'wd_s_$i'],
      ]) {
        if (!stringsHi.containsKey(k)) missing.add(k);
      }
      expect(missing, isEmpty);
    });
  });
}
