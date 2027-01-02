// नए पन्नों के चित्र: SHOTS=/कहीं/ flutter test --update-goldens test/pictures_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:alfa_physical/academy.dart';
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

  test('अकादमी की फ़ाइल: ढाँचा, ग़लत फ़ाइल, नेट नहीं, फ़ोटो एक बार', () async {
    final raw = File('assets/alfa/alfa.json').readAsBytesSync();
    final x = AcademyInfo.parse(utf8.decode(raw))!;
    expect((x.won.length, x.apps.length, x.name.en, x.phone), (7, 3, 'Md Johar', '+919955150786'));
    expect(AcademyInfo.parse('{"v":1}'), isNull);
    expect(AcademyInfo.parse('<html>'), isNull);
    expect(AcademyInfo.parse('{"v":1,"contact":{"phone":"javascript:1"},"mentor":{"photo":"https://evil.example/a.jpg"}}')!.photo, isNull);
    final asked = <String>[];
    var net = true;
    AcademyStore store() => AcademyStore(
        dir: () async => tmp,
        get: (u, _) async {
          asked.add(u);
          return !net ? null : (u == academyUrl ? raw : [1, 2, 3]);
        });
    expect((await store().refresh())!.won.length, 7);
    expect(asked.every((u) => !u.contains('?')), isTrue, reason: 'पते के साथ कुछ नहीं जाता');
    asked.clear();
    await store().refresh();
    expect(asked, [academyUrl], reason: 'फ़ोटो दोबारा नहीं उतरती');
    net = false;
    expect(await store().refresh(), isNull);
    expect((await store().load()).won.length, 7, reason: 'बिना नेट पिछली प्रति');
  });

  for (final (id, look, w, h, k) in [('', 'dark', 360.0, 800.0, 1.0), ('white_', 'white', 360.0, 800.0, 1.0), ('small_', 'dark', 320.0, 640.0, 1.3)]) {
    testWidgets('ALFA ACADEMY और दूसरे ऐप $look $w', (t) async {
      rootBundle.clear(); // पिछले टेस्ट का Future इस टेस्ट की घड़ी में पूरा नहीं होता
      final st = await open();
      st.chooseLang('hi');
      fill(st);
      st.setLook(look);
      await show(t, st, w: w, h: h, scale: k);
      final store = AcademyStore(dir: () async => tmp, get: (_, _) async => null);
      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      for (final (n, apps) in [('academy', false), ('apps', true)]) {
        nav.push(MaterialPageRoute<void>(builder: (_) => AcademyScreen(key: ValueKey(n), apps: apps, store: store)));
        await settle(t);
        for (var i = 0; i < 80 && find.descendant(of: find.byKey(ValueKey(n)), matching: find.byType(ListView)).evaluate().isEmpty; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
          await t.pump();
        }
        await t.runAsync(() async {
          for (final e in find.byType(Image).evaluate()) {
            await precacheImage((e.widget as Image).image, e, onError: (_, _) {});
          }
        });
        await settle(t);
        expectClean(t, n, within: find.byKey(ValueKey(n)));
        await shot(t, '$id$n');
        if (!apps) {
          await t.drag(find.descendant(of: find.byKey(ValueKey(n)), matching: find.byType(ListView)), const Offset(0, -400));
          await settle(t);
          expectClean(t, n, within: find.byKey(ValueKey(n)));
          await shot(t, '$id${n}_2');
        }
      }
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
