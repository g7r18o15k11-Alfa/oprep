import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/tutor/voice_consent.dart';

void main() {
  test('जवाब न देना = नहीं; हाँ वाला ही रिकॉर्ड हो; फ़ैसला बदल सके; नई रिकॉर्डिंग पर फिर सवाल', () {
    final v = VoiceConsent();
    expect(v.mixNow([]), false); // रिकॉर्डिंग नहीं चल रही
    v.start();
    expect(v.of('a'), null);
    expect(v.mixNow(['a']), false);
    v.answer('a', true);
    expect(v.mixNow(['a']), true);
    expect(v.mixNow(['a', 'b']), false); // एक ने भी हाँ नहीं की तो मिली आवाज़ नहीं
    v.answer('a', false);
    expect(v.mixNow(['a']), false);
    v.answer('a', true);
    v.stop();
    v.start();
    expect(v.mixNow(['a']), false);
  });
}
