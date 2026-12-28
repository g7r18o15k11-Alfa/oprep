// निदेशक (27 दिसं 2026): "जहाँ कहीं भी लैंग्वेज बटन है वहाँ केवल इंग्लिश हिंदी लिखा होगा, लैंग्वेज इंग्लिश या भाषा हिंदी नहीं होगा।"
// पुराना लेख ("भाषा: हिंदी", "Language: English", "हिं", "EN") कोड या पैकेज में कहीं लौटे तो यह टेस्ट फ़ेल होता है।
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/screens/home.dart' show LangDropChip;
import 'package:oprep/screens/shell.dart';

import 'screens_test.dart' show seeded, app, settle, teardown;
import 'support/test_fonts.dart';

final _old = [
  RegExp('''['">`]\\s*(हिं|EN)\\s*[▾]?\\s*['"<`]'''),
  RegExp('''['">`]\\s*भाषा\\s*[::]\\s*(हिंदी|English|\\\$)'''),
  RegExp('''['">`]\\s*Language\\s*:\\s*(हिंदी|Hindi|English|\\\$)'''),
  RegExp('नोट्स की भाषा:'),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadAppFonts);
  test('कोड और पैकेज में पुराना भाषा-लेख कहीं नहीं', () {
    final files = <File>[
      for (final d in ['lib', '../packages/oprep_arcade/lib', '../packages/oprep_style/lib', '../packages/oprep_physical/lib'])
        ...Directory(d).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')),
      for (final f in ['assets/mindmap/www/app.js', 'assets/mindmap/www/index.html'])
        if (File(f).existsSync()) File(f),
      ...Directory('assets/study_bot').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('app.js') || f.path.endsWith('index.html')),
    ];
    expect(files.length, greaterThan(100));
    final bad = <String>[];
    for (final f in files) {
      for (final (i, l) in f.readAsLinesSync().indexed) {
        // Study Bot की बातचीत का वाक्य ("आगे के संदेश हिंदी में"), बटन नहीं; उसके बटन पर केवल "हिंदी"/"English" है
        if (l.trimLeft().startsWith('//') || l.contains('आगे के संदेश')) continue;
        for (final r in _old) {
          final m = r.firstMatch(l);
          if (m != null) bad.add('${f.path}:${i + 1}: ${m.group(0)}');
        }
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  for (final (w, font) in [(320.0, 1.0), (320.0, 1.3), (360.0, 1.0)]) {
    testWidgets('हर टैब पर पूरे नाम "हिंदी" और "English" (${w.toInt()}, x$font)', (t) async {
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      t.view.physicalSize = Size(w * 2, 1280);
      t.view.devicePixelRatio = 2;
      t.platformDispatcher.textScaleFactorTestValue = font;
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      final st = await seeded(t);
      st.streakCelebrated = 1000;
      await t.pumpWidget(app(st, const HomeShell()));
      await settle(t);
      for (var i = 0; i < 6; i++) {
        t.state<HomeShellState>(find.byType(HomeShell)).setTab(i);
        await settle(t);
        final chip = find.byType(LangDropChip).hitTestable();
        expect(chip, findsOneWidget, reason: 'tab $i');
        for (final n in ['हिंदी', 'English']) {
          expect(find.descendant(of: chip, matching: find.text(n)), findsOneWidget, reason: 'tab $i: $n');
        }
        final r = t.getRect(chip);
        expect(r.right, lessThanOrEqualTo(w), reason: 'tab $i');
        expect(t.takeException(), isNull, reason: 'tab $i');
        await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/d27/lang_${w.toInt()}_${font}_$i.png'));
      }
      await teardown(t);
    });
  }
}
