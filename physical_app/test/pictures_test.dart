// नए पन्नों के चित्र: SHOTS=/कहीं/ flutter test --update-goldens test/pictures_test.dart
import 'dart:io';

import 'package:alfa_physical/app_state.dart';
import 'package:alfa_physical/language.dart';
import 'package:alfa_physical/pro.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';

import 'support.dart';

void main() {
  final dir = Platform.environment['SHOTS'];
  setUpApp();
  setUpAll(() async {
    final f = File('/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf');
    if (!f.existsSync()) return;
    await (FontLoader('NotoColorEmoji')..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())))).load();
  });
  Future<void> shot(WidgetTester t, String n) async {
    await t.runAsync(() => precacheImage(PageBack.stadiumArt, t.element(find.byType(Scaffold).first)));
    await settle(t);
    if (dir != null && autoUpdateGoldenFiles) await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$dir$n.png')));
  }

  for (final (id, look, w, h, k) in [('', 'dark', 360.0, 800.0, 1.0), ('white_', 'white', 360.0, 800.0, 1.0), ('small_', 'dark', 320.0, 640.0, 1.3)]) {
    testWidgets('भाषा → किसकी तैयारी; PRO $look $w', (t) async {
      final st = await open();
      st.setLook(look);
      await show(t, st, w: w, h: h, scale: k);
      expect(find.byType(LanguageScreen), findsOneWidget);
      expectClean(t, 'भाषा');
      await shot(t, '${id}app_1_language');
      await tap(t, key('lang_hi'));
      expect(st.langChosen, isTrue);
      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(MaterialPageRoute<void>(builder: (_) => PathScreen(onExam: () {})));
      await settle(t);
      expectClean(t, 'रास्ता', within: find.byType(PathScreen));
      await shot(t, '${id}app_2_path');
      nav.pop();
      await settle(t);
      nav.push(MaterialPageRoute<void>(builder: (_) => const ProScreen()));
      await settle(t);
      expectClean(t, 'PRO', within: find.byType(ProScreen));
      await shot(t, '${id}app_3_pro');
      expect(AppScope.read(t.element(find.byType(ProScreen))).locked, isFalse);
      await tap(t, key('pro_elite'));
      expectClean(t, 'एलिट', within: find.byType(ProScreen));
      expect(key('pro_pay'), findsNothing, reason: 'दाम पक्का होने तक एलिट की ख़रीद बंद');
      await shot(t, '${id}app_5_elite');
    });
  }

  testWidgets('मेनू', (t) async {
    final st = await open();
    st.chooseLang('hi');
    fill(st);
    await show(t, st);
    await tap(t, key('rd_menu'));
    await shot(t, 'app_4_menu');
  });
}
