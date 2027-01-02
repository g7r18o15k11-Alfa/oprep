import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// असली फ़ॉन्ट (Mukta, SpaceGrotesk, आइकन) ताकि नाप और चित्र ऐप जैसे हों।
Future<void> loadFonts() async {
  Future<ByteData> file(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  const dir = '../../app/assets/fonts';
  await (FontLoader('Mukta')
        ..addFont(file('$dir/Mukta-Regular.ttf'))
        ..addFont(file('$dir/Mukta-SemiBold.ttf'))
        ..addFont(file('$dir/Mukta-ExtraBold.ttf')))
      .load();
  await (FontLoader('SpaceGrotesk')..addFont(file('$dir/SpaceGrotesk-Variable.ttf'))).load();
  // <flutter>/bin/cache/artifacts/engine/<platform>/flutter_tester
  final artifacts = File(Platform.resolvedExecutable).parent.parent.parent.path;
  await (FontLoader('MaterialIcons')..addFont(file('$artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
}

/// चित्र repo में नहीं रखे जाते: `--update-goldens` पर बनते हैं; फ़ाइल न हो तो मिलान नहीं होता।
Future<void> golden(Finder f, String name) async {
  if (!autoUpdateGoldenFiles && !File('test/goldens/$name.png').existsSync()) return;
  await expectLater(f, matchesGoldenFile('goldens/$name.png'));
}

/// Shows a page and, if it is the first page, opens "मेरी प्रगति" from the side panel: the exam boxes are there.
Future<void> pumpHome(WidgetTester t, Widget w) async {
  await t.pumpWidget(const SizedBox()); // the progress page of the app before must not stay on top
  await t.pumpWidget(w);
  await t.pump();
  await openProgress(t);
}

Future<void> openProgress(WidgetTester t) async {
  final menu = find.byKey(const ValueKey('rd_menu'));
  if (menu.evaluate().isEmpty) return;
  Future<void> tick() async {
    for (var i = 0; i < 3; i++) {
      await t.pump(const Duration(milliseconds: 300)); // also: a toast of the page before has gone
    }
  }

  await tick();
  await t.tap(menu);
  await tick();
  await t.tap(find.byKey(const ValueKey('rd_p_progress')));
  await tick();
}

/// Back from "मेरी प्रगति" to the first page.
Future<void> closeProgress(WidgetTester t) async {
  final page = find.byKey(const ValueKey('rd_progress_page'));
  if (page.evaluate().isEmpty) return;
  Navigator.of(t.element(page)).pop();
  await t.pumpAndSettle();
}

/// Brings the thing on the screen, then touches it.
Future<void> press(WidgetTester t, Finder x) async {
  if (x.evaluate().isNotEmpty && find.ancestor(of: x.first, matching: find.byType(Scrollable)).evaluate().isNotEmpty) {
    await t.ensureVisible(x.first);
    await t.pump();
  }
  await t.tap(x);
}

/// "दौड़ शुरू करें", then a touch on the countdown: the run begins at once.
Future<void> startRun(WidgetTester t, String label) async {
  await t.tap(find.text(label));
  await t.pump();
  await t.tap(find.byKey(const ValueKey('rw_count')));
  await t.pump();
  await t.pump();
}

/// "तीन, दो, एक" of the countdown, in both languages: not the coach.
const countdown = ['तीन', 'दो', 'एक', 'Three', 'Two', 'One'];

/// The page's own scrolling list, whatever it is made of.
final pageList = find.byWidgetPredicate((w) => w is ScrollView).first;

/// Opens the settings sheet from the gear, or closes it.
Future<void> openSettings(WidgetTester t, {bool feedback = false}) async {
  await t.tap(find.byKey(const ValueKey('rd_gear')));
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  if (feedback) await press(t, find.byKey(const ValueKey('rd_fb_row')));
  await t.pump();
}

Future<void> closeSettings(WidgetTester t) async {
  await press(t, find.descendant(of: find.byKey(const ValueKey('rd_settings_sheet')), matching: find.byIcon(Icons.close_rounded)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump();
}
