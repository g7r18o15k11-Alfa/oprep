import 'levels.dart';

/// Where an item is worn. Only one item per slot can be equipped at a time.
enum GearSlot { head, crown, body, hands, weapon, offhand, back, shoulders, chest, effect }

/// A wearable avatar item. Unlocked by level, bought with spendable coins.
class ShopItem {
  const ShopItem({
    required this.id,
    required this.slot,
    required this.unlockLevel,
    required this.price,
    required this.nameHi,
    required this.nameEn,
    required this.descHi,
    required this.descEn,
  });

  final String id;
  final GearSlot slot;
  final WarriorLevel unlockLevel;
  final int price;
  final String nameHi;
  final String nameEn;
  final String descHi;
  final String descEn;

  String name(String lang) => lang == 'en' ? nameEn : nameHi;
  String desc(String lang) => lang == 'en' ? descEn : descHi;
}

/// Where a power-up may be used. Power-ups are NEVER allowed in mocks or PYQ papers.
enum PlayMode { practice, battle, mock, pyq }

/// A one-time consumable. The package only describes it; the host app applies the effect.
class PowerUp {
  const PowerUp({
    required this.id,
    required this.price,
    required this.unlockLevel,
    required this.maxOwned,
    required this.nameHi,
    required this.nameEn,
    required this.descHi,
    required this.descEn,
  });

  final String id;
  final int price;
  final WarriorLevel unlockLevel;

  /// Most a student may hold at once (host enforces; the shop disables "buy" at the cap).
  final int maxOwned;
  final String nameHi;
  final String nameEn;
  final String descHi;
  final String descEn;

  String name(String lang) => lang == 'en' ? nameEn : nameHi;
  String desc(String lang) => lang == 'en' ? descEn : descHi;

  /// Practice and battles only — never weekly mocks or PYQ papers.
  static const allowedModes = {PlayMode.practice, PlayMode.battle};

  bool isAllowedIn(PlayMode mode) => allowedModes.contains(mode);
}

/// Result of a purchase check.
enum BuyState { canBuy, locked, owned, notEnoughCoins, maxOwned }

/// "बस X सिक्के और!" nudge for the home screen.
class ShopNudge {
  const ShopNudge({required this.item, required this.coinsShort});
  final ShopItem item;

  /// 0 = can buy right now.
  final int coinsShort;
}

/// The full catalogue (gear + power-ups) and the shop rules.
class ShopCatalog {
  ShopCatalog._();

  // Item ids (use these constants in host code).
  static const headband = 'headband';
  static const toyBlaster = 'toy_blaster';
  static const tacticalJacket = 'tactical_jacket';
  static const gloves = 'gloves';
  static const lightArmour = 'light_armour';
  static const goldBlaster = 'gold_blaster';
  static const fullArmour = 'full_armour';
  static const helmet = 'helmet';
  static const glowArmour = 'glow_armour';
  static const shield = 'shield';
  static const crystalBlaster = 'crystal_blaster';
  static const cape = 'cape';
  static const shoulderGlow = 'shoulder_glow';
  static const jetpackWings = 'jetpack_wings';
  static const aura = 'aura';
  static const crown = 'crown';
  static const medals = 'medals';

  // Power-up ids.
  static const streakShield = 'pu_streak_shield';
  static const coins2x = 'pu_coins_2x_30m';
  static const fiftyFifty = 'pu_fifty_fifty';
  static const hint = 'pu_hint';

  /// Arcade game-mode power-ups (प्रश्न-बारिश / फ़ास्ट-फ़ायर): समय-रोक and लड़ी-रक्षक.
  static const timeFreeze = 'pu_time_freeze';
  static const comboShield = 'pu_combo_shield';

