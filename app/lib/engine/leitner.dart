import 'dart:math';

import '../content/essentials.dart';

/// OP Essentials का दोहराव (Leitner) — शुद्ध फ़ंक्शन।
/// * सही → अगला डिब्बा (box), अगली बार 1/2/4/7/15 दिन बाद; ग़लत → डिब्बा 0, कल फिर।
/// * लगातार 2 सही = "पक्का"। ग़लत होते ही पक्का हटता है (सिक्का दोबारा नहीं)।
class CardState {
  const CardState({this.box = 0, this.streak = 0, this.due = 0, this.pakka = false, this.coined = false, this.seen = 0});
  final int box, streak, due, seen;
  final bool pakka;

  /// "पक्का" का सिक्का एक बार मिल चुका
  final bool coined;

  List<int> toJson() => [box, streak, due, pakka ? 1 : 0, coined ? 1 : 0, seen];
  static CardState fromJson(List j) => CardState(
        box: (j[0] as num).toInt(),
        streak: (j[1] as num).toInt(),
        due: (j[2] as num).toInt(),
        pakka: (j[3] as num) == 1,
        coined: (j[4] as num) == 1,
        seen: j.length > 5 ? (j[5] as num).toInt() : 1,
      );
}

class Leitner {
  static const pakkaStreak = 2;
  static const intervals = [1, 2, 4, 7, 15];

  /// बैज: उस स्तर के डेक ≥80% पक्का हों तो
  static const badgeShare = .80;
}

