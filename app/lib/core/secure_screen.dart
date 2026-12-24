// 🔒 स्क्रीनशॉट/स्क्रीन-रिकॉर्ड बंद (खंड SB2_voice): Android विंडो पर FLAG_SECURE — केवल उन पन्नों पर जो इसे माँगें
// (अभी केवल OPrep Study Bot)। पन्ना छोड़ते ही हटता है, ताकि बाक़ी ऐप में स्क्रीनशॉट-शेयर / रिकॉर्ड-एंड-शेयर चलते रहें।
// MainActivity.kt का छोटा channel "oprep/secure" (on/off) — कोई तीसरे-पक्ष पैकेज नहीं। दोहरा/घोंसलेदार उपयोग: गिनती से।
import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';

class SecureScreen {
  SecureScreen._();

  static const channel = MethodChannel('oprep/secure');
  static int _refs = 0;

  /// अभी कितने पन्नों ने माँगा है (0 = बंद)
  static int get refs => _refs;

  /// पन्ना खुला: पहली माँग पर FLAG_SECURE चालू
  static void acquire() {
    _refs++;
    if (_refs == 1) _send('on');
  }

  /// पन्ना बंद: आख़िरी पर FLAG_SECURE हटे
  static void release() {
    if (_refs == 0) return;
    _refs--;
    if (_refs == 0) _send('off');
  }

  static void _send(String m) {
    // Android के बाहर / टेस्ट में channel न हो तो चुप
    unawaited(channel.invokeMethod<bool>(m).then<void>((_) {}, onError: (_) {}));
  }

  @visibleForTesting
  static void debugReset() => _refs = 0;
}

/// सुनते समय (वन-लाइनर ऑडियो) स्क्रीन अपने-आप न बुझे — वरना आवाज़ आधे मिनट में रुक जाती। वही channel ("awake_on/off")।
class KeepAwake {
  KeepAwake._();
  static void set(bool on) =>
      unawaited(SecureScreen.channel.invokeMethod<bool>(on ? 'awake_on' : 'awake_off').then<void>((_) {}, onError: (_) {}));
}
