#!/usr/bin/env python3
"""करंट अफ़ेयर्स के वन-लाइनर/MCQ पर विषय-टैग (v0.3.3)।

अंक के अपने तथ्य-कार्डों के `tag` ही विषय हैं (बिहार, राष्ट्रीय, अर्थव्यवस्था, अंतरराष्ट्रीय, विज्ञान, खेल व अन्य) —
कोई नया विषय नहीं गढ़ा जाता। हर अभ्यास-पंक्ति को:
  1. उसी अंक के सबसे मिलते कार्ड से (शब्दों का IDF-भार वाला मेल) उसका tag;
  2. मेल कमज़ोर हो तो keyword-नियम;
  3. फिर हाथ से जाँचे गए सुधार `ca_tag_overrides.json` ({"ol": {"12": "बिहार"}, "mcq": {...}}) — अंतिम शब्द इन्हीं का।
तथ्य-पाठ (प्रश्न, उत्तर, विकल्प, व्याख्या) कभी नहीं बदलता: सिर्फ़ हर पंक्ति के अंत में tag जुड़ता है
(ol: [q, a, tag], mcq: [q, opts, ans, exp, tag]) — ऐप का parser (lib/content/feeds.dart) यही पढ़ता है।

चलाएँ:  python3 -I tools/content_pack/ca_tags.py [--write] [--report]
"""
import json
import math
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FEEDS = ROOT / 'app' / 'assets' / 'feeds'
OVR = Path(__file__).resolve().parent / 'ca_tag_overrides.json'

STOP = set('''का की के में है हैं से को ने पर और या तथा भी एक किस किसे कौन कौन-सा कौन-सी कितना कितने कितनी क्या किसने
किसको द्वारा लिए लिया गया गई गए हुआ हुई हुए था थी थे वाला वाली वाले उस उसके उसकी इस इसके इसकी जो जिस जिसे जिसमें
नवंबर अक्टूबर दिसंबर 2026 2025 वर्ष तिथि दिन रूप अंतर्गत संबंध बीच साथ बाद पहले नाम नया नई नए वहाँ यहाँ अनुसार
the of in and to a for on is by with as at from'''.split())

TAGS_ORDER = ['बिहार', 'राष्ट्रीय', 'अर्थव्यवस्था', 'अंतरराष्ट्रीय', 'विज्ञान', 'खेल व अन्य']

# keyword-नियम (सिर्फ़ जब कार्ड-मेल कमज़ोर हो)
RULES = [
    ('बिहार', r'बिहार|पटना|गया|भागलपुर|मुज़फ़्फ़रपुर|मुजफ्फरपुर|वैशाली|दरभंगा|पूर्णिया|किशनगंज|नालंदा|सम्राट चौधरी|नीतीश'),
    ('अर्थव्यवस्था', r'RBI|रिज़र्व बैंक|रिजर्व बैंक|GDP|WPI|CPI|मुद्रास्फीति|महँगाई|बैंक|निर्यात|आयात|GST|सेबी|SEBI|शेयर|रुपये?\b|करोड़|FICCI|निवेश|बजट|कर\b'),
    ('विज्ञान', r'ISRO|इसरो|उपग्रह|अंतरिक्ष|मिसाइल|DRDO|वैज्ञानिक|प्रौद्योगिकी|तकनीक|AI\b|कृत्रिम बुद्धिमत्ता|रोग|वैक्सीन|टीका|क्वांटम'),
    ('खेल व अन्य', r'खेल|ओलंपिक|क्रिकेट|हॉकी|फ़ुटबॉल|फुटबॉल|टेनिस|बैडमिंटन|शतरंज|पदक|चैंपियनशिप|विश्व कप|पुरस्कार|सम्मान|दिवस'),
    ('अंतरराष्ट्रीय', r'संयुक्त राष्ट्र|UN\b|अमेरिका|चीन|रूस|जापान|ब्रिटेन|फ़्रांस|फ्रांस|G20|BRICS|ब्रिक्स|आसियान|ASEAN|शिखर सम्मेलन|विदेश'),
]


def words(s):
    return [w for w in re.findall(r'[\wऀ-ॿ]+', s) if len(w) > 1 and w not in STOP and not w.isdigit()]