/// दिन-संख्या (स्थानीय तारीख़) — due की तुलना के लिए
int dayNum(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

/// एक उत्तर के बाद नई स्थिति
CardState review(CardState? s, bool correct, int today) {
  final cur = s ?? const CardState();
  if (!correct) {
    return CardState(box: 0, streak: 0, due: today + 1, pakka: false, coined: cur.coined, seen: cur.seen + 1);
  }
  final box = min(cur.box + 1, Leitner.intervals.length - 1);
  final streak = cur.streak + 1;
  return CardState(
    box: box,
    streak: streak,
    due: today + Leitner.intervals[box],
    pakka: cur.pakka || streak >= Leitner.pakkaStreak,
    coined: cur.coined,
    seen: cur.seen + 1,
  );
}

bool isDue(CardState? s, int today) => s == null || s.due <= today;

/// डेक का कितना हिस्सा पक्का (0–1)
double deckPakka(EssDeck d, CardState? Function(String id) st) {
  if (d.cards.isEmpty) return 0;
  return d.cards.where((c) => st(c.id)?.pakka == true).length / d.cards.length;
}

/// किट का % पक्का (सब डेकों के कार्ड)
double kitPakka(List<EssDeck> decks, CardState? Function(String id) st) {
  final n = decks.fold(0, (a, d) => a + d.cards.length);
  if (n == 0) return 0;
  return decks.fold(0, (a, d) => a + d.cards.where((c) => st(c.id)?.pakka == true).length) / n;
}

enum KitBadge { start, pakka, advanced }

/// बैज: शुरुआत → पक्का (शुरुआती डेक ≥80% पक्का) → एडवांस (इंटरमीडिएट + एडवांस डेक भी ≥80% पक्का)
KitBadge kitBadge(List<EssDeck> decks, CardState? Function(String id) st) {
  bool done(Iterable<EssDeck> ds) => ds.isEmpty || kitPakka(ds.toList(), st) >= Leitner.badgeShare;
  final beg = decks.where((d) => d.level == KitLevel.beginner);
  final up = decks.where((d) => d.level != KitLevel.beginner);
  if (beg.isEmpty && up.isEmpty) return KitBadge.start;
  if (!done(beg)) return KitBadge.start;
  if (up.isNotEmpty && done(up)) return KitBadge.advanced;
  return up.isEmpty ? KitBadge.advanced : KitBadge.pakka;
}

/// फ़्लैशकार्ड का क्रम: पहले due (पहले देखे, पक्के नहीं), फिर नए, फिर due पक्के। आज के नहीं (आगे due) बाद में।
List<EssCard> studyOrder(EssDeck d, CardState? Function(String id) st, int today) {
  int rank(EssCard c) {
    final s = st(c.id);
    if (s == null) return 1; // नया
    if (s.due <= today && !s.pakka) return 0; // ग़लत/दोहराने वाले
    if (s.due <= today) return 2;
    return 3;
  }

  final list = [...d.cards];
  final idx = {for (var i = 0; i < list.length; i++) list[i].id: i};
  list.sort((a, b) {
    final r = rank(a).compareTo(rank(b));
    return r != 0 ? r : idx[a.id]!.compareTo(idx[b.id]!);
  });
  return list;
}

// ------------------------------------------------------------ तेज़ परीक्षा: विकल्प

/// "50%", "676", "1.414", "5 मीटर/सेकंड", "₹ 200" — संख्या + छोटा अंक-रहित prefix/suffix
final _numRe = RegExp(r'^([^\d\n(]{0,6}?)(-?\d+(?:\.\d+)?)(\s*[^\d\n(]{0,14})$');

({String pre, num v, int dec, String suf})? parseNumeric(String s) {
  final m = _numRe.firstMatch(s.trim());
  if (m == null) return null;
  final raw = m.group(2)!;
  final dec = raw.contains('.') ? raw.split('.')[1].length : 0;
  return (pre: m.group(1)!, v: num.parse(raw), dec: dec, suf: m.group(3)!);
}

String _fmt(({String pre, num v, int dec, String suf}) p, num v) => '${p.pre}${p.dec > 0 ? v.toStringAsFixed(p.dec) : v.round()}${p.suf}';

/// 4-विकल्प के लिए ग़लत विकल्प — उसी डेक के दूसरे कार्डों से; संख्या वाले डेक में पास की संख्याएँ।
/// कभी उत्तर के बराबर नहीं, आपस में अलग। डेक छोटा हो तो कम विकल्प।
List<String> distractors(EssCard card, EssDeck deck, String lang, Random rnd, {int n = 3}) {
  final ans = card.back(lang).trim();
  final out = <String>[];
  bool add(String x) {
    final t = x.trim();
    if (t.isEmpty || t == ans || out.contains(t)) return false;
    out.add(t);
    return true;
  }

  final p = parseNumeric(ans);
  if (p != null) {
    // 1) उसी डेक की पास वाली संख्याएँ (उसी रूप की)
    final sib = <(num, String)>[];
    for (final c in deck.cards) {
      if (c.id == card.id) continue;
      final b = c.back(lang).trim();
      final q = parseNumeric(b);
      if (q != null && q.pre == p.pre && q.suf.trim() == p.suf.trim() && q.v != p.v) sib.add(((q.v - p.v).abs(), b));
    }
    sib.sort((a, b) => a.$1.compareTo(b.$1));
    final near = sib.take(6).toList()..shuffle(rnd);
    for (final x in near) {
      if (out.length >= n) break;
      add(x.$2);
    }
    // 2) गणित से पास के मान
    final step = p.dec > 0 ? pow(10, -p.dec) : 1;
    final deltas = <num>[step, -step, 2 * step, -2 * step, if (p.v.abs() >= 20) ...[p.v * .1, -p.v * .1, 10, -10], 3 * step, -3 * step]
      ..shuffle(rnd);
    for (final d in deltas) {
      if (out.length >= n) break;
      final v = p.v + d;
      if (v < 0 && p.v >= 0) continue;
      add(_fmt(p, p.dec > 0 ? v : v.round()));
    }
    return out.take(n).toList();
  }
  // शब्द/तथ्य: उसी डेक के दूसरे उत्तर — पहले उसी समूह (टैग) वाले
  final same = <String>[], other = <String>[];
  for (final c in deck.cards) {
    if (c.id == card.id) continue;
    final b = c.back(lang).trim();
    if (b == ans) continue;
    (c.tags.length > 1 && card.tags.length > 1 && c.tags[1] == card.tags[1] ? same : other).add(b);
  }
  same.shuffle(rnd);
  other.shuffle(rnd);
  for (final x in [...same, ...other]) {
    if (out.length >= n) break;
    add(x);
  }
  return out;
}

/// एक तेज़-परीक्षा प्रश्न: विकल्प (उत्तर सहित, मिले हुए) और सही index
class EssQuizItem {
  EssQuizItem(this.card, this.options, this.answer);
  final EssCard card;
  final List<String> options;
  final int answer;
}

List<EssQuizItem> buildQuiz(EssDeck deck, String lang, Random rnd, CardState? Function(String id) st, int today, {int n = 10}) {
  final order = studyOrder(deck, st, today).take(n).toList()..shuffle(rnd);
  final out = <EssQuizItem>[];
  for (final c in order) {
    final opts = [c.back(lang).trim(), ...distractors(c, deck, lang, rnd)];
    if (opts.length < 2) continue;
    opts.shuffle(rnd);
    out.add(EssQuizItem(c, opts, opts.indexOf(c.back(lang).trim())));
  }
  return out;
}
