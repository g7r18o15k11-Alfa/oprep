# oprep_avatar

OPrep v0.2 avatar package (ALFA Academy). It gives you:

- one universal cartoon warrior, the same for every student, drawn entirely in code;
- 8 levels with a level badge;
- an avatar shop with gear and power-ups;
- the "+10" coin burst and the level-up celebration;
- Hindi and English text everywhere (`lang: 'hi' | 'en'`).

**The host app owns all coins, storage and rules about earning.** This package only draws things,
checks rules, and calls your callbacks.

```dart
import 'package:oprep_avatar/oprep_avatar.dart';
```

No image assets, fonts or copyrighted art. The warrior is an original design made only with
`CustomPainter` shapes. Text uses the host's `Mukta` and `SpaceGrotesk` fonts (see INTEGRATION.md).

---

## 1. `WarriorAvatar`

```dart
WarriorAvatar(
  level: WarriorLevel.gold,             // required
  equipped: {'headband', 'light_armour', 'gold_blaster'},  // item ids worn (unknown ids ignored)
  size: 240,                            // logical px, square
  animate: true,                        // idle loop: breathing, glow pulse, blink, cape/wing/flame motion
  framing: AvatarFraming.auto,          // auto = bust below 96 px, full body otherwise
  backdrop: null,                       // round tier-coloured disc; default on for bust framing
  legendStars: 0,                       // after OP Legend: number of chest medals (1 + stars, max 5)
  lang: 'hi',                           // accessibility label only
)
```

- **48 px top bar:** `WarriorAvatar(level: l, equipped: eq, size: 48)` gives a head-and-shoulders bust
  in a round badge with a ring in the tier colour.
- **240 px profile or shop:** `size: 240` gives the full body.
- Animation stops on its own when the system asks for reduced motion
  (`MediaQuery.disableAnimations`). Each avatar sits inside a `RepaintBoundary`.
- Layer order, back to front: aura, cape or wings, legs and boots, torso, body armour, belt, medals,
  arms, blaster, hands, shield, shoulder glow, head, headband or helmet, crown, front sparkles.
- Even with no gear bought, the level shows on the warrior. The collar trim, sleeve trim, belt
  buckle and boot straps all take the tier colour.
- `ItemPreview(itemId:, width:, height:)` shows a close-up of the warrior wearing one item. The shop
  uses it for thumbnails.
- Advanced: `WarriorPainter` (with `staticT` for a fixed frame) and `WarriorViews.forItem(id)`.

**The cartoon blaster.** It is a chunky, toy-like water/foam blaster with an orange toy tip
(gold and crystal versions at higher levels). The warrior always holds it at rest, with the muzzle
angled down at the ground beside him. It never points at anyone and never fires, and there is no
violence anywhere in the package. Please say so in the Play content-rating questionnaire.

## 2. Levels: `LevelSystem`, `LevelBadge`

Levels depend only on **total EARNED coins** (lifetime). Spending coins in the shop never lowers a
student's level or rank. All the numbers are in the single const table `kLevelTable` in
`lib/src/levels.dart`.

The basis is **10 coins every 5 minutes of study, which is 120 coins per hour**
(`LevelSystem.coinsPer5Min`, `coinsPerStudyHour`). Quizzes, missions and tests give extra coins,
so real students will level up a little faster than the hours below.

| # | Level | Hindi | Total earned coins | Approx. study hours | At 2 h/day |
|---|---|---|---|---|---|
| 0 | Bronze | ब्रॉन्ज़ | 0 | 0 | day 1 |
| 1 | Silver | सिल्वर | 600 | 5 h | ~3 days |
| 2 | Gold | गोल्ड | 1,800 | 15 h | ~1 week |
| 3 | Platinum | प्लैटिनम | 4,200 | 35 h | ~2.5 weeks |
| 4 | Diamond | डायमंड | 8,400 | 70 h | ~5 weeks |
| 5 | Master | मास्टर | 15,000 | 125 h | ~2 months |
| 6 | Grandmaster | ग्रैंडमास्टर | 24,000 | 200 h | ~3.3 months |
| 7 | OP Legend | OP लीजेंड | 36,000 | 300 h | ~5 months (2.5 months at the 4 h/day goal) |

Why this curve: the first levels come quickly, which hooks new students. The gaps then grow, so
OP Legend means real, steady preparation.

After OP Legend, every extra **6,000 coins** gives a **Legend star**
(`LevelSystem.coinsPerLegendStar`). Each star adds one more chest medal, up to 5, so coins still
mean something at the top.

