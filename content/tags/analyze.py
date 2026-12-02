#!/usr/bin/env python3
"""REPORT/SAMPLES के आँकड़े: qtype×स्तर तालिका, पुराने type से तुलना, टॉपिक-वार कमी, नमूना-सटीकता।
   python3 -I tags/analyze.py  -> tags/_analysis.json"""
import json, os, collections, re
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EX = ['sipahi', 'daroga', 'ntpc', 'sscgd']
ADV = {'statement', 'match', 'assertion', 'sequence'}
out = {}
def names_daroga():
    m = json.load(open(f'{ROOT}/daroga/manifest.json', encoding='utf-8'))
    N = {}
    for s in m['subjects']:
        N[s['id']] = s.get('name_hi') or s['id']
        for c in s.get('chapters', []):
            N[c['id']] = c.get('name_hi') or c['id']
            for t in c.get('topics', []):
                N[t['id']] = (c.get('name_hi') or '') + ' › ' + (t.get('name_hi') or t['id'])
    return N
DN = names_daroga()
SUBJ_HI = {'polity': 'राजव्यवस्था', 'history': 'इतिहास', 'bio': 'जीव विज्ञान', 'chemistry': 'रसायन', 'physics': 'भौतिकी',
           'current_affairs': 'समसामयिकी', 'gk': 'सामान्य ज्ञान', 'geography': 'भूगोल', 'bihar_gk': 'बिहार GK', 'economy': 'अर्थव्यवस्था',
           'maths': 'गणित', 'hindi': 'हिंदी', 'english': 'अंग्रेज़ी', 'environment': 'पर्यावरण', 'reasoning': 'तर्कशक्ति', 'misc': 'विविध',
           'general_science': 'सामान्य विज्ञान', 'general_awareness': 'सामान्य जागरूकता'}
def topic_key(ex, r):
    s = SUBJ_HI.get(r['subject'], r['subject'])
    if ex == 'sipahi':
        t = r.get('topic_name_hi') or r.get('chapter_name_hi')
        return f"{s} › {t}" if t else f"{s} › (टॉपिक दर्ज नहीं)"
    if ex == 'daroga':
        # दारोगा के टॉपिक बहुत बारीक (764) हैं: कमी-विश्लेषण अध्याय-स्तर पर
        if r.get('chapter'): return f"{s} › {DN.get(r['chapter'], r['chapter'])}"
        return f"{s} › (मॉक प्रश्न, टॉपिक नहीं)"
    return f"{s} (टॉपिक-स्तर उपलब्ध नहीं)"
J = json.load(open(f'{ROOT}/tags/_judgements.json', encoding='utf-8'))
for ex in EX:
    Q = {}
    for l in open(f'{ROOT}/{ex}/questions.jsonl', encoding='utf-8'):
        r = json.loads(l); Q[r['id']] = r
    T = [json.loads(l) for l in open(f'{ROOT}/tags/{ex}.jsonl', encoding='utf-8')]
    tab = collections.defaultdict(lambda: [0, 0, 0])
    conf_old = collections.Counter()
    topics = collections.defaultdict(lambda: collections.Counter())
    subj_tab = collections.defaultdict(lambda: collections.Counter())
    match_nolist = 0
    lowconf = 0
    for t in T:
        r = Q[t['id']]
        tab[t['qtype']][t['difficulty'] - 1] += 1
        conf_old[(r.get('type') or 'null', t['qtype'])] += 1
        k = topic_key(ex, r)
        topics[k]['n'] += 1
        topics[k][t['qtype']] += 1
        if t['qtype'] in ADV: topics[k]['adv'] += 1
        if t['difficulty'] == 3: topics[k]['d3'] += 1
        if t['qtype'] in ADV and t['difficulty'] == 3: topics[k]['adv3'] += 1
        subj_tab[SUBJ_HI.get(r['subject'], r['subject'])][t['qtype']] += 1
        subj_tab[SUBJ_HI.get(r['subject'], r['subject'])]['n'] += 1
        if t['qtype'] == 'match' and 'match_list_missing' in t['signals']:
            match_nolist += 1
        if t['confidence'] < 0.75: lowconf += 1
    gaps = sorted([(k, dict(v)) for k, v in topics.items() if v['n'] >= 30 and v['adv'] < 5], key=lambda x: -x[1]['n'])
    out[ex] = dict(table={k: v for k, v in sorted(tab.items())}, old_vs_new={f'{a}->{b}': c for (a, b), c in conf_old.most_common()},
                   gaps=gaps, n_topics=len(topics), n_topics_ge30=sum(1 for v in topics.values() if v['n'] >= 30),
                   subjects={k: dict(v) for k, v in subj_tab.items()}, match_without_list=match_nolist, low_conf=lowconf,
                   topics_all={k: dict(v) for k, v in topics.items()})
# नमूना-सटीकता
S = [json.loads(l) for l in open(f'{ROOT}/tags/_samples.jsonl', encoding='utf-8')]
prec = collections.defaultdict(lambda: [0, 0])
for x in S:
    if x['kind'] != 'qtype': continue
    k = (x['exam'], x['tag']['qtype'])
    prec[k][0] += 1
    lab = J.get(x['tag']['id'], {}).get('label', x['tag']['qtype'])
    if lab == x['tag']['qtype']: prec[k][1] += 1
out['precision'] = {f'{a}|{b}': v for (a, b), v in sorted(prec.items())}
json.dump(out, open(f'{ROOT}/tags/_analysis.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
for ex in EX:
    o = out[ex]
    print('==', ex, 'topics', o['n_topics'], '>=30:', o['n_topics_ge30'], 'gaps:', len(o['gaps']), 'match_without_list', o['match_without_list'], 'lowconf', o['low_conf'])
    print(' old->new', list(o['old_vs_new'].items())[:14])
print(out['precision'])
