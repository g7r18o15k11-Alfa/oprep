// दोस्त-खोज का हिसाब (सर्वर के नियम: firebase/tests/search.test.mjs)
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/find_service.dart';
import 'package:oprep/cloud/together_service.dart';
import 'package:oprep/engine/name_key.dart';

import 'comm/comm_support.dart';

Map<String, dynamic> person(String u, String n, {String g = 'M', bool on = true, String d = 'पटना', List<String> ex = const ['sipahi']}) =>
    {'u': u, 'n': n, 'd': d, 'dk': districtKey(d), 'ex': {for (final e in ex) e: true}, 'lv': 1, 'eq': [], 'k': searchKeys(name: n, username: u), 'g': g, 'on': on};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('oprep/device'), (call) async => call.method == 'simCountry' ? 'in' : true));

  testWidgets('चालू करने से पहले कुछ नहीं; फिर नाम, username, ज़िला, परीक्षा, पन्ने, ब्लॉक, छिपना', (t) async {
    final st = await make(t);
    final f = FindService.of(st.cloud);
    await t.runAsync(() async {
      await f.load();
      expect(f.gender, isNull);
      expect(commDb.docs['search/u_me'], isNull, reason: 'बिना हाँ के कोई नाम खोज में नहीं');
      expect((await f.search(const FindQuery(text: 'राहुल'))).rows, isEmpty);

      final db = commDb.docs;
      db['search/a1'] = person('rahul_1', 'राहुल कुमार');
      db['search/a2'] = person('rk_99', 'Rahul Yadav', d: 'Gaya', ex: ['ntpc']);
      db['search/a3'] = person('amit_x', 'अमित सिंह');
      db['search/a4'] = person('rahul', 'सोनू');
      db['search/a5'] = person('hidden_m', 'राहुल छिपा', on: false);
      db['search/b1'] = person('rahul_ki_behan', 'राहुल कुमारी', g: 'F');

      expect(await f.start('M'), isNull);
      final me = db['search/u_me']!;
      expect((me['n'], me['g'], me['on'], me['dk'], me['u']), ('आरव कुमार', 'M', true, 'kishanganj', 'aarav_kne'));
      expect(me.keys.toSet(), {'u', 'n', 'd', 'dk', 'ex', 'lv', 'eq', 'k', 'g', 'on', 'at'}, reason: 'जन्मतिथि, ईमेल, फ़ोन, श्रेणी नहीं');

      Future<List<String>> who(FindQuery q) async => [for (final p in (await f.search(q)).rows) p.username];
      expect(await who(const FindQuery(text: 'राहुल')), ['rahul_1', 'rk_99']);
      expect(await who(const FindQuery(text: 'rahul')), ['rahul', 'rahul_1', 'rk_99'], reason: 'पूरा username सबसे ऊपर');
      expect(await who(const FindQuery(text: '@rahul_1')), ['rahul_1', 'rk_99']);
      expect(await who(const FindQuery(text: 'rahul yadav')), ['rk_99']);
      expect(await who(const FindQuery(district: 'Patna')), ['rahul_1', 'amit_x', 'rahul']);
      expect(await who(const FindQuery(text: 'rahul', district: 'पटना')), ['rahul', 'rahul_1']);
      expect(await who(const FindQuery(text: 'rahul', exam: 'ntpc')), ['rk_99']);
      expect(await who(const FindQuery(text: 'rahul', exam: 'ntpc', district: 'पटना')), isEmpty);
      expect(await who(const FindQuery(text: 'र')), isEmpty);
      expect(await who(const FindQuery(text: 'र', district: 'पटना')), isEmpty);
      expect(const FindQuery(exam: 'ntpc').ready, isFalse);
      expect(await who(const FindQuery(text: 'aarav')), isEmpty, reason: 'ख़ुद नहीं');

      await TogetherService.of(st.cloud).block(const FriendRow(uid: 'a1', username: 'rahul_1', status: 'none'));
      expect(await who(const FindQuery(text: 'राहुल')), ['rk_99']);

      // पन्ने: 45 लोग → 20 + 20 + 5, कोई दोहराव नहीं
      for (var i = 0; i < 45; i++) {
        db['search/z${'$i'.padLeft(2, '0')}'] = person('gaya_$i', 'विकास', d: 'सीवान');
      }
      final seen = <String>[];
      String? at;
      final sizes = <int>[];
      do {
        final p = await f.search(const FindQuery(district: 'siwan'), after: at);
        sizes.add(p.rows.length);
        seen.addAll([for (final x in p.rows) x.uid]);
        at = p.next;
      } while (at != null);
      expect(sizes, [20, 20, 5]);
      expect(seen.toSet().length, 45);

      expect(await f.setVisible(false), isNull);
      expect(db['search/u_me']!['on'], false);
      // लिंग दोबारा चुनने से नहीं बदलता
      await f.start('F');
      expect(db['search/u_me']!['g'], 'M');
    });
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('नाम/ज़िला/username बदले तो खोज में भी; नाम में लिखा नंबर बाहर नहीं; "अन्य" कभी नहीं दिखता', (t) async {
    final st = await make(t);
    final f = FindService.of(st.cloud);
    await t.runAsync(() async {
      await f.start('M');
      st.profile
        ..name = 'राहुल 9876543210'
        ..district = 'पटना';
      await st.cloud.pushProfile();
      expect(commDb.docs['search/u_me']!['n'], 'राहुल');
      expect(commDb.docs['search/u_me']!['dk'], 'patna');
      expect(await st.cloud.changeUsername('rahul_new'), isNull);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(commDb.docs['search/u_me']!['u'], 'rahul_new');
      final w = commDb.writes;
      await f.refresh();
      expect(commDb.writes, w, reason: 'कुछ न बदला हो तो लिखावट नहीं');
      st.profile.dob = '2012-01-01'; // 18 से कम
      await st.cloud.pushProfile();
      expect(commDb.docs['search/u_me']!['on'], false);
      expect(f.canList, isFalse);
    });
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('"अन्य": सूची नहीं', (t) async {
    final st = await make(t);
    await t.runAsync(() async {
      final f = FindService.of(st.cloud);
      await f.start('T');
      expect(commDb.docs['search/u_me']!['on'], false);
      expect(f.canList, isFalse);
    });
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('अनुरोध: 24 घंटे में 20, 21वें पर साफ़ संदेश; खोज चालू न हो तो पहले जैसा; खाता मिटे तो खोज से भी', (t) async {
    final st = await make(t);
    await t.runAsync(() async {
      for (var i = 0; i < 22; i++) {
        commDb.docs['usernames/p_$i'] = {'uid': 'p$i'};
        commDb.docs['users/p$i'] = {'username': 'p_$i', 'minor': false};
      }
      expect(await st.cloud.requestFriend('p_21'), isNull);
      expect(commDb.docs['friendQuota/u_me'], isNull);
      await FindService.of(st.cloud).start('M');
      for (var i = 0; i < 20; i++) {
        expect(await st.cloud.requestFriend('p_$i'), isNull, reason: '$i');
      }
      expect(commDb.docs['friendQuota/u_me']!['n'], 20);
      expect(await st.cloud.requestFriend('p_20'), 'ff_limit');
      expect(commDb.docs['friends/u_me/list/p20'], isNull);
      commDb.docs['friendQuota/u_me']!['from'] = st.now.subtract(const Duration(hours: 24));
      expect(await st.cloud.requestFriend('p_20'), isNull);
      expect(commDb.docs['friendQuota/u_me']!['n'], 1);

      expect(await st.cloud.deleteAccount(), isNull);
      expect(commDb.docs.keys.where((k) => k == 'search/u_me' || k == 'friendQuota/u_me'), isEmpty);
    });
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('सर्वर पर नए नियम न हों: खोज साफ़ संदेश दे, पुराना अनुरोध और खाता मिटाना चलता रहे', (t) async {
    final st = await make(t);
    await t.runAsync(() async {
      commDb.docs['usernames/p_1'] = {'uid': 'p1'};
      commDb.docs['users/p1'] = {'username': 'p_1'};
      commDb
        ..failCode = 'permission-denied'
        ..failPaths.add('search');
      expect(await FindService.of(st.cloud).start('M'), 'cl_rules');
      expect(await st.cloud.requestFriend('p_1'), isNull);
      expect(await st.cloud.deleteAccount(), isNull);
    });
    await t.pumpWidget(const SizedBox());
  });
}
