import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/theme.dart';
import 'package:oprep/screens/home.dart';

Future<void> _fonts() async {
  final mukta = FontLoader('Mukta')
    ..addFont(rootBundle.load('assets/fonts/Mukta-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Mukta-ExtraBold.ttf'));
  await mukta.load();
  await (FontLoader('SpaceGrotesk')..addFont(rootBundle.load('assets/fonts/SpaceGrotesk-Variable.ttf'))).load();
}

void main() {
  setUpAll(_fonts);

  test('रंग हल्के से गहरे की ओर', () {
    final a = StudyBar.colorAt(0.05).computeLuminance();
    final b = StudyBar.colorAt(0.5).computeLuminance();
    final c = StudyBar.colorAt(1.0).computeLuminance();
    expect(a > b && b > c, isTrue);
    expect(StudyBar.colorAt(-1), isSameColorAs(StudyBar.colors.first));
    expect(StudyBar.colorAt(2), isSameColorAs(StudyBar.colors.last));
  });

  testWidgets('पट्टी — 0%, 20%, 45%, 70%, 100% (पूर्वावलोकन)', (t) async {
    t.view.physicalSize = const Size(1179, 1500);
    t.view.devicePixelRatio = 3.0;
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: C.bg,
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            for (final v in [0.0, 0.2, 0.45, 0.7, 1.0]) ...[
              Row(children: [
                SizedBox(width: 56, child: Text('${(v * 100).round()}%', style: numStyle(16, color: StudyBar.colorAt(v)))),
                Expanded(child: StudyBar(value: v)),
              ]),
              const SizedBox(height: 28),
            ],
          ]),
        ),
      ),
    ));
    await t.pumpAndSettle();
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/study_bar_levels.png'));
    addTearDown(t.view.reset);
  });
}
