#!/usr/bin/env python3
"""content/fixes/explanations_copy.json.gz लगाता है (पेपरों की प्रति में भी): ख़ाली या केवल-दोहराव वाली व्याख्या की जगह
उसी प्रश्न की अच्छी व्याख्या। प्रश्न, सही उत्तर या पुरानी व्याख्या बदल चुकी हो तो नहीं लगती; दोबारा चलाने पर 0 बदलाव।
python3 -I tools/content_pack/apply_copy_explanations.py
"""
import collections, glob, json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, ROOT, read, tidy, write  # noqa: E402
from match_copy_explanations import LETTER, digest  # noqa: E402
from match_explanations import key  # noqa: E402


def apply(q, r, c):
    old = (q.get('x') or '').strip()
    if digest(old) != r['old'] or r['k'] != key(q):
        return False
    # पेपर की प्रति में विकल्प-क्रम अलग हो तो अक्षर वाली व्याख्या नहीं
    if digest(json.dumps(q.get('o') or q.get('oe'), ensure_ascii=False)) != r['o'] and LETTER.search(r['x'] + ' ' + r.get('xe', '')):
        c['क्रम अलग'] += 1
        return False
    x = tidy(q['id'], r['x'], 'x')
    if x == old:
        return False
    q['x'] = x
    c['व्याख्या'] += 1
    if r.get('xe') and digest((q.get('xe') or '').strip()) == r['olde']:
        q['xe'] = tidy(q['id'], r['xe'], 'xe')
        c['English'] += 1
    return True


def main():
    src = read(os.path.join(ROOT, 'content', 'fixes', 'explanations_copy.json.gz'))
    c = collections.Counter()
    files = glob.glob(os.path.join(PACK, '*', 'q', '*', '*.json.gz')) + glob.glob(os.path.join(PACK, '*', 'mocks', '*.json.gz'))
    for p in sorted(files):
        if p.endswith('index.json.gz'):
            continue
        doc, hit = read(p), False
        for q in doc['questions'] if isinstance(doc, dict) else doc:
            r = src.get(q['id'])
            if r and apply(q, r, c):
                hit = True
        if hit:
            write(p, doc)
    print('कॉपी व्याख्याएँ:', dict(c) or 0)


if __name__ == '__main__':
    main()
