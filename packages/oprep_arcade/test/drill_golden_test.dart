// Screenshots of the study drills (शब्द-बारिश, गणित-बारिश, फ़ास्ट-फ़ायर, game-mode practice),
// Hindi and English, at 360×800 and 320×640.
// Regenerate: flutter test --update-goldens test/drill_golden_test.dart
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:oprep_arcade/src/games/course.dart';
import 'package:oprep_arcade/src/games/drill_play.dart';
import 'package:oprep_arcade/src/games/fast_fire.dart';
import 'package:oprep_arcade/src/games/rule_book.dart';
import 'package:oprep_arcade/src/ui/env.dart';
import 'package:oprep_arcade/src/ui/theme.dart';

import 'helpers.dart';

const daroga = ExamPace(secondsPerQuestion: 72, examNameHi: 'दरोगा', examNameEn: 'Daroga');

ArcadeStudyHooks hooks({bool pace = true, bool powerUps = false}) => ArcadeStudyHooks(
  speak: (_, _) async {},
  examPace: pace ? daroga : null,
  powerUps: powerUps ? const {PowerUp.fiftyFifty: 2, PowerUp.timeFreeze: 1, PowerUp.comboShield: 1} : const {},
  onUsePowerUp: (_) async => true,
);

ArcadeEnv env(String lang, {String game = ArcadeGames.fastFire, bool pace = true, bool powerUps = false}) => makeEnv(
  game,
  lang,
  hooks: hooks(pace: pace, powerUps: powerUps),
  reduceMotion: false,
);

const sizes = {'': Size(360, 800), '_320': Size(320, 640)};

Future<void> shot(WidgetTester t, String name, Widget w, Size size) async {
  phone(t, size: size);
  await show(t, w);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/drills/$name.png'));
  expect(t.takeException(), isNull, reason: 'no overflow / errors in $name');
  await teardownWidget(t);
}

DrillItem rainItem(String ui, String id) {
  final it = rainItems(id.substring(0, 2)).firstWhere((i) => i.id == id);
  return rainDrillItem(it, ui: ui, words: 4, rnd: Random(3));
}

DrillRun streakRun(int streak) {
  final r = DrillRun();
  for (var i = 0; i < streak; i++) {
    r.submit(
      item: DrillItem(id: 's$i', prompt: 'x', options: const ['a', 'b'], correctIndex: 0),
      isCorrect: true,
      ms: 2500,
      allottedSec: 8,
    );
  }
  return r;
}

DrillRun resultRun() {
  final r = DrillRun();
  final items = [
    for (var i = 0; i < 12; i++) DrillItem(id: 'q$i', prompt: 'q$i', options: const ['a', 'b', 'c', 'd'], correctIndex: 0, kind: DrillKind.exam),
  ];
  for (var i = 0; i < 12; i++) {
    r.submit(item: items[i], isCorrect: i % 5 != 2, ms: 30000 + i * 1500, allottedSec: 72);
  }
  return r;
}

const stmt = PracticeQuestion(
  id: 'q-stmt',
  textHi: 'निम्नलिखित कथनों पर विचार कीजिए:\n1. गंगा नदी गंगोत्री हिमनद से निकलती है।\n2. कोसी को "बिहार का शोक" कहते हैं।\nकौन-सा/से कथन सही है/हैं?',
  textEn: 'Consider the statements:\n1. The Ganga rises from the Gangotri glacier.\n2. The Kosi is called the "Sorrow of Bihar".\nWhich is/are correct?',
  optionsHi: ['केवल 1', 'केवल 2', '1 और 2 दोनों', 'न तो 1 और न ही 2'],
  optionsEn: ['1 only', '2 only', 'Both 1 and 2', 'Neither 1 nor 2'],
  answer: 2,
  qtype: 'statement',
  explanationHi: 'दोनों कथन सही हैं: गंगा गंगोत्री से, कोसी बिहार का शोक।',
  explanationEn: 'Both are correct.',
);

const blankQ = PracticeQuestion(
  id: 'q-blank',
  textHi: 'मानव शरीर में गुणसूत्रों की संख्या _______ होती है।',
  textEn: 'The number of chromosomes in a human body cell is _______.',
  optionsHi: ['46', '44', '23', '48'],
  answer: 0,
  qtype: 'numeric',
  explanationHi: '23 जोड़े = 46',
  explanationEn: '23 pairs = 46',
);

