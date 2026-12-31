/// करंट अफ़ेयर्स के वन-लाइनर/MCQ का विषय (निदेशक, 26 दिसंबर 2026: "बिहार" चुनो तो वन-लाइनर और MCQ भी केवल बिहार के)।
///
/// वेबसाइट का अभ्यास-JSON विषय नहीं भेजता, इसलिए क्रम से:
///  1. JSON में लिखा tag, हो तो;
///  2. assets/feeds/ca-tags.json: {feedHash(प्रश्न): विषय}, हाथ से जाँचा (tools/content_pack/ca_tags.py);
///  3. नया अंक: वही नियम यहीं — उसी अंक के सबसे मिलते तथ्य-कार्ड का विषय, फिर शब्द-नियम।
/// प्रश्न, उत्तर, विकल्प और व्याख्या कभी नहीं बदलते।
library;

import 'dart:math';

import 'feeds.dart';

/// विषय, दिखाने के क्रम में
const caTagOrder = ['बिहार', 'राष्ट्रीय', 'अर्थव्यवस्था', 'अंतरराष्ट्रीय', 'विज्ञान', 'खेल व अन्य'];

final _word = RegExp(r'[\p{L}\p{N}_\u0900-\u097F]+', unicode: true);
final _digits = RegExp(r'^\p{Nd}+$', unicode: true);
final _stop = '''का की के में है हैं से को ने पर और या तथा भी एक किस किसे कौन कौन-सा कौन-सी कितना कितने कितनी क्या किसने
किसको द्वारा लिए लिया गया गई गए हुआ हुई हुए था थी थे वाला वाली वाले उस उसके उसकी इस इसके इसकी जो जिस जिसे जिसमें
नवंबर अक्टूबर दिसंबर 2026 2025 वर्ष तिथि दिन रूप अंतर्गत संबंध बीच साथ बाद पहले नाम नया नई नए वहाँ यहाँ अनुसार
the of in and to a for on is by with as at from'''.split(RegExp(r'\s+')).toSet();

final _rules = <(String, RegExp)>[
  ('बिहार', RegExp('बिहार|पटना|गया|भागलपुर|मुज़फ़्फ़रपुर|मुजफ्फरपुर|वैशाली|दरभंगा|पूर्णिया|किशनगंज|नालंदा|सम्राट चौधरी|नीतीश')),
  ('अर्थव्यवस्था', RegExp('RBI|रिज़र्व बैंक|रिजर्व बैंक|GDP|WPI|CPI|मुद्रास्फीति|महँगाई|बैंक|निर्यात|आयात|GST|सेबी|SEBI|शेयर|रुपये?(?![ऀ-ॿ])|करोड़|FICCI|निवेश|बजट|कर(?![ऀ-ॿ])')),
  ('विज्ञान', RegExp(r'ISRO|इसरो|उपग्रह|अंतरिक्ष|मिसाइल|DRDO|वैज्ञानिक|प्रौद्योगिकी|तकनीक|AI\b|कृत्रिम बुद्धिमत्ता|रोग|वैक्सीन|टीका|क्वांटम')),
  ('खेल व अन्य', RegExp('खेल|ओलंपिक|क्रिकेट|हॉकी|फ़ुटबॉल|फुटबॉल|टेनिस|बैडमिंटन|शतरंज|पदक|चैंपियनशिप|विश्व कप|पुरस्कार|सम्मान|दिवस')),
  ('अंतरराष्ट्रीय', RegExp(r'संयुक्त राष्ट्र|UN\b|अमेरिका|चीन|रूस|जापान|ब्रिटेन|फ़्रांस|फ्रांस|G20|BRICS|ब्रिक्स|आसियान|ASEAN|शिखर सम्मेलन|विदेश')),
];

Iterable<String> _words(String s) => _word.allMatches(s).map((m) => m[0]!).where((w) => w.length > 1 && !_stop.contains(w) && !_digits.hasMatch(w));

/// एक अंक के तथ्य-कार्डों से विषय पहचानने वाला
class CaTagger {
  CaTagger(List<CaCard> cards) : _cards = [for (final c in cards) if (c.tag.isNotEmpty) c] {
    for (final c in _cards) {
      final w = _words([c.title, ...c.points, ...c.gk].join(' ')).toSet();
      _docs.add(w);
      for (final x in w) {
        _df[x] = (_df[x] ?? 0) + 1;
      }
    }
  }

  final List<CaCard> _cards;
  final _docs = <Set<String>>[];
  final _df = <String, int>{};

  String call(String text) {
    final q = _words(text).toSet();
    var best = 0.0, second = 0.0;
    String? tag;
    for (final (i, d) in _docs.indexed) {
      var s = 0.0;
      for (final w in q) {
        if (d.contains(w)) s += log((_docs.length + 1) / (_df[w]! + .5));
      }
      if (s > best) {
        second = best;
        best = s;
        tag = _cards[i].tag;
      } else if (s > second) {
        second = s;
      }
    }
    if (tag != null && best >= 6 && best >= 1.25 * second) return tag;
    for (final (t, rx) in _rules) {
      if (rx.hasMatch(text)) return t;
    }
    return best >= 3 ? tag! : 'राष्ट्रीय';
  }
}

/// अभ्यास-JSON की हर पंक्ति पर विषय (ol = [q, a, tag], mcq = [q, विकल्प, उत्तर, व्याख्या, tag])। हिंदी मूल पर चलाएँ, अनुवाद से पहले।
Object? withCaTags(Object? practice, List<CaCard> cards, Map<String, String> known) {
  if (practice is! Map) return practice;
  CaTagger? tagger; // सब पंक्तियाँ पहले से जाँची हों तो गिनती की ज़रूरत नहीं
  List<Object?> rows(Object? l, int at) => [
        for (final r in l is List ? l : const [])
          if (r is List && r.length >= at - (at == 4 ? 1 : 0) && r.isNotEmpty && r.first is String && (r.length <= at || r[at] is! String || (r[at] as String).trim().isEmpty))
            [
              ...r.take(at),
              if (r.length < at) null, // MCQ बिना व्याख्या
              known[feedHash(r.first as String)] ??
                  (tagger ??= CaTagger(cards))([for (final x in r.take(at)) if (x is List) ...x.whereType<String>() else if (x is String) x].join(' ')),
            ]
          else
            r,
      ];
  return {...practice, 'ol': rows(practice['ol'], 2), 'mcq': rows(practice['mcq'], 4)};
}
