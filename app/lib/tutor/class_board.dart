import 'dart:convert';
import 'dart:typed_data';

/// लाइव क्लास का साझा हाल: कौन-सा पन्ना खुला है और उस पर क्या लिखा है।
///
/// स्क्रीन की तस्वीर नहीं जाती, केवल पन्ने का नंबर और कलम के बिंदु जाते हैं, इसलिए यह 2G पर भी चलता है।
/// पन्ने और रफ़ हर फ़ोन में एक ही नाप ([classPageW] × [classPageH]) पर बनते हैं और फिर छोटे-बड़े होते हैं; इसी से
/// शिक्षक की रेखा हर फ़ोन में ठीक उसी शब्द के नीचे आती है।
const classPageW = 360.0, classPageH = 520.0;

/// रफ़ पन्ने की चाबी (नोट के पन्ने 0, 1, 2 …)
const roughKey = -1;

class InkLine {
  InkLine(this.id, this.color, this.width, [List<int>? pts]) : pts = pts ?? [];
  final String id;
  final int color, width;

  /// x, y, x, y … (पन्ने की नाप × 4, पूरे अंक)
  final List<int> pts;

  Map<String, Object> toJson() => {'i': id, 'c': color, 'w': width, 'p': pts};
  static InkLine? fromJson(Object? j) {
    if (j is! Map || j['i'] is! String || j['c'] is! int || j['w'] is! int) return null;
    final p = _pts(j['p']);
    return p == null ? null : InkLine(j['i'] as String, j['c'] as int, j['w'] as int, p);
  }
}

List<int>? _pts(Object? v) {
  if (v is! List || v.length.isOdd || v.length > ClassBoard.maxPts) return null;
  final out = <int>[];
  for (final x in v) {
    if (x is! int || x < -400 || x > 4000) return null;
    out.add(x);
  }
  return out;
}

/// शिक्षक का चेहरा (निदेशक, 27 दिसं 2026): छिपा · ऊपर चौथाई · ऊपर आधा · पूरी स्क्रीन (केवल बोलते समय)
enum Face { hidden, quarter, half, full }

class ClassBoard {
  ClassBoard({required this.pages});
  static const maxPts = 4000, maxLines = 400;
  final int pages;
  int page = 0;
  bool rough = false;
  Face face = Face.hidden;

  /// शिक्षक को पन्ने का कौन-सा हिस्सा दिख रहा है: ऊपर से [top], ऊँचाई [span] (पन्ने की नाप में)।
  /// बच्चे का फ़ोन छोटा हो तो वही हिस्सा थोड़ा छोटा दिखे, पर कटे नहीं।
  int top = 0, span = 520;
  final Map<int, List<InkLine>> ink = {};

  int get key => rough ? roughKey : page;
  List<InkLine> get lines => ink[key] ?? const [];

  // ---------------------------------------------------------------- शिक्षक की ओर से संदेश
  Map<String, Object> show({int? page, bool? rough, Face? face, int? top, int? span}) => {
        't': 'show', 'p': page ?? this.page, 'r': rough ?? this.rough, 'f': (face ?? this.face).index,
        // नया पन्ना हमेशा ऊपर से खुले
        'y': top ?? (page != null || rough != null ? 0 : this.top), 'h': span ?? this.span,
      };
  Map<String, Object> stroke(InkLine l, List<int> add) => {'t': 'ink', 'k': key, 'i': l.id, 'c': l.color, 'w': l.width, 'p': add};
  Map<String, Object> undo() => {'t': 'undo', 'k': key};
  Map<String, Object> clear() => {'t': 'clear', 'k': key};

  /// देर से आने वाले को पूरा हाल। एक संदेश ~15 KB तक ही जाता है, इसलिए टुकड़ों में।
  Iterable<Map<String, Object>> snapshot() sync* {
    yield {'t': 'reset'};
    for (final e in ink.entries) {
      for (final l in e.value) {
        for (var a = 0; a < l.pts.length; a += 1000) {
          yield {'t': 'ink', 'k': e.key, 'i': l.id, 'c': l.color, 'w': l.width, 'p': l.pts.sublist(a, (a + 1000).clamp(0, l.pts.length))};
        }
      }
    }
    yield show();
  }

  /// संदेश लागू करो; ग़लत या अनजान संदेश चुपचाप छूटता है (false)
  bool apply(Object? m) {
    if (m is! Map) return false;
    switch (m['t']) {
      case 'reset':
        ink.clear();
        return true;
      case 'show':
        final p = m['p'], f = m['f'], y = m['y'], h = m['h'];
        if (p is! int || p < 0 || p >= pages || f is! int || f < 0 || f >= Face.values.length) return false;
        if (y is! int || y < 0 || y > classPageH || h is! int || h < 60 || h > classPageH) return false;
        page = p;
        face = Face.values[f];
        top = y;
        span = h;
        rough = m['r'] == true;
        return true;
      case 'ink':
        final k = m['k'];
        final add = InkLine.fromJson(m);
        if (add == null || k is! int || k < roughKey || k >= pages) return false;
        final list = ink.putIfAbsent(k, () => []);
        final at = list.lastIndexWhere((x) => x.id == add.id);
        if (at >= 0) {
          if (list[at].pts.length + add.pts.length > maxPts) return false;
          list[at].pts.addAll(add.pts);
        } else {
          if (list.length >= maxLines) return false;
          list.add(add);
        }
        return true;
      case 'undo':
        final l = ink[m['k']];
        if (l == null || l.isEmpty) return false;
        l.removeLast();
        return true;
      case 'clear':
        ink.remove(m['k']);
        return true;
    }
    return false;
  }

  static Uint8List encode(Map<String, Object?> m) => utf8.encode(jsonEncode(m));
  static Object? decode(List<int> b) {
    try {
      return jsonDecode(utf8.decode(b));
    } on FormatException {
      return null;
    }
  }
}
