#!/usr/bin/env python3
"""QA से पास English (27 दिसं 2026): प्रश्न और व्याख्याएँ। केवल ख़ाली खाने भरता है; हिंदी, कुंजी और मौजूदा English नहीं छूता।

स्रोत content/english_27dec/app_mcq.json.gz (बनाना: --build <English_27dec फ़ोल्डर>): exam + id से।
मूल हिंदी (प्रश्न qh, व्याख्या xh = md5 के पहले 8 अक्षर) बदल चुकी हो तो वह हिस्सा नहीं लगता और गिनती छपती है।
पेपर की प्रति में विकल्प दूसरे क्रम में हों तो English भी उसी क्रम में। कड़ी का सबसे आख़िरी कदम; दोबारा चलाने पर 0 बदलाव।
python3 -I tools/content_pack/apply_english_27.py
"""
import collections, glob, gzip, hashlib, json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, ROOT, read, write  # noqa: E402

SRC = os.path.join(ROOT, 'content', 'english_27dec', 'app_mcq.json.gz')


def h(s):
    return hashlib.md5((s or '').encode()).hexdigest()[:8]


def build(folder):
    rows = json.load(open(f'{folder}/app_mcq_en.json', encoding='utf-8'))
    d = {f"{r['exam']}|{r['id']}": {k: v for k, v in r.items() if k not in ('exam', 'id')} for r in rows}
    assert len(d) == len(rows), 'दोहरी exam+id'
    with open(SRC, 'wb') as f:
        f.write(gzip.compress(json.dumps(d, ensure_ascii=False, sort_keys=True, separators=(',', ':')).encode(), 9, mtime=0))


def options(q, r, order):
    """English विकल्प इस प्रति के हिंदी क्रम में; क्रम पक्का न हो तो None"""
    base, o = order, q.get('o') or []
    if not base or o == base:
        return r['oe'] if len(o) == len(r['oe']) else None
    if len(set(base)) != len(base) or sorted(base) != sorted(o) or len(base) != len(r['oe']):
        return None
    return [r['oe'][base.index(x)] for x in o]


def main():
    if '--build' in sys.argv:
        return build(sys.argv[sys.argv.index('--build') + 1])
    src, c, seen, bad = read(SRC), collections.Counter(), set(), {}
    main_files = sorted(glob.glob(f'{PACK}/*/q/*/*.json.gz'))
    order = {}
    for p in main_files + sorted(glob.glob(f'{PACK}/*/mocks/*.json.gz')):
        if p.endswith('index.json.gz'):
            continue
        ex, d, hit = os.path.relpath(p, PACK).split(os.sep)[0], read(p), False
        for q in d['questions'] if isinstance(d, dict) else d:
            k = f"{ex}|{q['id']}"
            r = src.get(k)
            if not r:
                continue
            seen.add(k)
            if '/q/' in p:
                order.setdefault(k, q.get('o'))
            if r.get('qe') and not (q.get('qe') and q.get('oe')):
                oe = options(q, r, order.get(k)) if h(q.get('q')) == r['qh'] else None
                if oe:
                    q['qe'], q['oe'], hit = r['qe'], oe, True
                    c['प्रश्न'] += 1
                else:
                    bad[k + ' q'] = 1
            if r.get('xe') and not q.get('xe'):
                if h(q.get('x')) == r['xh']:
                    q['xe'], hit = r['xe'], True
                    c['व्याख्या'] += 1
                else:
                    bad[k + ' x'] = 1
        if hit:
            write(p, d)
    print('27 दिसं की English:', dict(c) or 0, '| हिंदी बदलने से छूटे:', len(bad), '| ऐप में न मिले:', len(src) - len(seen))
    if '-v' in sys.argv:
        print(*sorted(bad), sep='\n')
        print(*sorted(set(src) - seen), sep='\n')


if __name__ == '__main__':
    main()
