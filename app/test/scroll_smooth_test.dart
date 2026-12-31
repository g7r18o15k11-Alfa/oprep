// स्क्रोल न अटके (निदेशक, 25 दिसं 2026): चमकते बटन/तीर/कण अपने ही घेरे में बनें, हर फ़्रेम पूरा पन्ना नहीं।
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/screens/shell.dart';
import 'package:oprep/widgets/gfx/fx.dart' show ScrollQuiet;
import 'package:material_ui/material_ui.dart';

import 'aaj_feedback_test.dart' show fonts;
import 'screens_test.dart' show seeded, app, settle, teardown;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(fonts);

  // पहले आज पर 423 चीज़ें हर फ़्रेम दोबारा बनती थीं
  for (final tab in [0, 1, 2, 3, 4, 5]) {
    testWidgets('टैब $tab: खड़े पन्ने पर एक फ़्रेम में थोड़ी ही चीज़ें दोबारा बनें', (t) async {
      t.view.physicalSize = const Size(360, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final st = await seeded(t);
      await t.pumpWidget(app(st, const HomeShell()));
      await settle(t);
      t.state<HomeShellState>(find.byType(HomeShell)).setTab(tab);
      await settle(t);
      await t.pump(const Duration(seconds: 6));
      await settle(t);
      var n = 0;
      debugOnProfilePaint = (_) => n++;
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      debugOnProfilePaint = null;
      expect(n / 40, lessThan(70), reason: 'किसी चलती चीज़ पर RepaintBoundary नहीं');
      await teardown(t);
    });
  }

  testWidgets('स्क्रोल के समय पीछे का दृश्य रुकता है, फिर अपने-आप चलता है', (t) async {
    await t.pumpWidget(MaterialApp(home: ScrollQuiet.listen(ListView(children: [for (var i = 0; i < 60; i++) SizedBox(height: 60, child: Text('$i'))]))));
    expect(ScrollQuiet.on, isFalse);
    await t.drag(find.byType(ListView), const Offset(0, -200));
    expect(ScrollQuiet.on, isTrue);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 220)));
    expect(ScrollQuiet.on, isFalse);
    await t.pumpAndSettle();
  });
}
