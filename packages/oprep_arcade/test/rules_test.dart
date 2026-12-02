import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_arcade/oprep_arcade.dart';

void main() {
  group('catalog', () {
    test('const table: kinds, unlocks and energy as specified', () {
      final g = {for (final e in kArcadeCatalog) e.id: e};
      expect(g.length, 9);
      for (final id in [ArcadeGames.wordRain, ArcadeGames.mathRain, ArcadeGames.fastFire]) {
        expect(g[id]!.kind, ArcadeKind.learning);
        expect(g[id]!.alwaysOpen, isTrue, reason: 'studying is never blocked');
        expect(g[id]!.unlockPrice, 0);
        expect(ArcadeRules.energyCost(g[id]!, ArcadePlayMode.practice, isPro: false, trialAllFree: false), 0);
        final gate = ArcadeRules.gate(g[id]!, level: WarriorLevel.bronze, spendable: 0, unlocked: const {}, funMinutesUsed: 99, funCapMinutes: 10);
        expect(gate.state, GateState.playable);
      }
      for (final id in [ArcadeGames.mathGym, ArcadeGames.sentenceBuilder, ArcadeGames.vocabBuilder]) {
        expect(g[id]!.kind, ArcadeKind.learning);
        expect(g[id]!.energyLearn, 5);
        expect(g[id]!.energyPractice, 5);
        expect(g[id]!.energyTest, 10);
        expect(g[id]!.unlockLevel, WarriorLevel.bronze);
        expect(g[id]!.unlockPrice, 150);
      }
      expect(g[ArcadeGames.mathDash]!.kind, ArcadeKind.fun);
      expect((g[ArcadeGames.mathDash]!.unlockLevel, g[ArcadeGames.mathDash]!.unlockPrice, g[ArcadeGames.mathDash]!.energyPlay), (WarriorLevel.silver, 300, 15));
      expect((g[ArcadeGames.mathGrid]!.unlockLevel, g[ArcadeGames.mathGrid]!.unlockPrice, g[ArcadeGames.mathGrid]!.energyPlay), (WarriorLevel.silver, 300, 10));
      expect(
        (g[ArcadeGames.monsterBattle]!.unlockLevel, g[ArcadeGames.monsterBattle]!.unlockPrice, g[ArcadeGames.monsterBattle]!.energyPlay),
        (WarriorLevel.gold, 600, 20),
      );
      expect(g.values.where((e) => e.isFun).length, 3);
    });

    test('fun-time constants', () {
      expect(ArcadeTimeRules.freeBaseMinutes, 10);
      expect(ArcadeTimeRules.bonusStepMinutes, 5);
      expect(ArcadeTimeRules.studyMinutesPerBonus, 30);
      expect(ArcadeTimeRules.freeMaxMinutes, 30);
      expect(ArcadeTimeRules.proMinutes, 60);
    });
  });

  group('time caps', () {
    test('free: 10 + earned bonus, never above 30; Pro: 60', () {
      expect(ArcadeRules.funCapMinutes(isPro: false), 10);
      expect(ArcadeRules.funCapMinutes(isPro: false, bonusMinutes: 5), 15);
      expect(ArcadeRules.funCapMinutes(isPro: false, bonusMinutes: 40), 30);
      expect(ArcadeRules.funCapMinutes(isPro: true), 60);
      expect(ArcadeRules.funCapMinutes(isPro: true, bonusMinutes: 20), 60);
      expect(ArcadeRules.funCapMinutes(isPro: false, baseMinutes: 15, bonusMinutes: 5), 20);
    });
    test('+5 per 30 study minutes or per mission item, capped', () {
      expect(ArcadeRules.bonusMinutesFor(studyMinutes: 29, missionItemsDone: 0), 0);
      expect(ArcadeRules.bonusMinutesFor(studyMinutes: 30, missionItemsDone: 0), 5);
      expect(ArcadeRules.bonusMinutesFor(studyMinutes: 65, missionItemsDone: 1), 15);
      expect(ArcadeRules.bonusMinutesFor(studyMinutes: 300, missionItemsDone: 5), 20);
    });
  });

  group('gate', () {
    GameGate gate(
      String id, {
      WarriorLevel level = WarriorLevel.gold,
      int coins = 1000,
      Set<String> unlocked = const {},
      int used = 0,
      int cap = 10,
      bool pro = false,
      bool trial = false,
    }) => ArcadeRules.gate(
      arcadeGame(id),
      level: level,
      spendable: coins,
      unlocked: unlocked,
      funMinutesUsed: used,
      funCapMinutes: cap,
      isPro: pro,
      trialAllFree: trial,
    );

    test('locked by level, then coins to unlock, then can unlock', () {
      expect(gate(ArcadeGames.monsterBattle, level: WarriorLevel.silver).state, GateState.lockedLevel);
      final g = gate(ArcadeGames.monsterBattle, coins: 450);
      expect(g.state, GateState.needCoinsToUnlock);
      expect(g.coinsShort, 150);
      expect(gate(ArcadeGames.monsterBattle).state, GateState.canUnlock);
      expect(gate(ArcadeGames.monsterBattle).unlockCost, 600);
    });

    test('unlocked: playable, not enough coins, time cap (fun only)', () {
      const u = {ArcadeGames.mathDash, ArcadeGames.mathGym};
      expect(gate(ArcadeGames.mathDash, unlocked: u).state, GateState.playable);
      expect(gate(ArcadeGames.mathDash, unlocked: u).playCost, 15);
      final low = gate(ArcadeGames.mathDash, unlocked: u, coins: 4);
      expect(low.state, GateState.needCoinsToPlay);
      expect(low.coinsShort, 11);
      expect(gate(ArcadeGames.mathDash, unlocked: u, used: 10, cap: 10).state, GateState.timeCap);
      expect(gate(ArcadeGames.mathGym, unlocked: u, used: 999, cap: 10).state, GateState.playable, reason: 'learning games are never capped');
      expect(gate(ArcadeGames.mathGym, unlocked: u).playCost, 5);
    });

    test('Pro and trialAllFree: everything costs 0 coins; caps still apply to fun games', () {
      const u = {ArcadeGames.mathDash};
      for (final (pro, trial) in [(true, false), (false, true)]) {
        expect(gate(ArcadeGames.mathDash, unlocked: u, coins: 0, pro: pro, trial: trial).state, GateState.playable);
        expect(gate(ArcadeGames.mathDash, unlocked: u, coins: 0, pro: pro, trial: trial).playCost, 0);
        expect(gate(ArcadeGames.monsterBattle, coins: 0, pro: pro, trial: trial).state, GateState.canUnlock);
        expect(gate(ArcadeGames.monsterBattle, coins: 0, pro: pro, trial: trial).unlockCost, 0);
        expect(
          gate(ArcadeGames.monsterBattle, level: WarriorLevel.bronze, pro: pro, trial: trial).state,
          GateState.lockedLevel,
          reason: 'unlock levels stay',
        );
        expect(gate(ArcadeGames.mathDash, unlocked: u, used: 60, cap: 60, pro: pro, trial: trial).state, GateState.timeCap);
      }
      for (final m in ArcadePlayMode.values) {
        expect(ArcadeRules.energyCost(arcadeGame(ArcadeGames.vocabBuilder), m, isPro: true, trialAllFree: false), 0);
      }
    });

    test('mission mode is free for learning games only', () {
      expect(ArcadeRules.energyCost(arcadeGame(ArcadeGames.mathGym), ArcadePlayMode.test, isPro: false, trialAllFree: false, mission: true), 0);
      expect(ArcadeRules.energyCost(arcadeGame(ArcadeGames.mathGym), ArcadePlayMode.test, isPro: false, trialAllFree: false), 10);
      expect(ArcadeRules.energyCost(arcadeGame(ArcadeGames.mathDash), ArcadePlayMode.play, isPro: false, trialAllFree: false, mission: true), 15);
    });
  });
}
