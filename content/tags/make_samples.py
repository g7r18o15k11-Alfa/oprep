#!/usr/bin/env python3
"""हाथ से जाँच के लिए नमूने: हर परीक्षा × हर qtype 40 (कम हों तो सब), और हर स्तर 40 (परीक्षाओं में बाँटकर)।
   python3 -I tags/make_samples.py   -> tags/_samples.jsonl (स्थिर seed)"""
import json, random, os, collections, hashlib
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
random.seed(20261129)
def pick(items, n, salt=''):
    # स्थिर नमूना: id के hash से — नियम बदलने पर भी वही प्रश्न चुने जाते हैं (समूह में रहें तो)
    return sorted(items, key=lambda t: hashlib.md5((salt + t['id']).encode()).hexdigest())[:n]
out = []
Q, T = {}, {}
for ex in ['sipahi', 'daroga', 'ntpc', 'sscgd']:
    for l in open(f'{ROOT}/{ex}/questions.jsonl', encoding='utf-8'):
        r = json.loads(l); Q[r['id']] = r
    T[ex] = [json.loads(l) for l in open(f'{ROOT}/tags/{ex}.jsonl', encoding='utf-8')]
for ex in T:
    by = collections.defaultdict(list)
    for t in T[ex]:
        by[t['qtype']].append(t)
    for qt in ['assertion', 'match', 'statement', 'sequence', 'negative', 'numeric', 'simple']:
        for t in pick(by[qt], 40):
            out.append(dict(kind='qtype', exam=ex, group=qt, tag=t))
share = {'sipahi': 14, 'daroga': 12, 'ntpc': 12, 'sscgd': 2}
for lv in (1, 2, 3):
    for ex, n in share.items():
        pool = [t for t in T[ex] if t['difficulty'] == lv]
        for t in pick(pool, n, salt=str(lv)):
            out.append(dict(kind='difficulty', exam=ex, group=lv, tag=t))
with open(f'{ROOT}/tags/_samples.jsonl', 'w', encoding='utf-8') as f:
    for x in out:
        r = Q[x['tag']['id']]
        x['q'] = ((r.get('q_hi') or '') + (' || ' + r['q_en'] if r.get('q_en') and r.get('q_en') != r.get('q_hi') else '')).strip()
        x['o'] = r.get('options_hi') or r.get('options_en') or []
        x['subject'] = r.get('subject'); x['src_type'] = r.get('type'); x['src_diff'] = r.get('difficulty')
        f.write(json.dumps(x, ensure_ascii=False) + '\n')
print(len(out), collections.Counter((x['kind'], x['exam']) for x in out))