const matchQ = PracticeQuestion(
  id: 'sipahi-q-000436',
  textHi: 'सूची-I एवं सूची-II को सुमेलित कीजिए',
  textEn: 'Match List-I with List-II',
  optionsHi: ['2, 3, 4, 1', '4, 3, 2, 1', '3, 1, 2, 4', '3, 4, 1, 2'],
  answer: 3,
  qtype: 'match',
  explanationHi: 'सांभर-राजस्थान, लोनार-महाराष्ट्र, पुलीकट-तमिलनाडु, नौकुचियाताल-उत्तराखंड।',
  ml: {
    's': 'सूची-I (झील) को सूची-II (राज्य) से सुमेलित कीजिए:',
    'h1': 'सूची-I (झील)',
    'h2': 'सूची-II (राज्य)',
    'l1': [
      ['A', 'सांभर'],
      ['B', 'लोनार'],
      ['C', 'पुलीकट'],
      ['D', 'नौकुचिया ताल'],
    ],
    'l2': [
      ['1', 'तमिलनाडु'],
      ['2', 'उत्तराखण्ड'],
      ['3', 'राजस्थान'],
      ['4', 'महाराष्ट्र'],
      ['5', 'केरल'],
    ],
  },
  mle: {
    's': 'Match List-I (lake) with List-II (state):',
    'h1': 'List-I (lake)',
    'h2': 'List-II (state)',
    'l1': [
      ['A', 'Sambhar'],
      ['B', 'Lonar'],
      ['C', 'Pulicat'],
      ['D', 'Naukuchiyatal'],
    ],
    'l2': [
      ['1', 'Tamil Nadu'],
      ['2', 'Uttarakhand'],
      ['3', 'Rajasthan'],
      ['4', 'Maharashtra'],
      ['5', 'Kerala'],
    ],
  },
);

PracticeQuestion withEnCodes(PracticeQuestion q) => q;

DrillPlayConfig practiceCfg(String lang) => DrillPlayConfig(
  recordKey: 'pr.test',
  title: lang == 'en' ? 'Geography · topic practice' : 'भूगोल · टॉपिक अभ्यास',
  subtitle: ArcadeStrings(lang).t('pr.title'),
  timer: DrillTimerMode.exam,
  accent: AC.blue,
);

