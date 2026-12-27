// नक़ली पे-रिले: असली Ed25519 हस्ताक्षर वाली PRO-पर्ची (टेस्ट की चाबी से)
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:oprep/core/ed25519.dart';
import 'package:oprep/core/premium.dart';

final _l = (BigInt.one << 252) + BigInt.parse('27742317777372353535851937790883648493');
BigInt _int(List<int> b) => b.reversed.fold(BigInt.zero, (n, x) => (n << 8) | BigInt.from(x));

/// टेस्ट की निजी चाबी: 00 01 02 … 1f
final List<int> kTestSeed = [for (var i = 0; i < 32; i++) i];

(BigInt, List<int>) _parts(List<int> seed) {
  final h = sha512.convert(seed).bytes;
  return ((_int(h.sublist(0, 32)) & ((BigInt.one << 254) - BigInt.from(8))) | (BigInt.one << 254), h.sublist(32));
}

String testPub([List<int>? seed]) => [for (final b in ed25519Base(_parts(seed ?? kTestSeed).$1)) b.toRadixString(16).padLeft(2, '0')].join();

Uint8List testSign(List<int> msg, [List<int>? seed]) {
  final (a, pre) = _parts(seed ?? kTestSeed);
  final r = _int(sha512.convert([...pre, ...msg]).bytes) % _l, big = ed25519Base(r);
  final s = (r + _int(sha512.convert([...big, ...ed25519Base(a), ...msg]).bytes) * a) % _l;
  return Uint8List.fromList([...big, for (var i = 0; i < 32; i++) ((s >> (8 * i)) & BigInt.from(255)).toInt()]);
}

String testLease(String appId, String uid, String exp, String until, {List<int>? seed}) =>
    'R.$appId.$exp.$until.${base64Url.encode(testSign(utf8.encode('oprep-pro|1|$appId|${proAccount(uid)}|$exp|$until'), seed)).replaceAll('=', '')}';
