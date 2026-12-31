"""ऐप के पैक में किए गए प्रश्न-फ़ैसले मास्टर बैंक के उन्हीं प्रश्नों पर (content/fixes/master_questions.json)।

fix = बदले क्षेत्र (विषय और असली पेपर, दोनों की प्रति में), drop = पूरे हटे, paper_only = अभ्यास से हटे, असली पेपर में रहे।
हटने पर tree, exams और registry की प्रश्न-गिनतियाँ और पेपर की संख्या भी ठीक होती है। make_mb13.py बुलाता है।
"""
import collections, glob, json, os

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))


def apply(full, files, rd, save):
    d = json.load(open(f'{ROOT}/content/fixes/master_questions.json', encoding='utf-8'))
    fix, drop, paper_only = d['fix'], set(d['drop']), set(d['paper_only'])
    for p in glob.glob(f'{ROOT}/content/fixes/doubt_hold_*.json'):  # कुंजी की जाँच तक रुके
        hold = json.load(open(p, encoding='utf-8'))['master']
        drop |= set(hold['hide'])
        paper_only |= set(hold['paper_only'])
    out = drop | paper_only
    gone, seen, c = {}, set(), collections.Counter()

    def change(q):
        if q['id'] in fix:
            seen.add(q['id'])
            q.update(fix[q['id']])
            c['सुधरे'] += 1
        return q

    short = collections.defaultdict(dict)
    for p in files:
        if p.startswith('subjects/'):
            j = rd(f'{full}/{p}')
            hit = [q for q in j['q'] if q['id'] in out or q['id'] in fix]
            if not hit:
                continue
            gone.update({q['id']: q for q in hit if q['id'] in out})
            j['q'] = [change(q) for q in j['q'] if q['id'] not in out]
            save(p, j)
        elif p.startswith('papers/') and not p.endswith('index.json.gz'):
            j = rd(f'{full}/{p}')
            if not any(q['id'] in drop or q['id'] in fix for q in j['questions']):
                continue
            keep = [change(q) for q in j['questions'] if q['id'] not in drop]
            n = len(j['questions']) - len(keep)
            j['questions'] = keep
            if n:
                c['पेपर से हटे'] += n
                new = {'n': len(keep), 'dropped': j['dropped'] + n, 'complete': False}
                j.update(new)
                short[p.split('/')[1]][j['id']] = new
            save(p, j)
    assert set(gone) == out, sorted(out - set(gone))
    c['अभ्यास से हटे'] = len(gone)
    # paper_only वाले सुधार असली पेपर में ही दिखते हैं; जिसका पेपर पैक में नहीं, वह कहीं नहीं
    assert set(fix) - seen <= paper_only, sorted(set(fix) - seen)
    for ex, m in short.items():
        p = f'papers/{ex}/index.json.gz'
        j = rd(f'{full}/{p}')
        for r in j:
            if r['id'] in m:
                r.update(m.pop(r['id']))
        assert not m, m
        save(p, j)

    by_u = collections.defaultdict(list)
    for q in gone.values():
        by_u[q['u']].append(q)
    tree = rd(f'{full}/tree.json.gz')
    for s in tree['subjects']:
        for ch in s['chapters']:
            for t in ch['topics']:
                for u in t['subs']:
                    u['q'] -= len(by_u.get(u['code'], ()))
    save('tree.json.gz', tree)
    reg = rd(f'{full}/registry.json.gz')
    for e in reg['exams']:
        p = f'exams/{e["id"]}.json.gz'
        j = rd(f'{full}/{p}')
        for u, qs in by_u.items():
            if u not in j['u']:
                continue
            for q in qs:
                if q['l'] not in j['langs']:
                    continue
                own = any(o[0] == e['id'] for o in q.get('oc', ()))
                hi, en = q['l'] == 'hi', q['l'] == 'en' or 'qe' in q
                for box in (j['u'][u], j['sum'][q['s']]):
                    box[0] -= 1
                    box[1] -= own
                e['counts']['q'] -= 1
                e['counts']['own'] -= own
                for k, on in (('q', True), ('hi', hi), ('en_full', q['l'] == 'en'), ('en_stem', en), ('both', hi and en),
                              ('hi_only', hi and not en), ('en_only', en and not hi)):
                    if on:
                        j['lang'][k] -= 1
        assert e['counts']['q'] == j['lang']['q'] == sum(v[0] for v in j['sum'].values()), e['id']
        save(p, j)
    save('registry.json.gz', reg)
    return dict(c)