```dart
final p = LevelSystem.progress(totalEarned);  // LevelProgress
p.level; p.next;            // next is null at OP Legend
p.coinsIntoLevel; p.coinsForLevel; p.coinsToNext; p.fraction;  // 0..1 for a progress bar
p.legendStars; p.isMax;
LevelSystem.levelFor(total);
LevelSystem.didLevelUp(before, after);       // use this to trigger showLevelUp
LevelSystem.coinsUntil(WarriorLevel.gold, total);
LevelSystem.info(level)     // LevelInfo: nameHi/nameEn/name(lang), color, colorDark, minTotalEarned, studyHours

LevelBadge(level: l, size: 40, showName: false, lang: 'hi', legendStars: 0)
```

Each badge is a shield-shaped emblem in the tier colour: chevrons for Bronze, Silver and Gold;
a star for Platinum; a gem for Diamond; wings with gem/star emblems for Master and Grandmaster;
and a crown with lime glow for OP Legend.

## 3. Shop: `ShopCatalog` and `AvatarShopScreen`

Rules: **the level unlocks an item, and coins buy it.** There is one item per slot
(head, crown, body, hands, weapon, offhand, back, shoulders, chest, effect). Wearing an item
replaces whatever was in that slot.

### Gear (17 items)

| Unlock | id | Hindi / English | Slot | Price |
|---|---|---|---|---|
| Bronze | `headband` | योद्धा पट्टा / Warrior Headband | head | 150 |
| Bronze | `toy_blaster` | कार्टून ब्लास्टर / Cartoon Blaster | weapon | 300 |
| Silver | `tactical_jacket` | टैक्टिकल जैकेट / Tactical Jacket | body | 500 |
| Silver | `gloves` | टैक्टिकल दस्ताने / Tactical Gloves | hands | 350 |
| Gold | `light_armour` | हल्का कवच / Light Armour (gold stripes) | body | 1,100 |
| Gold | `gold_blaster` | सुनहरा ब्लास्टर / Golden Blaster | weapon | 900 |
| Platinum | `full_armour` | पूरा कवच / Full Armour | body | 2,000 |
| Platinum | `helmet` | योद्धा हेलमेट / Warrior Helmet | head | 1,500 |
| Diamond | `glow_armour` | चमकता कवच / Glowing Armour | body | 2,600 |
| Diamond | `shield` | ऊर्जा ढाल / Energy Shield | offhand | 2,000 |
| Diamond | `crystal_blaster` | क्रिस्टल ब्लास्टर / Crystal Blaster | weapon | 1,400 |
| Master | `cape` | मास्टर लबादा / Master Cape | back | 4,000 |
| Master | `shoulder_glow` | चमकते कंधे / Shoulder Glow | shoulders | 3,000 |
| Grandmaster | `jetpack_wings` | जेटपैक पंख / Jetpack Wings | back | 9,000 |
| OP Legend | `aura` | लीजेंड आभा / Legend Aura | effect | 6,000 |
| OP Legend | `crown` | लीजेंड मुकुट / Legend Crown | crown | 8,000 |
| OP Legend | `medals` | सीने के मेडल / Chest Medals (1 + Legend stars, max 5) | chest | 5,000 |

A unit test checks that each level's gear costs no more than the coins earned on the way to the
next level. A student who studies can always afford their level's gear.

### Power-ups (data and icons only; the host applies the effect)

| id | Hindi / English | Price | Max held | Unlock |
|---|---|---|---|---|
| `pu_hint` | संकेत / Hint | 25 | 20 | Bronze |
| `pu_fifty_fifty` | 50-50 | 40 | 20 | Bronze |
| `pu_time_freeze` | समय-रोक / Time Freeze (arcade game mode) | 30 | 10 | Bronze |
| `pu_combo_shield` | लड़ी-रक्षक / Combo Shield (arcade game mode) | 40 | 10 | Bronze |
| `pu_streak_shield` | स्ट्रीक कवच / Streak Shield | 200 | 2 | Bronze |
| `pu_coins_2x_30m` | 2x सिक्के · 30 मिनट / 2x Coins · 30 min | 50 | 3 | Silver |

**Power-ups work in practice and battles only, never in weekly mocks or PYQ papers.** The
`PowerUp.isAllowedIn(PlayMode)` method returns `false` for `PlayMode.mock` and `PlayMode.pyq`, and
the shop shows this rule as a banner. Suggestion for the host: count 2x bonus coins as spendable
coins, but leave them out of the leaderboard total if you want ranking to reflect study time only.

### Catalogue API

```dart
ShopCatalog.items / ShopCatalog.powerUps
ShopCatalog.item(id) / ShopCatalog.powerUp(id)
ShopCatalog.itemsForLevel(level)
ShopCatalog.isUnlocked(item, totalEarned)
ShopCatalog.checkBuy(item, totalEarned:, spendable:, owned:)        // BuyState.canBuy | locked | owned | notEnoughCoins
ShopCatalog.checkBuyPowerUp(pu, totalEarned:, spendable:, count:)  // ... | maxOwned
ShopCatalog.coinsShort(price, spendable)
ShopCatalog.equip(equipped, id) / unequip(equipped, id)   // returns a new Set, with slot rule applied
ShopCatalog.sanitize(storedEquipped, owned:)              // clean up a saved set
ShopCatalog.bestLoadout(level)                            // best set unlocked at a level (previews/marketing)
ShopCatalog.newlyUnlocked(fromLevel, toLevel)
ShopCatalog.nudge(totalEarned:, spendable:, owned:)       // ShopNudge(item, coinsShort) for the home screen
AvatarStrings(lang).nudgeText(totalEarned:, spendable:, owned:)
//   → "बस 120 सिक्के और — फिर योद्धा पट्टा आपका!"  /  "You can buy the Warrior Headband now!"
```

