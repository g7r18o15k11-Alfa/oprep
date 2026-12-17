import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/core/premium.dart';

void main() {
  const secret = 'TEST-SECRET-ONLY';
  final id = premiumAppId('device-123');
  final today = DateTime(2026, 12, 17);
  // परीक्षण-कोड उसी सूत्र से बनाते हैं जिससे असली बनेंगे (secret केवल test का)
  test('ID: 8 अक्षर, स्थिर, अलग फ़ोन = अलग', () {
    expect(id.length, 8);
    expect(premiumAppId('device-123'), id);
    expect(premiumAppId('device-124'), isNot(id));
  });
  test('ग़लत/टूटा कोड → null; secret ख़ाली → null', () {
    expect(checkUnlockCode('abc', secret: secret, appId: id, today: today), isNull);
    expect(checkUnlockCode('270131-AAAA-AAAA', secret: secret, appId: id, today: today), isNull);
    expect(checkUnlockCode('270131-AAAA-AAAA', secret: '', appId: id, today: today), isNull);
  });
  test('सही कोड: तारीख़ बाक़ी = ok, निकली = expired, दूसरे फ़ोन का कोड नहीं चलता', () {
    String make(String sec, String who, String exp) => codeFor(sec, who, exp);
    final good = make(secret, id, '270131');
    final r = checkUnlockCode(good, secret: secret, appId: id, today: today)!;
    expect(r.expired, isFalse);
    expect(checkUnlockCode(good.toLowerCase().replaceAll('-', ' '), secret: secret, appId: id, today: today), isNotNull);
    expect(checkUnlockCode(make(secret, id, '260101'), secret: secret, appId: id, today: today)!.expired, isTrue);
    expect(checkUnlockCode(make(secret, premiumAppId('other'), '270131'), secret: secret, appId: id, today: today), isNull);
    expect(checkUnlockCode(make(secret, 'ALL', '991231'), secret: secret, appId: id, today: today)!.exp, '991231');
  });
  test('तंत्र बंद (Play build) में कभी ताला नहीं', () {
    expect(Premium.instance.enabled, isFalse);
    expect(Premium.instance.topicLocked(5), isFalse);
    expect(Premium.instance.active(), isTrue);
  });
}
