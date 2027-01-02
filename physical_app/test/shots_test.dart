// झलक के चित्र (repo में नहीं): SHOTS=/कोई/folder/ flutter test --update-goldens test/shots_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  final dir = Platform.environment['SHOTS'];
  if (dir == null || !autoUpdateGoldenFiles) return;
  setUpApp();
  Future<void> shot(String n) => expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$dir$n.png')));

  testWidgets('पहला पन्ना', (t) async {
    final st = await open();
    await show(t, st);
    await t.enterText(key('pf_name'), 'राहुल कुमार');
    await tap(t, key('slab_M'));
    await tap(t, key('exam_sipahi'));
    await tap(t, key('exam_homeguard'));
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(t);
    await shot('01_onboarding');
  });
  for (final (n, look) in [('02_home_dark', 'dark'), ('03_home_light', 'light'), ('04_home_white', 'white')]) {
    testWidgets(n, (t) async {
      final st = await open();
      fill(st, look: look);
      await show(t, st);
      await shot(n);
    });
  }
  testWidgets('मेनू, ऐप के बारे में', (t) async {
    final st = await open();
    fill(st);
    await show(t, st);
    await tap(t, key('rd_menu'));
    await shot('05_menu');
    await tap(t, key('m_about'));
    await shot('06_about');
  });
  testWidgets('छोटा फ़ोन', (t) async {
    final st = await open();
    fill(st);
    await show(t, st, w: 320, h: 640, scale: 1.3);
    await shot('08_home_320_x13');
  });
  // बाकी थीम में जाँच के लिए (माँगे गए आठ में नहीं)
  final extra = Platform.environment['EXTRA'];
  if (extra == null) return;
  Future<void> more(String n) => expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$extra$n.png')));
  for (final look in ['light', 'white']) {
    testWidgets('और: $look', (t) async {
      final st = await open();
      st.setLook(look);
      await show(t, st);
      await tap(t, key('slab_M'));
      await more('onb_$look');
      fill(st, look: look, lang: 'en');
      await show(t, st);
      await tap(t, key('rd_menu'));
      await more('menu_$look');
      await tap(t, key('m_about'));
      await more('about_$look');
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await settle(t);
      await tap(t, key('rd_menu'));
      await tap(t, key('m_wipe'));
      await more('wipe_$look');
      await tap(t, key('confirm_no'));
      await tap(t, key('rd_menu'));
      await tap(t, key('m_backup'));
      await more('backup_$look');
    });
  }
  testWidgets('और: छोटा', (t) async {
    final st = await open();
    await show(t, st, w: 320, h: 640, scale: 1.3);
    await more('onb_320');
    fill(st, lang: 'en');
    await show(t, st, w: 320, h: 640, scale: 1.3);
    await tap(t, key('rd_menu'));
    await more('menu_320');
  });
  testWidgets('और: दौड़ का पन्ना', (t) async {
    final st = await open();
    fill(st, look: 'light');
    await show(t, st);
    await tap(t, find.byIcon(Icons.play_arrow_rounded));
    await more('run_light');
  });
}
