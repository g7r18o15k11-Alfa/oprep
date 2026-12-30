#!/usr/bin/env python3
"""QA से पास आख़िरी English (30 दिसं 2026) और उसी दिन के पाठ-सुधार। apply_english_27.py के बाद, कड़ी के अंत में।

क्रम ज़रूरी है: पहले English (मूल हिंदी का md5 मिलाकर), फिर हिंदी के सुधार, फिर चिपके परीक्षा-नाम।
जो पंक्ति ऐप से मेल न खाए वह नहीं लगती और id छपती है। दोबारा चलाने पर 0 बदलाव।
python3 -I tools/content_pack/apply_english_30.py [--build <missing_topics_26dec>]   (--build: स्रोत content/english_30dec.json.gz में)
"""
import collections, csv, glob, gzip, json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_english_27 import h, options  # noqa: E402
from apply_fixes import PACK, ROOT, read, write  # noqa: E402

SRC = os.path.join(ROOT, 'content', 'english_30dec.json.gz')


def build(d):
    tsv = lambda p: list(csv.reader(open(f'{d}/{p}', encoding='utf-8'), delimiter='\t', quoting=csv.QUOTE_NONE))[1:]
    e, more = f'{d}/English_30dec', json.load(open(f'{d}/English_30dec/bcc_aedo_नोट_वनलाइनर_en.json', encoding='utf-8'))
    out = {'mcq': json.load(open(f'{e}/app_mcq_en.json', encoding='utf-8')), 'ol': more['ol'], 'notes': more['notes_md_en'], 'text': tsv('English_30dec/ऐप_मूल_सुधार.tsv'),
           'ol_fix': tsv('English_30dec/ऐप_पुरानी_English_सुधार.tsv'), 'note_fix': tsv('English_30dec/ऐप_नोट_English_पंक्ति_सुधार.tsv'), 'glued': tsv('ऐप_चिपका_परीक्षा_नाम.tsv')}
    with open(SRC, 'wb') as f:
        f.write(gzip.compress(json.dumps(out, ensure_ascii=False, separators=(',', ':')).encode(), 9, mtime=0))
    print({k: len(v) for k, v in out.items()})


def swap(q, f, a, b):
    """खाने f (q, x, o3, o, oe …) में a → b; लगा/पहले से लगा = True"""
    k, n = (f[:-1], int(f[-1])) if f[-1].isdigit() else (f, None)
    v = q.get(k)
    if v is None:
        return None
    if isinstance(v, list):
        ix = [n] if n is not None else [i for i, o in enumerate(v) if o == a]
        if n is None and not ix:
            return False if b in v else None
        if v[ix[0]] == a:
            v[ix[0]] = b
            return True
        return False if v[ix[0]] == b else None
    if v == a:
        q[k] = b
        return True
    return False if v == b else None