  /// All gear, in shop order (by unlock level). Prices are spendable coins.
  static const List<ShopItem> items = [
    // Bronze (gap to Silver: 600)
    ShopItem(id: headband, slot: GearSlot.head, unlockLevel: WarriorLevel.bronze, price: 150,
        nameHi: 'योद्धा पट्टा', nameEn: 'Warrior Headband',
        descHi: 'पहली पहचान — नींबू-हरा माथे का पट्टा', descEn: 'Your first mark — a lime headband'),
    ShopItem(id: toyBlaster, slot: GearSlot.weapon, unlockLevel: WarriorLevel.bronze, price: 300,
        nameHi: 'कार्टून ब्लास्टर', nameEn: 'Cartoon Blaster',
        descHi: 'खिलौने जैसी कार्टून बंदूक़ — आराम की मुद्रा में', descEn: 'A toy-style cartoon blaster, held at rest'),
    // Silver (gap to Gold: 1200)
    ShopItem(id: tacticalJacket, slot: GearSlot.body, unlockLevel: WarriorLevel.silver, price: 500,
        nameHi: 'टैक्टिकल जैकेट', nameEn: 'Tactical Jacket',
        descHi: 'जेबों वाली मज़बूत जैकेट', descEn: 'A tough jacket with pockets'),
    ShopItem(id: gloves, slot: GearSlot.hands, unlockLevel: WarriorLevel.silver, price: 350,
        nameHi: 'टैक्टिकल दस्ताने', nameEn: 'Tactical Gloves',
        descHi: 'पकड़ मज़बूत, इरादा पक्का', descEn: 'Firm grip, firm goal'),
    // Gold (gap to Platinum: 2400)
    ShopItem(id: lightArmour, slot: GearSlot.body, unlockLevel: WarriorLevel.gold, price: 1100,
        nameHi: 'हल्का कवच', nameEn: 'Light Armour',
        descHi: 'सुनहरी धारियों वाला कवच', descEn: 'Armour with gold stripes'),
    ShopItem(id: goldBlaster, slot: GearSlot.weapon, unlockLevel: WarriorLevel.gold, price: 900,
        nameHi: 'सुनहरा ब्लास्टर', nameEn: 'Golden Blaster',
        descHi: 'चमचमाता सुनहरा कार्टून ब्लास्टर', descEn: 'A shiny golden cartoon blaster'),
    // Platinum (gap to Diamond: 4200)
    ShopItem(id: fullArmour, slot: GearSlot.body, unlockLevel: WarriorLevel.platinum, price: 2000,
        nameHi: 'पूरा कवच', nameEn: 'Full Armour',
        descHi: 'कंधे से घुटने तक प्लैटिनम कवच', descEn: 'Platinum plates, shoulder to knee'),
    ShopItem(id: helmet, slot: GearSlot.head, unlockLevel: WarriorLevel.platinum, price: 1500,
        nameHi: 'योद्धा हेलमेट', nameEn: 'Warrior Helmet',
        descHi: 'वाइज़र वाला मज़बूत हेलमेट', descEn: 'A strong helmet with a visor'),
    // Diamond (gap to Master: 6600)
    ShopItem(id: glowArmour, slot: GearSlot.body, unlockLevel: WarriorLevel.diamond, price: 2600,
        nameHi: 'चमकता कवच', nameEn: 'Glowing Armour',
        descHi: 'नीली रोशनी से चमकता कवच', descEn: 'Armour with glowing blue lines'),
    ShopItem(id: shield, slot: GearSlot.offhand, unlockLevel: WarriorLevel.diamond, price: 2000,
        nameHi: 'ऊर्जा ढाल', nameEn: 'Energy Shield',
        descHi: 'हर मुश्किल से बचाने वाली ढाल', descEn: 'A shield against every hurdle'),
    ShopItem(id: crystalBlaster, slot: GearSlot.weapon, unlockLevel: WarriorLevel.diamond, price: 1400,
        nameHi: 'क्रिस्टल ब्लास्टर', nameEn: 'Crystal Blaster',
        descHi: 'हीरे जैसा चमकता कार्टून ब्लास्टर', descEn: 'A diamond-bright cartoon blaster'),
    // Master (gap to Grandmaster: 9000)
    ShopItem(id: cape, slot: GearSlot.back, unlockLevel: WarriorLevel.master, price: 4000,
        nameHi: 'मास्टर लबादा', nameEn: 'Master Cape',
        descHi: 'सुनहरे किनारे वाला लहराता लबादा', descEn: 'A flowing cape with gold edges'),
    ShopItem(id: shoulderGlow, slot: GearSlot.shoulders, unlockLevel: WarriorLevel.master, price: 3000,
        nameHi: 'चमकते कंधे', nameEn: 'Shoulder Glow',
        descHi: 'कंधों पर बैंगनी ऊर्जा', descEn: 'Purple energy on the shoulders'),
    // Grandmaster (gap to OP Legend: 12000)
    ShopItem(id: jetpackWings, slot: GearSlot.back, unlockLevel: WarriorLevel.grandmaster, price: 9000,
        nameHi: 'जेटपैक पंख', nameEn: 'Jetpack Wings',
        descHi: 'उड़ान के लिए धातु के पंख', descEn: 'Metal wings for take-off'),
    // OP Legend (endless phase — keeps coins meaningful after the top level)
    ShopItem(id: aura, slot: GearSlot.effect, unlockLevel: WarriorLevel.opLegend, price: 6000,
        nameHi: 'लीजेंड आभा', nameEn: 'Legend Aura',
        descHi: 'पूरे शरीर पर चमकती आभा', descEn: 'A glowing full-body aura'),
    ShopItem(id: crown, slot: GearSlot.crown, unlockLevel: WarriorLevel.opLegend, price: 8000,
        nameHi: 'लीजेंड मुकुट', nameEn: 'Legend Crown',
        descHi: 'सबसे ऊपर वालों का मुकुट', descEn: 'The crown of the very best'),
    ShopItem(id: medals, slot: GearSlot.chest, unlockLevel: WarriorLevel.opLegend, price: 5000,
        nameHi: 'सीने के मेडल', nameEn: 'Chest Medals',
        descHi: 'हर लीजेंड-स्टार पर एक और मेडल (5 तक)', descEn: 'One more medal per Legend star (up to 5)'),
  ];

