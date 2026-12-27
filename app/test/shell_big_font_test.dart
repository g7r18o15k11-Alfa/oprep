// "आज" और ऊपर की पट्टी बड़े अक्षर (×1.3) पर भी पूरी: नया, बीच का और पुराना छात्र, दोनों भाषाएँ, 320 और 360।
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/screens/shell.dart';

import 'progress_fx_test.dart' show Level, makeState;
import 'screens_test.dart' show app, settle, teardown;
import 'support/test_fonts.dart';

void main() {
  setUpAll(loadAppFonts);
  for (final lang in ['hi', 'en']) {
    for (final w in [320.0, 360.0]) {
      for (final level in Level.values) {
        testWidgets('$lang ${w.toInt()} ×1.3 ${level.name}: कुछ बाहर नहीं', (t) async {
          t.view.physicalSize = Size(w * 2, 1600);
          t.view.devicePixelRatio = 2;
          t.platformDispatcher.textScaleFactorTestValue = 1.3;
          addTearDown(t.view.reset);
          addTearDown(t.platformDispatcher.clearAllTestValues);
          final st = await makeState(t, lang: lang, level: level);
          await t.pumpWidget(app(st, const HomeShell()));
          await settle(t);
          expect(t.takeException(), isNull);
          await teardown(t);
        });
      }
    }
  }
}
