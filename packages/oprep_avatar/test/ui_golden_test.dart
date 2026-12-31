// Screenshots (goldens) of the shop, badges, coin burst and level-up.
// Update: flutter test --update-goldens
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_avatar/oprep_avatar.dart';

import 'helpers.dart';

ThemeData _theme() => ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      fontFamily: 'Mukta',
      scaffoldBackgroundColor: AvatarColors.bg,
      colorScheme: const ColorScheme.dark(primary: AvatarColors.lime, surface: AvatarColors.card),
    );

Widget _app(Widget home) => MaterialApp(debugShowCheckedModeBanner: false, theme: _theme(), home: home);

void _phone(WidgetTester t, {double h = 852}) {
  t.view.physicalSize = Size(393 * 2, h * 2);
  t.view.devicePixelRatio = 2;
}

// A Gold student (3,000 earned) who owns Bronze gear + jacket, wears headband + blaster + jacket.
AvatarShopScreen _shop(String lang, {int tab = 0, void Function(String, int)? onBuy, ShopEquipCallback? onEquip}) => AvatarShopScreen(
      lang: lang,
      coinsSpendable: 980,
      totalEarned: 3000,
      owned: const {ShopCatalog.headband, ShopCatalog.toyBlaster, ShopCatalog.tacticalJacket},
      equipped: const {ShopCatalog.headband, ShopCatalog.toyBlaster, ShopCatalog.tacticalJacket},
      powerUpCounts: const {ShopCatalog.hint: 3, ShopCatalog.streakShield: 2},
      onBuy: onBuy ?? (_, _) {},
      onEquip: onEquip ?? (_, _, _) {},
      initialTab: tab,
      animateAvatar: false,
    );