def main():
    if '--build' in sys.argv:
        return build(sys.argv[sys.argv.index('--build') + 1])
    d, c, bad, seen = read(SRC), collections.Counter(), set(), set()
    en = {(r['exam'], r['id']): r for r in d['mcq']}
    text, glued = collections.defaultdict(list), collections.defaultdict(list)
    for ex, i, f, a, b in d['text']:
        text[ex, i].append((f, a, b))
    for i, f, a, b in d['glued']:
        glued[i].append((f, a, b))
    order = {}
    for p in sorted(glob.glob(f'{PACK}/*/q/*/*.json.gz')) + sorted(glob.glob(f'{PACK}/*/mocks/*.json.gz')):
        if p.endswith('index.json.gz'):
            continue
        ex, j, hit = os.path.relpath(p, PACK).split(os.sep)[0], read(p), False
        for q in j['questions'] if isinstance(j, dict) else j:
            k = (ex, q['id'])
            if r := en.get(k):
                seen.add(('mcq', *k))
                if '/q/' in p:
                    order.setdefault(k, list(q.get('o') or []))
                if r.get('qe') and not (q.get('qe') and q.get('oe')):
                    oe = options(q, r, order.get(k)) if h(q.get('q')) == r['qh'] else None
                    if oe:
                        q['qe'], q['oe'], hit = r['qe'], oe, True
                        c['प्रश्न'] += 1
                    else:
                        bad.add(('प्रश्न', *k))
                if r.get('xe') and not q.get('xe'):
                    if h(q.get('x')) == r['xh']:
                        q['xe'], hit = r['xe'], True
                        c['व्याख्या'] += 1
                    else:
                        bad.add(('व्याख्या', *k))
            for name, rows in (('मूल पाठ', text.get(k)), ('चिपका नाम', glued.get(q['id']))):
                for f, a, b in rows or []:
                    seen.add((name, q['id'], f, a))
                    r = swap(q, f, a, b)
                    if r is None:
                        bad.add((name, *k, f))
                    elif r:
                        hit = True
                        c[name] += 1
        if hit:
            write(p, j)
    ol_en, ol_fix = {(r['exam'], r['id']): r for r in d['ol']}, {(r[0], r[1]): r for r in d['ol_fix']}
    for p in sorted(glob.glob(f'{PACK}/*/ol/*.json.gz')):
        ex, j, hit = os.path.relpath(p, PACK).split(os.sep)[0], read(p), False
        for o in j:
            k = (ex, o['id'])
            if (r := ol_en.get(k)) and not o.get('xe'):
                if h(o['x']) == r['xh']:
                    o['xe'], hit = r['xe'], True
                    c['वन-लाइनर'] += 1
                else:
                    bad.add(('वन-लाइनर', *k))
            if r := ol_fix.get(k):
                seen.add(('ol_fix', *k))
                if o['x'] == r[2] and o.get('xe') in (r[3], None):
                    o['xe'], hit = r[4], True
                    c['पुरानी English'] += 1
                elif o.get('xe') != r[4]:
                    bad.add(('पुरानी English', *k))
            if k in ol_en:
                seen.add(('ol', *k))
            for f, a, b in glued.get(o['id'], []):
                seen.add(('चिपका नाम', o['id'], f, a))
                r = swap(o, f, a, b)
                if r is None:
                    bad.add(('चिपका नाम', *k, f))
                elif r:
                    hit = True
                    c['चिपका नाम'] += 1
        if hit:
            write(p, j)
    lines = collections.defaultdict(list)
    for ex, t, a, b in d['note_fix']:
        lines[ex, t].append((a, b, True))
    for ex, _, _, a, b in d['ol_fix']:  # नोट में वही वाक्य हो तो वहाँ भी
        for p in glob.glob(f'{PACK}/{ex}/notes/*.json.gz'):
            if a in (read(p).get('md_en') or ''):
                lines[ex, os.path.basename(p)[:-8]].append((a, b, False))
    whole = {(r['exam'], r['topic']): r for r in d['notes']}
    for ex, t in sorted({*lines, *whole}):
        p = f'{PACK}/{ex}/notes/{t}.json.gz'
        if not os.path.exists(p):
            bad.add(('नोट', ex, t))
            continue
        n, hit = read(p), False
        if (r := whole.get((ex, t))) and not n.get('md_en'):
            if h(n['md']) == r['mh']:
                n['md_en'], hit = r['md_en'], True
                c['नोट'] += 1
            else:
                bad.add(('नोट', ex, t))
        for a, b, line in lines.get((ex, t), []):
            v = (n.get('md_en') or '').split('\n')
            if line and a in v:
                n['md_en'], hit = '\n'.join(b if x == a else x for x in v), True
                c['नोट की पंक्ति'] += 1
            elif not line and a in n['md_en']:
                n['md_en'], hit = n['md_en'].replace(a, b), True
                c['नोट में वन-लाइनर'] += 1
            elif line and b not in v:
                bad.add(('नोट की पंक्ति', ex, t, a[:50]))
        if hit:
            write(p, n)
    want = {('mcq', *k) for k in en} | {('मूल पाठ', i, f, a) for (_, i), v in text.items() for f, a, _ in v} | {('चिपका नाम', i, f, a) for i, v in glued.items() for f, a, _ in v} | {('ol', *k) for k in ol_en} | {('ol_fix', *k) for k in ol_fix}
    miss = want - seen
    print('30 दिसं की English:', dict(c) or 0, '| मेल नहीं:', len(bad), '| ऐप में न मिले:', len(miss))
    if '-v' in sys.argv:
        print(*sorted(map(str, bad)), sep='\n')
        print('--- न मिले', *sorted(map(str, miss)), sep='\n')


if __name__ == '__main__':
    main()
