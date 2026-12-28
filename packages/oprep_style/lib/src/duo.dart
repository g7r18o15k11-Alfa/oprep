import 'dart:ui';

/// एक रंग, तीन रूप: डार्क, लाइट (सुनहरा) और सफ़ेद (सादा नीला/लाल/हरा) थीम। पूरे ऐप में रंग इसी से (C, G, AC, PC और पन्नों के अपने रंग)।
///
/// रंग तब तय होता है जब पढ़ा जाता है ([Duo.light]), इसलिए `const` widget भी थीम के साथ बदलते हैं
/// (Flutter के CupertinoDynamicColor जैसा तरीका)। थीम बदलने पर पूरा पेड़ दोबारा बनाना ज़रूरी है: app/lib/core/theme_mode.dart।
/// जो रंग दोनों थीम में एक ही रहना चाहिए (रंगीन बटन पर सफ़ेद अक्षर, सुनहरे बटन का भराव), उसके लिए सादा [Color]।
class Duo extends Color {
  const Duo(this.dark, this.lite, [int? white])
      : white = white ?? lite,
        super(dark);

  /// डार्क, लाइट और सफ़ेद का ARGB मान (तीसरा न दिया हो तो लाइट वाला ही)
  final int dark, lite, white;

  /// अभी दोनों उजली थीमों में से कोई चालू है? (लाइट या सफ़ेद)
  static bool light = false;

  /// उजली थीम सफ़ेद (सादी) वाली है? केवल [light] के साथ गिना जाता है; पढ़ने का रास्ता `Plain.on`।
  static bool simple = false;

  /// लाइट (सुनहरी) थीम चालू है: गहरी पृष्ठभूमि पर हल्की ढाल वाली पट्टियाँ (सफ़ेद नहीं)
  static bool get golden => light && !simple;

  int get _v => light ? (simple ? white : lite) : dark;

  @override
  double get a => (_v >> 24 & 0xff) / 255;
  @override
  double get r => (_v >> 16 & 0xff) / 255;
  @override
  double get g => (_v >> 8 & 0xff) / 255;
  @override
  double get b => (_v & 0xff) / 255;

  @override
  bool operator ==(Object other) => identical(this, other) || other is Duo && other.dark == dark && other.lite == lite && other.white == white;
  @override
  int get hashCode => Object.hash(dark, lite, white);
}

/// लाइट थीम (निदेशक, 27 दिसं 2026: "बैकग्राउंड डार्क रखिए, स्ट्रिप यही रहे"): पन्ने की पृष्ठभूमि गहरी, पट्टियाँ और कार्ड हल्के।
/// जो अक्षर, आइकन या रेखा किसी हल्की पट्टी पर नहीं, सीधे पन्ने पर है, उस पर `.pg`: लाइट में डार्क वाला (चमकीला) रंग।
extension OnPage on Color {
  Color get pg {
    final c = this;
    return c is Duo ? Duo(c.dark, c.dark, c.white) : c;
  }
}
