// लाइट के सादे रूप की नाप: चित्र में मंज़ूर रंगों (सफ़ेद, नीला, लाल, हरा, काला/धूसर) से बाहर का रंग,
// और widget-पेड़ में कटे कोने, चमक, ढाल। plain_light_test.dart और flutter_test_config.dart दोनों यही चलाते हैं।
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// जिनके अपने रंग सामग्री हैं, सजावट नहीं: फ़ोटो, पात्र, राक्षस, सवाल के चित्र
const artPainters = {'_LookSample', 'WarriorPainter', '_WarriorPainter', 'MonsterPainter', '_MonsterPainter', 'BossPainter'};

/// हमेशा अपने मंज़ूर (सुनहरे) रूप में रहने वाले पन्ने
const fixedPages = {'PayScreen', 'PayReceipt', 'PayHelpScreen'};

bool okColor(int r, int g, int b) {
  final mx = math.max(r, math.max(g, b)), mn = math.min(r, math.min(g, b)), d = mx - mn;
  if (d <= 28) return true; // धूसर, सफ़ेद, काला
  final double h;
  if (mx == r) {
    h = ((g - b) / d % 6) * 60;
  } else if (mx == g) {
    h = ((b - r) / d + 2) * 60;
  } else {
    h = ((r - g) / d + 4) * 60;
  }
  return (h >= 200 && h <= 228) || h >= 346 || h <= 16 || (h >= 95 && h <= 165);
}

/// पर्दे पर दिखती फ़ोटो/पात्र की जगहें (पिक्सेल में)
List<Rect> _artRects(RenderObject root, double k) {
  final out = <Rect>[];
  void ro(RenderObject o) {
    if (o is RenderOffstage && o.offstage) return;
    if (o is RenderBox && o.hasSize && o.attached) {
      final painter = o is RenderCustomPaint ? '${o.painter.runtimeType}|${o.foregroundPainter.runtimeType}' : '';
      final deco = o is RenderDecoratedBox ? o.decoration : null;
      final photo = o is RenderImage || (deco is BoxDecoration && deco.image != null) || (deco is ShapeDecoration && deco.image != null);
      if (photo || painter.split('|').any(artPainters.contains)) {
        final r = MatrixUtils.transformRect(o.getTransformTo(null), Offset.zero & o.size);
        if (r.isFinite) out.add(Rect.fromLTRB(r.left * k - 2, r.top * k - 2, r.right * k + 2, r.bottom * k + 2));
      }
    }
    o.visitChildren(ro);
  }

  ro(root);
  return out;
}

/// मंज़ूर रंगों से बाहर के पिक्सेल: (गिनती, घेरा, सबसे ज़्यादा दिखा रंग)। हर दूसरा पिक्सेल देखा जाता है।
(int, Rect, String)? offPalette(ByteData px, int w, int h) {
  if (_hasFixedPage()) return null;
  final view = RendererBinding.instance.renderViews.first;
  final art = _artRects(view, w / view.size.width);
  final whole = (h / w - view.size.height / view.size.width).abs() < .01;
  var n = 0, x0 = w, y0 = h, x1 = 0, y1 = 0;
  final hist = <int, int>{};
  for (var y = 0; y < h; y += 2) {
    for (var x = 0; x < w; x += 2) {
      final i = (y * w + x) * 4;
      final r = px.getUint8(i), g = px.getUint8(i + 1), b = px.getUint8(i + 2);
      if (okColor(r, g, b)) continue;
      if (whole && art.any((a) => x >= a.left && x <= a.right && y >= a.top && y <= a.bottom)) continue;
      n++;
      x0 = math.min(x0, x);
      y0 = math.min(y0, y);
      x1 = math.max(x1, x);
      y1 = math.max(y1, y);
      final key = r >> 4 << 8 | g >> 4 << 4 | b >> 4;
      hist[key] = (hist[key] ?? 0) + 1;
    }
  }
  if (n < math.max(20, 150 * (w / 1080) * (w / 1080))) return null; // अक्षर के किनारे की मिलावट
  final top = hist.entries.reduce((a, b) => a.value >= b.value ? a : b).key.toRadixString(16).padLeft(3, '0');
  return (n, Rect.fromLTRB(x0 * 1.0, y0 * 1.0, x1 * 1.0, y1 * 1.0), top);
}

