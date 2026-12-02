#!/usr/bin/env python3
"""प्रश्न → टॉपिक लिंक (gap-fill, v0.3.3 के लिए) — content/<exam>/_topic_links/patch.jsonl बनाता है।

build.py नहीं चलाता, app/ को नहीं छूता। build.py की ही छँटाई + TopicMatcher को मेमोरी में दोहराता है
(content/_gaps/work/sim.py की तरह), फिर जिन प्रश्नों का टॉपिक नहीं मिला उन्हें तीन तरीक़ों से जोड़ता है:

  A. subtopic_name   — प्रश्न का अपना उप-टॉपिक (`subtopic_name_hi`, या "भौतिकी – प्रकाश" जैसे नाम का
                        "–" के बाद का हिस्सा) टॉपिक के नाम/उपनाम से हूबहू (सामान्यीकृत) मिलता है।
     subtopic_tokens — उप-टॉपिक के सारे शब्द ठीक एक ही टॉपिक के नाम में हैं।
     (अध्याय पता हो तो सिर्फ़ उसी अध्याय में; "सामान्य"/अध्याय-नाम जैसे उप-टॉपिक नहीं गिने जाते)
  B. terms           — शब्द-मिलान (TF-IDF शब्द + शब्द-जोड़ी + अक्षर n-gram): हर टॉपिक की "प्रोफ़ाइल" =
                        टॉपिक का नाम + उसके वन-लाइनर + नोट्स के अनुच्छेद + पहले से जुड़े प्रश्न (प्रश्न + सही
                        उत्तर + व्याख्या)। प्रश्न का पाठ (प्रश्न + सही विकल्प + व्याख्या; ग़लत विकल्प नहीं)
                        logistic-regression से टॉपिक-संभावना देता है। शर्तें: विषय वही (अध्याय पता हो तो वही
                        अध्याय), सबसे ऊँची संभावना ≥ P_MIN, दूसरे से अंतर ≥ MARGIN, और प्रश्न-पाठ के कम-से-कम
                        MIN_SHARED विशिष्ट शब्द उस टॉपिक की प्रोफ़ाइल में हों। वरना अनजुड़ा (अनुमान नहीं)।
  A का नतीजा अगर B से साफ़ टकराए (B ≥ 0.90 किसी दूसरे टॉपिक पर) तो A भी छोड़ दिया जाता है।

    python3 -I tools/content_pack/link_topics.py            # sipahi daroga
    python3 -I tools/content_pack/link_topics.py sipahi

आउटपुट (हर परीक्षा):
  content/<exam>/_topic_links/patch.jsonl   {id, topic, chapter, subject, score, method}
  content/<exam>/_topic_links/stats.json    विषय-वार नए लिंक, पहले/बाद ≥10 MCQ वाले टॉपिक
  content/<exam>/_topic_links/ambiguous.jsonl  छोड़े गए (top-2 टॉपिक + संभावना) — हाथ से जोड़ने के लिए
"""
from __future__ import annotations

import csv
import difflib
import json
import os
import re
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build as B  # noqa: E402  (सिर्फ़ फ़ंक्शन; main() नहीं चलता)
import facts as factlib  # noqa: E402

# (अध्याय पता, सिर्फ़ विषय पता) — held-out जाँच (content/_gaps/work/cv_eval.py) से तय:
# सिपाही: अध्याय-भीतर 0.6/0.3 → 98.0%, विषय-भर 0.8/0.5 → 97.4% सही
# पहले नमूने (174 हाथ-जाँच, content/_gaps/work/judge_round1.md) के बाद और सख़्त किया
P_MIN = {'sipahi': (0.70, 0.85), 'daroga': (0.75, 0.90)}
MARGIN = {'sipahi': (0.40, 0.60), 'daroga': (0.50, 0.70)}
A_AGREE = 0.50   # उप-टॉपिक (A) तभी माना जब शब्द-मिलान (B) भी उसी टॉपिक को सबसे ऊपर रखे, या उसे ≥ 0.50 दे
MIN_SHARED = 2
GENERIC_SUB = {'सामान्य', 'अन्य', 'विविध', 'मिश्रित', 'general', 'misc'}


