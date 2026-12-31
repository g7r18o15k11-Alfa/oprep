#!/usr/bin/env python3
"""पूछे गए पर ऐप में छूटे 249 टॉपिक (QA PASS, 28 और 30 दिसं 2026) ऐप की 11 परीक्षाओं में: नोट, वन-लाइनर, MCQ। केवल जोड़ता है, कुछ बदलता नहीं।

स्रोत content/gap_topics/<परीक्षा>.json.gz (--build <छूटे_टॉपिक_28dec>)। कड़ी के शुरू में --clear, fill_mcq.py के बाद लगाना। दोबारा चलाने पर 0 बदलाव।
"""
import collections, glob, gzip, json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from add_study_notes import write  # noqa: E402
from apply_fixes import PACK, ROOT, read  # noqa: E402
from add_exam import SUBJECTS  # noqa: E402
from fill_mcq import bump  # noqa: E402
from new_exams import title_en  # noqa: E402

BOX = os.path.join(ROOT, 'content', 'gap_topics')


def build(d):
    os.makedirs(BOX, exist_ok=True)
    for p in sorted(glob.glob(f'{d}/*.json')):
        j = json.load(open(p, encoding='utf-8'))
        assert '⟦' not in json.dumps(j, ensure_ascii=False), p
        for i in set(j['notes']) - {o['t'] for o in j['ol']}:  # केवल bssc का वर्णमाला: वही टॉपिक पटना हाई कोर्ट वाली QA PASS सूची से, उस परीक्षा के वर्ष हटाकर
            more = [o for o in json.load(open(f'{d}/../patna_high_court/ol.json', encoding='utf-8')) if o['t'] == i]
            assert more, (p, i)
            j['ol'] += [{**{k: v for k, v in o.items() if k not in ('y', 'id')}, 'id': os.path.basename(p)[:-5] + '-ol-gap-' + o['id'].split('-ol-')[1]} for o in more]
        for i, n in j['notes'].items():
            n['title_en'] = title_en(i, n)
        with open(f'{BOX}/{os.path.basename(p)}.gz', 'wb') as f:
            f.write(gzip.compress(json.dumps(j, ensure_ascii=False, separators=(',', ':')).encode(), 9, mtime=0))


def place(box, man):
    """पैक के विषय-नाम ऐप के उस परीक्षा वाले विषय में (NTPC में सब "सामान्य जागरूकता"): वही अध्याय जहाँ है, वरना उसी मास्टर-विषय के बाकी अध्याय जहाँ हैं।"""
    home, near, base = {}, collections.defaultdict(collections.Counter), {c: s for s, _, _, cs in SUBJECTS for c in cs} | {'LAW': 'polity'}
    for s in man['subjects']:
        for c in s['chapters']:
            home[c['id']] = s['id']
            near[c['id'][:6]][s['id']] += 1
    for r in [*box['ol'], *box['mcq']]:
        r['s'] = home.get(r['c']) or (near[r['c'][:6]].most_common(1)[0][0] if near[r['c'][:6]] else base[r['c'][3:6].upper()])


def clear(ex, box, man):
    base, mine = f'{PACK}/{ex}', set(box['notes'])
    ids = {r['id'] for r in box['mcq']}
    for s in man['subjects']:
        for n in reversed(range(s['parts'])):
            p = f"{base}/q/{s['id']}/{n}.json.gz"
            rows = read(p)
            if rows and all(q['id'] in ids for q in rows):
                assert n == s['parts'] - 1, p
                bump(man, s, rows, n, -1)
                s['parts'] -= 1
                os.remove(p)
        for t in (t for c in s['chapters'] for t in c['topics'] if t['id'] in mine):
            for k, v in t['pyc'].items():
                s['pyc'][k] = [a - b for a, b in zip(s['pyc'][k], v)]
        s['pyc'] = {k: v for k, v in s['pyc'].items() if any(v)}
        for c in s['chapters']:
            c['pyq'] -= sum(t.get('pyq', 0) for t in c['topics'] if t['id'] in mine)
            c['topics'] = [t for t in c['topics'] if t['id'] not in mine]
        s['chapters'] = [c for c in s['chapters'] if c['topics']]
        p = f"{base}/ol/{s['id']}.json.gz"
        old = read(p) if os.path.exists(p) else []
        new = [o for o in old if o.get('t') not in mine]
        if len(new) != len(old):
            write(p, new)
            s['ol'] -= len(old) - len(new)
            man['counts']['ol'] -= len(old) - len(new)
    for i in mine:
        if os.path.exists(f'{base}/notes/{i}.json.gz'):
            os.remove(f'{base}/notes/{i}.json.gz')
            man['counts']['notes'] -= 1


