import sys, json, random
sys.path.insert(0, '/home/claude/oprep/tools/content_pack')
import link_topics as L, build as B
from collections import defaultdict
exam = sys.argv[1]; N = int(sys.argv[2]); seed = int(sys.argv[3]) if len(sys.argv) > 3 else 1
manifest = json.load(open(f'{B.SRC}/{exam}/manifest.json'))
names = {}
for s in manifest['subjects']:
    for c in s.get('chapters', []):
        for t in c['topics']:
            names[t['id']] = (c['name_hi'], t['name_hi'])
qs = {q['id']: q for q in B.read_jsonl(f'{B.SRC}/{exam}/questions.jsonl')}
rows = [json.loads(l) for l in open(f'{B.SRC}/{exam}/_topic_links/patch.jsonl')]
random.seed(seed)
strata = defaultdict(list)
for r in rows:
    strata[(r['subject'], r['method'].replace('_in_chapter', ''))].append(r)
tot = len(rows); out = []
for k, v in sorted(strata.items()):
    n = max(2, round(N * len(v) / tot))
    out += random.sample(v, min(n, len(v)))
out.sort(key=lambda r: (r['subject'], r['method']))
for i, r in enumerate(out):
    q = qs.get(r['id'])
    if not q: continue
    a = q['options_hi'][q['answer']] if q.get('options_hi') and isinstance(q.get('answer'), int) else q.get('answer_text')
    print(f"{i}|{r['id'][-6:]}|{r['method'][:9]}|{r['score']}|{names[r['topic']][1]}  ::  Q: {(q.get('q_hi') or q.get('q_en') or '')[:150]!r} A: {str(a)[:50]!r} X: {(q.get('exp_hi') or '')[:90]!r}")