  /// Power-ups (consumables). Practice/battles only — never mocks or PYQ papers.
  static const List<PowerUp> powerUps = [
    PowerUp(id: hint, price: 25, unlockLevel: WarriorLevel.bronze, maxOwned: 20,
        nameHi: 'संकेत', nameEn: 'Hint',
        descHi: 'कठिन प्रश्न पर एक छोटा इशारा', descEn: 'A small clue on a tough question'),
    PowerUp(id: fiftyFifty, price: 40, unlockLevel: WarriorLevel.bronze, maxOwned: 20,
        nameHi: '50-50', nameEn: '50-50',
        descHi: 'दो ग़लत विकल्प हट जाएँ', descEn: 'Removes two wrong options'),
    PowerUp(id: timeFreeze, price: 30, unlockLevel: WarriorLevel.bronze, maxOwned: 10,
        nameHi: 'समय-रोक', nameEn: 'Time Freeze',
        descHi: 'खेल में एक प्रश्न की घड़ी रुक जाए', descEn: 'Stops the clock on one game question'),
    PowerUp(id: comboShield, price: 40, unlockLevel: WarriorLevel.bronze, maxOwned: 10,
        nameHi: 'लड़ी-रक्षक', nameEn: 'Combo Shield',
        descHi: 'खेल में अगली ग़लती पर लड़ी न टूटे', descEn: 'Your next game mistake keeps the streak'),
    PowerUp(id: streakShield, price: 200, unlockLevel: WarriorLevel.bronze, maxOwned: 2,
        nameHi: 'स्ट्रीक कवच', nameEn: 'Streak Shield',
        descHi: 'एक दिन छूटे तो भी स्ट्रीक बची रहे', descEn: 'Keeps your streak if you miss one day'),
    PowerUp(id: coins2x, price: 50, unlockLevel: WarriorLevel.silver, maxOwned: 3,
        nameHi: '2x सिक्के · 30 मिनट', nameEn: '2x Coins · 30 min',
        descHi: 'अगले 30 मिनट अभ्यास में दोगुने सिक्के', descEn: 'Double coins in practice for 30 minutes'),
  ];

