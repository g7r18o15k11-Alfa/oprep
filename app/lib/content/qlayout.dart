// प्रश्न-पाठ की बनावट: सुमेलन (दो सूचियाँ), कथन/क्रम (क्रमांकित पंक्तियाँ), अभिकथन–कारण।
//
// सुमेलन का parser tools/content_pack/qlayout.py की हूबहू नकल है (build.py उसी से pack में `ml`/`mle` लिखता है)।
// यहाँ वह runtime fallback है — जैसे करंट-अफ़ेयर्स feed या भविष्य की remote सामग्री, जो build.py से नहीं गुज़रती।
// test/qlayout_test.dart pack के हर `ml`/`mle` को इसी parser से दोबारा बनाकर मिलाता है: दोनों में बदलाव साथ करें।
//
// नियम: अनुमान नहीं। जो पाठ साफ़ न टूटे उसकी बनावट null — ऐप मूल पाठ (पंक्ति-विराम सहित) दिखाता है।

import 'dart:convert';

class LItem {
  const LItem(this.label, this.text);
  final String label, text;
  List<String> toJson() => [label, text];
  @override
  bool operator ==(Object other) => other is LItem && other.label == label && other.text == text;
  @override
  int get hashCode => Object.hash(label, text);
  @override
  String toString() => '$label. $text';
}

/// सुमेलन: प्रश्न-वाक्य, दो शीर्षक (हो सकते हैं न हों), दो सूचियाँ, बाद की पंक्ति ("कूट:")
class MatchLayout {
  const MatchLayout({required this.stem, this.h1, this.h2, required this.l1, required this.l2, this.tail = ''});
  final String stem, tail;
  final String? h1, h2;
  final List<LItem> l1, l2;

  Map<String, dynamic> toJson() => {
        if (stem.isNotEmpty) 's': stem,
        if (h1 != null) 'h1': h1,
        if (h2 != null) 'h2': h2,
        'l1': [for (final x in l1) x.toJson()],
        'l2': [for (final x in l2) x.toJson()],
        if (tail.isNotEmpty) 't': tail,
      };

