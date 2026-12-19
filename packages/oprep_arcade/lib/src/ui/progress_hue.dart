import 'package:material_ui/material_ui.dart';

/// प्रगति के साथ रंग बदलने वाली पट्टी (निदेशक, 19 दिसं):
/// लाल → नारंगी → पीला → हरा → आसमानी नीला (पूरा)।
/// रंग धीरे-धीरे "गर्म से ठंडा" होता है, ताकि बच्चे को आगे बढ़ना दिखे।
abstract final class ProgressHue {
  static const red = Color(0xFFE53935);
  static const orange = Color(0xFFFB8C00);
  static const yellow = Color(0xFFFDD835);
  static const green = Color(0xFF43A047);
  static const sky = Color(0xFF29B6F6);

  static const _stops = <double>[0, .25, .5, .75, 1];
  static const _colors = <Color>[red, orange, yellow, green, sky];

  /// v (0..1) पर रंग — दो पड़ावों के बीच चिकना मिश्रण
  static Color at(double v) {
    final x = v.isNaN ? 0.0 : v.clamp(0.0, 1.0);
    for (var i = 1; i < _stops.length; i++) {
      if (x <= _stops[i]) {
        final t = (x - _stops[i - 1]) / (_stops[i] - _stops[i - 1]);
        return Color.lerp(_colors[i - 1], _colors[i], t)!;
      }
    }
    return sky;
  }

  /// भराव का gradient: शुरू में थोड़ा गहरा, सिरे पर अभी का रंग
  static List<Color> gradient(double v) {
    final c = at(v);
    return [Color.lerp(c, const Color(0xFF000000), .22)!, c];
  }
}
