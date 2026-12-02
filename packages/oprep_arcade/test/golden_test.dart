// Screenshots of the hub and every game in a mid-play state, Hindi and English.
// Regenerate: flutter test --update-goldens test/golden_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
import 'package:oprep_arcade/src/games/math_dash.dart';
import 'package:oprep_arcade/src/games/math_grid.dart';
import 'package:oprep_arcade/src/games/math_gym.dart';
import 'package:oprep_arcade/src/games/monster_battle.dart';
import 'package:oprep_arcade/src/games/sentence_builder.dart';
import 'package:oprep_arcade/src/games/vocab_builder.dart';
import 'package:oprep_arcade/src/ui/shell.dart';

import 'helpers.dart';

Future<void> shot(WidgetTester t, String name, Widget w, {Duration settle = const Duration(milliseconds: 400)}) async {
  phone(t);
  await show(t, w, settle: settle);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  expect(t.takeException(), isNull, reason: 'no overflow / errors in $name');
  await teardownWidget(t);
}

Widget hub(String lang, {bool states = false}) => ArcadeHome(
  lang: lang,
  level: states ? WarriorLevel.silver : WarriorLevel.gold,
  spendableCoins: states ? 120 : 840,
  unlocked: states
      ? {ArcadeGames.mathGym, ArcadeGames.mathDash}
      : {ArcadeGames.mathGym, ArcadeGames.sentenceBuilder, ArcadeGames.mathDash, ArcadeGames.mathGrid},
  playMinutesToday: states ? 15 : 6,
  bonusMinutesEarned: 5,
  trialAllFree: states,
  progress: sampleProgress(),
  missionTask: states ? null : ArcadeMissionTask.forDay(sampleProgress(), testNow),
  onUnlock: (_, _) {},
  onStartPlay: (_, _) async => true,
  onPlayEnded: (_, _) {},
  sound: const SilentArcadeSound(),
  now: testNow,
  haptics: false,
  equipped: const {'headband', 'tactical_jacket'},
);

