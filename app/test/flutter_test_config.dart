// हर टेस्ट-फ़ाइल से पहले चलता है। सामान्य रूप से कुछ नहीं करता।
//
// लाइट थीम की जाँच: `flutter test --update-goldens --dart-define=LOOK=light [--dart-define=LOOK_OUT=/tmp/light] test/x_test.dart`
// तब वही सारे golden पन्ने लाइट में बनते हैं (LOOK_OUT में, goldens/ नहीं छूता), और हर चित्र पर हर दिखते पाठ/आइकन का
// contrast नापा जाता है; हर पाठ LOOK_OUT/contrast_*.tsv में, 3:1 से कम पर BAD (फ़ाइल:पंक्ति सहित)।
// लाइट में साथ-साथ plain_*.tsv: मंज़ूर रंगों से बाहर का रंग, कटा कोना, चमक, ढाल; और seen_*.txt: कोड की कौन-सी पंक्ति किस चित्र में दिखी
// (tools/plain_inventory.py इसी से बताता है कि कौन-सा पन्ना/खिड़की/सूचना अब तक किसी चित्र में नहीं)।
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep_style/oprep_style.dart' show Duo;

import 'plain_check.dart';

const _look = String.fromEnvironment('LOOK');
const _out = String.fromEnvironment('LOOK_OUT', defaultValue: '/tmp/light');

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  if (_look.isNotEmpty) {
    setUpAll(() {
      Duo.light = _look == 'light' || _look == 'white';
      Duo.simple = _look == 'white';
    });
    goldenFileComparator = _LookComparator();
  }
  await testMain();
}

class _LookComparator extends GoldenFileComparator {
  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async => true;

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) async {
    final name = golden.path.replaceAll('goldens/', '').replaceAll('/', '__');
    final f = File('$_out/$name');
    await f.parent.create(recursive: true);
    await f.writeAsBytes(imageBytes);
    final codec = await ui.instantiateImageCodec(imageBytes);
    final img = (await codec.getNextFrame()).image;
    final px = (await img.toByteData())!;
    final rows = lowContrast(px, img.width, img.height);
    if (rows.isNotEmpty) {
      await File('$_out/contrast_${name.replaceAll('.png', '')}.tsv').writeAsString([for (final r in rows) '$name\t$r\n'].join());
    }
    if (_look == 'white') {
      final off = offPalette(px, img.width, img.height);
      final bad = [
        if (off != null) 'रंग\t${off.$1}\t#${off.$3}\t${off.$2.left.toInt()},${off.$2.top.toInt()},${off.$2.right.toInt()},${off.$2.bottom.toInt()}',
        for (final x in plainShapeFaults(WidgetsBinding.instance.rootElement!)) 'आकार\t$x',
      ];
      if (bad.isNotEmpty) await File('$_out/plain_${name.replaceAll('.png', '')}.tsv').writeAsString([for (final r in bad) '$name\t$r\n'].join());
      final fresh = _locations().difference(_seen);
      _seen.addAll(fresh);
      if (fresh.isNotEmpty) await File('$_out/seen_${name.replaceAll('.png', '')}.txt').writeAsString([for (final r in fresh) '$name\t$r\n'].join());
    }
    img.dispose();
  }
}

final _seen = <String>{};

/// पर्दे के हर widget की बनने की जगह (फ़ाइल:पंक्ति), केवल अपना कोड
Set<String> _locations() {
  final out = <String>{};
  final d = InspectorSerializationDelegate(service: WidgetInspectorService.instance);
  void walk(Element e) {
    final w = e.widget;
    if (w is Offstage && w.offstage) return;
    final l = e.toDiagnosticsNode().toJsonMap(d)['creationLocation'];
    if (l is Map) {
      final m = RegExp(r'/((?:app|packages/\w+)/lib/.*)$').firstMatch('${l['file']}');
      if (m != null && !'${l['file']}'.contains('/flutter/')) out.add('${m[1]}:${l['line']}');
    }
    e.visitChildren(walk);
  }

  walk(WidgetsBinding.instance.rootElement!);
  return out;
}

double _lum(int r, int g, int b) {
  double f(int c) {
    final v = c / 255;
    return v <= .03928 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble();
  }

  return .2126 * f(r) + .7152 * f(g) + .0722 * f(b);
}

double _ratio(double a, double b) => (math.max(a, b) + .05) / (math.min(a, b) + .05);

Color? _firstColor(InlineSpan s, [Color? up]) {
  final c = s.style?.color ?? up;
  if (s is TextSpan) {
    if ((s.text ?? '').trim().isNotEmpty) return c;
    for (final k in s.children ?? const <InlineSpan>[]) {
      final r = _firstColor(k, c);
      if (r != null) return r;
    }
  }
  return null;
}

/// ऊपर का पहला widget जो हमारे code में बना
String _where(Element e) {
  String? at(Element x) {
    final m = x.toDiagnosticsNode().toJsonMap(InspectorSerializationDelegate(service: WidgetInspectorService.instance));
    final l = m['creationLocation'];
    if (l is! Map) return null;
    final f = '${l['file']}';
    return f.contains('/lib/') && !f.contains('/flutter/') ? '${f.split('/wt_all/').last}:${l['line']}' : null;
  }

  final r = <String>[];
  void add(Element x) {
    final a = at(x);
    if (a != null && !r.contains(a)) r.add(a);
  }

  add(e);
  e.visitAncestorElements((x) {
    add(x);
    return r.length < 3;
  });
  return r.join(' < ');
}