### `AvatarShopScreen`

```dart
Navigator.push(context, MaterialPageRoute(builder: (_) => AvatarShopScreen(
  lang: 'hi',
  coinsSpendable: wallet.spendable,   // earned − spent
  totalEarned: wallet.totalEarned,    // decides the level
  owned: wallet.ownedItems,           // Set<String>
  equipped: wallet.equippedItems,     // Set<String>
  powerUpCounts: wallet.powerUps,     // Map<String,int>
  onBuy: (String itemId, int price) { /* deduct, add to owned or power-up count, persist, setState */ },
  onEquip: (String itemId, bool wear, Set<String> newEquipped) { /* save newEquipped, setState */ },
  // optional: initialTab: 0|1, confirmPurchases: true, animateAvatar: true, showAppBar: true, legendStars
)));
```

- At the top: the student's warrior, their level badge, total earned coins, and a progress bar
  ("प्लैटिनम तक · बस 1,200 सिक्के और").
- Tapping any item card, even a locked one, **previews it on the warrior** (try-on). It does not
  buy anything.
- Each card shows one of these states:
  - "पहना है / उतारें" (wearing / take off)
  - "पहनें" (wear)
  - "ख़रीदें" (buy), which opens a confirm dialog before `onBuy` is called
  - "**बस X सिक्के और!**" (just X more coins) when the item is unlocked but there aren't enough coins
  - "🔒 Gold पर खुलेगा" (unlocks at Gold) when the level is too low
- Locked level sections show "Gold तक X सिक्के और कमाएँ" (earn X more coins to reach Gold).
- The screen is built from props. After a callback, rebuild it with the new values; the host
  checks and stores everything.
- The footer says coins can never be bought with money (Play policy).

## 4. `CoinBurst` and level-up

```dart
final coinCounterKey = GlobalKey();   // attach to the coin counter in the top bar
// every 5 minutes of study:
CoinBurst.show(context,
  targetKey: coinCounterKey,          // or to: Offset (global)
  from: null,                         // global start point; default = screen centre
  amount: 10, coinCount: 8,
  onArrive: () => wallet.add(10),     // fires once, when the first coin lands (~0.7 s into the 1.5 s run)
  onDone: () {}, haptic: true);       // light haptic at start + tick on arrival (no permission needed)
```

The "+10" label pops and floats up while coins burst out in a ring, then fly in a curve into the
counter, which pings. `CoinBurstView(progress:, from:, to:, amount:)` draws a single frame, for
previews or a custom controller.

```dart
if (LevelSystem.didLevelUp(before, after)) {
  await showLevelUp(context,
      level: LevelSystem.levelFor(after), from: LevelSystem.levelFor(before),
      equipped: equipped, lang: lang, legendStars: LevelSystem.legendStars(after));
}
```

The level-up screen shows, in order: rotating tier-coloured rays, confetti, "लेवल अप!", the new
badge, the warrior popping in, "अब आप गोल्ड योद्धा हैं", chips for the newly unlocked shop items,
and a "शानदार!" button. `LevelUpCelebration(...)` is the same screen as an embeddable widget
(`animate: false` gives a still final frame).

## 5. Other exports

- `CoinIcon(size:)`
- `PowerUpIcon(id:, size:)`
- `AvatarStrings(lang).t(key)` / `.f(key, args)`
- `formatCoins(int)`, which uses Indian grouping: 1,25,000
- `AvatarColors`, the same theme values as the app's `C`

## Tests and screenshots

```
flutter test                     # 65 tests: levels, prices, unlock/equip rules, widget flows, goldens
flutter test --update-goldens    # regenerate PNGs in test/goldens/
```

Main screenshots in `test/goldens/`:

- `warrior_0_bronze.png` … `warrior_7_opLegend.png`
- `warrior_base.png`
- `item_<id>.png`
- `topbar_48.png`, `topbar_48_at3x.png`
- `anim_frames_legend.png`
- `shop_gear_hi.png`, `shop_gear_en.png`, `*_full.png`
- `shop_powerups_hi.png`, `shop_powerups_en.png`
- `shop_preview_helmet.png`
- `badges_icons.png`
- `coin_burst_frames.png`
- `level_up_hi.png`, `level_up_en.png`

`test/fonts/` holds copies of the app's OFL fonts, used only by the tests.
