import 'dart:ui';

/// एक रंग, दो रूप: डार्क और लाइट थीम। पूरे ऐप में रंग इसी से (C, G, AC, PC और पन्नों के अपने रंग)।
///
/// रंग तब तय होता है जब पढ़ा जाता है ([Duo.light]), इसलिए `const` widget भी थीम के साथ बदलते हैं
/// (Flutter के CupertinoDynamicColor जैसा तरीका)। थीम बदलने पर पूरा पेड़ दोबारा बनाना ज़रूरी है: app/lib/core/theme_mode.dart।
/// जो रंग दोनों थीम में एक ही रहना चाहिए (रंगीन बटन पर सफ़ेद अक्षर, सुनहरे बटन का भराव), उसके लिए सादा [Color]।
class Duo extends Color {
  const Duo(this.dark, this.lite) : super(dark);

  /// डार्क और लाइट का ARGB मान
  final int dark, lite;

  /// अभी लाइट थीम चालू है?
  static bool light = false;

  int get _v => light ? lite : dark;

  @override
  double get a => (_v >> 24 & 0xff) / 255;
  @override
  double get r => (_v >> 16 & 0xff) / 255;
  @override
  double get g => (_v >> 8 & 0xff) / 255;
  @override
  double get b => (_v & 0xff) / 255;

  @override
  bool operator ==(Object other) => identical(this, other) || other is Duo && other.dark == dark && other.lite == lite;
  @override
  int get hashCode => Object.hash(dark, lite);
}
