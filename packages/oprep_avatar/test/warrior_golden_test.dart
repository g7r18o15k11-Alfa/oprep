import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_avatar/oprep_avatar.dart';

import 'helpers.dart';

const _shot = ValueKey('shot');

Widget _frame(Widget child, {Color bg = const Color(0xFF0B0E14)}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: bg,
        body: Center(child: RepaintBoundary(key: _shot, child: ColoredBox(color: bg, child: child))),
      ),
    );

void main() {
  setUpAll(loadFonts);

  // Every level wearing its best unlocked gear, 240 px.
  for (final l in WarriorLevel.values) {
    testWidgets('warrior ${l.name} best gear', (t) async {
      t.view.physicalSize = const Size(260, 260);
      t.view.devicePixelRatio = 1;
      await t.pumpWidget(_frame(WarriorAvatar(
        level: l,
        equipped: ShopCatalog.bestLoadout(l),
        size: 240,
        animate: false,
        legendStars: l == WarriorLevel.opLegend ? 2 : 0,
      )));
      await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/warrior_${l.index}_${l.name}.png'));
    });
  }

  testWidgets('warrior base (no gear)', (t) async {
    t.view.physicalSize = const Size(260, 260);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(_frame(const WarriorAvatar(level: WarriorLevel.bronze, size: 240, animate: false)));
    await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/warrior_base.png'));
  });

  // Each item alone, so layering of every single piece is visible.
  for (final item in ShopCatalog.items) {
    testWidgets('item ${item.id}', (t) async {
      t.view.physicalSize = const Size(260, 260);
      t.view.devicePixelRatio = 1;
      await t.pumpWidget(_frame(WarriorAvatar(level: item.unlockLevel, equipped: {item.id}, size: 240, animate: false)));
      await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/item_${item.id}.png'));
    });
  }

  // Small sizes: top bar (48 px, bust + backdrop) for every level, on a 3x phone.
  testWidgets('top bar 48px all levels', (t) async {
    t.view.physicalSize = const Size(1320, 210);
    t.view.devicePixelRatio = 3;
    await t.pumpWidget(_frame(Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final l in WarriorLevel.values)
          Padding(
            padding: const EdgeInsets.all(2),
            child: WarriorAvatar(level: l, equipped: ShopCatalog.bestLoadout(l), size: 48, animate: false, legendStars: 2),
          ),
      ],
    )));
    await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/topbar_48.png'));
  });

  // The same top-bar avatar as a 3x phone really draws it (48 dp = 144 px).
  testWidgets('top bar 48dp at 3x', (t) async {
    t.view.physicalSize = const Size(1240, 160);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(_frame(Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final l in [WarriorLevel.bronze, WarriorLevel.gold, WarriorLevel.diamond, WarriorLevel.grandmaster, WarriorLevel.opLegend])
          Padding(
            padding: const EdgeInsets.all(4),
            child: WarriorAvatar(
                level: l, equipped: ShopCatalog.bestLoadout(l), size: 144, framing: AvatarFraming.bust, animate: false, legendStars: 2),
          ),
      ],
    )));
    await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/topbar_48_at3x.png'));
  });

  // Idle-animation frames (breathing, glow, flame, blink at t≈0.92) — checks nothing glitches.
  testWidgets('animation frames legend', (t) async {
    t.view.physicalSize = const Size(1000, 250);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(_frame(Row(mainAxisSize: MainAxisSize.min, children: [
      for (final ph in [0.0, 0.25, 0.5, 0.75, 0.92])
        SizedBox.square(
          dimension: 190,
          child: CustomPaint(
            painter: WarriorPainter(
              level: WarriorLevel.opLegend,
              equipped: ShopCatalog.bestLoadout(WarriorLevel.opLegend),
              medals: 3,
              staticT: ph,
            ),
          ),
        ),
    ])));
    await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/anim_frames_legend.png'));
  });
}
