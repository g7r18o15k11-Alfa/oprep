import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_avatar/oprep_avatar.dart';

void main() {
  group('LevelSystem', () {
    test('table is ordered, starts at 0 and has 8 levels', () {
      expect(kLevelTable.length, 8);
      expect(kLevelTable.first.minTotalEarned, 0);
      for (var i = 0; i < kLevelTable.length; i++) {
        expect(kLevelTable[i].level, WarriorLevel.values[i]);
        if (i > 0) expect(kLevelTable[i].minTotalEarned, greaterThan(kLevelTable[i - 1].minTotalEarned));
      }
      expect(kLevelTable.last.nameEn, 'OP Legend');
    });

    test('coin economy constants', () {
      expect(LevelSystem.coinsPer5Min * 12, LevelSystem.coinsPerStudyHour);
      expect(LevelSystem.info(WarriorLevel.silver).studyHours, 5);
      expect(LevelSystem.info(WarriorLevel.opLegend).studyHours, 300);
    });

    test('levelFor boundaries', () {
      expect(LevelSystem.levelFor(0), WarriorLevel.bronze);
      expect(LevelSystem.levelFor(-50), WarriorLevel.bronze);
      expect(LevelSystem.levelFor(599), WarriorLevel.bronze);
      expect(LevelSystem.levelFor(600), WarriorLevel.silver);
      expect(LevelSystem.levelFor(1800), WarriorLevel.gold);
      expect(LevelSystem.levelFor(4199), WarriorLevel.gold);
      expect(LevelSystem.levelFor(4200), WarriorLevel.platinum);
      expect(LevelSystem.levelFor(8400), WarriorLevel.diamond);
      expect(LevelSystem.levelFor(15000), WarriorLevel.master);
      expect(LevelSystem.levelFor(24000), WarriorLevel.grandmaster);
      expect(LevelSystem.levelFor(35999), WarriorLevel.grandmaster);
      expect(LevelSystem.levelFor(36000), WarriorLevel.opLegend);
      expect(LevelSystem.levelFor(9999999), WarriorLevel.opLegend);
    });

    test('progress to next level', () {
      final p = LevelSystem.progress(1000);
      expect(p.level, WarriorLevel.silver);
      expect(p.next, WarriorLevel.gold);
      expect(p.coinsIntoLevel, 400);
      expect(p.coinsForLevel, 1200);
      expect(p.coinsToNext, 800);
      expect(p.fraction, closeTo(1 / 3, 1e-9));
      expect(p.isMax, isFalse);
    });

    test('legend stars and medals after OP Legend', () {
      expect(LevelSystem.legendStars(35999), 0);
      expect(LevelSystem.legendStars(36000), 0);
      expect(LevelSystem.legendStars(41999), 0);
      expect(LevelSystem.legendStars(42000), 1);
      expect(LevelSystem.legendStars(36000 + 6000 * 7), 7);
      expect(LevelSystem.medalCount(0), 1);
      expect(LevelSystem.medalCount(2), 3);
      expect(LevelSystem.medalCount(40), LevelSystem.maxMedals);
      final p = LevelSystem.progress(45000);
      expect(p.isMax, isTrue);
      expect(p.next, isNull);
      expect(p.legendStars, 1);
      expect(p.coinsIntoLevel, 3000);
      expect(p.coinsToNext, 3000);
    });

    test('didLevelUp and coinsUntil', () {
      expect(LevelSystem.didLevelUp(590, 600), isTrue);
      expect(LevelSystem.didLevelUp(600, 610), isFalse);
      expect(LevelSystem.didLevelUp(500, 5000), isTrue);
      expect(LevelSystem.coinsUntil(WarriorLevel.gold, 1000), 800);
      expect(LevelSystem.coinsUntil(WarriorLevel.gold, 5000), 0);
    });
  });

  group('ShopCatalog', () {
    test('ids unique; every level has at least one item; prices positive', () {
      final ids = ShopCatalog.items.map((i) => i.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final l in WarriorLevel.values) {
        expect(ShopCatalog.itemsForLevel(l), isNotEmpty, reason: '$l');
      }
      for (final i in ShopCatalog.items) {
        expect(i.price, greaterThan(0));
        expect(i.nameHi, isNotEmpty);
        expect(i.nameEn, isNotEmpty);
      }
    });

    test('a level\'s gear is affordable before the next level (study-only coins)', () {
      for (var i = 0; i < WarriorLevel.values.length - 1; i++) {
        final l = WarriorLevel.values[i];
        final gap = LevelSystem.info(WarriorLevel.values[i + 1]).minTotalEarned - LevelSystem.info(l).minTotalEarned;
        final cost = ShopCatalog.itemsForLevel(l).fold<int>(0, (a, it) => a + it.price);
        expect(cost, lessThanOrEqualTo(gap), reason: '$l gear $cost > gap $gap');
      }
    });

    test('director\'s gear order is kept', () {
      WarriorLevel lv(String id) => ShopCatalog.item(id)!.unlockLevel;
      expect(lv(ShopCatalog.headband), WarriorLevel.bronze);
      expect(lv(ShopCatalog.tacticalJacket), WarriorLevel.silver);
      expect(lv(ShopCatalog.gloves), WarriorLevel.silver);
      expect(lv(ShopCatalog.lightArmour), WarriorLevel.gold);
      expect(lv(ShopCatalog.fullArmour), WarriorLevel.platinum);
      expect(lv(ShopCatalog.helmet), WarriorLevel.platinum);
      expect(lv(ShopCatalog.glowArmour), WarriorLevel.diamond);
      expect(lv(ShopCatalog.shield), WarriorLevel.diamond);
      expect(lv(ShopCatalog.cape), WarriorLevel.master);
      expect(lv(ShopCatalog.shoulderGlow), WarriorLevel.master);
      expect(lv(ShopCatalog.jetpackWings), WarriorLevel.grandmaster);
      expect(lv(ShopCatalog.aura), WarriorLevel.opLegend);
      expect(lv(ShopCatalog.crown), WarriorLevel.opLegend);
      expect(lv(ShopCatalog.medals), WarriorLevel.opLegend);
    });

    test('unlock + buy rules', () {
      final jacket = ShopCatalog.item(ShopCatalog.tacticalJacket)!;
      expect(ShopCatalog.checkBuy(jacket, totalEarned: 599, spendable: 5000, owned: {}), BuyState.locked);
      expect(ShopCatalog.checkBuy(jacket, totalEarned: 600, spendable: 499, owned: {}), BuyState.notEnoughCoins);
      expect(ShopCatalog.checkBuy(jacket, totalEarned: 600, spendable: 500, owned: {}), BuyState.canBuy);
      expect(ShopCatalog.checkBuy(jacket, totalEarned: 600, spendable: 500, owned: {jacket.id}), BuyState.owned);
      expect(ShopCatalog.coinsShort(500, 380), 120);
      expect(ShopCatalog.coinsShort(500, 900), 0);
    });

    test('spending never lowers the level', () {
      // Level comes only from totalEarned; spendable is separate.
      expect(LevelSystem.levelFor(2000), WarriorLevel.gold);
      final armour = ShopCatalog.item(ShopCatalog.lightArmour)!;
      expect(ShopCatalog.checkBuy(armour, totalEarned: 2000, spendable: 0, owned: {}), BuyState.notEnoughCoins);
    });

    test('equip replaces item in same slot; sanitize drops unowned', () {
      var eq = <String>{ShopCatalog.toyBlaster, ShopCatalog.headband};
      eq = ShopCatalog.equip(eq, ShopCatalog.goldBlaster);
      expect(eq, {ShopCatalog.goldBlaster, ShopCatalog.headband});
      eq = ShopCatalog.equip(eq, ShopCatalog.helmet);
      expect(eq, {ShopCatalog.goldBlaster, ShopCatalog.helmet});
      eq = ShopCatalog.equip(eq, ShopCatalog.cape);
      eq = ShopCatalog.equip(eq, ShopCatalog.jetpackWings);
      expect(eq.contains(ShopCatalog.cape), isFalse);
      expect(ShopCatalog.unequip(eq, ShopCatalog.helmet).contains(ShopCatalog.helmet), isFalse);
      final clean = ShopCatalog.sanitize({'nope', ShopCatalog.helmet, ShopCatalog.headband, ShopCatalog.crown},
          owned: {ShopCatalog.helmet, ShopCatalog.headband});
      expect(clean.length, 1);
      expect(clean.contains(ShopCatalog.crown), isFalse);
    });

    test('bestLoadout uses one item per slot', () {
      for (final l in WarriorLevel.values) {
        final set = ShopCatalog.bestLoadout(l);
        final slots = set.map((id) => ShopCatalog.item(id)!.slot).toList();
        expect(slots.toSet().length, slots.length);
        for (final id in set) {
          expect(ShopCatalog.item(id)!.unlockLevel.index, lessThanOrEqualTo(l.index));
        }
      }
      expect(ShopCatalog.bestLoadout(WarriorLevel.bronze), {ShopCatalog.headband, ShopCatalog.toyBlaster});
    });

    test('newlyUnlocked and nudge', () {
      final n = ShopCatalog.newlyUnlocked(WarriorLevel.bronze, WarriorLevel.gold).map((e) => e.id).toSet();
      expect(n, {ShopCatalog.tacticalJacket, ShopCatalog.gloves, ShopCatalog.lightArmour, ShopCatalog.goldBlaster});
      final nudge = ShopCatalog.nudge(totalEarned: 100, spendable: 30, owned: {});
      expect(nudge!.item.id, ShopCatalog.headband);
      expect(nudge.coinsShort, 120);
      expect(const AvatarStrings('hi').nudgeText(totalEarned: 100, spendable: 30, owned: {}), 'बस 120 सिक्के और — फिर योद्धा पट्टा आपका!');
      expect(const AvatarStrings('en').nudgeText(totalEarned: 100, spendable: 200, owned: {}), 'You can buy the Warrior Headband now!');
      expect(
          ShopCatalog.nudge(totalEarned: 100, spendable: 0, owned: {ShopCatalog.headband, ShopCatalog.toyBlaster}), isNull);
    });
  });

  group('Power-ups', () {
    test('never allowed in mocks or PYQ papers', () {
      for (final p in ShopCatalog.powerUps) {
        expect(p.isAllowedIn(PlayMode.practice), isTrue);
        expect(p.isAllowedIn(PlayMode.battle), isTrue);
        expect(p.isAllowedIn(PlayMode.mock), isFalse);
        expect(p.isAllowedIn(PlayMode.pyq), isFalse);
      }
      expect(ShopCatalog.powerUps.map((p) => p.id).toSet(),
          {ShopCatalog.streakShield, ShopCatalog.coins2x, ShopCatalog.fiftyFifty, ShopCatalog.hint, ShopCatalog.timeFreeze, ShopCatalog.comboShield});
      // सिक्के सिर्फ़ पढ़ाई से — हर पावर-अप की कीमत सिक्कों में (कोई पैसे वाली चीज़ नहीं)
      for (final p in ShopCatalog.powerUps) {
        expect(p.price, greaterThan(0));
      }
    });

    test('buy rules incl. max held', () {
      final shield = ShopCatalog.powerUp(ShopCatalog.streakShield)!;
      expect(shield.price, 200); // निदेशक: स्ट्रीक कवच = 200 पढ़ाई-सिक्के
      expect(ShopCatalog.checkBuyPowerUp(shield, totalEarned: 0, spendable: 199), BuyState.notEnoughCoins);
      expect(ShopCatalog.checkBuyPowerUp(shield, totalEarned: 0, spendable: 500, count: 0), BuyState.canBuy);
      expect(ShopCatalog.checkBuyPowerUp(shield, totalEarned: 0, spendable: 500, count: 2), BuyState.maxOwned);
      expect(ShopCatalog.checkBuyPowerUp(shield, totalEarned: 0, spendable: 10), BuyState.notEnoughCoins);
      final x2 = ShopCatalog.powerUp(ShopCatalog.coins2x)!;
      expect(ShopCatalog.checkBuyPowerUp(x2, totalEarned: 100, spendable: 500), BuyState.locked);
    });
  });

  group('Strings + format', () {
    test('both languages have every key', () {
      const hi = AvatarStrings('hi'), en = AvatarStrings('en');
      for (final k in ['shop_title', 'just_more', 'pu_rule', 'level_up', 'coins_note', 'locked_at']) {
        expect(hi.t(k), isNot(k));
        expect(en.t(k), isNot(k));
        expect(hi.t(k), isNot(en.t(k)));
      }
      expect(hi.f('just_more', {'n': 40}), 'बस 40 सिक्के और!');
    });

    test('Indian grouping', () {
      expect(formatCoins(0), '0');
      expect(formatCoins(999), '999');
      expect(formatCoins(36000), '36,000');
      expect(formatCoins(125000), '1,25,000');
      expect(formatCoins(12345678), '1,23,45,678');
    });
  });
}
