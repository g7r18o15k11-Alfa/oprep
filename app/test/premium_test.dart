import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/core/ed25519.dart';
import 'package:oprep/core/flavor.dart';
import 'package:oprep/core/premium.dart';
import 'package:oprep/core/pro_keys.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pro_sign.dart';

Uint8List _hex(String s) => Uint8List.fromList([for (var i = 0; i < s.length; i += 2) int.parse(s.substring(i, i + 2), radix: 16)]);

void main() {
  final id = premiumAppId('device-123');
  test('ID: 8 अक्षर, स्थिर, अलग फ़ोन = अलग', () {
    expect(id.length, 8);
    expect(premiumAppId('device-123'), id);
    expect(premiumAppId('device-124'), isNot(id));
  });
  test('तंत्र बंद (Play build) में कभी ताला नहीं', () {
    expect(Premium.instance.enabled, isFalse);
    expect(Premium.instance.topicLocked(5), isFalse);
    expect(Premium.instance.active(), isTrue);
  });
  test('ऐप में लिखी चाबियाँ सही रूप की और अलग-अलग', () {
    expect(kProSpareKey, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(kProRelayKey, matches(RegExp(r'^([0-9a-f]{64})?$')));
    expect(kProRelayKey, isNot(kProSpareKey));
  });

  group('Ed25519 (RFC 8032 के नमूने)', () {
    final v = [
      ('d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a', '', 'e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b'),
      ('3d4017c3e843895a92b70aa74d1b7ebc9c982ccf2ec4968cc0cd55f12af4660c', '72', '92a009a9f0d4cab8720e820b5f642540a2b27b5416503f8fb3762223ebdb69da085ac1e43e15996e458f3613d0f11d8c387b2eaeb4302aeeb00d291612bb0c00'),
      ('fc51cd8e6218a1a38da47ed00230f0580816ed13ba3303ac5deb911548908025', 'af82', '6291d657deec24024827e69c3abe01a30ce548a284743a445e3680d7db5ac3ac18ff9b538d16f290ae67f760984dc6594a7c15e9716ed28dc027beceea1ec40a'),
    ];
    test('सही हस्ताक्षर माने; एक भी बिट बदले तो नहीं', () {
      for (final (p, m, s) in v) {
        expect(ed25519Verify(_hex(p), _hex(m), _hex(s)), isTrue);
        for (final i in [0, 31, 32, 63]) {
          expect(ed25519Verify(_hex(p), _hex(m), _hex(s)..[i] ^= 1), isFalse, reason: '$i');
        }
        expect(ed25519Verify(_hex(p), [..._hex(m), 1], _hex(s)), isFalse);
        expect(ed25519Verify(_hex(p)..[0] ^= 1, _hex(m), _hex(s)), isFalse);
      }
    });
    test('S + L (वही हस्ताक्षर दूसरे रूप में), ग़लत लंबाई, वक्र से बाहर का बिंदु: नहीं', () {
      final l = (BigInt.one << 252) + BigInt.parse('27742317777372353535851937790883648493');
      final s = _hex(v[1].$3);
      var n = s.sublist(32).reversed.fold(BigInt.zero, (n, x) => (n << 8) | BigInt.from(x)) + l;
      for (var i = 32; i < 64; i++, n >>= 8) {
        s[i] = (n & BigInt.from(255)).toInt();
      }
      expect(ed25519Verify(_hex(v[1].$1), _hex('72'), s), isFalse);
      expect(ed25519Verify(_hex(v[1].$1), _hex('72'), s.sublist(1)), isFalse);
      expect(ed25519Verify(List.filled(32, 255), _hex('72'), _hex(v[1].$3)), isFalse);
      expect(ed25519Verify(_hex('02${'00' * 31}'), _hex('72'), _hex(v[1].$3)), isFalse);
    });
  });

  group('PRO की पर्ची', () {
    final keys = [testPub()];
    late SharedPreferences prefs;
    final p = Premium.instance;
    final day = DateTime(2027, 1, 1);
    Future<void> boot([Map<String, Object> saved = const {}]) async {
      SharedPreferences.setMockInitialValues(saved);
      prefs = await SharedPreferences.getInstance();
      p.setAccount(null);
      await p.init(prefs, deviceIdForTest: 'device-123');
      p.setAccount('u_1');
    }

    setUp(() {
      Flavor.debugOverride = Flavor.direct;
      Premium.debugKeys = keys;
    });
    tearDown(() {
      p.setAccount(null);
      Flavor.debugOverride = null;
      Premium.debugKeys = null;
    });

    test('पे-रिले (Python) की असली पर्ची ऐप में चलती है', () {
      const raw = 'R.ABCDEFGH.271220.270105.ELNmYv8JcZj9JYPE2pgzkLzLVcWNg-AoJR5nD52jYxnwjyZ7PIl65lD3qn-NXtcHACEEpBeln7XXvp_grKiOBw';
      expect(proAccount('u_test'), '6de93b10834990b1991a81f1f3fe582f');
      expect(testPub(), '03a107bff3ce10be1d70dd18e74bc09967e4d6309ba50d5f1ddc8664125531b8');
      expect(readLease(raw, appId: 'ABCDEFGH', uid: 'u_test', keys: keys), (exp: '271220', until: '270105'));
      expect(testLease('ABCDEFGH', 'u_test', '271220', '270105'), raw);
    });

    test('दूसरा फ़ोन, दूसरा खाता, बदली तारीख़, दूसरी चाबी, पुराने कोड, कचरा: कुछ नहीं खुलता', () async {
      await boot();
      final good = testLease(id, 'u_1', '271220', '270105');
      for (final bad in [
        testLease('ABCDEFGH', 'u_1', '271220', '270105'),
        testLease(id, 'u_2', '271220', '270105'),
        good.replaceFirst('271220', '991231'),
        good.replaceFirst('270105', '991231'),
        testLease(id, 'u_1', '271220', '270105', seed: List.filled(32, 9)),
        '991231-ABCD-EFGH', '', 'R.', good.substring(0, good.length - 1), '$good=', good.replaceFirst('R.', 'S.'),
      ]) {
        expect(await p.apply(bad), isFalse, reason: bad);
        expect(p.active(day), isFalse);
      }
      expect(await p.apply(good), isTrue);
      expect(p.active(day), isTrue);
      expect(p.exp, '271220');
      // ऊपर की पंक्तियों में हस्ताक्षर भी सही था, इसलिए मनाही सच में खाते/फ़ोन की जाँच से है
      expect(utf8.encode(good).length, lessThan(130));
    });

    test('पर्ची 7 दिन बाद रुकती है (PRO बचा हो तो नेट माँगे), नई आते ही लौटती है', () async {
      await boot();
      await p.apply(testLease(id, 'u_1', '271220', '270105'));
      expect(p.active(DateTime(2027, 1, 5, 23)), isTrue);
      expect(p.active(DateTime(2027, 1, 6)), isFalse);
      await p.apply(testLease(id, 'u_1', '271220', '270112'));
      expect(p.active(DateTime(2027, 1, 6)), isTrue);
      await p.apply(testLease(id, 'u_1', '991231', '200101'));
      expect(p.needNet, isTrue);
      await p.apply(testLease(id, 'u_1', '200101', '200101'));
      expect(p.needNet, isFalse, reason: 'PRO ख़ुद ही पूरा हो चुका');
    });

    test('खाते के साथ: लॉगआउट पर PRO बंद, दूसरे खाते में नहीं, उसी खाते में ऐप दोबारा खुलने पर भी चालू', () async {
      await boot();
      await p.apply(testLease(id, 'u_1', '991231', '991231'));
      expect(p.setAccount(null), isTrue);
      expect(p.active(), isFalse);
      p.setAccount('u_2');
      expect(p.active(), isFalse);
      p.setAccount('u_1');
      expect(p.active(), isTrue);
      expect(p.setAccount('u_1'), isFalse);
      await p.init(prefs, deviceIdForTest: 'device-123');
      expect(p.active(), isTrue);
      await p.init(prefs, deviceIdForTest: 'device-999');
      expect(p.active(), isFalse, reason: 'फ़ाइल दूसरे फ़ोन में रख दी');
      await p.init(prefs, deviceIdForTest: 'device-123');
      await p.drop();
      expect(p.active(), isFalse, reason: 'पैसा लौटा');
      expect(p.exp, '');
    });

    test('पुराने ऐप में खुला PRO: अपडेट पर न जाए, पर 31 जन 2027 के बाद बिना खाते के नहीं; असली पर्ची आते ही छूट ख़त्म', () async {
      await boot({'premium_exp': '991231'});
      expect(p.active(day), isTrue);
      expect(p.active(DateTime(2027, 1, 31, 23)), isTrue);
      expect(p.active(DateTime(2027, 2, 1)), isFalse);
      await p.drop();
      expect(p.active(day), isTrue, reason: 'रिले में दर्ज नहीं, फिर भी छूट की तारीख़ तक');
      await p.apply(testLease(id, 'u_1', '270301', '270108'));
      expect(p.exp, '270301');
      expect(prefs.getString('premium_exp'), isNull);
      await boot({'premium_exp': '261231'});
      expect(p.active(day), isFalse, reason: 'अवधि पूरी');
      await boot({'premium_exp': 'zzz'});
      expect(p.active(day), isFalse);
    });

    test('रिले की चाबी न लिखी हो तो तंत्र बंद', () {
      Premium.debugKeys = ['', testPub()];
      expect(p.enabled, isFalse);
    });
  });
}