/// पर्दे पर हमेशा-सुनहरा (भुगतान) पन्ना खुला है?
bool _hasFixedPage() {
  var hit = false;
  void walk(Element e) {
    if (hit) return;
    final w = e.widget;
    if (w is Offstage && w.offstage) return;
    if (fixedPages.contains('${w.runtimeType}')) {
      hit = true;
      return;
    }
    e.visitChildren(walk);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(walk);
  return hit;
}

/// [size] = असली नाप: गोल फ़ोटो/चिह्न (चारों ओर 63° पर भी त्रिज्या के पास) कटा कोना नहीं, षट्कोण है
bool _cut(ShapeBorder? s, Size? size) {
  if (s == null) return false;
  if (size != null && size.width > 0 && (size.width / size.height - 1).abs() < .15) {
    final p = s.getOuterPath(Offset.zero & size, textDirection: TextDirection.ltr);
    final c = size.center(Offset.zero);
    if ([for (var i = 0; i < 24; i++) i * math.pi / 12].every((a) => p.contains(c + Offset(math.cos(a) * size.width * .48, math.sin(a) * size.height * .48)))) return false;
  }
  if (s is BeveledRectangleBorder || s is StadiumBorder) return true;
  // अपने आकार (SlantBorder, ChamferShape …): कोने के बिंदु देखो, नाम नहीं। 6 से बड़ा कटाव = कटा कोना
  const r = Rect.fromLTWH(0, 0, 200, 60);
  final p = s.getOuterPath(r, textDirection: TextDirection.ltr);
  if (s is CircleBorder) return false;
  return ![const Offset(5, 5), const Offset(195, 5), const Offset(5, 55), const Offset(195, 55)].every(p.contains);
}

/// widget-पेड़ में कटे कोने, 6 से ज़्यादा गोलाई, चमक (छाया/blur) और असली ढाल
List<String> plainShapeFaults(Element root) {
  final out = <String>{};
  bool blend(Gradient? g) => g != null && g.colors.any((c) => c.withValues(alpha: 1).toARGB32() != g.colors.first.withValues(alpha: 1).toARGB32() && c.a > 0 && g.colors.first.a > 0);
  void deco(Decoration? d, Element e) {
    final where = '${e.widget.runtimeType} ${e.widget.key ?? ''} < ${_near(e)}';
    if (d is ShapeDecoration) {
      final box = e.renderObject;
      if (_cut(d.shape, box is RenderBox && box.hasSize ? box.size : null)) out.add('कटा कोना: ${d.shape.runtimeType} $where');
      if ((d.shadows ?? const []).any((s) => s.color.a > 0 && (s.blurRadius > 0 || s.offset != Offset.zero))) out.add('छाया: $where');
      if (blend(d.gradient)) out.add('ढाल: ${d.gradient!.colors} $where');
    } else if (d is BoxDecoration) {
      final r = d.borderRadius;
      if (r is BorderRadius && [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight].any((x) => x.x > 6.01)) out.add('गोलाई ${r.topLeft.x}/${r.topRight.x}: $where');
      if ((d.boxShadow ?? const []).any((s) => s.color.a > 0 && (s.blurRadius > 0 || s.offset != Offset.zero))) out.add('छाया: $where');
      if (blend(d.gradient)) out.add('ढाल: ${d.gradient!.colors} $where');
    }
  }

  void walk(Element e) {
    final w = e.widget;
    if (fixedPages.contains('${w.runtimeType}') || (w is Offstage && w.offstage)) return;
    if (w is DecoratedBox) deco(w.decoration, e);
    if (w is Text && (w.style?.shadows ?? const []).any((s) => s.color.a > 0)) out.add('अक्षर की चमक: "${w.data}" < ${_near(e)}');
    e.visitChildren(walk);
  }

  walk(root);
  return out.toList();
}

/// ऊपर का पहला अपना (Flutter का नहीं) widget, ताकि जगह मिल जाए
String _near(Element e) {
  final names = <String>[];
  e.visitAncestorElements((x) {
    final n = '${x.widget.runtimeType}';
    if (RegExp(r'^_?[A-Z]\w+$').hasMatch(n) && x is ComponentElement && !_std.contains(n)) names.add(n);
    return names.length < 3;
  });
  return names.join(' < ');
}

const _std = {'Container', 'Builder', 'Padding', 'Semantics', 'Material', 'Ink', 'InkWell', 'Text', 'Icon', 'AnimatedContainer', 'AnimatedBuilder', 'Positioned', 'Expanded', 'Flexible', 'KeyedSubtree', 'LayoutBuilder', 'Stack', 'Column', 'Row', 'GestureDetector', 'SafeArea', 'ListenableBuilder', 'ValueListenableBuilder', 'StatefulBuilder', 'MediaQuery', 'NotificationListener', 'RawGestureDetector', 'Listener'};

/// दिखने में 44 से पतले बटन, जिनके ठीक ऊपर या नीचे (44 के दायरे में) छूने पर न वे दबते हैं, न कोई पास वाला बटन
List<String> thinTouchFaults(WidgetTester t) {
  bool tap(HitTestTarget o) => o is RenderSemanticsGestureHandler && o.onTap != null || o is RenderSemanticsAnnotations && o.properties.onTap != null;
  Set<HitTestTarget> at(Offset p) => {for (final e in t.hitTestOnBinding(p).path) e.target};
  final screen = Offset.zero & t.view.physicalSize / t.view.devicePixelRatio;
  final bad = <String>{};
  void visit(Element e) {
    final o = e.renderObject;
    if (e is RenderObjectElement && o is RenderBox && o.attached && o.hasSize && tap(o) && o.size.height >= 12 && o.size.height < 43) {
      final r = MatrixUtils.transformRect(o.getTransformTo(null), Offset.zero & o.size);
      final reach = (44 - r.height) / 2 - 1;
      final own = at(r.center);
      if (screen.contains(r.center) && own.contains(o)) {
        for (final p in [r.topCenter - Offset(0, reach), r.bottomCenter + Offset(0, reach)]) {
          if (!screen.contains(p)) continue;
          final hit = at(p);
          if (hit.contains(o) || hit.any((x) => (tap(x) || x is RenderPointerListener && x.onPointerDown != null) && !own.contains(x) && x is RenderBox)) continue;
          bad.add('छूने की जगह 44 से कम: ${r.width.round()}×${r.height.round()} @${r.left.round()},${r.top.round()} (${p.dy < r.top ? 'ऊपर' : 'नीचे'})');
        }
      }
    }
    e.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return bad.toList();
}
