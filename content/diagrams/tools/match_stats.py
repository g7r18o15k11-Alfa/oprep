import json, collections, sys, random
man = json.load(open('/home/claude/oprep/content/diagrams/manifest.json'))['diagrams']
exams = ['sipahi', 'daroga', 'ntpc', 'sscgd']
def text(q):
    parts = [q.get('q_hi') or '', ' '.join(str(o) for o in (q.get('options_hi') or []) if o), q.get('exp_hi') or '']
    return ' '.join(parts)
stats = collections.defaultdict(lambda: collections.Counter())
samples = collections.defaultdict(list)
covered = collections.Counter(); total = collections.Counter()
multi = collections.Counter()
for ex in exams:
    for l in open(f'/home/claude/oprep/content/{ex}/questions.jsonl'):
        q = json.loads(l); total[ex] += 1
        t = text(q); hit = []
        for e in man:
            by_topic = q.get('topic') and q['topic'] in e['topics_by_exam'].get(ex, [])
            tt = t; kw = 0
            for k in sorted(e['keywords_hi'], key=len, reverse=True):
                if k in tt:
                    kw += 1; tt = tt.replace(k, ' ')
            if by_topic or (kw >= 2 and q.get('subject') in e['subjects']):
                hit.append(e['id']); stats[e['id']][ex] += 1
                if kw >= 2 and not by_topic and len(samples[e['id']]) < 40: samples[e['id']].append(q.get('q_hi'))
        if hit: covered[ex] += 1
        multi[min(len(hit), 4)] += 1
for e in man:
    c = stats[e['id']]
    print(f"{e['id']:34s} " + ' '.join(f"{ex[:3]}={c[ex]:4d}" for ex in exams) + f"  tot={sum(c.values())}")
print('covered', dict(covered), 'of', dict(total)); print('hits per q', dict(multi))
json.dump({k: v for k, v in samples.items()}, open('/tmp/samples.json', 'w'), ensure_ascii=False, indent=0)
json.dump({k: dict(v) for k, v in stats.items()}, open('/tmp/stats.json', 'w'))