void main() {
  setUpAll(loadFonts);

  for (final lang in ['hi', 'en']) {
    testWidgets('shop gear $lang (phone)', (t) async {
      _phone(t);
      await t.pumpWidget(_app(_shop(lang)));
      await t.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/shop_gear_$lang.png'));
    });
    testWidgets('shop gear $lang (whole list)', (t) async {
      _phone(t, h: 3900);
      await t.pumpWidget(_app(_shop(lang)));
      await t.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/shop_gear_${lang}_full.png'));
    });
    testWidgets('shop: कम सिक्कों पर "ख़रीदें" की जगह छूने पर पॉपअप $lang', (t) async {
      _phone(t, h: 3900);
      final bought = <String>[];
      await t.pumpWidget(_app(_shop(lang, onBuy: (id, _) => bought.add(id))));
      await t.pumpAndSettle();
      final pill = find.textContaining(lang == 'hi' ? 'सिक्के और!' : 'more coins!').first;
      await t.ensureVisible(pill);
      await t.tap(pill);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('shop_no_coins_dialog')), findsOneWidget);
      expect(find.text(lang == 'hi' ? 'सिक्के कम हैं' : 'Not enough coins'), findsOneWidget);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/shop_no_coins_$lang.png'));
      await t.tap(find.text(lang == 'hi' ? 'ठीक है' : 'OK'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('shop_no_coins_dialog')), findsNothing);
      expect(bought, isEmpty);
    });
    testWidgets('shop power-ups $lang', (t) async {
      _phone(t, h: 1100);
      await t.pumpWidget(_app(_shop(lang, tab: 1)));
      await t.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/shop_powerups_$lang.png'));
    });
  }

  testWidgets('shop preview (try-on) of a locked item', (t) async {
    _phone(t);
    await t.pumpWidget(_app(_shop('hi')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('योद्धा हेलमेट'), 300, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('योद्धा हेलमेट')); // लाइट में पंक्तियाँ छोटी: नाम किनारे पर रुक सकता है
    await t.pumpAndSettle();
    await t.tap(find.text('योद्धा हेलमेट'));
    await t.pumpAndSettle();
    t.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await t.pumpAndSettle();
    expect(find.text('झलक: योद्धा हेलमेट'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/shop_preview_helmet.png'));
  });

  testWidgets('buy flow: confirm then onBuy(id, price)', (t) async {
    _phone(t, h: 3900);
    String? boughtId;
    int? boughtPrice;
    await t.pumpWidget(_app(_shop('hi', onBuy: (id, p) {
      boughtId = id;
      boughtPrice = p;
    })));
    await t.pumpAndSettle();
    // Gloves (350) are affordable with 980.
    final card = find.ancestor(of: find.text('टैक्टिकल दस्ताने'), matching: find.byType(InkWell)).first;
    await t.tap(find.descendant(of: card, matching: find.text('ख़रीदें')));
    await t.pumpAndSettle();
    expect(find.text('ख़रीदना है?'), findsOneWidget);
    await t.tap(find.text('हाँ, ख़रीदें'));
    await t.pumpAndSettle();
    expect(boughtId, ShopCatalog.gloves);
    expect(boughtPrice, 350);
  });

  testWidgets('not enough coins shows "बस X सिक्के और!"', (t) async {
    _phone(t, h: 3900);
    await t.pumpWidget(_app(_shop('hi')));
    await t.pumpAndSettle();
    // Light armour 1100 vs 980 spendable.
    expect(find.text('बस 120 सिक्के और!'), findsOneWidget);
  });

  testWidgets('equip / take off callback gives new set', (t) async {
    _phone(t, h: 3900);
    Set<String>? got;
    bool? wear;
    await t.pumpWidget(_app(_shop('en', onEquip: (id, w, set) {
      wear = w;
      got = set;
    })));
    await t.pumpAndSettle();
    final card = find.ancestor(of: find.text('Warrior Headband'), matching: find.byType(InkWell)).first;
    await t.tap(find.descendant(of: card, matching: find.text('Take off')));
    await t.pumpAndSettle();
    expect(wear, isFalse);
    expect(got, {ShopCatalog.toyBlaster, ShopCatalog.tacticalJacket});
  });

  testWidgets('power-up buy', (t) async {
    _phone(t, h: 1500); // 6 पावर-अप — स्ट्रीक कवच नीचे
    String? id;
    await t.pumpWidget(_app(_shop('en', tab: 1, onBuy: (i, _) => id = i)));
    await t.pumpAndSettle();
    await t.tap(find.text('Buy').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Yes, buy'));
    await t.pumpAndSettle();
    expect(id, ShopCatalog.hint);
    expect(find.text('Max held'), findsOneWidget); // streak shield 2/2
  });

  testWidgets('level badges', (t) async {
    t.view.physicalSize = const Size(900, 330);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(_app(Scaffold(
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final l in WarriorLevel.values) Padding(padding: const EdgeInsets.all(6), child: LevelBadge(level: l, size: 96)),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 14, runSpacing: 8, alignment: WrapAlignment.center, children: [
            for (final l in WarriorLevel.values) LevelBadge(level: l, size: 32, showName: true, legendStars: 3),
          ]),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const CoinIcon(size: 40),
            const SizedBox(width: 12),
            for (final p in ShopCatalog.powerUps) Padding(padding: const EdgeInsets.all(6), child: PowerUpIcon(id: p.id, size: 64)),
          ]),
        ]),
      ),
    )));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/badges_icons.png'));
  });

  testWidgets('coin burst frames', (t) async {
    t.view.physicalSize = const Size(393 * 2, 330 * 2 * 3);
    t.view.devicePixelRatio = 2;
    await t.pumpWidget(_app(Scaffold(
      body: Column(children: [
        for (final p in [0.14, 0.45, 0.8])
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(2),
              color: AvatarColors.card,
              child: Stack(children: [
                Positioned(
                  right: 12,
                  top: 12,
                  child: Row(children: [
                    const CoinIcon(size: 20),
                    Text(' 1,240', style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 17, color: AvatarColors.gold)),
                  ]),
                ),
                Positioned.fill(child: CoinBurstView(progress: p, from: const Offset(196, 200), to: const Offset(336, 24))),
              ]),
            ),
          ),
      ]),
    )));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/coin_burst_frames.png'));
  });

  testWidgets('CoinBurst.show runs and calls onArrive once', (t) async {
    _phone(t);
    final key = GlobalKey();
    var arrived = 0, done = 0;
    await t.pumpWidget(_app(Scaffold(
      appBar: AppBar(actions: [Padding(padding: const EdgeInsets.all(12), child: CoinIcon(key: key, size: 24))]),
      body: Builder(
        builder: (ctx) => Center(
          child: FilledButton(
            onPressed: () => CoinBurst.show(ctx, targetKey: key, onArrive: () => arrived++, onDone: () => done++, haptic: false),
            child: const Text('go'),
          ),
        ),
      ),
    )));
    await t.tap(find.text('go'));
    await t.pump(const Duration(milliseconds: 700));
    expect(find.text('+10'), findsOneWidget);
    await t.pumpAndSettle();
    expect(arrived, 1);
    expect(done, 1);
    expect(find.text('+10'), findsNothing);
  });

  for (final lang in ['hi', 'en']) {
    testWidgets('level up $lang', (t) async {
      _phone(t);
      await t.pumpWidget(_app(Scaffold(
        backgroundColor: Colors.black,
        body: LevelUpCelebration(
          level: WarriorLevel.gold,
          from: WarriorLevel.silver,
          equipped: const {ShopCatalog.headband, ShopCatalog.toyBlaster, ShopCatalog.tacticalJacket, ShopCatalog.gloves},
          lang: lang,
          animate: false,
          onClose: () {},
        ),
      )));
      await t.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/level_up_$lang.png'));
    });
  }

  testWidgets('showLevelUp dialog closes on button', (t) async {
    _phone(t);
    await t.pumpWidget(_app(Scaffold(
      body: Builder(
        builder: (ctx) => Center(
          child: FilledButton(
            onPressed: () => showLevelUp(ctx, level: WarriorLevel.platinum, from: WarriorLevel.gold, haptic: false),
            child: const Text('lv'),
          ),
        ),
      ),
    )));
    await t.tap(find.text('lv'));
    await t.pump(const Duration(milliseconds: 1600));
    expect(find.text('लेवल अप!'), findsOneWidget);
    await t.tap(find.text('शानदार!'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('लेवल अप!'), findsNothing);
  });

  testWidgets('avatar respects reduce-motion and animates otherwise', (t) async {
    await t.pumpWidget(_app(const Center(child: WarriorAvatar(level: WarriorLevel.diamond, size: 120))));
    await t.pump(const Duration(milliseconds: 500));
    expect(t.hasRunningAnimations, isTrue);
    await t.pumpWidget(_app(const MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: Center(child: WarriorAvatar(level: WarriorLevel.diamond, size: 120)),
    )));
    await t.pump();
    expect(t.hasRunningAnimations, isFalse);
  });
}
