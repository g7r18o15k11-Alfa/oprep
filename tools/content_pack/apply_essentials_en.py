#!/usr/bin/env python3
"""Essential Kit के जिन कार्डों की English नहीं थी या उसमें हिंदी मिली थी, उनकी English: content/fixes/essentials_en.json

cards = {id: {"fe", "be"}} (जो पाठ दोनों भाषाओं में एक-सा है, जैसे "1764", वह नहीं लिखा); src = डेक के स्रोत के टुकड़े।
हिंदी Kit के कार्ड हिंदी में ही रहते हैं (विषय ही हिंदी है)। दोबारा चलाने पर 0 बदलाव।
"""
import glob, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, ROOT, read, write  # noqa: E402

DEV = re.compile('[ऀ-ॿ]')


def main():
    d = {'cards': {}, 'src': {}}
    for f in sorted(glob.glob(f'{ROOT}/content/fixes/essentials_en*.json')):  # बाद वाली (107वाँ संशोधन) पहले वाली से ऊपर
        r = json.load(open(f, encoding='utf-8'))
        for i, v in r['cards'].items():
            d['cards'].setdefault(i, {}).update(v)
        d['src'].update(r.get('src', {}))
    seen, left, n = set(), [], 0
    for p in sorted(glob.glob(f'{PACK}/*/essentials.json.gz')):
        doc, hit = read(p), 0
        for k in doc['decks']:
            src = k.get('src') or ''
            if DEV.search(src):
                en = src
                for old, new in d['src'].items():
                    en = en.replace(old, new)
                if not DEV.search(re.sub(r'https?://\S+', '', en)) and k.get('src_en') != en:
                    k['src_en'] = en
                    hit += 1
            for c in k['cards']:
                r = d['cards'].get(c['id'])
                if r:
                    seen.add(c['id'])
                    hit += any(c.get(f) != v for f, v in r.items())
                    c.update(r)
                if k['kit'] != 'hindi' and any(DEV.search(c.get(f + 'e') or c[f]) for f in 'fb'):
                    left.append(c['id'])
        if hit:
            write(p, doc)
        n += hit
    print('Essential Kit English: बदलाव', n, '| बिना English:', len(left), left[:5], '| नहीं मिले:', sorted(set(d['cards']) - seen)[:5])


if __name__ == '__main__':
    main()
