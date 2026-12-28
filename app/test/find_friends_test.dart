// दोस्त खोजें: पन्ने की जाँच + चित्र (goldens/find/{रूप}_{भाषा}_{चौड़ाई}_*.png)
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/core/theme_mode.dart';
import 'package:oprep/engine/name_key.dart';
import 'package:oprep/screens/find_friends.dart';
import 'package:oprep/screens/friends.dart';
import 'package:oprep_style/plain.dart';

import 'comm/comm_support.dart';

Map<String, dynamic> person(String u, String n, {String g = 'M', String d = 'पटना', List<String> ex = const ['sipahi'], int lv = 1}) =>
    {'u': u, 'n': n, 'd': d, 'dk': districtKey(d), 'ex': {for (final e in ex) e: true}, 'lv': lv, 'eq': [], 'k': searchKeys(name: n, username: u), 'g': g, 'on': true};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true);
    await commFonts();
  });
  tearDown(() => Duo.light = Duo.simple = false);

  Future<void> tick(WidgetTester t, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  void people() {
    final db = commDb.docs;
    db['search/a1'] = person('rahul_patna', 'राहुल कुमार', lv: 3);
    db['search/a2'] = person('rk_yadav99', 'Rahul Yadav', d: 'गया', ex: ['ntpc', 'sipahi']);
    db['search/a3'] = person('rahulsingh_2026_xyz', 'राहुल प्रताप नारायण सिंह चौहान', d: 'पश्चिम चंपारण', lv: 6);
    db['search/a4'] = person('amit_x', 'अमित सिंह', d: '');
    db['search/b1'] = person('rahuli_f', 'राहुल कुमारी', g: 'F');
    for (final a in ['a1', 'a2', 'a3', 'a4']) {
      db['users/$a'] = {'username': db['search/$a']!['u'], 'minor': false};
      db['usernames/${db['search/$a']!['u']}'] = {'uid': a};
    }
    db['friends/u_me/list/a2'] = {'status': 'out', 'username': 'rk_yadav99'};
    for (var i = 0; i < 30; i++) {
      db['search/z${'$i'.padLeft(2, '0')}'] = person('siwan_$i', 'विकास', d: 'सीवान');
    }
  }

  for (final (look, lang, w, h, f) in [('dark', 'hi', 360.0, 800.0, 1.0), ('light', 'hi', 360.0, 800.0, 1.0), ('white', 'hi', 360.0, 800.0, 1.0), ('dark', 'hi', 320.0, 640.0, 1.3), ('light', 'en', 320.0, 640.0, 1.3), ('white', 'en', 320.0, 640.0, 1.0)]) {
    final tag = '${look}_${lang}_${w.toInt()}';
    testWidgets('पूरा रास्ता $tag', (t) async {
      commPhone(t, w: w, h: h);
      t.platformDispatcher.textScaleFactorTestValue = f;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final st = await make(t, lang: lang);
      people();
      await t.runAsync(() async => st.setLook(look));
      Future<void> pic(String n) => expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens/find/${tag}_$n.png'));
      Future<void> tap(String k) async {
        final x = find.byKey(ValueKey(k));
        await t.ensureVisible(x);
        await t.pump();
        await t.tap(x);
        await tick(t);
      }

      await t.pumpWidget(LookScope(st: st, child: app(st, const FindFriendsScreen(phase: .35))));
      await tick(t);
      await pic('1_पहली_बार');
      expect(find.byKey(const ValueKey('ff_text')), findsNothing);
      // बिना चुने बटन कुछ नहीं करता
      await tap('ff_start');
      expect(commDb.docs['search/u_me'], isNull);
      await tap('ff_g_M');
      await tap('ff_start');
      expect(commDb.docs['search/u_me']!['g'], 'M');
      await pic('2_खोज');

      await t.enterText(find.byKey(const ValueKey('ff_text')), 'rahul');
      await t.pump(const Duration(milliseconds: 500));
      await tick(t);
      await pic('3_नाम_से');
      expect(find.byKey(const ValueKey('ff_row_a1')), findsOneWidget);
      expect(find.byKey(const ValueKey('ff_row_a2')), findsOneWidget);
      expect(find.byKey(const ValueKey('ff_row_b1')), findsNothing);
      expect(find.byKey(const ValueKey('ff_ask_a2')), findsNothing, reason: 'भेज चुके');

      // छोटी प्रोफ़ाइल → अनुरोध
      await tap('ff_row_a1');
      expect(find.byKey(const ValueKey('ff_small')), findsOneWidget);
      await pic('4_छोटी_प्रोफ़ाइल');
      await tap('ff_small_ask');
      expect(commDb.docs['friends/u_me/list/a1']!['status'], 'out');
      expect(find.byKey(const ValueKey('ff_ask_a1')), findsNothing);

      // परीक्षा का फ़िल्टर
      await tap('ff_exam');
      await pic('5_परीक्षा');
      await tap('ff_ex_ntpc');
      expect(find.byKey(const ValueKey('ff_row_a1')), findsNothing);
      expect(find.byKey(const ValueKey('ff_row_a2')), findsOneWidget);
      await tap('ff_exam');
      await tap('ff_ex_all');

      // ज़िला: नाम हटाकर, सूची से; 20 + 10
      await tap('ff_clear');
      await tap('ff_district');
      await pic('6_ज़िला');
      await t.enterText(find.byKey(const ValueKey('ff_d_text')), 'siw');
      await tick(t, 2);
      await tap(lang == 'hi' ? 'ff_d_सीवान' : 'ff_d_Siwan');
      expect(find.byType(FoundTile, skipOffstage: false).evaluate().length, greaterThan(3));
      expect(t.state<FindFriendsScreenState>(find.byType(FindFriendsScreen)).shown, 20);
      await t.scrollUntilVisible(find.byKey(const ValueKey('ff_more')), 300, scrollable: find.byType(Scrollable).first);
      await tap('ff_more');
      expect(t.state<FindFriendsScreenState>(find.byType(FindFriendsScreen)).shown, 30);
      await t.scrollUntilVisible(find.byKey(const ValueKey('ff_wrong')), 400, scrollable: find.byType(Scrollable).first);
      await tick(t, 2);
      await pic('7_नीचे');
      await tap('ff_visible');
      expect(commDb.docs['search/u_me']!['on'], false);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }

  testWidgets('मेरे दोस्त: जोड़ें → खोज; 18 से कम → केवल यूज़रनेम; अनुरोध वापस लेने से पहले पूछे', (t) async {
    commPhone(t);
    final st = await make(t);
    people();
    await t.pumpWidget(app(st, const FriendsScreen(phase: .35)));
    await tick(t);
    await t.tap(find.byKey(const ValueKey('fr_cancel_a2')));
    await tick(t);
    expect(commDb.docs['friends/u_me/list/a2'], isNotNull);
    await t.tap(find.text(st.s.t('ff_cancel_ok')));
    await tick(t);
    expect(commDb.docs['friends/u_me/list/a2'], isNull);
    await t.tap(find.byKey(const ValueKey('fr_add_btn')));
    await tick(t);
    expect(find.byType(FindFriendsScreen), findsOneWidget);
    await t.binding.handlePopRoute();
    await tick(t);
    st.profile.dob = '2012-01-01';
    await t.tap(find.byKey(const ValueKey('fr_add_btn')));
    await tick(t);
    expect(find.byType(FindFriendsScreen), findsNothing);
    expect(find.byKey(const ValueKey('comm_field_0')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('कोई न मिले, छोटा नाम, नेट नहीं: साफ़ संदेश', (t) async {
    commPhone(t);
    final st = await make(t);
    commDb
      ..failCode = 'unavailable'
      ..failPaths.add('search');
    await t.pumpWidget(app(st, const FindFriendsScreen(phase: .35)));
    await tick(t);
    expect(find.text(st.s.t('cl_offline')), findsOneWidget);
    commDb.failCode = null;
    await t.tap(find.byKey(const ValueKey('ff_retry')));
    await tick(t);
    await t.tap(find.byKey(const ValueKey('ff_g_F')));
    await tick(t, 2);
    await t.tap(find.byKey(const ValueKey('ff_start')));
    await tick(t);
    await t.enterText(find.byKey(const ValueKey('ff_text')), 'र');
    await t.pump(const Duration(milliseconds: 500));
    await tick(t);
    expect(find.text(st.s.t('ff_short')), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('ff_text')), 'जगजीवन');
    await t.pump(const Duration(milliseconds: 500));
    await tick(t);
    expect(find.byKey(const ValueKey('ff_none')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}