void main() {
  setUpAll(loadFonts);

  for (final lang in ['hi', 'en']) {
    for (final sz in sizes.entries) {
      final sfx = sz.key;
      final size = sz.value;
      group('$lang$sfx', () {
        // ---------------- शब्द-बारिश ----------------
        testWidgets('word rain map', (t) {
          final e = env(lang, game: ArcadeGames.wordRain);
          e.progress.tracks['wr.en'] = TrackProgress(unlocked: 3, stars: [3, 2, 1]);
          return shot(
            t,
            '${lang}_wr_00_map$sfx',
            CourseHome(env: e, title: e.s.t('g.word_rain'), courses: [wordRainCourse('en', lang), wordRainCourse('hi', lang)]),
            size,
          );
        });
        testWidgets('word rain learn card', (t) {
          final e = env(lang, game: ArcadeGames.wordRain);
          return shot(t, '${lang}_wr_01_learn$sfx', CourseLessonPage(env: e, course: wordRainCourse('en', lang), index: 0), size);
        });
        testWidgets('word rain falling', (t) {
          final e = env(lang, game: ArcadeGames.wordRain);
          final cfg = CourseLessonPage(env: e, course: wordRainCourse('en', lang), index: 0).config();
          return shot(
            t,
            '${lang}_wr_02_rain$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: cfg,
              debug: DrillDebug(item: rainItem(lang, 'en.pres.01'), t: 0.42, run: streakRun(1)),
            ),
            size,
          );
        });
        testWidgets('word rain right (burst, streak, spoken)', (t) {
          final e = env(lang, game: ArcadeGames.wordRain);
          final cfg = CourseLessonPage(env: e, course: wordRainCourse('en', lang), index: 1).config();
          final it = rainItem(lang, 'en.prog.02');
          return shot(
            t,
            '${lang}_wr_03_right$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: cfg,
              debug: DrillDebug(item: it, t: 0.35, phase: 'right', picked: it.correctIndex, run: streakRun(3), fxAt: const Alignment(0, -0.2)),
            ),
            size,
          );
        });
        testWidgets('word rain wrong (rule line)', (t) {
          final e = env(lang, game: ArcadeGames.wordRain);
          final cfg = CourseLessonPage(env: e, course: wordRainCourse('en', lang), index: 2).config();
          final it = rainItem(lang, 'en.past.01');
          final wrong = it.correctIndex == 0 ? 1 : 0;
          return shot(
            t,
            '${lang}_wr_04_wrong$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: cfg,
              debug: DrillDebug(item: it, t: 0.6, phase: 'wrong', picked: wrong, escaped: 1),
            ),
            size,
          );
        });
        testWidgets('hindi grammar rain', (t) {
          final e = env(lang, game: ArcadeGames.wordRain);
          final cfg = CourseLessonPage(env: e, course: wordRainCourse('hi', lang), index: 0).config();
          final it = rainDrillItem(rainItems('hi').firstWhere((i) => i.id == 'hi.gen.02'), ui: lang, words: 5, rnd: Random(1));
          return shot(
            t,
            '${lang}_wr_05_hindi$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: cfg,
              debug: DrillDebug(item: it, t: 0.5),
            ),
            size,
          );
        });
        testWidgets('rule book', (t) {
          return shot(
            t,
            '${lang}_wr_06_rulebook$sfx',
            Scaffold(
              backgroundColor: AC.bg,
              body: SafeArea(
                child: RuleBookView(lessons: [for (final l in kRainLevelsEn) l.lesson], lang: lang, onClose: () {}),
              ),
            ),
            size,
          );
        });

        testWidgets('sentence builder: 3-second hint', (t) {
          final e = env(lang, game: ArcadeGames.wordRain);
          final course = wordRainCourse('en', lang);
          final cfg = CourseLessonPage(env: e, course: course, index: 3).config();
          final it = builderItems(const ['ps'], ui: lang, tier: 3).firstWhere((i) => i.id == 'wb:ps01');
          return shot(
            t,
            '${lang}_wb_00_hint$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: cfg,
              debug: DrillDebug(item: it, phase: 'hint'),
            ),
            size,
          );
        });
        testWidgets('sentence builder: slots falling, two words placed', (t) {
          final e = env(lang, game: ArcadeGames.wordRain);
          final course = wordRainCourse('en', lang);
          final cfg = CourseLessonPage(env: e, course: course, index: 3).config();
          final it = builderItems(const ['ps'], ui: lang, tier: 3).firstWhere((i) => i.id == 'wb:ps01');
          return shot(
            t,
            '${lang}_wb_01_play$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: cfg,
              debug: DrillDebug(item: it, t: 0.35, placed: const [1, 3], run: streakRun(2)),
            ),
            size,
          );
        });
        testWidgets('sentence builder: wrong order → right sentence + your order', (t) {
          final e = env(lang, game: ArcadeGames.wordRain);
          final course = wordRainCourse('en', lang);
          final cfg = CourseLessonPage(env: e, course: course, index: 3).config();
          final it = builderItems(const ['ps'], ui: lang, tier: 3).firstWhere((i) => i.id == 'wb:ps01');
          final n = it.order!.tiles.length;
          return shot(
            t,
            '${lang}_wb_02_wrong$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: cfg,
              debug: DrillDebug(item: it, t: 0.7, phase: 'wrong', picked: -1, placed: [for (var i = n - 1; i >= 0; i--) i]),
            ),
            size,
          );
        });
        testWidgets('hindi tense rain', (t) {
          final e = env(lang, game: ArcadeGames.wordRain);
          final course = wordRainCourse('hi', lang);
          final cfg = CourseLessonPage(env: e, course: course, index: course.levels.indexWhere((l) => l.id == 'hi.kaal')).config();
          final it = rainDrillItem(rainItems('hi').firstWhere((i) => i.id == 'hi.kaal.02'), ui: lang, words: 4, rnd: Random(2));
          return shot(
            t,
            '${lang}_wr_07_kaal$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: cfg,
              debug: DrillDebug(item: it, t: 0.4),
            ),
            size,
          );
        });

        // ---------------- गणित-बारिश ----------------
        testWidgets('math rain map', (t) {
          final e = env(lang, game: ArcadeGames.mathRain);
          e.progress.tracks['mr.math'] = TrackProgress(unlocked: 2, stars: [3, 2]);
          return shot(t, '${lang}_mr_00_map$sfx', CourseHome(env: e, title: e.s.t('g.math_rain'), courses: [mathRainCourse(lang)], padToggle: true), size);
        });
        testWidgets('math rain options', (t) async {
          final e = env(lang, game: ArcadeGames.mathRain);
          final items = await GymLevelSource('mul', 2).items(count: 1, lang: lang, rnd: Random(5));
          final course = mathRainCourse(lang);
          final cfg = CourseLessonPage(env: e, course: course, index: course.levels.indexWhere((l) => l.id == 'mr.mul.2')).config();
          return shot(
            t,
            '${lang}_mr_01_rain$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: cfg,
              debug: DrillDebug(item: items.first, t: 0.55, run: streakRun(4)),
            ),
            size,
          );
        });
        testWidgets('math rain number pad', (t) async {
          final e = env(lang, game: ArcadeGames.mathRain);
          final items = await GymLevelSource('mul', 1, numericOnly: true).items(count: 1, lang: lang, rnd: Random(2));
          final cfg = CourseLessonPage(env: e, course: mathRainCourse(lang), index: 8, numpad: true).config();
          return shot(
            t,
            '${lang}_mr_02_pad$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: cfg,
              debug: DrillDebug(item: items.first, t: 0.4, typed: '5'),
            ),
            size,
          );
        });

        // ---------------- v0.3.2: stages, level-up, "अगला गेम", speed chip, "पहले ये याद कर लें" ----------------
        testWidgets('math rain stage map', (t) {
          final e = env(lang, game: ArcadeGames.mathRain);
          final course = mathRainCourse(lang);
          final i = course.levels.indexWhere((l) => l.id == 'mr.add.1');
          e.progress.tracks[CourseLessonPage.stageTrack(course, course.levels[i])] = TrackProgress(unlocked: 2, stars: [3, 2]);
          return shot(t, '${lang}_mr_03_stages$sfx', CourseLessonPage(env: e, course: course, index: i), size);
        });
        testWidgets('math rain level-up result (auto next + अगला गेम)', (t) async {
          final e = env(lang, game: ArcadeGames.mathRain);
          final course = mathRainCourse(lang);
          final i = course.levels.indexWhere((l) => l.id == 'mr.add.1');
          final items = await course.levels[i].stageSource!(1, false).items(count: 1, lang: lang, rnd: Random(4));
          return shot(
            t,
            '${lang}_mr_04_levelup$sfx',
            DrillPlayPage(
              env: e,
              source: course.levels[i].stageSource!(1, false),
              config: CourseLessonPage(env: e, course: course, index: i).config(stage: 1),
              debug: DrillDebug(item: items.first, phase: 'over', run: streakRun(11), stage: StageOutcome.autoNext),
            ),
            size,
          );
        });
        testWidgets('fast-fire weak round → पहले ये याद कर लें', (t) {
          final e = env(lang);
          return shot(
            t,
            '${lang}_ff_05_studyfirst$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.squares,
              config: DrillPlayConfig(recordKey: 'squares', title: BuiltinDrills.squares.title(lang)),
              debug: DrillDebug(
                item: DrillItem(id: 'sq', prompt: '17² = ?', options: const ['289', '279', '299', '189'], correctIndex: 0),
                phase: 'over',
                run: resultRun(),
                studyFirst: StudyFirst(title: lang == 'hi' ? 'वर्ग 1–30' : 'Squares 1–30', open: () {}),
              ),
            ),
            size,
          );
        });

        // ---------------- फ़ास्ट-फ़ायर ----------------
        testWidgets('fast-fire home', (t) {
          final e = env(lang);
          e.progress.best['ff.tables.rain'] = 9840;
          e.progress.best['ff.tables.rain.ms'] = 2300;
          return shot(t, '${lang}_ff_00_home$sfx', FastFireHome(env: e), size);
        });
        testWidgets('fast-fire monster wave', (t) async {
          final e = env(lang, powerUps: true);
          final it = (await BuiltinDrills.squares.items(count: 1, lang: lang, rnd: Random(8), tier: 2)).first;
          final cfg = DrillPlayConfig(
            recordKey: 'squares.wave',
            title: BuiltinDrills.squares.title(lang),
            subtitle: ArcadeStrings(lang).t('ff.skin.wave'),
            skin: DrillSkin.wave,
            accent: AC.purple,
          );
          return shot(
            t,
            '${lang}_ff_01_wave$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.squares,
              config: cfg,
              debug: DrillDebug(item: it, t: 0.45, run: streakRun(2), escaped: 1),
            ),
            size,
          );
        });
        testWidgets('fast-fire rocket + number pad', (t) async {
          final e = env(lang);
          final it = (await BuiltinDrills.tables.items(count: 1, lang: lang, rnd: Random(4), tier: 2)).first;
          final cfg = DrillPlayConfig(
            recordKey: 'tables.rocket.pad',
            title: BuiltinDrills.tables.title(lang),
            subtitle: ArcadeStrings(lang).t('ff.skin.rocket'),
            skin: DrillSkin.rocket,
            numpad: true,
            shields: null,
            accent: AC.teal,
          );
          return shot(
            t,
            '${lang}_ff_02_rocket$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: cfg,
              debug: DrillDebug(item: it, t: 0.3, typed: '1', km: 46, run: streakRun(5)),
            ),
            size,
          );
        });

        // ---------------- game-mode practice (app MCQs) ----------------
        testWidgets('practice start (v0.3.8: one MCQ window — topic box, level, count; no pace/speed)', (t) {
          final e = env(lang);
          return shot(
            t,
            '${lang}_pr_00_start$sfx',
            PracticeStartPage(
              env: e,
              request: PracticeRequest(
                id: 'geo',
                titleHi: 'भूगोल · टॉपिक अभ्यास',
                titleEn: 'Geography · topic practice',
                subtitle: lang == 'en' ? 'Geography · Rivers of India' : 'भूगोल · भारत की नदियाँ',
                questions: [for (final (i, q) in [blankQ, stmt, matchQ].indexed) PracticeQuestion(id: q.id, answer: q.answer, textHi: q.textHi, textEn: q.textEn, optionsHi: q.optionsHi, optionsEn: q.optionsEn, explanationHi: q.explanationHi, explanationEn: q.explanationEn, qtype: q.qtype, ml: q.ml, mle: q.mle, level: i + 1)],
              ),
            ),
            size,
          );
        });
        testWidgets('question rain (blank + time chip)', (t) {
          final e = env(lang);
          return shot(
            t,
            '${lang}_pr_01_rain$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: practiceCfg(lang),
              debug: DrillDebug(item: blankQ.toDrillItem(lang)!, t: 0.3),
            ),
            size,
          );
        });
        testWidgets('static arena (statements, wrong + explanation)', (t) {
          final e = env(lang);
          return shot(
            t,
            '${lang}_pr_02_arena$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: practiceCfg(lang),
              debug: DrillDebug(item: stmt.toDrillItem(lang)!, t: 0.5, phase: 'wrong', picked: 0),
            ),
            size,
          );
        });
        testWidgets('match board (spare slot)', (t) {
          final e = env(lang);
          return shot(
            t,
            '${lang}_pr_03_match$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: practiceCfg(lang),
              debug: DrillDebug(item: matchQ.toDrillItem(lang)!, t: 0.2, matchOrder: const [0, 2, 3, 1, 4]),
            ),
            size,
          );
        });
        testWidgets('match board checked (partial)', (t) {
          final e = env(lang);
          return shot(
            t,
            '${lang}_pr_04_match_checked$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: practiceCfg(lang),
              debug: DrillDebug(item: matchQ.toDrillItem(lang)!, t: 0.6, phase: 'wrong', matchOrder: const [2, 3, 1, 0, 4], matchChecked: true),
            ),
            size,
          );
        });
        testWidgets('round result (redemption first, exam pace)', (t) {
          final e = env(lang);
          return shot(
            t,
            '${lang}_pr_05_result$sfx',
            DrillPlayPage(
              env: e,
              source: BuiltinDrills.tables,
              config: practiceCfg(lang),
              debug: DrillDebug(item: blankQ.toDrillItem(lang)!, phase: 'over', run: resultRun()),
            ),
            size,
          );
        });
      });
    }
  }
}