# ---------------------------------------------------------------- build.py की छँटाई (मेमोरी में)
def simulate(exam: str):
    src = f'{B.SRC}/{exam}'
    manifest = json.load(open(f'{src}/manifest.json', encoding='utf-8'))
    alias = B.SUBJECT_ALIAS.get(exam, {})
    sub = lambda s: alias.get(s, s)  # noqa: E731
    for s in manifest['subjects']:
        s['id'] = sub(s['id'])
    matcher = B.TopicMatcher(exam, manifest)
    ov = B.load_overrides()
    qs_raw = B.read_jsonl(f'{src}/questions.jsonl')
    rep = {}
    B.apply_enrich(exam, qs_raw, (ov.get('web_import') or {}).get('enrich_patch'), rep)
    override_ex = {x['id']: x['reason'] for x in ov.get('exclude', []) if x.get('exam') == exam}
    mf_clear, mf_exclude, _ = B.apply_match_fix(exam, qs_raw, rep)
    override_ex.update(mf_exclude)
    rp = f'{B.SRC}/_repair/{exam}/flags.jsonl'
    if os.path.exists(rp):
        for r in B.read_jsonl(rp):
            if str(r.get('severity')).strip() not in ('कम', 'low'):
                override_ex.setdefault(r['id'], 'source_defect')
    qs_raw = qs_raw + B.web_extras(exam, ov, rep)
    tags = B.load_tags(exam)
    kept = []
    for q in qs_raw:
        reason = override_ex.get(q['id']) or B.exclusion_reason(q)
        if not reason and q['id'] not in mf_clear and 'match_list_missing' in ((tags.get(q['id']) or {}).get('signals') or []):
            reason = 'match_list_missing'
        if reason:
            continue
        s = sub(q['subject'])
        cid, tid, how = matcher.match(s, q)
        kept.append(dict(q=q, s=s, c=cid, t=tid, how=how))
    return manifest, kept


def qtext(q: dict) -> str:
    """प्रश्न + सही विकल्प + व्याख्या (ग़लत विकल्प नहीं — वे दूसरे टॉपिक की ओर खींचते हैं)"""
    parts = [q.get('q_hi') or '', q.get('q_en') or '']
    a = q.get('answer')
    for k in ('options_hi', 'options_en'):
        o = q.get(k) or []
        if isinstance(a, int) and 0 <= a < len(o):
            parts.append(o[a] or '')
    parts += [q.get('exp_hi') or '', q.get('exp_en') or '', q.get('answer_text') or '']
    return ' '.join(p for p in parts if p)


def analyzer(s: str):
    toks = factlib.tokens(s)
    out = list(toks)
    out += [a + ' ' + b for a, b in zip(toks, toks[1:])]
    return out


# ---------------------------------------------------------------- catalog
class Catalog:
    def __init__(self, exam: str, manifest: dict):
        rows = []
        p = f'{B.SRC}/{exam}/topic_index.csv'
        if os.path.exists(p):
            rows = list(csv.DictReader(open(p, encoding='utf-8')))
        aliases = {r['topic_id']: [a.strip() for a in (r.get('aliases') or '').split(';') if a.strip()] for r in rows}
        self.topics = {}          # tid -> dict(subject, chapter, name, names(norm), tokens)
        self.chap_names = {}      # norm chapter name -> chapter id (per subject)
        self.by_subject = defaultdict(list)
        self.by_chapter = defaultdict(list)
        for s in manifest['subjects']:
            for c in s.get('chapters', []):
                self.chap_names[(s['id'], B.norm(c['name_hi']))] = c['id']
                for t in c.get('topics', []):
                    names = [t['name_hi']] + aliases.get(t['id'], []) + ([t['name_en']] if t.get('name_en') else [])
                    toks = set()
                    for n in names:
                        toks |= set(factlib.tokens(n))
                    self.topics[t['id']] = dict(subject=s['id'], chapter=c['id'], name=t['name_hi'],
                                                names={B.norm(n) for n in names if n}, tokens=toks)
                    self.by_subject[s['id']].append(t['id'])
                    self.by_chapter[c['id']].append(t['id'])

    def candidates(self, subject: str, chapter: str | None) -> list:
        if chapter and self.by_chapter.get(chapter):
            return self.by_chapter[chapter]
        return self.by_subject.get(subject, [])


