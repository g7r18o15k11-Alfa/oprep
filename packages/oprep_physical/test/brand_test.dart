import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_physical/oprep_physical.dart';

void main() {
  tearDown(() => PStrings.brand = null);
  test('host का अपना नाम: रिपोर्ट, दौड़ के चित्र और सूचना में OPrep की जगह', () {
    const hi = PStrings('hi'), en = PStrings('en');
    expect(hi.t('rp_app'), 'OPrep ऐप');
    PStrings.brand = ('ALFA फ़िज़िकल', 'ALFA Physical');
    for (final k in ['rp_app', 'rp_cta', 'rp_text', 'rc_text', 'notif_title']) {
      expect(hi.t(k), isNot(contains('OPrep')), reason: k);
      expect(en.t(k), isNot(contains('OPrep')), reason: k);
    }
    expect((hi.t('rp_app'), en.t('rp_app'), hi.t('notif_title')), ('ALFA फ़िज़िकल ऐप', 'ALFA Physical app', 'ALFA फ़िज़िकल दौड़ चल रही है'));
  });
}
