import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'plain.dart';

/// तिरछा/कटे-कोने वाला आकार — बटन, पट्टी, chip सब इसी से।
/// [slant] = दाएँ नीचे (और बाएँ ऊपर, [both] हो तो) कितना कटे।
class SlantBorder extends OutlinedBorder {
  const SlantBorder({this.slant = 9, this.both = true, this.fixed = false, super.side});

  /// true = लाइट में भी यही तिरछा आकार (केवल भुगतान का पन्ना)
  final bool fixed;
  final double slant;
  final bool both;

  Path _path(Rect r) {
    if (Plain.on && !fixed) return Plain.box(r);
    final s = math.min(slant, r.height / 2);
    return Path()
      ..moveTo(r.left + (both ? s : 0), r.top)
      ..lineTo(r.right, r.top)
      ..lineTo(r.right - s, r.bottom)
      ..lineTo(r.left, r.bottom)
      ..close();
  }

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _path(rect.deflate(side.width));
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width == 0) return;
    canvas.drawPath(_path(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) => SlantBorder(slant: slant * t, both: both, fixed: fixed, side: side.scale(t));
  @override
  SlantBorder copyWith({BorderSide? side}) => SlantBorder(slant: slant, both: both, fixed: fixed, side: side ?? this.side);
}

/// कटे कोनों वाला कार्ड-आकार (बाएँ-ऊपर और दाएँ-नीचे)
class ChamferShape extends OutlinedBorder {
  const ChamferShape({this.cut = 10, this.fixed = false, super.side});
  final bool fixed;
  final double cut;
  Path _p(Rect r) => Plain.on && !fixed
      ? Plain.box(r)
      : (Path()
        ..moveTo(r.left + cut, r.top)
        ..lineTo(r.right, r.top)
        ..lineTo(r.right, r.bottom - cut)
        ..lineTo(r.right - cut, r.bottom)
        ..lineTo(r.left, r.bottom)
        ..lineTo(r.left, r.top + cut)
        ..close());
  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _p(rect.deflate(side.width));
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _p(rect);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.width == 0) return;
    canvas.drawPath(_p(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) => ChamferShape(cut: cut * t, fixed: fixed, side: side.scale(t));
  @override
  ChamferShape copyWith({BorderSide? side}) => ChamferShape(cut: cut, fixed: fixed, side: side ?? this.side);
}

