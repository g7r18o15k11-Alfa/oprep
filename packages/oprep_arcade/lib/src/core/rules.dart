import 'dart:math' as math;

import 'package:oprep_avatar/oprep_avatar.dart' show WarriorLevel;

import 'catalog.dart';

/// Card / start-button state for one game.
enum GateState {
  /// Level too low for the unlock.
  lockedLevel,

  /// Level ok, not unlocked yet, enough coins (or free) → can unlock now.
  canUnlock,

  /// Level ok, not unlocked yet, not enough coins.
  needCoinsToUnlock,

  /// Unlocked fun game, but today's fun time is used up.
  timeCap,

  /// Unlocked, but not enough coins for one play / the cheapest mode.
  needCoinsToPlay,

  /// Ready.
  playable,
}

class GameGate {
  const GameGate({required this.state, required this.unlockCost, required this.playCost, this.coinsShort = 0});
  final GateState state;

  /// Coins the unlock costs now (0 for Pro / trial).
  final int unlockCost;

  /// Coins one play (fun) or the cheapest mode (learning) costs now (0 for Pro / trial / mission).
  final int playCost;

  /// Coins still needed (needCoins* states).
  final int coinsShort;

  bool get isUnlocked => state == GateState.playable || state == GateState.timeCap || state == GateState.needCoinsToPlay;
  bool get canStart => state == GateState.playable;
}

/// Hub rules in one pure, tested place.
///
/// * Unlock: the level must reach `unlockLevel`; then a one-time coin price (waived for Pro
///   and during `trialAllFree`).
/// * Energy per mode from [kArcadeCatalog]; 0 for Pro, `trialAllFree`, and mission mode.
/// * Fun games: daily cap ([funCapMinutes]); learning games: never capped.
class ArcadeRules {
  ArcadeRules._();

  static bool isFree({required bool isPro, required bool trialAllFree, bool mission = false}) => isPro || trialAllFree || mission;

  static int energyCost(ArcadeGameInfo g, ArcadePlayMode mode, {required bool isPro, required bool trialAllFree, bool mission = false}) =>
      isFree(isPro: isPro, trialAllFree: trialAllFree, mission: mission && g.isLearning) ? 0 : g.energyFor(mode);

  static int unlockCost(ArcadeGameInfo g, {required bool isPro, required bool trialAllFree}) => isPro || trialAllFree ? 0 : g.unlockPrice;

  /// Bonus fun minutes a FREE student has earned today: +5 per 30 study minutes or per
  /// completed mission item, so that base + bonus never exceeds 30.
  static int bonusMinutesFor({required int studyMinutes, required int missionItemsDone}) {
    final steps = studyMinutes ~/ ArcadeTimeRules.studyMinutesPerBonus + missionItemsDone;
    return math.min(steps * ArcadeTimeRules.bonusStepMinutes, ArcadeTimeRules.freeMaxMinutes - ArcadeTimeRules.freeBaseMinutes);
  }

  /// Today's fun-game cap. [baseMinutes] defaults to 10 (free) / 60 (Pro); free students add
  /// [bonusMinutes] up to the 30-minute ceiling.
  static int funCapMinutes({required bool isPro, int? baseMinutes, int bonusMinutes = 0}) {
    if (isPro) return baseMinutes ?? ArcadeTimeRules.proMinutes;
    final base = baseMinutes ?? ArcadeTimeRules.freeBaseMinutes;
    return math.min(base + math.max(0, bonusMinutes), math.max(base, ArcadeTimeRules.freeMaxMinutes));
  }

  static GameGate gate(
    ArcadeGameInfo g, {
    required WarriorLevel level,
    required int spendable,
    required Set<String> unlocked,
    required int funMinutesUsed,
    required int funCapMinutes,
    bool isPro = false,
    bool trialAllFree = false,
  }) {
    if (g.alwaysOpen) return const GameGate(state: GateState.playable, unlockCost: 0, playCost: 0);
    final uCost = unlockCost(g, isPro: isPro, trialAllFree: trialAllFree);
    final cheapest = g.isFun ? ArcadePlayMode.play : ArcadePlayMode.learn;
    final pCost = energyCost(g, cheapest, isPro: isPro, trialAllFree: trialAllFree);
    if (!unlocked.contains(g.id)) {
      if (level.index < g.unlockLevel.index) {
        return GameGate(state: GateState.lockedLevel, unlockCost: uCost, playCost: pCost);
      }
      if (spendable < uCost) {
        return GameGate(state: GateState.needCoinsToUnlock, unlockCost: uCost, playCost: pCost, coinsShort: uCost - spendable);
      }
      return GameGate(state: GateState.canUnlock, unlockCost: uCost, playCost: pCost);
    }
    if (g.isFun && funMinutesUsed >= funCapMinutes) {
      return GameGate(state: GateState.timeCap, unlockCost: uCost, playCost: pCost);
    }
    if (spendable < pCost) {
      return GameGate(state: GateState.needCoinsToPlay, unlockCost: uCost, playCost: pCost, coinsShort: pCost - spendable);
    }
    return GameGate(state: GateState.playable, unlockCost: uCost, playCost: pCost);
  }
}
