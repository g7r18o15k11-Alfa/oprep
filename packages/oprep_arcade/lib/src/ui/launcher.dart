import 'package:material_ui/material_ui.dart';
import 'package:oprep_avatar/oprep_avatar.dart' show WarriorLevel;

import '../audio/arcade_sound.dart';
import '../core/catalog.dart';
import '../core/hooks.dart';
import '../core/mission.dart';
import '../core/models.dart';
import '../core/progress.dart';
import '../core/rules.dart';
import '../games/course.dart';
import '../games/fast_fire.dart';
import '../games/math_dash.dart';
import '../games/math_grid.dart';
import '../games/math_gym.dart';
import '../games/monster_battle.dart';
import '../games/sentence_builder.dart';
import '../games/vocab_builder.dart';
import 'env.dart';
import 'theme.dart';

/// Everything needed to open a game outside (or from) the hub.
class ArcadeConfig {
  const ArcadeConfig({
    required this.lang,
    required this.level,
    required this.spendableCoins,
    required this.progress,
    required this.onStartPlay,
    required this.onResult,
    this.onProgress,
    this.onNeedMore,
    this.questionSource,
    this.equipped = const {},
    this.avatarLevel,
    this.isPro = false,
    this.trialAllFree = false,
    this.funSecondsLeft,
    this.sound,
    this.now,
    this.seed,
    this.haptics = true,
    this.hooks = const ArcadeStudyHooks(),
  });

  /// Speech, mistake diary, mastery, host decks, exam pace, power-ups (see INTEGRATION_v2.md).
  final ArcadeStudyHooks hooks;

  final String lang;
  final WarriorLevel level;
  final int spendableCoins;
  final ArcadeProgress progress;
  final void Function(ArcadeProgress progress)? onProgress;
  final Future<bool> Function(String gameId, int energyCost) onStartPlay;
  final void Function(String gameId, ArcadeResult result) onResult;
  final void Function(ArcadeNeed need)? onNeedMore;
  final ArcadeQuestionSource? questionSource;
  final Set<String> equipped;
  final WarriorLevel? avatarLevel;
  final bool isPro;
  final bool trialAllFree;

  /// Fun-game seconds left today (null = no cap).
  final int? funSecondsLeft;
  final ArcadeSound? sound;
  final DateTime? now;
  final int? seed;
  final bool haptics;
}

/// Opens arcade games as full-screen routes.
class ArcadeLauncher {
  ArcadeLauncher._();

  /// Builds the environment a game screen runs in (energy, mission, progress plumbing).
  static ArcadeEnv makeEnv(String gameId, ArcadeConfig c, {ArcadeMissionTask? mission}) {
    final info = arcadeGame(gameId);
    var wallet = c.spendableCoins;
    final work = c.progress.copy();
    late final ArcadeEnv env;
    env = ArcadeEnv(
      gameId: gameId,
      lang: c.lang,
      progress: work,
      onProgress: c.onProgress,
      warriorLevel: c.avatarLevel ?? c.level,
      equipped: c.equipped,
      questionSource: c.questionSource,
      sound: c.sound,
      funSecondsLeft: info.isFun ? c.funSecondsLeft : null,
      missionTask: mission,
      now: c.now,
      seed: c.seed,
      haptics: c.haptics,
      previousBest: c.progress.best[gameId] ?? 0,
      chargePreview: (m) => ArcadeRules.energyCost(info, m, isPro: c.isPro, trialAllFree: c.trialAllFree),
      chargeHook: (m) async {
        final cost = ArcadeRules.energyCost(info, m, isPro: c.isPro, trialAllFree: c.trialAllFree);
        if (cost == 0 && info.isLearning) return true;
        if (wallet < cost) {
          c.onNeedMore?.call(ArcadeNeed(reason: ArcadeNeedReason.coins, gameId: gameId, coinsShort: cost - wallet));
          return false;
        }
        final ok = await c.onStartPlay(gameId, cost);
        if (ok) wallet -= cost;
        return ok;
      },
      onResult: (r) => c.onResult(gameId, r),
      hooks: c.hooks,
    );
    return env;
  }

  static Widget screenFor(ArcadeEnv env) => switch (env.gameId) {
    ArcadeGames.mathGym => MathGymScreen(env: env),
    ArcadeGames.sentenceBuilder => SentenceBuilderScreen(env: env),
    ArcadeGames.vocabBuilder => VocabBuilderScreen(env: env),
    ArcadeGames.mathDash => MathDashScreen(env: env),
    ArcadeGames.mathGrid => MathGridScreen(env: env),
    ArcadeGames.wordRain => WordRainScreen(env: env),
    ArcadeGames.mathRain => MathRainScreen(env: env),
    ArcadeGames.fastFire => FastFireScreen(env: env),
    _ => MonsterBattleScreen(env: env),
  };

  static Route<void> _route(ArcadeEnv env) => MaterialPageRoute<void>(
    builder: (ctx) => Theme(data: Theme.of(ctx).brightness == Brightness.dark ? Theme.of(ctx) : arcadeTheme(), child: screenFor(env)),
  );

  /// Opens [gameId]. Fun games spend one play's energy first and respect the daily cap.
  /// Returns after the student leaves the game.
  static Future<void> open(BuildContext context, String gameId, ArcadeConfig c) async {
    final info = arcadeGame(gameId);
    final env = makeEnv(gameId, c);
    if (info.isFun) {
      if ((c.funSecondsLeft ?? 1) <= 0) {
        c.onNeedMore?.call(ArcadeNeed(reason: ArcadeNeedReason.timeCap, gameId: gameId));
        return;
      }
      if (!await env.charge(ArcadePlayMode.play)) return;
    }
    if (!context.mounted) return;
    await Navigator.of(context).push(_route(env));
    env.dispose();
    if (env.timeUp) c.onNeedMore?.call(ArcadeNeed(reason: ArcadeNeedReason.timeCap, gameId: gameId));
  }

  /// Starts a FREE mission session of a learning game (one level test or 10 active minutes).
  /// The result reports `missionDone: true` when the rule was met. Plays after that follow
  /// the normal energy table.
  static Future<void> openMission(BuildContext context, ArcadeMissionTask task, ArcadeConfig c) async {
    final env = makeEnv(task.gameId, c, mission: task);
    await Navigator.of(context).push(_route(env));
    env.dispose();
  }
}
