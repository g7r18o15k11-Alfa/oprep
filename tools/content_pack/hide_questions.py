#!/usr/bin/env python3
"""दोषपूर्ण प्रश्न छिपाता है, मिटाता नहीं।

सूची: content/fixes/hidden_questions.json (प्रश्न-ID)। verdicts_*.json में act = P वाले केवल अभ्यास और बने मॉक से हटते हैं, असली पेपर में रहते हैं। doubt_hold_*.json = कुंजी की जाँच तक रुके प्रश्न। सूची से ID हटाकर दोबारा चलाएँ तो प्रश्न ठीक उसी जगह लौट आता है।
छिपी पंक्तियाँ और मॉक का पुराना हिसाब: content/fixes/hidden_rows.json.gz
हर बार पहले सब लौटाता है, फिर सूची वाले हटाता है; इसलिए दोहराना सुरक्षित है। अभ्यास (q/), पेपर (mocks/), मॉक-सूची और
manifest की गिनती साथ बदलती है। सुधार-स्क्रिप्टों (apply_fixes, apply_english) से पहले --restore, उनके बाद बिना झंडे के।
python3 -I tools/content_pack/hide_questions.py [--restore]
"""
import glob, json, math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_from_books import PACK, ROOT, read, write  # noqa: E402
from apply_verdicts import paper_only  # noqa: E402

LIST = os.path.join(ROOT, 'content', 'fixes', 'hidden_questions.json')
HOLD = os.path.join(ROOT, 'content', 'fixes', 'doubt_hold_*.json')  # कुंजी की जाँच तक रुके: {"app": {"hide", "paper_only"}}
STORE = os.path.join(ROOT, 'content', 'fixes', 'hidden_rows.json.gz')
META = ('n', 'dropped', 'duration_min', 'complete')


def rows_of(d):
    return d['questions'] if isinstance(d, dict) else d


def restore(store):
    """पंक्तियाँ पुरानी जगह पर; जो सचमुच लौटीं वही वापस देता है (गिनती उन्हीं की बढ़ेगी)"""
    back = {}
    for f, rows in store['rows'].items():
        d = read(os.path.join(PACK, f))
        qs = rows_of(d)
        have = {q['id'] for q in qs}
        for i, q in rows:  # छोटे क्रमांक से, ताकि हर पंक्ति अपनी पुरानी जगह पर बैठे
            if q['id'] not in have:
                qs.insert(i, q)
                back.setdefault(f, []).append((i, q))
        if f in store['mocks']:
            d.update(store['mocks'][f])
        write(os.path.join(PACK, f), d)
    return back


def hide(ids, only_paper=frozenset()):
    """ids = हर जगह से; only_paper = अभ्यास और बने मॉक से, असली पेपर (pyq_paper) में रहे"""
    kind = {f'{e}/mocks/{m["id"]}.json.gz': m['kind'] for e in os.listdir(PACK) if os.path.exists(f'{PACK}/{e}/mocks/index.json.gz')
            for m in read(f'{PACK}/{e}/mocks/index.json.gz')}
    store, seen, todo = {'rows': {}, 'mocks': {}}, set(), []
    for p in sorted(glob.glob(f'{PACK}/*/q/*/*.json.gz') + glob.glob(f'{PACK}/*/mocks/*.json.gz')):
        if p.endswith('index.json.gz'):
            continue
        d, f = read(p), os.path.relpath(p, PACK)
        qs = rows_of(d)
        gone = ids if kind.get(f) == 'pyq_paper' else ids | only_paper
        seen |= only_paper & {q['id'] for q in qs}
        out = [(i, q) for i, q in enumerate(qs) if q['id'] in gone]
        if not out:
            continue
        store['rows'][f] = out
        seen |= {q['id'] for _, q in out}
        qs[:] = [q for q in qs if q['id'] not in gone]
        if '/mocks/' in f:  # पेपर छोटा हुआ: प्रश्न, समय और "अधूरा" निशान build.py के नियम से
            store['mocks'][f] = {k: d[k] for k in META}
            d.update(n=len(qs), dropped=d['total_q'] - len(qs), complete=False,
                     duration_min=math.ceil(d['orig_duration_min'] * len(qs) / d['total_q']))
        todo.append((p, d))
    if (ids | only_paper) - seen:  # लिखने से पहले, ताकि ग़लत सूची पर पैक आधा न बदले
        sys.exit(f'सूची के ये प्रश्न पैक में नहीं मिले: {sorted((ids | only_paper) - seen)}')
    for p, d in todo:
        write(p, d)
    return store


