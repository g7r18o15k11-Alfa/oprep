#!/usr/bin/env python3
"""content/fixes/explanations.json.gz की व्याख्याएँ उन प्रश्नों में भरता है जिनकी व्याख्या ख़ाली है (पेपरों की प्रति में भी)।

प्रश्न या सही उत्तर का पाठ मिलान के बाद बदल गया हो (k अलग) तो नहीं लगती। 107वें संशोधन वाली व्याख्या केवल
उस शाखा में, जहाँ संशोधन का पैकेज लगा है। दोबारा चलाने पर 0 बदलाव।
python3 -I tools/content_pack/apply_explanations.py
"""
import collections, glob, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, ROOT, read, tidy, write  # noqa: E402
from match_explanations import key  # noqa: E402

HAS_107 = os.path.exists(os.path.join(ROOT, 'content', 'fixes', 'text_2026-12-25z_107.json'))


def main():
    src = read(os.path.join(ROOT, 'content', 'fixes', 'explanations.json.gz'))
    c, changed, late = collections.Counter(), set(), set()
    files = glob.glob(os.path.join(PACK, '*', 'q', '*', '*.json.gz')) + glob.glob(os.path.join(PACK, '*', 'mocks', '*.json.gz'))
    for p in sorted(files):
        if p.endswith('index.json.gz'):
            continue
        doc, hit = read(p), False
        for q in doc['questions'] if isinstance(doc, dict) else doc:
            r = src.get(q['id'])
            if not r:
                continue
            if q.get('x'):  # व्याख्या पहले से है: वही व्याख्या हो और English ख़ाली, तो केवल English
                if r.get('xe') and not q.get('xe') and q['x'] == tidy(q['id'], r['x'], 'x'):
                    q['xe'], hit = tidy(q['id'], r['xe'], 'xe'), True
                    c['केवल English'] += 1
                continue
            if r['k'] != key(q):
                changed.add(q['id'])
            elif not HAS_107 and re.search('107व[ाे]', r['x']):
                late.add(q['id'])
            else:
                q['x'], hit = tidy(q['id'], r['x'], 'x'), True
                if r.get('xe') and not q.get('xe'):
                    q['xe'] = tidy(q['id'], r['xe'], 'xe')
                    c['English'] += 1
                c['व्याख्या'] += 1
        if hit:
            write(p, doc)
    print('व्याख्याएँ:', dict(c) or 0, '| प्रश्न बदला, नहीं लगी:', len(changed), sorted(changed)[:6], '| 107 की प्रतीक्षा:', len(late))


if __name__ == '__main__':
    main()
