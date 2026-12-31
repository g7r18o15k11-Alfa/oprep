import 'package:material_ui/material_ui.dart';

import 'shapes.dart';

/// TextField का कटे-कोनों वाला किनारा (बाएँ-ऊपर और दाएँ-नीचे, [ChamferShape] जैसा) — दौर 2 (जाँच-रिपोर्ट #18/#19):
/// पहले हर खाना `OutlineInputBorder(circular(14))` से गोल था (प्रोफ़ाइल, BMI, सेटिंग के फ़ॉर्म)। floating label का
/// खाँचा नहीं बनाता — ऐप के खाने label ऊपर अलग पाठ में रखते हैं।
class ChamferInputBorder extends InputBorder {
  const ChamferInputBorder({super.borderSide = const BorderSide(), this.cut = 8, this.gapPadding = 4});
  final double cut, gapPadding;

  @override
  bool get isOutline => true;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(borderSide.width);

  @override
  ChamferInputBorder copyWith({BorderSide? borderSide}) => ChamferInputBorder(borderSide: borderSide ?? this.borderSide, cut: cut, gapPadding: gapPadding);

  @override
  ShapeBorder scale(double t) => ChamferInputBorder(borderSide: borderSide.scale(t), cut: cut * t, gapPadding: gapPadding * t);

  Path _path(Rect r) => ChamferShape(cut: cut).getOuterPath(r);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _path(rect.deflate(borderSide.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  void paintInterior(Canvas canvas, Rect rect, Paint paint, {TextDirection? textDirection}) => canvas.drawPath(_path(rect), paint);

  @override
  bool get preferPaintInterior => true;

  @override
  void paint(Canvas canvas, Rect rect, {double? gapStart, double gapExtent = 0.0, double gapPercentage = 0.0, TextDirection? textDirection}) {
    if (borderSide.style == BorderStyle.none || borderSide.width == 0) return;
    final path = _path(rect.deflate(borderSide.width / 2));
    if (gapStart == null || gapExtent <= 0 || gapPercentage <= 0) {
      canvas.drawPath(path, borderSide.toPaint());
      return;
    }
    // तैरते label का खाँचा: ऊपरी रेखा का उतना हिस्सा न बनाएँ (OutlineInputBorder जैसा माप)
    final extent = (gapExtent + gapPadding * 2) * gapPercentage;
    final start = textDirection == TextDirection.rtl ? gapStart + gapPadding - extent : gapStart - gapPadding;
    final gap = Rect.fromLTWH(rect.left + start.clamp(0, rect.width), rect.top - borderSide.width - 1, extent, borderSide.width * 2 + 2);
    canvas.save();
    canvas.clipPath(Path.combine(PathOperation.difference, Path()..addRect(rect.inflate(borderSide.width + 2)), Path()..addRect(gap)));
    canvas.drawPath(path, borderSide.toPaint());
    canvas.restore();
  }

  @override
  bool operator ==(Object other) => other is ChamferInputBorder && other.borderSide == borderSide && other.cut == cut && other.gapPadding == gapPadding;

  @override
  int get hashCode => Object.hash(borderSide, cut, gapPadding);
}