def subtopic_names(q: dict) -> list:
    out = []
    st = (q.get('subtopic_name_hi') or '').strip()
    if st:
        out.append(st)
    tn = q.get('topic_name_hi') or ''
    if re.search(r'\s[–—]\s', tn):
        out.append(re.sub(r'^[^–—]+[–—]\s*', '', tn).strip())
    return [x for x in out if x and B.norm(x) not in {B.norm(g) for g in GENERIC_SUB}]


def method_a(cat: Catalog, s: str, c: str | None, q: dict):
    cands = cat.candidates(s, c)
    for st in subtopic_names(q):
        n = B.norm(st)
        if (s, n) in cat.chap_names:  # उप-टॉपिक = अध्याय का नाम → टॉपिक नहीं बताता
            continue
        hits = [t for t in cands if n in cat.topics[t]['names']]
        if len(hits) == 1:
            return hits[0], 'subtopic_name'
        # बहुत क़रीबी वर्तनी (ओजोन/ओज़ोन, शृंखला/श्रृंखला) — एक ही टॉपिक ≥ 0.92
        sc = sorted(((max(difflib.SequenceMatcher(None, n, nm).ratio() for nm in cat.topics[t]['names']), t) for t in cands), reverse=True)
        if sc and sc[0][0] >= 0.92 and (len(sc) == 1 or sc[1][0] < 0.85):
            return sc[0][1], 'subtopic_name'
        st_t = set(factlib.tokens(re.sub(r'[/]', ' ', st)))
        if st_t:
            hits = [t for t in cands if st_t <= cat.topics[t]['tokens']]
            if len(hits) == 1:
                return hits[0], 'subtopic_tokens'
    return None, None


# ---------------------------------------------------------------- profiles + classifier
def note_paragraphs(exam: str) -> list:
    out = []
    for p in sorted(os.listdir(f'{B.SRC}/{exam}/notes')) if os.path.isdir(f'{B.SRC}/{exam}/notes') else []:
        if not p.endswith('.md'):
            continue
        n = B.parse_note(f'{B.SRC}/{exam}/notes/{p}')
        tid = n['topic'] or p[:-3]
        for para in re.split(r'\n\s*\n', n['md']):
            para = para.strip()
            if len(para) > 40:
                out.append((tid, para))
    return out


