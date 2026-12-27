import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart' show Duo;

/// प्रगति के साथ रंग बदलने वाली पट्टी (निदेशक, 19 दिसं):
/// लाल → नारंगी → पीला → हरा → आसमानी नीला (पूरा)।
/// रंग धीरे-धीरे "गर्म से ठंडा" होता है, ताकि बच्चे को आगे बढ़ना दिखे।
abstract final class ProgressHue {
  static const red = Duo(0xFFE53935, 0xFFE53935, 0xFFC62828);
  static const orange = Duo(0xFFFB8C00, 0xFF8B4F04, 0xFF1457B8);
  static const yellow = Duo(0xFFFDD835, 0xFF6D5A03, 0xFF1457B8);
  static const green = Duo(0xFF43A047, 0xFF43A047, 0xFF157A3C);
  static const sky = Duo(0xFF29B6F6, 0xFF06638E, 0xFF1457B8);

  static const _stops = <double>[0, .25, .5, .75, 1];
  static const _colors = <Color>[red, orange, yellow, green, sky];

  /// v (0..1) पर रंग — दो पड़ावों के बीच चिकना मिश्रण
  static Color at(double v) {
    final x = v.isNaN ? 0.0 : v.clamp(0.0, 1.0);
    if (Plain.on) return x < 1 / 3 ? Plain.red : (x < 2 / 3 ? Plain.blue : Plain.green); // बहुत बाकी = लाल, आधा = नीला, लगभग पूरा = हरा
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
    return [opShade(c, const Color(0xFF000000), .22), c];
  }
}