def put(ex, box, man, chap, names_en):
    base = f'{PACK}/{ex}'
    place(box, man)
    subs, have = {s['id']: s for s in man['subjects']}, {t['id'] for s in man['subjects'] for c in s['chapters'] for t in c['topics']}
    assert not have & set(box['notes']), (ex, have & set(box['notes']))
    where = {}
    for r in [*box['ol'], *box['mcq']]:
        assert where.setdefault(r['t'], (r['s'], r['c'])) == (r['s'], r['c']), r['id']
    assert set(where) == set(box['notes']), ex
    text = {(q.get('q') or q.get('qe'), tuple(q.get('o') or q.get('oe'))) for s in subs.values() for n in range(s['parts']) for q in read(f"{base}/q/{s['id']}/{n}.json.gz")}
    stat, n, keep = collections.Counter(), collections.Counter(q['t'] for q in box['mcq']), []
    for q in box['mcq']:  # वही प्रश्न ऐप की इसी परीक्षा में पहले से (दूसरे टॉपिक में या बिना टॉपिक)
        if (q['q'], tuple(q['o'])) in text and n[q['t']] > 12:
            n[q['t']] -= 1
            stat['वही प्रश्न पहले से, छोड़ा'] += 1
        else:
            keep.append(q)
    box['mcq'] = keep
    for i, d in sorted(box['notes'].items()):
        sid, cid = where[i]
        s = subs[sid]
        c = next((c for c in s['chapters'] if c['id'] == cid), None)
        if not c:
            m = chap[cid[3:].upper()]
            c = {'id': cid, 'hi': m['hi'], 'en': names_en[m['hi']], 'pro': len(s['chapters']) >= 2, 'q': 0, 'topics': [], 'qtc': {}, 'pyq': 0}
            s['chapters'].append(c)
            stat['नया अध्याय ' + sid + '/' + cid] += 1
        qs = [q for q in box['mcq'] if q['t'] == i]
        assert qs and d['md'] and d['md_en'], (ex, i)
        t = {'id': i, 'hi': d['title'], 'en': d['title_en'], 'notes': True, 'ol': sum(o['t'] == i for o in box['ol']), 'q': 0, 'parts': [], **({'mt': i[3:].upper()} if i[3:].upper() in {x['code'] for x in chap[cid[3:].upper()]['topics']} else {}), 'qtc': {}, 'pyc': {}, 'pyq': 0, 'pyq5': 0}
        for q in qs:
            if q['or'] == 'pyq':
                for x in (s, t):
                    x.setdefault('pyc', {}).setdefault(q.get('qt') or 'simple', [0, 0, 0])[q['df'] - 1] += 1
                c['pyq'] = c.get('pyq', 0) + 1
                t['pyq'] += 1
                t['pyq5'] += q['y'] >= man['pyq_recent_from']
        c['topics'] = sorted([*c['topics'], t], key=lambda t: (t['id'].rsplit('-', 1)[0], int(t['id'].rsplit('-', 1)[-1]))) if all(x['id'].startswith('mb-') for x in c['topics']) else [*c['topics'], t]
        write(f'{base}/notes/{i}.json.gz', d)
    for sid in sorted({w[0] for w in where.values()}):
        s, rows = subs[sid], [q for q in box['mcq'] if q['s'] == sid]
        n = s['parts']
        write(f'{base}/q/{sid}/{n}.json.gz', rows)
        s['parts'] += 1
        bump(man, s, rows, n, 1)
        ol = [o for o in box['ol'] if o['s'] == sid]
        p = f'{base}/ol/{sid}.json.gz'
        write(p, (read(p) if os.path.exists(p) else []) + ol)
        s['ol'] += len(ol)
        man['counts']['ol'] += len(ol)
    man['counts']['notes'] += len(box['notes'])
    print(ex, 'टॉपिक', len(box['notes']), 'वन-लाइनर', len(box['ol']), 'MCQ', len(box['mcq']), dict(stat))


def main():
    if '--build' in sys.argv:
        return build(sys.argv[sys.argv.index('--build') + 1])
    chap = {c['code']: c for s in read(f'{ROOT}/app/assets/master/tree.json.gz')['subjects'] for c in s['chapters']}
    names_en = json.load(open(f'{ROOT}/app/assets/master/names_en.json', encoding='utf-8'))
    for p in sorted(glob.glob(f'{BOX}/*.json.gz')):
        ex, box = os.path.basename(p)[:-8], read(p)
        man = read(f'{PACK}/{ex}/manifest.json.gz')
        clear(ex, box, man)
        if '--clear' not in sys.argv:
            put(ex, box, man, chap, names_en)
        write(f'{PACK}/{ex}/manifest.json.gz', man)


if __name__ == '__main__':
    main()