def link_exam(exam: str, verbose=True):
    from sklearn.feature_extraction.text import TfidfVectorizer
    from sklearn.linear_model import LogisticRegression
    from sklearn.pipeline import FeatureUnion
    import numpy as np

    manifest, kept = simulate(exam)
    cat = Catalog(exam, manifest)
    ols = [o for o in B.read_oneliners(f'{B.SRC}/{exam}') if o.get('topic') in cat.topics]
    paras = [(t, p) for t, p in note_paragraphs(exam) if t in cat.topics]

    # --- A
    a_res = {}
    for k in kept:
        if k['t'] or k['s'] not in cat.by_subject:
            continue
        tid, how = method_a(cat, k['s'], k['c'], k['q'])
        if tid:
            a_res[k['q']['id']] = (tid, how)

    # --- training docs per subject
    train = defaultdict(list)  # subject -> [(text, tid)]
    for t, p in paras:
        train[cat.topics[t]['subject']].append((cat.topics[t]['name'] + ' ' + p, t))
    for o in ols:
        train[cat.topics[o['topic']]['subject']].append((o['text_hi'] + ' ' + (o.get('text_en') or ''), o['topic']))
    # A-लेबल वाले प्रश्न cross-fitting से: fold-k के प्रश्न की जाँच उस model से जो fold-k पर नहीं सीखा
    # (वरना model अपने ही लेबल याद कर लेता है और ग़लत उप-टॉपिक को भी "सहमति" दे देता है)
    a_train = defaultdict(list)  # subject -> [(text, tid, fold)]
    for k in kept:
        if k['t'] and k['t'] in cat.topics:
            train[k['s']].append((qtext(k['q']), k['t']))
        elif k['q']['id'] in a_res:
            fold = sum(map(ord, k['q']['id'])) % 2
            a_train[k['s']].append((qtext(k['q']), a_res[k['q']['id']][0], fold))
    for t, info in cat.topics.items():  # नाम खुद भी एक दस्तावेज़ (×3)
        train[info['subject']] += [(info['name'], t)] * 3

    results, ambiguous = {}, []
    pmins, margins = P_MIN.get(exam, (0.7, 0.85)), MARGIN.get(exam, (0.4, 0.6))
    for subj, docs in train.items():
        labels = sorted({t for _, t in docs})
        todo = [k for k in kept if k['s'] == subj and not k['t']]
        if not todo:
            continue
        if len(labels) < 2:
            continue
        def fit(extra):
            vec = FeatureUnion([
                ('w', TfidfVectorizer(analyzer=analyzer, sublinear_tf=True, min_df=1)),
                ('c', TfidfVectorizer(analyzer='char_wb', ngram_range=(3, 5), sublinear_tf=True, min_df=2,
                                      preprocessor=factlib.norm_text, max_features=60000)),
            ])
            dd = docs + extra
            X = vec.fit_transform([d for d, _ in dd])
            clf = LogisticRegression(C=8.0, max_iter=3000).fit(X, [t for _, t in dd])
            return vec, clf
        models = [fit([(d, t) for d, t, f in a_train.get(subj, []) if f != fold]) for fold in (0, 1)]
        cls = list(models[0][1].classes_)
        assert cls == list(models[1][1].classes_)
        # प्रोफ़ाइल-शब्द (साझा-शब्द शर्त के लिए): टॉपिक के दस्तावेज़ों के tokens; बहुत आम शब्द (≥40% टॉपिक) नहीं
        prof = defaultdict(Counter)
        for d, t in docs:
            prof[t].update(set(factlib.tokens(d)))
        df = Counter()
        for t in prof:
            df.update(prof[t].keys())
        common = {w for w, n in df.items() if n >= 0.4 * len(prof)}
        txt = [qtext(k['q']) for k in todo]
        P0 = models[0][1].predict_proba(models[0][0].transform(txt))
        P1 = models[1][1].predict_proba(models[1][0].transform(txt))
        P = []
        for i, k in enumerate(todo):
            if k['q']['id'] in a_res:  # अपना fold छोड़कर सीखा model
                fold = sum(map(ord, k['q']['id'])) % 2
                P.append(P0[i] if fold == 0 else P1[i])
            else:
                P.append((P0[i] + P1[i]) / 2)
        for k, prow in zip(todo, P):
            qid = k['q']['id']
            allowed = [t for t in cat.candidates(subj, k['c']) if t in cls]
            if not allowed:
                continue
            idx = [cls.index(t) for t in allowed]
            pr = prow[idx]
            pr = pr / pr.sum() if pr.sum() > 0 else pr
            order = np.argsort(-pr)
            top, p1 = allowed[order[0]], float(pr[order[0]])
            p2 = float(pr[order[1]]) if len(order) > 1 else 0.0
            second = allowed[order[1]] if len(order) > 1 else None
            qt = set(factlib.tokens(qtext(k['q'])))
            shared = sorted(w for w in qt if prof[top].get(w, 0) >= 1 and w not in common and not w.isdigit())
            # A पहले — पर B किसी दूसरे टॉपिक पर बहुत पक्का हो तो A भी छोड़ें
            if qid in a_res:
                ta, how = a_res[qid]
                pa = float(pr[allowed.index(ta)]) if ta in allowed else 0.0
                if top != ta and pa < A_AGREE:
                    ambiguous.append(dict(id=qid, subject=subj, reason='A_vs_B', a=ta, pa=round(pa, 3), b=top, pb=round(p1, 3)))
                    continue
                results[qid] = dict(id=qid, topic=ta, chapter=cat.topics[ta]['chapter'], subject=subj,
                                    score=round(pa, 3), method=how, p_terms=round(pa, 3))
                continue
            mi = 0 if (k['c'] and cat.by_chapter.get(k['c'])) else 1
            if p1 >= pmins[mi] and (p1 - p2) >= margins[mi] and len(shared) >= MIN_SHARED:
                results[qid] = dict(id=qid, topic=top, chapter=cat.topics[top]['chapter'], subject=subj,
                                    score=round(p1, 3), method='terms' + ('_in_chapter' if k['c'] else ''),
                                    terms=shared[:8])
            else:
                ambiguous.append(dict(id=qid, subject=subj, reason='low_confidence', top=top, p1=round(p1, 3),
                                      second=second, p2=round(p2, 3), shared=len(shared)))
    # विषय जिनमें टॉपिक ही नहीं (english/reasoning) — गिनती के लिए
    no_topics = Counter(k['s'] for k in kept if not k['t'] and k['s'] not in cat.by_subject)

    # --- stats: before/after topic MCQ counts
    before = Counter(k['t'] for k in kept if k['t'])
    after = Counter(before)
    for r in results.values():
        after[r['topic']] += 1
    new_by_subj = Counter(r['subject'] for r in results.values())
    unl_by_subj = Counter(k['s'] for k in kept if not k['t'])
    meth = Counter(r['method'] for r in results.values())
    all_topics = list(cat.topics)
    stats = dict(
        exam=exam, kept=len(kept), unlinked_before=sum(unl_by_subj.values()), newly_linked=len(results),
        unlinked_after=sum(unl_by_subj.values()) - len(results), methods=dict(meth),
        by_subject={s: dict(unlinked_before=unl_by_subj[s], newly_linked=new_by_subj.get(s, 0)) for s in sorted(unl_by_subj)},
        subjects_without_topics=dict(no_topics),
        topics=len(all_topics),
        topics_ge10_before=sum(1 for t in all_topics if before.get(t, 0) >= 10),
        topics_ge10_after=sum(1 for t in all_topics if after.get(t, 0) >= 10),
        topics_zero_before=sum(1 for t in all_topics if not before.get(t)),
        topics_zero_after=sum(1 for t in all_topics if not after.get(t)),
        thresholds=dict(p_min_chapter_subject=pmins, margin_chapter_subject=margins, min_shared=MIN_SHARED),
    )
    od = f'{B.SRC}/{exam}/_topic_links'
    os.makedirs(od, exist_ok=True)
    with open(f'{od}/patch.jsonl', 'w', encoding='utf-8') as f:
        for qid in sorted(results):
            r = results[qid]
            f.write(json.dumps({k: r[k] for k in ('id', 'topic', 'chapter', 'subject', 'score', 'method')}, ensure_ascii=False) + '\n')
    with open(f'{od}/_debug.jsonl', 'w', encoding='utf-8') as f:
        for qid in sorted(results):
            f.write(json.dumps(results[qid], ensure_ascii=False) + '\n')
    with open(f'{od}/ambiguous.jsonl', 'w', encoding='utf-8') as f:
        for r in ambiguous:
            f.write(json.dumps(r, ensure_ascii=False) + '\n')
    json.dump(stats, open(f'{od}/stats.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    if verbose:
        print(json.dumps(stats, ensure_ascii=False))
    return stats


if __name__ == '__main__':
    for ex in (sys.argv[1:] or ['sipahi', 'daroga']):
        link_exam(ex)
