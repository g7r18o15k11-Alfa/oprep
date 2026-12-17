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

  /// सीधा APK (Drive/WhatsApp) — in.alfaacademy.oprep.direct: UPI + ALFA अनलॉक-कोड; Play वाले build में यह सब बंद
  static const direct = 'direct';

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