def count(man, sid, q, step):
    """एक प्रश्न manifest में जोड़ो (+1) या घटाओ (-1): परीक्षा, विषय, अध्याय और टॉपिक, चारों जगह"""
    s = next(x for x in man['subjects'] if x['id'] == sid)
    ch = next((x for x in s['chapters'] if x['id'] == q.get('c')), None)
    t = next((x for c in s['chapters'] for x in c['topics'] if x['id'] == q.get('t')), None)
    pyq, qt, i = q.get('or') == 'pyq', q.get('qt', 'simple'), max(1, min(3, q.get('df', 2))) - 1
    man['counts']['q'] += step
    s['loose'] += step * (t is None)
    accs = [man['qtc']]
    for x in (s, ch, t):
        if x is None:
            continue
        x['q'] += step
        accs.append(x['qtc'])
        if pyq and x is not ch:
            accs.append(x['pyc'])
        if pyq and x is not s:
            x['pyq'] += step
    if t is not None and pyq and (q.get('y') or 0) >= (man['pyq_recent_from'] or 2022):
        t['pyq5'] += step
    for acc in accs:
        acc.setdefault(qt, [0, 0, 0])[i] += step
        if not any(acc[qt]):
            del acc[qt]


def refresh(old, new):
    """manifest की गिनती: लौटी पंक्तियाँ जुड़ें, छिपी घटें। मॉक-सूची पेपर-फ़ाइल से।"""
    exams = {f.split('/')[0] for st in (old, new) for f in st['rows']}
    for exam in sorted(exams):
        base = f'{PACK}/{exam}'
        man = read(f'{base}/manifest.json.gz')
        for st, step in ((old, 1), (new, -1)):
            for f, rows in st['rows'].items():
                e, kind, sid = f.split('/')[:3]
                if e == exam and kind == 'q':
                    for _, q in rows:
                        count(man, sid, q, step)
        write(f'{base}/manifest.json.gz', man)
        index = read(f'{base}/mocks/index.json.gz')
        for m in index:
            d = read(f'{base}/mocks/{m["id"]}.json.gz')
            m.update({k: d[k] for k in META})
        write(f'{base}/mocks/index.json.gz', index)


def main():
    old = read(STORE) if os.path.exists(STORE) else {'rows': {}, 'mocks': {}}
    back = restore(old)
    ids, paper = set(), set()
    if '--restore' not in sys.argv:
        with open(LIST, encoding='utf-8') as f:
            ids = set(json.load(f))
        paper = paper_only()
        for p in glob.glob(HOLD):
            with open(p, encoding='utf-8') as f:
                hold = json.load(f)['app']
            ids |= set(hold['hide'])
            paper |= set(hold['paper_only'])
    store = hide(ids, paper)
    write(STORE, store)
    refresh({'rows': back}, store)
    print(f'लौटे: {sum(map(len, back.values()))} पंक्ति | छिपे: {len(ids)} प्रश्न, केवल असली पेपर में: {len(paper)}, '
          f'{sum(map(len, store["rows"].values()))} पंक्ति, {len(store["mocks"])} पेपर')
    for f, was in store['mocks'].items():
        d = read(os.path.join(PACK, f))
        print(f'  {d["hi"]}: {was["n"]} से {d["n"]}')


if __name__ == '__main__':
    main()
