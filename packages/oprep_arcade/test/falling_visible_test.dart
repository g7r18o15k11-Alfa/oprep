// v0.3.2 (director): every falling game shows ALL options fully on screen from the first frame (t = 0), then they
// fall together. The same `_fallingOptions` serves प्रश्न-बारिश (practice incl. current-affairs ca_quiz via
// ArcadePractice), शब्द-बारिश, गणित-बारिश (options) and फ़ास्ट-फ़ायर's rain skin.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart';
// ignore: implementation_imports
import 'package:oprep_arcade/src/games/drill_play.dart' show DrillDebug;

import 'helpers.dart';

void main() {
  for (final n in [2, 3, 4, 5]) {
    for (final w in [360.0, 320.0]) {
      testWidgets('$n options at t = 0 are fully inside the play area ($w wide)', (t) async {
        t.view.physicalSize = Size(w * 3, 800 * 3);
        t.view.devicePixelRatio = 3;
        addTearDown(t.view.reset);
        final e = makeEnv(ArcadeGames.fastFire, 'hi', reduceMotion: false);
        final it = DrillItem(
          id: 'ca1',
          prompt: '16–22 नवंबर 2026: किस राज्य ने नई खेल नीति घोषित की?',
          options: [for (var k = 0; k < n; k++) ['बिहार', 'ओडिशा', 'असम', 'केरल', 'गोवा'][k]],
          correctIndex: 1,
          kind: DrillKind.exam,
        );
        await show(
          t,
          DrillPlayPage(env: e, source: BuiltinDrills.tables, config: const DrillPlayConfig(recordKey: 'x', title: 'CA', skin: DrillSkin.rain), debug: DrillDebug(item: it, t: 0)),
          settle: const Duration(milliseconds: 50),
        );
        final area = t.getRect(find.byKey(const ValueKey('rain_area')));
        for (var k = 0; k < n; k++) {
          final r = t.getRect(find.byKey(ValueKey('fall_opt_$k')));
          expect(area.contains(r.topLeft) && area.contains(r.bottomRight - const Offset(.01, .01)), isTrue, reason: 'option $k $r not inside $area');
        }
        await teardownWidget(t);
      });
    }
  }
}