def card_text(c):
    return ' '.join([c.get('t', '')] + c.get('p', []) + c.get('gk', []))


def build(cards):
    docs = [Counter(words(card_text(c))) for c in cards]
    df = Counter()
    for d in docs:
        df.update(set(d))
    n = len(docs)
    idf = {w: math.log((n + 1) / (k + 0.5)) for w, k in df.items()}
    return docs, idf


def best(text, cards, docs, idf):
    q = set(words(text))
    scores = []
    for i, d in enumerate(docs):
        s = sum(idf.get(w, 0) for w in q if w in d)
        scores.append((s, i))
    scores.sort(reverse=True)
    (s1, i1), (s2, _) = scores[0], scores[1] if len(scores) > 1 else (0, None)
    return s1, s2, cards[i1]


def rule_tag(text):
    for tag, rx in RULES:
        if re.search(rx, text):
            return tag
    return None


def tag_all(cards, practice, ovr):
    docs, idf = build(cards)
    out = {'ol': [], 'mcq': []}
    for kind in ('ol', 'mcq'):
        for i, r in enumerate(practice.get(kind, [])):
            text = ' '.join([r[0], r[1]] if kind == 'ol' else [r[0], ' '.join(r[1]), r[3] if len(r) > 3 and r[3] else ''])
            s1, s2, card = best(text, cards, docs, idf)
            if s1 >= 6 and s1 >= 1.25 * s2:
                tag, why = card['tag'], f"कार्ड {card['id']} ({s1:.1f}/{s2:.1f})"
            else:
                rt = rule_tag(text)
                tag, why = (rt, 'नियम') if rt else (card['tag'] if s1 >= 3 else None, f"कमज़ोर मेल {card['id']} ({s1:.1f}/{s2:.1f})")
            o = ovr.get(kind, {}).get(str(i))
            if o is not None:
                tag, why = (o or None), 'हाथ से'
            out[kind].append((tag, why, card['id']))
    return out


def main():
    cards_j = json.loads((FEEDS / 'ca-cards.json').read_text('utf-8'))
    prac = json.loads((FEEDS / 'ca-practice.json').read_text('utf-8'))
    if cards_j.get('id') != prac.get('id'):
        sys.exit('cards और practice अलग अंक के हैं')
    cards = cards_j['cards']
    known = {c['tag'] for c in cards}
    ovr = json.loads(OVR.read_text('utf-8')) if OVR.exists() else {}
    for kind in ('ol', 'mcq'):
        for k, v in ovr.get(kind, {}).items():
            if v and v not in known:
                sys.exit(f'override {kind}[{k}] = {v}: यह विषय इस अंक में नहीं')
    tags = tag_all(cards, prac, ovr)
    if '--report' in sys.argv:
        for kind in ('ol', 'mcq'):
            for i, (r, (tag, why, cid)) in enumerate(zip(prac[kind], tags[kind])):
                print(f'{kind}[{i}] {tag} <- {why} :: {r[0][:90]} | {(r[1] if kind == "ol" else r[1][r[2]])[:40]}')
        for kind in ('ol', 'mcq'):
            print(kind, Counter(t for t, _, _ in tags[kind]))
    if '--write' in sys.argv:
        before = json.dumps([[r[:2] for r in prac['ol']], [r[:4] for r in prac['mcq']]], ensure_ascii=False)
        prac['ol'] = [r[:2] + ([t] if t else []) for r, (t, _, _) in zip(prac['ol'], tags['ol'])]
        prac['mcq'] = [r[:4] + ([t] if t else []) for r, (t, _, _) in zip(prac['mcq'], tags['mcq'])]
        after = json.dumps([[r[:2] for r in prac['ol']], [r[:4] for r in prac['mcq']]], ensure_ascii=False)
        assert before == after, 'तथ्य-पाठ बदल गया — रुकें'
        (FEEDS / 'ca-practice.json').write_text(json.dumps(prac, ensure_ascii=False, separators=(',', ':')), 'utf-8')
        print('लिखा:', FEEDS / 'ca-practice.json')


if __name__ == '__main__':
    main()
