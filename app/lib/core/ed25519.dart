// Ed25519 हस्ताक्षर की जाँच (RFC 8032), केवल जाँच: ऐप में निजी चाबी कभी नहीं होती।
// PRO की पर्ची ([Premium]) इसी से परखी जाती है। छोटा और सीधा रूप: दिन में एक-दो जाँच, कुछ मिलीसेकंड।
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha512;
import 'package:flutter/foundation.dart' show visibleForTesting;

final _p = (BigInt.one << 255) - BigInt.from(19);
final _l = (BigInt.one << 252) + BigInt.parse('27742317777372353535851937790883648493');
final _d = (-BigInt.from(121665) * BigInt.from(121666).modInverse(_p)) % _p;
final _i = BigInt.two.modPow((_p - BigInt.one) >> 2, _p);
final _g = _decode(_le(BigInt.from(4) * BigInt.from(5).modInverse(_p) % _p))!;

typedef _Pt = (BigInt, BigInt, BigInt, BigInt);

BigInt _int(List<int> b) => b.reversed.fold(BigInt.zero, (n, x) => (n << 8) | BigInt.from(x));
Uint8List _le(BigInt n) => Uint8List.fromList([for (var i = 0; i < 32; i++) ((n >> (8 * i)) & BigInt.from(255)).toInt()]);

_Pt _add(_Pt p, _Pt q) {
  final a = (p.$2 - p.$1) * (q.$2 - q.$1) % _p, b = (p.$2 + p.$1) * (q.$2 + q.$1) % _p;
  final c = BigInt.two * p.$4 * q.$4 * _d % _p, d = BigInt.two * p.$3 * q.$3 % _p;
  final e = b - a, f = d - c, g = d + c, h = b + a;
  return (e * f % _p, g * h % _p, f * g % _p, e * h % _p);
}

_Pt _mul(BigInt n, _Pt p) {
  _Pt q = (BigInt.zero, BigInt.one, BigInt.one, BigInt.zero);
  for (var i = n.bitLength - 1; i >= 0; i--) {
    q = _add(q, q);
    if ((n >> i).isOdd) q = _add(q, p);
  }
  return q;
}

_Pt? _decode(List<int> b) {
  final n = _int(b), y = n & ((BigInt.one << 255) - BigInt.one);
  if (y >= _p) return null;
  final y2 = y * y % _p, xx = (y2 - BigInt.one) * (_d * y2 + BigInt.one).modInverse(_p) % _p;
  var x = xx.modPow((_p + BigInt.from(3)) >> 3, _p);
  if ((x * x - xx) % _p != BigInt.zero) x = x * _i % _p;
  if ((x * x - xx) % _p != BigInt.zero) return null;
  final odd = (n >> 255) == BigInt.one;
  if (x == BigInt.zero && odd) return null;
  if (x.isOdd != odd) x = _p - x;
  return (x, y, BigInt.one, x * y % _p);
}

/// [sig] (64 बाइट) सच में [pub] (32 बाइट) की निजी चाबी से [msg] पर है?
bool ed25519Verify(List<int> pub, List<int> msg, List<int> sig) {
  if (pub.length != 32 || sig.length != 64) return false;
  final s = _int(sig.sublist(32)), a = _decode(pub), r = _decode(sig.sublist(0, 32));
  if (s >= _l || a == null || r == null) return false;
  final k = _int(sha512.convert([...sig.sublist(0, 32), ...pub, ...msg]).bytes) % _l;
  final x = _mul(s, _g), y = _add(r, _mul(k, a));
  return (x.$1 * y.$3 - y.$1 * x.$3) % _p == BigInt.zero && (x.$2 * y.$3 - y.$2 * x.$3) % _p == BigInt.zero;
}

/// टेस्ट में नक़ली रिले की पर्ची बनाने को: n × आधार-बिंदु, 32 बाइट में
@visibleForTesting
Uint8List ed25519Base(BigInt n) {
  final q = _mul(n, _g), z = q.$3.modInverse(_p);
  return _le((q.$2 * z % _p) | ((q.$1 * z % _p).isOdd ? BigInt.one << 255 : BigInt.zero));
}