void main() {
  setUpAll(loadFonts);

  for (final lang in ['hi', 'en']) {
    group(lang, () {
      testWidgets('hub', (t) => shot(t, '${lang}_00_hub', hub(lang)));
      testWidgets('hub states', (t) => shot(t, '${lang}_01_hub_states', hub(lang, states: true)));

      // ---------- Math Gym ----------
      testWidgets('gym map', (t) {
        final env = makeEnv(ArcadeGames.mathGym, lang);
        return shot(t, '${lang}_10_gym_map', MathGymScreen(env: env));
      });
      testWidgets('gym track', (t) => shot(t, '${lang}_11_gym_track', GymTrackPage(env: makeEnv(ArcadeGames.mathGym, lang), track: gymTrack('mul'))));
      testWidgets(
        'gym learn tables',
        (t) => shot(t, '${lang}_12_gym_learn_tables', GymLearnPage(env: makeEnv(ArcadeGames.mathGym, lang), track: gymTrack('mul'), level: 0, initialPage: 5)),
      );
      testWidgets(
        'gym hide & say',
        (t) => shot(t, '${lang}_13_gym_hide_say', GymLearnPage(env: makeEnv(ArcadeGames.mathGym, lang), track: gymTrack('sqcube'), level: 0, initialTab: 2)),
      );
      testWidgets(
        'gym practice hint',
        (t) => shot(
          t,
          '${lang}_14_gym_practice_hint',
          GymRunPage(env: makeEnv(ArcadeGames.mathGym, lang), track: gymTrack('mul'), level: 2, test: false, debugShowHint: true),
        ),
      );
      testWidgets(
        'gym test',
        (t) => shot(
          t,
          '${lang}_15_gym_test',
          GymRunPage(env: makeEnv(ArcadeGames.mathGym, lang), track: gymTrack('mul'), level: 1, test: true),
          settle: const Duration(milliseconds: 1600),
        ),
      );
      testWidgets(
        'gym trick',
        (t) => shot(t, '${lang}_16_gym_trick', GymLearnPage(env: makeEnv(ArcadeGames.mathGym, lang), track: gymTrack('tricks'), level: 4)),
      );
      testWidgets('gym progress', (t) => shot(t, '${lang}_17_gym_progress', GymProgressPage(env: makeEnv(ArcadeGames.mathGym, lang))));
      testWidgets(
        'gym fractions practice answered',
        (t) => shot(
          t,
          '${lang}_18_gym_frac_wrong',
          GymRunPage(env: makeEnv(ArcadeGames.mathGym, lang, seed: 3), track: gymTrack('frac'), level: 2, test: false, debugAnswered: 0),
        ),
      );

      // ---------- Sentence Builder ----------
      testWidgets('sb home', (t) => shot(t, '${lang}_20_sb_levels', SbHome(env: makeEnv(ArcadeGames.sentenceBuilder, lang))));
      testWidgets('sb learn', (t) => shot(t, '${lang}_21_sb_learn', SbLearnPage(env: makeEnv(ArcadeGames.sentenceBuilder, lang), topic: kGrammarTopics[1])));
      testWidgets(
        'sb practice wrong',
        (t) => shot(
          t,
          '${lang}_22_sb_practice_hint',
          SbPlayPage(
            env: makeEnv(ArcadeGames.sentenceBuilder, lang),
            level: 1,
            timed: false,
            items: [kGrammarTopics[1].sentences[1]],
            debugPlaced: const [0, 1, 2, 3, 4, 5, 6],
            debugWrong: true,
          ),
        ),
      );
      testWidgets(
        'sb correct',
        (t) => shot(
          t,
          '${lang}_23_sb_correct',
          SbPlayPage(env: makeEnv(ArcadeGames.sentenceBuilder, lang), level: 2, timed: false, items: [kGrammarTopics[2].sentences[0]], debugCorrect: true),
        ),
      );
      testWidgets(
        'sb timed',
        (t) => shot(
          t,
          '${lang}_24_sb_falling',
          SbPlayPage(
            env: makeEnv(ArcadeGames.sentenceBuilder, lang),
            level: 3,
            timed: true,
            items: [kGrammarTopics[3].sentences[6]],
            debugPlaced: const [2],
            debugFallT: 0.62,
          ),
        ),
      );

      // ---------- Vocab Builder ----------
      testWidgets(
        'vb home',
        (t) => shot(t, '${lang}_30_vb_home', VbHome(env: makeEnv(ArcadeGames.vocabBuilder, lang), initialLang: lang == 'hi' ? 'hi' : 'en')),
      );
      testWidgets(
        'vb learn',
        (t) => shot(
          t,
          '${lang}_31_vb_learn',
          VbLearnPage(env: makeEnv(ArcadeGames.vocabBuilder, lang), track: vocabTrack('en.syn'), level: 0, debugFlipped: true),
        ),
      );
      testWidgets(
        'vb practice',
        (t) => shot(
          t,
          '${lang}_32_vb_match',
          VbPracticePage(
            env: makeEnv(ArcadeGames.vocabBuilder, lang),
            track: vocabTrack(lang == 'hi' ? 'hi.par' : 'en.ant'),
            level: 0,
            debugMatched: const {0},
            debugSelected: 2,
          ),
        ),
      );
      testWidgets(
        'vb test',
        (t) => shot(
          t,
          '${lang}_33_vb_test',
          VbTestPage(env: makeEnv(ArcadeGames.vocabBuilder, lang), track: vocabTrack(lang == 'hi' ? 'hi.muh' : 'en.idm'), level: 0),
          settle: const Duration(milliseconds: 2000),
        ),
      );

      // ---------- fun games ----------
      testWidgets(
        'dash asking',
        (t) => shot(t, '${lang}_40_dash_question', MathDashScreen(env: makeEnv(ArcadeGames.mathDash, lang), debugDistance: 268, debugAsking: true)),
      );
      testWidgets(
        'dash running',
        (t) => shot(t, '${lang}_41_dash_run', MathDashScreen(env: makeEnv(ArcadeGames.mathDash, lang), debugDistance: 515, debugHurdleIn: 7)),
      );
      testWidgets(
        'battle asking',
        (t) => shot(
          t,
          '${lang}_50_battle',
          MonsterBattleScreen(
            env: makeEnv(ArcadeGames.monsterBattle, lang),
            debugStage: 2,
            debugQuestion: const ArcadeQuestion(text: '36 × 25 = ?', options: ['900', '875', '925', '960'], answerIndex: 0),
          ),
        ),
      );
      testWidgets(
        'battle beam',
        (t) => shot(
          t,
          '${lang}_51_battle_beam',
          MonsterBattleScreen(
            env: makeEnv(ArcadeGames.monsterBattle, lang),
            debugStage: 1,
            debugPhase: 'beam',
            debugPicked: 1,
            debugQuestion: ArcadeQuestion(
              text: lang == 'hi' ? 'बिहार की राजधानी कौन-सी है?' : 'What is the capital of Bihar?',
              options: const ['Gaya', 'Patna', 'Bhagalpur', 'Darbhanga'],
              answerIndex: 1,
            ),
          ),
        ),
      );
      testWidgets(
        'battle boss',
        (t) => shot(
          t,
          '${lang}_52_battle_boss_wrong',
          MonsterBattleScreen(
            env: makeEnv(ArcadeGames.monsterBattle, lang),
            debugStage: 7,
            debugPicked: 3,
            debugQuestion: const ArcadeQuestion(
              text: '15% of 240 = ?',
              options: ['36', '32', '24', '40'],
              answerIndex: 0,
              explanation: '10% = 24, 5% = 12 → 36',
            ),
          ),
        ),
      );
      testWidgets(
        'grid 6x6',
        (t) => shot(t, '${lang}_60_grid6', MathGridScreen(env: makeEnv(ArcadeGames.mathGrid, lang), debugSize: 6, debugFill: 15, debugNotes: true)),
      );
      testWidgets(
        'grid 4x4',
        (t) => shot(t, '${lang}_61_grid4', MathGridScreen(env: makeEnv(ArcadeGames.mathGrid, lang, seed: 2), debugSize: 4, debugFill: 7)),
      );
      testWidgets('grid picker', (t) => shot(t, '${lang}_62_grid_picker', MathGridScreen(env: makeEnv(ArcadeGames.mathGrid, lang))));
      testWidgets('how to', (t) {
        final env = makeEnv(ArcadeGames.mathDash, lang, progress: sampleProgress(howToSeen: false));
        return shot(t, '${lang}_70_howto', MathDashScreen(env: env, debugDistance: 40));
      });
      testWidgets('result', (t) async {
        phone(t);
        final env = makeEnv(ArcadeGames.mathDash, lang);
        await show(t, MathDashScreen(env: env, debugDistance: 300, debugAsking: true));
        // answer wrong twice → hearts 2 → 0
        for (var i = 0; i < 2; i++) {
          final st = t.state(find.byType(MathDashScreen)) as dynamic;
          final q = st.debugQuestion();
          await t.tap(find.text(q.options[(q.answerIndex + 1) % 4].show(lang) as String).first);
          await t.pump(const Duration(milliseconds: 1500));
          await t.pump(const Duration(milliseconds: 800));
          if (i == 0) st.debugAsk();
          await t.pump(const Duration(milliseconds: 100));
        }
        await t.pump(const Duration(milliseconds: 300));
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${lang}_71_result.png'));
        expect(GameShell, isNotNull);
        await teardownWidget(t);
      });
    });
  }
}