  static final Map<String, ShopItem> _byId = {for (final i in items) i.id: i};
  static final Map<String, PowerUp> _puById = {for (final p in powerUps) p.id: p};

  static ShopItem? item(String id) => _byId[id];
  static PowerUp? powerUp(String id) => _puById[id];

  static List<ShopItem> itemsForLevel(WarriorLevel l) => items.where((i) => i.unlockLevel == l).toList();

  static bool isUnlocked(ShopItem item, int totalEarned) =>
      LevelSystem.levelFor(totalEarned).index >= item.unlockLevel.index;

  /// Can this gear item be bought now?
  static BuyState checkBuy(ShopItem item, {required int totalEarned, required int spendable, required Set<String> owned}) {
    if (owned.contains(item.id)) return BuyState.owned;
    if (!isUnlocked(item, totalEarned)) return BuyState.locked;
    if (spendable < item.price) return BuyState.notEnoughCoins;
    return BuyState.canBuy;
  }

  /// Can this power-up be bought now? ([count] = how many the student already holds.)
  static BuyState checkBuyPowerUp(PowerUp p, {required int totalEarned, required int spendable, int count = 0}) {
    if (LevelSystem.levelFor(totalEarned).index < p.unlockLevel.index) return BuyState.locked;
    if (count >= p.maxOwned) return BuyState.maxOwned;
    if (spendable < p.price) return BuyState.notEnoughCoins;
    return BuyState.canBuy;
  }

  /// Spendable coins still missing for [price] (0 if affordable).
  static int coinsShort(int price, int spendable) => price > spendable ? price - spendable : 0;

  /// Returns the new equipped set after equipping [id]: any other item in the same slot is removed.
  static Set<String> equip(Set<String> equipped, String id) {
    final it = item(id);
    if (it == null) return {...equipped};
    final out = equipped.where((e) => item(e)?.slot != it.slot).toSet()..add(id);
    return out;
  }

  static Set<String> unequip(Set<String> equipped, String id) => equipped.where((e) => e != id).toSet();

  /// Cleans a stored equipped set: drops unknown/unowned items and slot duplicates
  /// (last one wins, in catalogue order).
  static Set<String> sanitize(Set<String> equipped, {required Set<String> owned}) {
    final bySlot = <GearSlot, String>{};
    for (final it in items) {
      if (equipped.contains(it.id) && owned.contains(it.id)) bySlot[it.slot] = it.id;
    }
    return bySlot.values.toSet();
  }

  /// The best-looking set using every item unlocked at [level] (highest tier per slot).
  /// Handy for previews, the level-up screen and marketing images.
  static Set<String> bestLoadout(WarriorLevel level) {
    final bySlot = <GearSlot, String>{};
    for (final it in items) {
      if (it.unlockLevel.index <= level.index) bySlot[it.slot] = it.id;
    }
    // At Legend the crown reads better over the headband than over the helmet.
    if (level == WarriorLevel.opLegend) bySlot[GearSlot.head] = headband;
    return bySlot.values.toSet();
  }

  /// Items that become available when moving from [from] to [to] (for the level-up screen).
  static List<ShopItem> newlyUnlocked(WarriorLevel from, WarriorLevel to) =>
      items.where((i) => i.unlockLevel.index > from.index && i.unlockLevel.index <= to.index).toList();

  /// The closest "बस X सिक्के और!" target: the cheapest unlocked item not yet owned.
  /// `coinsShort == 0` means it can be bought now. Returns null if everything unlocked is owned.
  static ShopNudge? nudge({required int totalEarned, required int spendable, required Set<String> owned}) {
    ShopItem? best;
    for (final it in items) {
      if (owned.contains(it.id) || !isUnlocked(it, totalEarned)) continue;
      if (best == null || it.price < best.price) best = it;
    }
    if (best == null) return null;
    return ShopNudge(item: best, coinsShort: coinsShort(best.price, spendable));
  }
}