List<String> lowContrast(ByteData px, int w, int h, {double min = 3.0, bool inkRule = _look == 'light' || _look == 'white'}) {
  final out = <String>[];
  final view = RendererBinding.instance.renderViews.first;
  final k = w / view.size.width;
  // पूरे पन्ने का चित्र न हो (केवल एक टुकड़ा) तो जगह मेल नहीं खाती
  if ((h / w - view.size.height / view.size.width).abs() > .01) return out;
  // किसी और चीज़ (नीचे की पट्टी, popup) के नीचे दबा पाठ नहीं गिनना
  bool covered(RenderObject o, Offset at) {
    final hit = BoxHitTestResult();
    view.child?.hitTest(hit, position: at);
    if (hit.path.isEmpty || hit.path.any((e) => e.target == o)) return false;
    final top = hit.path.first.target;
    for (RenderObject? p = o.parent; p != null; p = p.parent) {
      if (p == top) return false;
    }
    return true;
  }

  void ro(RenderObject o) {
    if (o is RenderOffstage && o.offstage) return;
    if (o is RenderOpacity && o.opacity < .7) return;
    if (o is RenderParagraph && o.attached && o.hasSize && o.size.width > 3) {
      final fg = _firstColor(o.text);
      final el = (o.debugCreator as DebugCreator?)?.element;
      if (fg != null && fg.a > .3 && el != null && (ModalRoute.of(el)?.isCurrent ?? true)) {
        final rect = MatrixUtils.transformRect(o.getTransformTo(null), Offset.zero & o.size);
        final s = k; // getTransformTo(null) logical px में देता है
        if (!rect.isFinite) return;
        final x0 = (rect.left * s).floor(), y0 = (rect.top * s).floor(), x1 = (rect.right * s).ceil(), y1 = (rect.bottom * s).ceil();
        if (x0 >= 0 && y0 >= 0 && x1 < w && y1 < h && x1 > x0 && y1 > y0 && !covered(o, rect.center)) {
          final hist = <int, int>{};
          for (var y = y0; y < y1; y++) {
            for (var x = x0; x < x1; x++) {
              final i = (y * w + x) * 4;
              final key = px.getUint8(i) >> 3 << 16 | px.getUint8(i + 1) >> 3 << 8 | px.getUint8(i + 2) >> 3;
              hist[key] = (hist[key] ?? 0) + 1;
            }
          }
          // अक्षर का रंग सच में दिखता है? (दूसरे पन्ने/पट्टी के नीचे दबा हो तो नहीं गिनना)
          var seen = 0;
          final area = (x1 - x0) * (y1 - y0);
          bool near(int key) =>
              ((key >> 16 & 31) * 8 + 4 - fg.r * 255).abs() + ((key >> 8 & 31) * 8 + 4 - fg.g * 255).abs() + ((key & 31) * 8 + 4 - fg.b * 255).abs() < 40;
          for (final e in hist.entries) {
            if (near(e.key)) seen += e.value;
          }
          if (fg.a > .9 && seen * 100 < area) return;
          // पृष्ठभूमि = अक्षर-रंग छोड़कर सबसे ज़्यादा; अक्षर-रंग ही लगभग सब हो तो पाठ डूबा हुआ है
          final rest = hist.entries.where((e) => !near(e.key)).toList();
          final sunk = area - seen < area * .15;
          // मोटे खाने (ढलवाँ पृष्ठभूमि कई बारीक रंगों में बँटती है), फिर सबसे बड़े खाने का औसत रंग
          final big = <int, List<int>>{};
          for (final e in sunk || rest.isEmpty ? hist.entries : rest) {
            final r = (e.key >> 16 & 31) * 8 + 4, g = (e.key >> 8 & 31) * 8 + 4, b = (e.key & 31) * 8 + 4;
            final q = big.putIfAbsent((r + 16) >> 5 << 16 | (g + 16) >> 5 << 8 | (b + 16) >> 5, () => [0, 0, 0, 0]);
            q[0] += e.value;
            q[1] += r * e.value;
            q[2] += g * e.value;
            q[3] += b * e.value;
          }
          final top = big.values.reduce((a, b) => a[0] >= b[0] ? a : b);
          final br = top[1] ~/ top[0], bg = top[2] ~/ top[0], bb = top[3] ~/ top[0];
          int mix(double c, int b) => (c * 255 * fg.a + b * (1 - fg.a)).round();
          final c = _ratio(_lum(mix(fg.r, br), mix(fg.g, bg), mix(fg.b, bb)), _lum(br, bg, bb));
          // लाइट: रंगीन भराव पर स्याही, जहाँ सफ़ेद बेहतर पढ़ा जाता
          final inkOnFill = inkRule && fg.r < .15 && fg.g < .15 && fg.b < .25 && c < _ratio(1, _lum(br, bg, bb));
          final bad = c < min || inkOnFill;
          {
            final t = o.text.toPlainText().replaceAll(RegExp(r'\s+'), ' ');
            String hx(int r, int g, int b) => [r, g, b].map((v) => v.toRadixString(16).padLeft(2, '0')).join();
            out.add('${bad ? 'BAD' : 'ok'}\t${c.toStringAsFixed(2)}\t${t.length > 30 ? t.substring(0, 30) : (t.runes.first > 0xE000 && t.length <= 2 ? 'icon' : t)}\t'
                '${hx((fg.r * 255).round(), (fg.g * 255).round(), (fg.b * 255).round())}\t${hx(br, bg, bb)}\t${_where(el)}');
          }
        }
      }
    }
    o.visitChildren(ro);
  }

  view.visitChildren(ro);
  return out;
}

