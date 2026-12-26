#!/usr/bin/env python3
"""मास्टर बैंक के वे असली प्रश्न जिनका हिंदी पाठ पंक्ति के अंत में कटा है ("एक् वर्ग", "पानी क अनुपात", "राज् बन गए") → content/fixes/cut_text.json

26 दिसं 2026: तीन स्कैन की किताबों में आधे से ज़्यादा प्रश्नों के अक्षर कटे मिले; वहाँ अंक या % भी कटा हो सकता है, जो पाठ से नहीं पकड़ा जाता।
इसलिए उन किताबों के सारे हिंदी प्रश्न, और बाकी किताबों के पकड़े गए प्रश्न, नई परीक्षाओं (add_exam.py) में नहीं लिए जाते।
पकड़: पूरे बैंक में शब्द के आगे-पीछे के शब्दों की गिनती; कोई अनुमान से सुधार नहीं।
चलाना: python3 -I tools/content_pack/find_cut_text.py <मास्टर पैक का full फ़ोल्डर>
"""
import collections, glob, gzip, json, os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
BANK = '/mnt/project-files/प्रश्न-बैंक_v1.3/ऐप-डेटा/*.jsonl.gz'
DAMAGED = ('YCT_SSC_CGL_संयुक्त_प्रति', 'YCT_SSC_CGL_सामान्य_जागरूकता', 'YCT_दिल्ली_पुलिस_कंप्यूटर')
TOK, W = re.compile(r'[ऀ-ॿ]+|[^\sऀ-ॿ]+'), re.compile('[ऀ-ॿ]+$')
HALF = re.compile(r'(?:विद्|षद्|वत्|श्चात्|भिद्|सतत्|ख्यात्|च्युत्|यकृत्|भृत्|द्युत्|^उत्|^हिम्|^यजुर्|^ऋग्|^सम्|^निर्|^शिव्|कुंतलम्|कुन्तलम्|सीतारामन्|श्रीमान्|इंर्|^बृहद्|^वृहद्|^महत्|जगत्|^अष्टम्|^दृक्|'
                  r'^सन्|^वाक्|^अर्थात्|^पृथक्|^संवत्|^वृहत्|^बृहत्|^महान्|^सम्यक्|^साक्षात्|^सत्|^चित्|^तत्|^सम्राट्|^विराट्|^शरद्|^संसद्|^विद्वान्|^कदाचित्|^षट्|^तडित्|^तड़ित्|^अकस्मात्)$')
SPLIT = re.compile(r'(?<![ऀ-ॿ])(?:अधि|विकल्|संबंधि|अनुच्छे|निम्नलिखि) [कपतद](?![ऀ-ॿ])')


def main(master):
    source = {}
    for p in sorted(glob.glob(BANK)):
        for line in gzip.open(p, 'rt', encoding='utf-8'):
            j = json.loads(line)
            source[j['Q_ID']] = j.get('स्रोत')
    uni, left, tri, docs = collections.Counter(), collections.Counter(), collections.Counter(), []
    for p in sorted(glob.glob(f'{master}/subjects/*/*.json.gz')):
        for q in json.load(gzip.open(p))['q']:
            for t in {x for x in [q.get('q'), *(q.get('o') or []), *(q.get('f') or []), q.get('x')] if isinstance(x, str)}:
                k = ['^', *TOK.findall(t), '$']
                for a, b, c in zip(k, k[1:], k[2:]):
                    uni[b] += 1
                    left[a, b] += 1
                    tri[a, b, c] += 1
            if q['or'] == 'pyq' and re.search('[ऀ-ॿ]', q.get('q') or ''):
                docs.append((q['id'], [q['q'], *(q.get('o') or [])]))
    longer = collections.defaultdict(list)
    for w, n in uni.items():
        if n >= 5 and W.match(w):
            for c in (1, 2, 3):
                if len(w) > c:
                    longer[w[:-c]].append(w)

    def cut(t):
        if SPLIT.search(t):
            return True
        k = ['^', *TOK.findall(t), '$']
        for p, w, n in zip(k, k[1:], k[2:]):
            if not W.match(w):
                continue
            more = [c for c in {*longer.get(w, []), *longer.get(w.rstrip('्'), []), w.rstrip('्')} if c != w and uni[c] >= 5]
            if w.endswith('्'):
                if n[0] in '\u200d\u200c+]' or HALF.search(w) or len(w) > 2 and w[-2] in 'मन' and max([0, *(uni[c] for c in more)]) < 40:
                    continue
                return True
            if len(w) == 1 and w in 'कहमसतपजथद':
                if p[-1] in '([{‘\'"“,–' or re.search(r'[\d\-IVX]$', p) or n[0] in ").:]}‘’'\"”,-" or p in ('^', 'भाग', 'खंड', 'वर्ग', 'सूची') or w == 'द' or n == '$' and w != 'ह':
                    continue
                return True
            if len(w) > 1 and uni[w] <= 8 and not (p == '^' and n == '$') and any(tri[p, c, n] >= 3 and uni[c] >= 60 * uni[w] for c in more):
                return True
        return False

    out = {'source': [], 'text': []}
    for i, texts in sorted(docs):
        if source.get(i) in DAMAGED:
            out['source'].append(i)
        elif any(cut(t) for t in texts):
            out['text'].append(i)
    with open(f'{ROOT}/content/fixes/cut_text.json', 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, indent=0)
    print({k: len(v) for k, v in out.items()}, 'असली हिंदी प्रश्न', len(docs))


if __name__ == '__main__':
    main(sys.argv[1])
