#!/usr/bin/env python3
"""दोषपूर्ण प्रश्न छिपाता है, मिटाता नहीं।

सूची: content/fixes/hidden_questions.json (प्रश्न-ID)। सूची से ID हटाकर दोबारा चलाएँ तो प्रश्न ठीक उसी जगह लौट आता है।
छिपी पंक्तियाँ और मॉक का पुराना हिसाब: content/fixes/hidden_rows.json.gz
हर बार पहले सब लौटाता है, फिर सूची वाले हटाता है; इसलिए दोहराना सुरक्षित है। अभ्यास (q/), पेपर (mocks/), मॉक-सूची और
manifest की गिनती साथ बदलती है। सुधार-स्क्रिप्टों (apply_fixes, apply_english) से पहले --restore, उनके बाद बिना झंडे के।
python3 -I tools/content_pack/hide_questions.py [--restore]
"""
import glob, json, math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_from_books import PACK, ROOT, add, read, recount, write  # noqa: E402

LIST = os.path.join(ROOT, 'content', 'fixes', 'hidden_questions.json')
STORE = os.path.join(ROOT, 'content', 'fixes', 'hidden_rows.json.gz')
META = ('n', 'dropped', 'duration_min', 'complete')


def rows_of(d):
    return d['questions'] if isinstance(d, dict) else d


def restore(store, touched):
    back = 0
    for f, rows in store['rows'].items():
        d = read(os.path.join(PACK, f))
        qs = rows_of(d)
        have = {q['id'] for q in qs}
        for i, q in rows:  # छोटे क्रमांक से, ताकि हर पंक्ति अपनी पुरानी जगह पर बैठे
            if q['id'] not in have:
                qs.insert(i, q)
                back += 1
        if f in store['mocks']:
            d.update(store['mocks'][f])
        write(os.path.join(PACK, f), d)
        touched.add(f.split('/')[0])
    return back


def hide(ids, touched):
    store, seen = {'rows': {}, 'mocks': {}}, set()
    for p in sorted(glob.glob(f'{PACK}/*/q/*/*.json.gz') + glob.glob(f'{PACK}/*/mocks/*.json.gz')):
        if p.endswith('index.json.gz'):
            continue
        d, f = read(p), os.path.relpath(p, PACK)
        qs = rows_of(d)
        out = [(i, q) for i, q in enumerate(qs) if q['id'] in ids]
        if not out:
            continue
        store['rows'][f] = out
        seen |= {q['id'] for _, q in out}
        qs[:] = [q for q in qs if q['id'] not in ids]
        if '/mocks/' in f:  # पेपर छोटा हुआ: प्रश्न, समय और "अधूरा" निशान build.py के नियम से
            store['mocks'][f] = {k: d[k] for k in META}
            d.update(n=len(qs), dropped=d['total_q'] - len(qs), complete=False,
                     duration_min=math.ceil(d['orig_duration_min'] * len(qs) / d['total_q']))
        write(p, d)
        touched.add(f.split('/')[0])
    if ids - seen:
        sys.exit(f'सूची के ये प्रश्न पैक में नहीं मिले: {sorted(ids - seen)}')
    return store


def refresh(exam):
    """manifest की गिनती और मॉक-सूची फ़ाइलों से दोबारा"""
    base = f'{PACK}/{exam}'
    man = read(f'{base}/manifest.json.gz')
    man['qtc'] = {}
    for s in man['subjects']:
        parts = [read(f'{base}/q/{s["id"]}/{i}.json.gz') for i in range(s['parts'])]
        recount(s, parts, man['pyq_recent_from'])
        for part in parts:
            for q in part:
                add(man['qtc'], q.get('qt', 'simple'), q.get('df', 2))
    man['counts']['q'] = sum(s['q'] for s in man['subjects'])
    write(f'{base}/manifest.json.gz', man)
    index = read(f'{base}/mocks/index.json.gz')
    for m in index:
        d = read(f'{base}/mocks/{m["id"]}.json.gz')
        m.update({k: d[k] for k in META})
    write(f'{base}/mocks/index.json.gz', index)


def main():
    touched = set()
    back = restore(read(STORE), touched) if os.path.exists(STORE) else 0
    with open(LIST, encoding='utf-8') as f:
        ids = set() if '--restore' in sys.argv else set(json.load(f))
    store = hide(ids, touched)
    write(STORE, store)
    for exam in sorted(touched):
        refresh(exam)
    print(f'लौटे: {back} पंक्ति | छिपे: {len(ids)} प्रश्न, {sum(map(len, store["rows"].values()))} पंक्ति, '
          f'{len(store["mocks"])} पेपर | परीक्षा: {" ".join(sorted(touched))}')
    for f, old in store['mocks'].items():
        d = read(os.path.join(PACK, f))
        print(f'  {d["hi"]}: {old["n"]} से {d["n"]}')


if __name__ == '__main__':
    main()
