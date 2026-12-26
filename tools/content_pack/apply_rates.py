#!/usr/bin/env python3
"""बदलती सरकारी दरें (रेपो, SDF, MSF, बैंक दर) नोट, वन-लाइनर और हमारे बनाए प्रश्नों में ताज़ा करता है।

content/fixes/rates_*.json: lines = {old, new} पाठ के टुकड़े; questions = वे प्रश्न जिनका उत्तर ही बदलता है।
असली परीक्षा के प्रश्न (or = "pyq") नहीं छूता; "pyq": true वाली फ़ाइल उनकी केवल व्याख्या और जुड़े तथ्य
ठीक करती है, प्रश्न, विकल्प और उत्तर नहीं। दोबारा चलाने पर 0 बदलाव।
"""
import collections, glob, json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, ROOT, read, write  # noqa: E402


def rules():
    """(fix, question, नहीं मिली पंक्तियाँ, गिनती)। मास्टर पैक (tools/master_pack/make_mb13.py) भी यही नियम लगाता है।"""
    lines, qs = [], {}
    for f in sorted(glob.glob(os.path.join(ROOT, 'content', 'fixes', 'rates_*.json'))):
        d = json.load(open(f, encoding='utf-8'))
        lines += [{**r, 'pyq': d.get('pyq', False)} for r in d['lines']]
        qs.update({i: q for q in d['questions'] for i in (q['id'], q['mb'])})
    used, c = collections.Counter(), collections.Counter()

    def fix(v, pyq=False):
        if isinstance(v, str):
            for n, r in enumerate(lines):
                if pyq and not r['pyq']:
                    continue
                if r['new'] in v and (r['old'] in r['new'] or r['old'] not in v):  # नया पाठ पुराने का टुकड़ा हो तो भी बदले
                    used[n] += 1
                elif r['old'] in v:
                    v = v.replace(r['old'], r['new'])
                    used[n] += 1
                    c['पंक्ति'] += 1
            return v
        if isinstance(v, list):
            return [fix(x, pyq) for x in v]
        return {k: fix(x, pyq) for k, x in v.items()} if isinstance(v, dict) else v

    def question(q):
        if q.get('or') == 'pyq':
            return {**q, **{k: fix(q[k], True) for k in ('x', 'xe', 'f', 'fe') if q.get(k)}}
        r = qs.get(q['id'])
        if not r:
            return fix(q)
        assert q['a'] == r['a'], q['id']
        n = {**fix(q), **r.get('set', {})}
        for old, new in r.get('sub', {}).items():
            n = json.loads(json.dumps(n, ensure_ascii=False).replace(json.dumps(old, ensure_ascii=False)[1:-1], json.dumps(new, ensure_ascii=False)[1:-1]))
        for k in ('ml', 'mle'):
            if 'l2' in r and n.get(k):
                n[k]['l2'] = r['l2']
        c['प्रश्न'] += n != q
        return n

    return fix, question, lambda: [r['old'][:60] for n, r in enumerate(lines) if not used[n]], c


def main():
    fix, question, missing, c = rules()
    files = [p for d in ('notes', 'ol', 'q/*', 'mocks') for p in glob.glob(os.path.join(PACK, '*', d, '*.json.gz'))]
    for p in sorted(files):
        if p.endswith('index.json.gz'):
            continue
        old = read(p)
        if os.sep + 'notes' + os.sep in p:
            new = {**old, **{k: fix(old[k]) for k in ('md', 'md_en') if old.get(k)}}
        else:
            rows = old['questions'] if isinstance(old, dict) else old
            rows = [question(q) if 'o' in q else fix(q) for q in rows]
            new = {**old, 'questions': rows} if isinstance(old, dict) else rows
        if new != old:
            c['फ़ाइलें'] += 1
            write(p, new)
    miss = missing()
    print('दरें:', dict(+c) or 0, '| नहीं मिले:', len(miss), miss[:20])
    return 1 if miss else 0


if __name__ == '__main__':
    sys.exit(main())
