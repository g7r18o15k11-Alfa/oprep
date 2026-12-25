// v0.3.2 (निदेशक): Pro/रिचार्ज आने पर हर परीक्षा के हर प्रकार (PRAHAR मॉक / PYQ पेपर) के पहले 3 पूरे पेपर
// मुफ़्त रहेंगे, बाकी Pro/रिचार्ज से। (पुराना "आज मुफ़्त चीज़ कभी पैसे वाली नहीं होगी" वादा निदेशक ने 19 दिसं को बंद किया —
// फ़्री-प्रो v1.2 भाग 10 ख।) निशान: पहले 3 "मुफ़्त", बाकी "Pro"। [PaperAccess.trialAllFree] true हो तो सब खुले।
// "पहले 3" = पेपर-सूची में जिस क्रम में दिखते हैं (सूची-फ़ाइल index.json का क्रम: PYQ में नए पहले) — वही क्रम
// ऊपर से, ताकि छात्र को जो दिखे वही गिना जाए।

import '../core/pro_access.dart';

/// एक ही switch: Pro/रिचार्ज शुरू होने पर false (कोई भुगतान-कोड यहाँ नहीं)
class PaperAccess {
  PaperAccess._();
  static const freePerType = 3;
  /// ट्रायल (सब खुले)? खंड H (20 दिसं): अब Direct APK के प्रो-ताले से जुड़ा — ताले चालू (ProAccess.enforced) तो ट्रायल
  /// नहीं; Play build में ताले नहीं, इसलिए वहाँ पहले जैसा सब खुला। (टेस्ट "switch बंद" वाला रास्ता setter से चला सकें)
  static bool get trialAllFree => _trialOverride ?? (!ProAccess.enforced || ProAccess.inTrial);
  static set trialAllFree(bool v) => _trialOverride = v;
  static bool? _trialOverride;

  /// सूची में [indexInType] (0-आधारित, उसी प्रकार के पेपरों में) वाला पेपर हमेशा मुफ़्त?
  static bool alwaysFree(int indexInType) => indexInType < freePerType;

  /// v0.3.4 (निदेशक): Pro आने पर Pro पेपरों की स्क्रीन-रिकॉर्डिंग रोकने का एक switch। अभी बंद (false) —
  /// true होने पर Pro पेपर खुलते समय चल रही रिकॉर्डिंग रुककर सहेजी जाती है और नई शुरू ही नहीं होती।
  static bool recordingBlocked = false;

  /// यह पेपर रिकॉर्डिंग रोकता है? (सिर्फ़ Pro वाले, और सिर्फ़ switch चालू होने पर)
  static bool blocksRecording(int indexInType) => recordingBlocked && !alwaysFree(indexInType);

  /// अभी खुल सकता है?
  static bool canOpen(int indexInType, {bool isPro = false, bool? trial}) => alwaysFree(indexInType) || isPro || (trial ?? trialAllFree);
}
