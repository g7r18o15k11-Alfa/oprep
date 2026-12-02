"""Held-out check of the 'terms' classifier: hide build-linked questions, predict, measure precision vs threshold."""
import sys, random
sys.path.insert(0, '/home/claude/oprep/tools/content_pack')
import link_topics as L
from collections import defaultdict, Counter
import numpy as np
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.pipeline import FeatureUnion
import facts as factlib, build as B

exam = sys.argv[1]
manifest, kept = L.simulate(exam)
cat = L.Catalog(exam, manifest)
ols = [o for o in B.read_jsonl(f'{B.SRC}/{exam}/oneliners.jsonl') if o.get('topic') in cat.topics]
paras = [(t, p) for t, p in L.note_paragraphs(exam) if t in cat.topics]
random.seed(3)
res = []
for subj in cat.by_subject:
    linked = [k for k in kept if k['s'] == subj and k['t']]
    # prefer non-quiz origins for test (closer to unlinked distribution)
    test = [k for k in linked if k['q'].get('origin') in ('pyq', 'alfa_bank', 'mock')]
    if len(test) < 20:
        test = linked
    random.shuffle(test)
    test = test[:150]
    tid_set = {k['q']['id'] for k in test}
    docs = [(cat.topics[t]['name'] + ' ' + p, t) for t, p in paras if cat.topics[t]['subject'] == subj]
    docs += [(o['text_hi'], o['topic']) for o in ols if cat.topics[o['topic']]['subject'] == subj]
    docs += [(L.qtext(k['q']), k['t']) for k in linked if k['q']['id'] not in tid_set]
    for t in cat.by_subject[subj]:
        docs += [(cat.topics[t]['name'], t)] * 3
    if len({t for _, t in docs}) < 2 or not test:
        continue
    vec = FeatureUnion([('w', TfidfVectorizer(analyzer=L.analyzer, sublinear_tf=True)),
                        ('c', TfidfVectorizer(analyzer='char_wb', ngram_range=(3, 5), sublinear_tf=True, min_df=2, preprocessor=factlib.norm_text, max_features=60000))])
    X = vec.fit_transform([d for d, _ in docs]); y = [t for _, t in docs]
    clf = LogisticRegression(C=8.0, max_iter=3000).fit(X, y)
    cls = list(clf.classes_)
    P = clf.predict_proba(vec.transform([L.qtext(k['q']) for k in test]))
    for k, prow in zip(test, P):
        for mode in ('chapter', 'subject'):
            allowed = [t for t in (cat.by_chapter[k['c']] if mode == 'chapter' else cat.by_subject[subj]) if t in cls]
            if not allowed: continue
            pr = prow[[cls.index(t) for t in allowed]]; pr = pr / pr.sum()
            o = np.argsort(-pr)
            p1 = pr[o[0]]; p2 = pr[o[1]] if len(o) > 1 else 0
            res.append((subj, mode, allowed[o[0]] == k['t'], p1, p1 - p2))
for mode in ('chapter', 'subject'):
    for pm, mg in [(0.5, 0.2), (0.6, 0.3), (0.7, 0.4), (0.8, 0.5), (0.9, 0.7)]:
        sel = [r for r in res if r[1] == mode and r[3] >= pm and r[4] >= mg]
        allm = [r for r in res if r[1] == mode]
        prec = sum(r[2] for r in sel) / max(len(sel), 1)
        print(mode, pm, mg, f'coverage {len(sel)}/{len(allm)} precision {prec:.3f}')
mode = 'subject'
print('per subject at 0.7/0.4 subject-mode:')
for s in cat.by_subject:
    sel = [r for r in res if r[0] == s and r[1] == mode and r[3] >= 0.7 and r[4] >= 0.4]
    if sel: print('  ', s, len(sel), round(sum(r[2] for r in sel) / len(sel), 3))
