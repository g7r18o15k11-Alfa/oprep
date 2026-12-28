// ऐप के दो रूप (Android productFlavors, निदेशक 3 दिसंबर 2026):
//   oprep     → in.oprep.app        "OPrep" — सारी परीक्षाएँ (पहले जैसा, default)
//   constable → in.oprep.constable  "OPrep Bihar Police Constable" — सिर्फ़ बिहार पुलिस सिपाही; परीक्षा चुनने/बदलने का
//               कोई विकल्प कहीं नहीं (onboarding में परीक्षा-चरण नहीं, "परीक्षा बदलें" नहीं, सूचियों में सिर्फ़ सिपाही)।
// रूप `flutter build … --flavor <नाम>` से आता है (appFlavor); pubspec का `default-flavor: oprep`।
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show appFlavor;

class Flavor {
  Flavor._();

  static const oprep = 'oprep';
  static const constable = 'constable';

  /// सीधा APK (Drive/WhatsApp) — in.alfaacademy.oprep.direct: Razorpay से भुगतान, केवल अकादमी की परख के लिए
  static const direct = 'direct';

  /// Play Store वाले रूप में PRO, डाउट-पैक, फ़्री महीना और ताले? बिल्ड में `--dart-define=OPREP_PLAY_PAY=true`।
  /// बंद = पहले जैसा Play वाला ऐप: सब खुला, ख़रीद का कोई शब्द नहीं
  static const _playPay = bool.fromEnvironment('OPREP_PLAY_PAY');
  static bool? _playPayOverride;
  @visibleForTesting
  static set debugPlayPay(bool? v) => _playPayOverride = v;

  /// Play Store वाला रूप, जिसमें Google Play से ख़रीद चालू है
  static bool get playShop => name == oprep && (_playPayOverride ?? _playPay);

  /// इस रूप में PRO और डाउट बिकते हैं (Direct: Razorpay, Play: Google Play)
  static bool get shop => isDirect || playShop;

  /// Google के पन्ने पर छात्र Razorpay भी चुन सके: Play Console में कार्यक्रम से जुड़ने के बाद ही (build.gradle.kts का oprepUcb)
  static const _playUcb = bool.fromEnvironment('OPREP_PLAY_UCB');
  static bool? _playUcbOverride;
  @visibleForTesting
  static set debugPlayUcb(bool? v) => _playUcbOverride = v;
  static bool get playUcb => playShop && (_playUcbOverride ?? _playUcb);

  /// सिपाही-ऐप की एकमात्र परीक्षा
  static const constableExam = 'sipahi';

  static String? _override;

  /// टेस्ट में रूप बदलें (null = असली appFlavor)
  @visibleForTesting
  static set debugOverride(String? f) => _override = f;

  static String get name => _override ?? appFlavor ?? oprep;

  static bool get isConstable => name == constable;
  static bool get isDirect => name == direct;

  /// परीक्षा जो बदल नहीं सकती (सिपाही-ऐप में 'sipahi'; मुख्य ऐप में null)
  static String? get lockedExam => isConstable ? constableExam : null;

  /// Play पर ऐप की पहचान (सेटिंग के नीचे छोटी पंक्ति)
  static String get packageId => isConstable ? 'in.oprep.constable' : (isDirect ? 'in.alfaacademy.oprep.direct' : 'in.oprep.app');
}