  /// pack का `ml`/`mle` — ख़राब/अधूरा हो तो null (तब पाठ से parse या मूल पाठ)
  static MatchLayout? fromJson(Object? j) {
    if (j is! Map) return null;
    List<LItem>? items(Object? v) {
      if (v is! List || v.length < 2) return null;
      final out = <LItem>[];
      for (final x in v) {
        if (x is! List || x.length != 2 || x[0] is! String || x[1] is! String) return null;
        out.add(LItem(x[0] as String, x[1] as String));
      }
      return out;
    }

    final l1 = items(j['l1']), l2 = items(j['l2']);
    if (l1 == null || l2 == null || l2.length < l1.length) return null;
    String? s(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    return MatchLayout(stem: s(j['s']) ?? '', h1: s(j['h1']), h2: s(j['h2']), l1: l1, l2: l2, tail: s(j['t']) ?? '');
  }

  @override
  String toString() => jsonEncode(toJson());
}

enum ParseStatus { ok, ambiguous, failed }

class MatchParse {
  const MatchParse(this.status, {this.layout, this.reason = ''});
  final ParseStatus status;
  final MatchLayout? layout;
  final String reason;
}

// ---------------------------------------------------------------- सुमेलन (qlayout.py की नकल)

const _families = <String, List<String>>{
  'UL': ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'],
  'LL': ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'],
  'PQ': ['P', 'Q', 'R', 'S', 'T', 'U'],
  'WX': ['W', 'X', 'Y', 'Z'],
  'NUM': ['1', '2', '3', '4', '5', '6', '7', '8', '9'],
  'ROM': ['i', 'ii', 'iii', 'iv', 'v', 'vi', 'vii', 'viii'],
  'ROMU': ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII'],
  'HI': ['क', 'ख', 'ग', 'घ', 'ङ', 'च'],
};
const _familyOrder = ['UL', 'LL', 'PQ', 'NUM', 'ROM', 'ROMU', 'HI', 'WX'];
const _labelAny = r'(?:[A-Za-z]|[1-9]|[ivxIVX]{1,4}|[कखगघङच])';
final _pair = RegExp(r'(?<![A-Za-z0-9])\(?(' + _labelAny + r')\)?\s*[-–—→:]\s*\(?(' + _labelAny + r')\)?(?![A-Za-z0-9])');
final _bareToken = RegExp(r'(?<![A-Za-z0-9])\(?(' + _labelAny + r')\)?(?![A-Za-z0-9])');
final _bare = RegExp(r'^[\s,;()0-9ivxIVXA-Za-d\-]+$');
final _bareDigits = RegExp(r'^\s*[1-9]{2,9}\s*$');

const _pre = r'(?:^|(?<=[\s;:,—–|]))';
const _hdrWord = r'(?:सूची|स्तंभ|स्तम्भ|कॉलम|कालम|समूह|list|column|group)';
const _hdr1Tail = r'\s*[-–]?\s*(?:I|1|A|अ|१|एक)(?![A-Za-z0-9])(?:\s*\([^()\n]{1,60}\))?\s*[:：\-–]?\s*';
const _hdr2Tail = r'\s*[-–]?\s*(?:II|2|B|ब|२|दो)(?![A-Za-z0-9])(?:\s*\([^()\n]{1,60}\))?\s*[:：\-–]?\s*';
final _hdr1Line = RegExp('^$_hdrWord$_hdr1Tail\$', caseSensitive: false);
final _hdr1End = RegExp('$_hdrWord$_hdr1Tail\$', caseSensitive: false);
final _hdr2End = RegExp('$_hdrWord$_hdr2Tail\$', caseSensitive: false);
final _hdrPairEnd = RegExp('($_hdrWord$_hdr1Tail)\\s+($_hdrWord$_hdr2Tail)\$', caseSensitive: false);
final _hdrAny = RegExp(r'(?:सूची|स्तंभ|स्तम्भ|कॉलम|list|column)\s*[-–]?\s*(?:I{1,2}|1|2)(?![A-Za-z0-9])', caseSensitive: false);
final _tailInline = RegExp(
    r'(?:कूट\s*[:：ः\-–]|कूट\s+A\s+B|नीचे\s+दि|निम्नलिखित\s+में\s+से|इनमें\s+से|उपर्युक्त|उपरोक्त|which\s+of\s+the|दिए\s+गए\s+कूट|सही\s+(?:उत्तर|कूट|मिलान|विकल्प|सुमेलन)|codes?\s*:|select\s+the\s+correct|choose\s+the\s+correct|use\s+the\s+code)',
    caseSensitive: false);
const _sepStrip = ' \t\n;,—–-:|→/';
const _maxItem = 160;
final _inlineHdr = RegExp(r'^(.*[।.;,?])\s*([^।.;,:：?\n]{1,30}?)\s*[:：]\s*$', dotAll: true);
final _inlineHdr1 = RegExp(r'^(.*[।.;,?:：])\s*([^।.;,:：?\n]{1,25}?)\s*[:：]\s*$', dotAll: true);
final _notHdr = RegExp(r'(?:कीजिए|कीजिये|करें|करे|मिलाइए|match|following|निम्न)', caseSensitive: false);
final _broken = RegExp(r'(?:\s|^)(?:the|of|an|to|in|for|and|with|by|or)$');
final _brokenStem = RegExp(r'(?:\s|^)(?:के|की|का|में|से|को|पर|लिए|the|of|an|to|in|for|with|by)$');
final _ws = RegExp(r'\s+');

RegExp _marker(String label) {
  final e = RegExp.escape(label);
  return RegExp('$_pre(?:\\($e\\)\\s*|$e[.)]\\s+)');
}

final Map<String, RegExp> _markers = {
  for (final f in _families.values)
    for (final l in f) l: _marker(l),
};

typedef _M = ({int start, int end, String label});

RegExpMatch? _search(RegExp re, String text, int start, int end) {
  final sub = end >= text.length ? text : text.substring(0, end);
  if (start > sub.length) return null;
  final it = re.allMatches(sub, start).iterator;
  return it.moveNext() ? it.current : null;
}

List<_M> _seq(String text, List<String> labels, int start, int end) {
  final out = <_M>[];
  var cur = start;
  for (final lab in labels) {
    final m = _search(_markers[lab] ?? _marker(lab), text, cur, end);
    if (m == null) break;
    out.add((start: m.start, end: m.end, label: lab));
    cur = m.end;
  }
  return out;
}

int _count(String text, String lab, int start, int end) {
  final sub = end >= text.length ? text : text.substring(0, end);
  if (start > sub.length) return 0;
  return _markers[lab]!.allMatches(sub, start).length;
}

/// Python के str.strip(chars) जैसा
String _stripChars(String s, String chars) {
  var a = 0, b = s.length;
  while (a < b && chars.contains(s[a])) {
    a++;
  }
  while (b > a && chars.contains(s[b - 1])) {
    b--;
  }
  return s.substring(a, b);
}

String _rstripChars(String s, String chars) {
  var b = s.length;
  while (b > 0 && chars.contains(s[b - 1])) {
    b--;
  }
  return s.substring(0, b);
}

String _clean(String s) => _stripChars(s, _sepStrip).replaceAll(_ws, ' ').trim();

String? _famOf(Set<String> labels) {
  if (labels.isEmpty) return null;
  for (final f in _familyOrder) {
    if (_families[f]!.toSet().containsAll(labels)) return f;
  }
  return null;
}

/// विकल्प-कूट: pair = हर विकल्प के (बायाँ, दायाँ) जोड़े; bare = हर विकल्प के टोकन ("4 3 2 1")
class OptionCodes {
  const OptionCodes.pair(this.pairs) : bare = null;
  const OptionCodes.bare(this.bare) : pairs = null;
  final List<List<(String, String)>>? pairs;
  final List<List<String>>? bare;
}

OptionCodes? optionCodes(List<String>? options) {
  if (options == null || options.isEmpty) return null;
  final pairs = [
    for (final o in options) [for (final m in _pair.allMatches(o)) (m.group(1)!, m.group(2)!)]
  ];
  if (pairs.every((p) => p.length >= 2) && options.every((o) => _stripChars(o.replaceAll(_pair, ''), ' ,;.और and').isEmpty)) {
    return OptionCodes.pair(pairs);
  }
  if (options.every(_bare.hasMatch)) {
    final toks = <List<String>>[];
    for (final o in options) {
      var t = [for (final m in _bareToken.allMatches(o)) m.group(1)!];
      if (_bareDigits.hasMatch(o)) t = o.trim().split('');
      toks.add(t);
    }
    if (toks.every((t) => t.length >= 2)) return OptionCodes.bare(toks);
  }
  return null;
}

List<(String, String)> _candidates(OptionCodes? codes) {
  final all = [
    for (final a in _familyOrder)
      for (final b in _familyOrder)
        if (a != b) (a, b)
  ];
  if (codes == null) return all;
  if (codes.pairs != null) {
    final f1 = _famOf({for (final p in codes.pairs!) for (final x in p) x.$1});
    final f2 = _famOf({for (final p in codes.pairs!) for (final x in p) x.$2});
    if (f1 != null && f2 != null && f1 != f2) return [(f1, f2)];
    if (f1 != null && f2 != null) return const [];
    return all;
  }
  final f2 = _famOf({for (final ts in codes.bare!) ...ts});
  return f2 == null ? all : [for (final a in _familyOrder) if (a != f2) (a, f2)];
}

(String, String) _splitTail(String raw) {
  final lines = raw.split('\n');
  var first = lines.first;
  var rest = lines.skip(1).join('\n').trim();
  final m = _tailInline.firstMatch(first);
  if (m != null && m.start > 0) {
    rest = (first.substring(m.start) + (rest.isNotEmpty ? '\n$rest' : '')).trim();
    first = first.substring(0, m.start);
  }
  return (first, rest);
}

(String, String?) _headerBefore(String pre) {
  final body = pre.trimRight();
  if (body.isEmpty) return ('', null);
  final lines = body.split('\n');
  final last = lines.last.trim();
  final stemLines = lines.sublist(0, lines.length - 1);
  if (_hdr1Line.hasMatch(last)) return (stemLines.join('\n').trim(), last);
  if (stemLines.isNotEmpty && (last.endsWith(':') || last.endsWith('：')) && last.length <= 60 && !_tailInline.hasMatch(last)) {
    return (stemLines.join('\n').trim(), last);
  }
  var m = _hdr1End.firstMatch(last);
  if (m != null && m.start > 0 && last.substring(0, m.start).trim().isNotEmpty) {
    return ([...stemLines, last.substring(0, m.start)].join('\n').trim(), last.substring(m.start));
  }
  m = _inlineHdr1.firstMatch(last);
  if (m != null && m.group(1)!.trim().isNotEmpty && !_notHdr.hasMatch(m.group(2)!)) {
    return ([...stemLines, m.group(1)!].join('\n').trim(), m.group(2));
  }
  return (body.trim(), null);
}

(String, String?, String?) _headerPairBefore(String pre) {
  final body = pre.trimRight();
  final lines = body.isEmpty ? [''] : body.split('\n');
  final last = lines.last.trim();
  final m = _hdrPairEnd.firstMatch(last);
  if (m != null) {
    return ([...lines.sublist(0, lines.length - 1), last.substring(0, m.start)].join('\n').trim(), m.group(1), m.group(2));
  }
  final (stem, h1) = _headerBefore(pre);
  return (stem, h1, null);
}

(String, String)? _splitHeader2(String raw) {
  final lines = raw.split('\n');
  final first = lines.first;
  final rest = [for (final x in lines.skip(1)) if (x.trim().isNotEmpty) x.trim()];
  if (rest.isNotEmpty) {
    final h = rest.join(' ');
    if (h.length > 60) return null;
    return (first, h);
  }
  var m = _hdr2End.firstMatch(first);
  if (m != null && m.start > 0) return (first.substring(0, m.start), first.substring(m.start));
  m = _inlineHdr.firstMatch(first);
  if (m != null && _stripChars(m.group(1)!, _sepStrip).isNotEmpty) return (m.group(1)!, m.group(2)!);
  return (first, '');
}

String? _hdr(String? h) {
  if (h == null) return null;
  final x = _rstripChars(h.replaceAll(_ws, ' ').trim(), ':：-–').trim();
  return x.isEmpty ? null : x;
}

String? _enrich(String? h, String stem, bool second) {
  if (h == null || h.contains('(')) return h;
  if (!RegExp('^$_hdrWord${second ? _hdr2Tail : _hdr1Tail}\$', caseSensitive: false).hasMatch(h)) return h;
  final m = RegExp('${RegExp.escape(h)}\\s*\\(([^()\\n]{1,40})\\)').firstMatch(stem);
  return m == null ? h : '$h (${m.group(1)!.trim()})';
}

/// null = यह जोड़ी लागू नहीं; String = कारण (dup/garbled); MatchLayout = टूटा
Object? _try(String text, String f1, String f2) {
  final n = text.length;
  var s1 = _seq(text, _families[f1]!, 0, n);
  if (s1.length < 2) return null;
  final first1 = s1.first.start;
  final s2 = _seq(text, _families[f2]!, first1, n);
  if (s2.length < 2) return null;
  var rows = s2.length >= s1.length;
  if (rows) {
    for (var i = 0; i < s1.length; i++) {
      final nxt = i + 1 < s1.length ? s1[i + 1].start : n;
      if (!(s1[i].start < s2[i].start && s2[i].start < nxt)) {
        rows = false;
        break;
      }
    }
  }
  String stem;
  String? h1, h2;
  final l1 = <LItem>[], l2 = <LItem>[];
  var tail = '';
  if (!rows) {
    // सूची-II के आइटम में सूची-I जैसा अक्षर ("Robert E. Hall") — सूची-I वहीं तक
    s1 = [for (final x in s1) if (x.start < s2.first.start) x];
    if (s1.length < 2) return null;
    // खंड-रूप: पूरी सूची-I, फिर पूरी सूची-II
    for (final x in s1) {
      if (_count(text, x.label, first1, s2.first.start) != 1) return 'dup';
    }
    for (final x in s2) {
      if (_count(text, x.label, s2.first.start, n) != 1) return 'dup';
    }
    (stem, h1) = _headerBefore(text.substring(0, first1));
    for (var i = 0; i < s1.length; i++) {
      String raw;
      if (i + 1 < s1.length) {
        raw = text.substring(s1[i].end, s1[i + 1].start);
      } else {
        final sp = _splitHeader2(text.substring(s1[i].end, s2.first.start));
        if (sp == null) return 'garbled';
        raw = sp.$1;
        h2 = sp.$2;
      }
      if (raw.trim().contains('\n')) return 'garbled';
      l1.add(LItem(s1[i].label, _clean(raw)));
    }
    for (var j = 0; j < s2.length; j++) {
      String raw;
      if (j + 1 < s2.length) {
        raw = text.substring(s2[j].end, s2[j + 1].start);
        if (raw.trim().contains('\n')) return 'garbled';
      } else {
        (raw, tail) = _splitTail(text.substring(s2[j].end));
      }
      l2.add(LItem(s2[j].label, _clean(raw)));
    }
  } else {
    // पंक्ति-रूप: "a. x 1. y" हर पंक्ति में
    for (final x in [...s1, ...s2]) {
      if (_count(text, x.label, first1, n) != 1) return 'dup';
    }
    (stem, h1, h2) = _headerPairBefore(text.substring(0, first1));
    for (var i = 0; i < s1.length; i++) {
      final raw = text.substring(s1[i].end, s2[i].start);
      if (raw.trim().contains('\n')) return 'garbled';
      l1.add(LItem(s1[i].label, _clean(raw)));
    }
    for (var j = 0; j < s2.length; j++) {
      String raw;
      if (j + 1 < s2.length) {
        var end = s2[j + 1].start;
        if (j + 1 < s1.length) end = s1[j + 1].start;
        raw = text.substring(s2[j].end, end);
        if (raw.trim().contains('\n')) return 'garbled';
      } else {
        (raw, tail) = _splitTail(text.substring(s2[j].end));
      }
      l2.add(LItem(s2[j].label, _clean(raw)));
    }
  }
  return MatchLayout(stem: stem.trim(), h1: _hdr(h1), h2: _hdr(h2), l1: l1, l2: l2, tail: tail.trim());
}

String? _valid(MatchLayout lay, OptionCodes? codes) {
  final l1 = lay.l1, l2 = lay.l2;
  if (l1.length < 2 || l2.length < l1.length || l2.length > l1.length + 3) return 'counts';
  for (final it in [...l1, ...l2]) {
    final t = it.text;
    if (t.isEmpty || t.length > _maxItem) return 'item_text';
    if (_hdrAny.hasMatch(t)) return 'header_in_item';
    if (_broken.hasMatch(t)) return 'broken_text';
  }
  if (_brokenStem.hasMatch(lay.stem)) return 'broken_text';
  if (codes != null) {
    final k1 = {for (final x in l1) x.label.toLowerCase()};
    final k2 = {for (final x in l2) x.label.toLowerCase()};
    if (codes.pairs != null) {
      for (final opt in codes.pairs!) {
        final a = {for (final x in opt) x.$1.toLowerCase()};
        final b = {for (final x in opt) x.$2.toLowerCase()};
        if (a.length != k1.length || !a.containsAll(k1) || !k2.containsAll(b)) return 'codes_mismatch';
      }
    } else {
      for (final opt in codes.bare!) {
        if (opt.length != l1.length || !k2.containsAll({for (final x in opt) x.toLowerCase()})) return 'codes_mismatch';
      }
    }
  }
  return null;
}

/// सुमेलन प्रश्न का पाठ → दो सूचियाँ। सिर्फ़ [ParseStatus.ok] पर layout।
MatchParse parseMatch(String? text0, [List<String>? options]) {
  if (text0 == null || text0.trim().isEmpty) return const MatchParse(ParseStatus.failed, reason: 'empty');
  final text = text0.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final codes = optionCodes(options);
  final cands = _candidates(codes);
  if (cands.isEmpty) return const MatchParse(ParseStatus.failed, reason: 'codes_family');
  final good = <MatchLayout>[];
  final goodKeys = <String>{};
  final reasons = <String>[];
  for (final (f1, f2) in cands) {
    final r = _try(text, f1, f2);
    if (r == null) continue;
    if (r is String) {
      reasons.add(r);
      continue;
    }
    final lay = r as MatchLayout;
    final bad = _valid(lay, codes);
    if (bad != null) {
      reasons.add(bad);
      continue;
    }
    if (goodKeys.add(jsonEncode(_rawJson(lay)))) good.add(lay);
  }
  if (good.length > 1) return const MatchParse(ParseStatus.ambiguous, reason: 'two_readings');
  if (good.isEmpty) {
    return MatchParse(reasons.contains('dup') ? ParseStatus.ambiguous : ParseStatus.failed, reason: reasons.isEmpty ? 'no_lists' : reasons.first);
  }
  final g = good.first;
  return MatchParse(ParseStatus.ok,
      layout: MatchLayout(stem: g.stem, h1: _enrich(g.h1, g.stem, false), h2: _enrich(g.h2, g.stem, true), l1: g.l1, l2: g.l2, tail: g.tail));
}

Map<String, dynamic> _rawJson(MatchLayout l) => {'s': l.stem, 'h1': l.h1, 'h2': l.h2, 'l1': l.l1, 'l2': l.l2, 't': l.tail};

// ---------------------------------------------------------------- कथन / क्रम (क्रमांकित पंक्तियाँ)

/// क्रमांकित पंक्तियाँ: "1. … 2. …", "I. … II. …", "(i) …", "कथन 1: …", "Statement I: …"
class ListLayout {
  const ListLayout({required this.stem, required this.items, this.tail = ''});
  final String stem, tail;
  final List<LItem> items;
  @override
  String toString() => jsonEncode({'s': stem, 'items': items, 't': tail});
}

/// अभिकथन (A) / कारण (R)
class AssertionLayout {
  const AssertionLayout({required this.stem, required this.aLabel, required this.a, required this.rLabel, required this.r, this.tail = ''});
  final String stem, aLabel, a, rLabel, r, tail;
}

const _listFamilies = ['NUM', 'ROMU', 'ROM', 'UL', 'LL'];
// "कथन 1:", "कथन-I", "कथन (2)", "Statement II:" — शब्द के साथ क्रमांक
RegExp _wordMarker(String label) {
  final e = RegExp.escape(label);
  return RegExp('$_pre(?:कथन|statement)\\s*[-–]?\\s*(?:\\($e\\)|$e)(?![A-Za-z0-9])\\s*[:.)\\-–]?\\s*', caseSensitive: false);
}

final Map<String, RegExp> _wordMarkers = {
  for (final f in ['NUM', 'ROMU'])
    for (final l in _families[f]!) l: _wordMarker(l),
};
final _listTail = RegExp(
    r'(?:उपर्युक्त|उपरोक्त|ऊपर\s+दिए|इनमें\s+से|इनमें|नीचे\s+दि|निम्नलिखित\s+में\s+से|सही\s+(?:कूट|क्रम|उत्तर|विकल्प)|कूट\s*[:：ः\-–]|कौन\s*[-–]?\s*(?:सा|से|सी)|which\s+of\s+(?:the|these)|select\s+the|choose\s+the|codes?\s*:|the\s+correct\s+(?:order|sequence|code|answer))',
    caseSensitive: false);
const _maxListItem = 400;

List<_M> _seqWith(String text, List<String> labels, Map<String, RegExp> markers, int start) {
  final out = <_M>[];
  var cur = start;
  for (final lab in labels) {
    final it = markers[lab]!.allMatches(text, cur).iterator;
    if (!it.moveNext()) break;
    out.add((start: it.current.start, end: it.current.end, label: lab));
    cur = it.current.end;
  }
  return out;
}

/// [newlineOnly]: हर क्रमांक पंक्ति के शुरू में हो (सामान्य प्रश्नों के लिए — कम जोखिम)
ListLayout? parseList(String? text0, {bool newlineOnly = false}) {
  if (text0 == null || text0.trim().isEmpty) return null;
  final text = text0.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  // पहले "कथन 1" जैसे, फिर सादे क्रमांक
  final tries = <(List<String>, Map<String, RegExp>)>[
    for (final f in ['NUM', 'ROMU']) (_families[f]!, _wordMarkers),
    for (final f in _listFamilies) (_families[f]!, _markers),
  ];
  for (final (labels, markers) in tries) {
    final s = _seqWith(text, labels, markers, 0);
    if (s.length < 2) continue;
    // हर लेबल ठीक एक बार
    if (s.any((x) => markers[x.label]!.allMatches(text, s.first.start).length != 1)) return null;
    if (newlineOnly && s.any((x) => x.start > 0 && text.substring(0, x.start).trimRight().isNotEmpty && !_lineStart(text, x.start))) continue;
    final stem = text.substring(0, s.first.start).trim();
    final items = <LItem>[];
    var tail = '';
    for (var i = 0; i < s.length; i++) {
      String raw;
      if (i + 1 < s.length) {
        raw = text.substring(s[i].end, s[i + 1].start);
      } else {
        raw = text.substring(s[i].end);
        final nl = raw.indexOf('\n');
        if (nl >= 0 && raw.substring(nl).trim().isNotEmpty) {
          tail = raw.substring(nl).trim();
          raw = raw.substring(0, nl);
        }
        final m = _listTail.firstMatch(raw);
        if (m != null && m.start > 0) {
          tail = (raw.substring(m.start) + (tail.isEmpty ? '' : '\n$tail')).trim();
          raw = raw.substring(0, m.start);
        }
      }
      final t = raw.replaceAll(_ws, ' ').trim();
      if (t.isEmpty || t.length > _maxListItem) return null;
      // दिखने वाला लेबल मूल चिह्न जैसा: "1." / "(ii)" / "कथन 1"
      items.add(LItem(text.substring(s[i].start, s[i].end).trim().replaceAll(RegExp(r'[:：\-–]+$'), '').trim(), t));
    }
    return ListLayout(stem: stem, items: items, tail: tail);
  }
  return null;
}

// "कथन: … निष्कर्ष: …", "Statements: … Conclusions: …", "प्रश्न: …": वाक्य ख़त्म होने के बाद आए शीर्षक
final _partHead = RegExp(r'(?<=[।.?!:)\]A-Za-z0-9\u0900-\u097F])[ \t]+(?=(?:कथन|कथनों|वक्तव्य|निष्कर्ष|धारणाएँ|पूर्वधारणाएँ|तर्क|प्रश्न|Statements?|Conclusions?|Assumptions?|Arguments?|Question)\s*[:ः])');
final _inlineSets = [
  for (final l in [
    ['I', 'II', 'III', 'IV', 'V', 'VI'],
    ['i', 'ii', 'iii', 'iv', 'v', 'vi'],
    ['1', '2', '3', '4', '5', '6'],
    ['A', 'B', 'C', 'D', 'E'],
    ['a', 'b', 'c', 'd', 'e'],
  ])
    [for (final x in l) RegExp('(?<=\\s)(?:\\($x\\)|$x[.)])(?=[\\s:])')],
];

/// एक ही पंक्ति में ठुँसे कथन/निष्कर्ष/सूची को अलग-अलग पंक्तियों में: केवल पंक्ति-विराम जुड़ते हैं, एक भी अक्षर नहीं बदलता।
/// क्रमांक तभी, जब 1 से क्रमवार कम से कम दो हों, हर एक ठीक एक बार, और पहला किसी वाक्य/शीर्षक के बाद आए।
String breakLines(String text) {
  if (text.contains('\n') || text.length < 40) return text;
  final cuts = <int>{for (final m in _partHead.allMatches(text)) m.end};
  final heads = [0, ...cuts, text.length]..sort();
  // हर हिस्से (कथन / निष्कर्ष) की अपनी सूची
  for (var h = 0; h + 1 < heads.length; h++) {
    final part = text.substring(heads[h], heads[h + 1]);
    for (final set in _inlineSets) {
      final at = <int>[];
      var ok = true;
      for (final re in set) {
        final m = re.allMatches(part).toList();
        if (m.isEmpty) break;
        if (m.length > 1 || (at.isNotEmpty && m.first.start < at.last)) {
          ok = false;
          break;
        }
        at.add(m.first.start);
      }
      if (!ok || at.length < 2 || !RegExp(r'[:।?.\-–—;)ः]\s*$').hasMatch(part.substring(0, at.first))) continue;
      cuts.addAll([for (final x in at) heads[h] + x]);
      // आख़िरी मद के बाद का सवाल अलग पंक्ति में
      final last = part.substring(at.last);
      final t = RegExp(r'(?<=[।.?;])\s+(?=(?:उपर्युक्त|उपरोक्त|ऊपर दिए|इनमें से|नीचे दि|निम्नलिखित में से|सही (?:कूट|क्रम|उत्तर|विकल्प)|Which of|Select the|Choose the|How many))').firstMatch(last);
      if (t != null) cuts.add(heads[h] + at.last + t.end);
      break;
    }
  }
  if (cuts.isEmpty) return text;
  final b = StringBuffer();
  var p = 0;
  for (final c in cuts.toList()..sort()) {
    b.write(text.substring(p, c).trimRight());
    if (c > 0) b.write('\n');
    p = c;
  }
  b.write(text.substring(p));
  return b.toString();
}

bool _lineStart(String text, int pos) {
  var i = pos - 1;
  while (i >= 0 && (text[i] == ' ' || text[i] == '\t')) {
    i--;
  }
  return i < 0 || text[i] == '\n';
}

final _aMark = RegExp(r'(अभिकथन|कथन|assertion)\s*(?:\(\s*(A|ए|I|1)\s*\)|-?\s*(A|I|1)(?![A-Za-z0-9]))\s*[:：\-–]?\s*', caseSensitive: false);
final _rMark = RegExp(r'(कारण|तर्क|reason|कथन)\s*(?:\(\s*(R|आर|II|2)\s*\)|-?\s*(R|II|2)(?![A-Za-z0-9]))\s*[:：\-–]?\s*', caseSensitive: false);

AssertionLayout? parseAssertion(String? text0) {
  if (text0 == null || text0.trim().isEmpty) return null;
  final text = text0.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final a = _aMark.allMatches(text).toList();
  if (a.length != 1) return null;
  final r = [for (final m in _rMark.allMatches(text, a.first.end)) m];
  if (r.length != 1) return null;
  final aText = text.substring(a.first.end, r.first.start).replaceAll(_ws, ' ').trim();
  var rText = text.substring(r.first.end);
  var tail = '';
  final nl = rText.indexOf('\n');
  if (nl >= 0 && rText.substring(nl).trim().isNotEmpty) {
    tail = rText.substring(nl).trim();
    rText = rText.substring(0, nl);
  }
  rText = rText.replaceAll(_ws, ' ').trim();
  if (aText.isEmpty || rText.isEmpty) return null;
  String label(RegExpMatch m) => text.substring(m.start, m.end).trim().replaceAll(RegExp(r'[:：\-–]+$'), '').trim();
  return AssertionLayout(
      stem: text.substring(0, a.first.start).trim(), aLabel: label(a.first), a: aText, rLabel: label(r.first), r: rText, tail: tail);
}

// ---------------------------------------------------------------- विकल्प-कूट का दिखना

/// "A-2, B-1, C-4, D-3" → जोड़े; "2 1 4 3" / "2-4-3-1" / "II, IV, I, III" → टोकन
class CodeOption {
  const CodeOption.pairs(this.pairs) : tokens = null;
  const CodeOption.tokens(this.tokens) : pairs = null;
  final List<(String, String)>? pairs;
  final List<String>? tokens;
}

final _seqToken = RegExp(r'(?<![A-Za-z0-9])\(?([1-9]|[ivxIVX]{1,4}|[A-Ha-h])\)?(?![A-Za-z0-9])');
final _seqOnly = RegExp(r'^[\s,;()\-–—→>0-9ivxIVXA-Ha-h]+$');

/// एक विकल्प को कूट मानें? (सिर्फ़ match/sequence प्रश्नों के लिए बुलाएँ)
CodeOption? parseCodeOption(String option) {
  final o = option.trim();
  final pairs = [for (final m in _pair.allMatches(o)) (m.group(1)!, m.group(2)!)];
  if (pairs.length >= 2 && _stripChars(o.replaceAll(_pair, ''), ' ,;.और and').isEmpty) return CodeOption.pairs(pairs);
  if (!_seqOnly.hasMatch(o)) return null;
  if (_bareDigits.hasMatch(o)) {
    final d = o.split('');
    return d.toSet().length == d.length ? CodeOption.tokens(d) : null;
  }
  final t = [for (final m in _seqToken.allMatches(o)) m.group(1)!];
  if (t.length < 2) return null;
  // सारे टोकन मिलकर पूरा पाठ बनाएँ (बीच में सिर्फ़ विराम/तीर)
  if (o.replaceAll(_seqToken, '').replaceAll(RegExp(r'[\s,;\-–—→>]'), '').isNotEmpty) return null;
  return CodeOption.tokens(t);
}
