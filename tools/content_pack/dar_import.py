#!/usr/bin/env python3
"""दरोगा (DAR) के द्विभाषी वन-लाइनर + MCQ (exam_oneliners: build_exam_oneliners.py / build_exam_mcq.py → dar_en_merge.py)
को ऐप-पैक के स्रोत में लाना: content/daroga/_bank_import/ (build.py इन्हें पढ़ता है)।

    python3 -I tools/content_pack/dar_import.py [DAR-फ़ोल्डर]   # डिफ़ॉल्ट /mnt/project-files/exam_oneliners/DAR
    OPREP_ROOT=<worktree> python3 -I tools/content_pack/build.py daroga

क्यों (फ़ोन-जाँच 3, खंड J): ऐप के दरोगा पैक में केवल 212 वन-लाइनर (इतिहास, हिंदी) थे और 5,568 प्रश्न केवल हिंदी —
9,112 वन-लाइनर + 7,447 MCQ (hi+en) बन चुके थे पर पैक में कभी जुड़े ही नहीं। English चुनने पर हिंदी ही दिखती थी।

नियम (कुछ गढ़ा नहीं जाता):
  * पाठ जस-का-तस (hi, en) — केवल स्रोत में चिपका कचरा "passage" (37, सब शीर्षक/पन्ना-अंक के टुकड़े) छोड़ा।
  * MCQ जो पैक में पहले से है (हिंदी प्रश्न-पाठ सामान्यीकृत मिलान): विकल्प और उत्तर दोनों मेल खाएँ तभी उसी id पर
    English (q_en, options_en) जोड़ते हैं — en_patch। उत्तर/विकल्प मेल न खाएँ तो कुछ नहीं (conflicts.jsonl में सूची)।
    पैक में छँटा हुआ (उत्तर ही नहीं — answer_null) हो तो DAR वाला नया प्रश्न; विवादित/संदिग्ध/चित्र वाले नहीं।
  * बाकी MCQ नए (origin: ★ इसी परीक्षा का PYQ = pyq, ☆ दूसरी परीक्षाओं के PYQ = bank)।
  * टॉपिक: बैंक-उपटॉपिक (sid) → पैक का पुराना टॉपिक, केवल सबूत से — दोनों में मिले एक-जैसे PYQ जिस पुराने टॉपिक में
    हैं (बहुमत ≥ 60%, कम-से-कम 2)। उपटॉपिक में सबूत कम तो बैंक-टॉपिक स्तर, फिर बैंक-अध्याय → पुराना अध्याय (केवल
    अध्याय), फिर विषय (एक-अध्याय वाले विषय में वही अध्याय)। अनुमान से कोई टॉपिक नहीं।
  * हिंदी (HIN) विषय: English पाठ नहीं (व्याकरण के प्रश्न का अनुवाद अर्थहीन) — हिंदी ही दिखे।
"""
from __future__ import annotations

import gzip
import json
import os
import re
import sys
from collections import Counter, defaultdict

ROOT = os.environ.get('OPREP_ROOT', '/home/claude/oprep')
EXAM = 'daroga'
SRC = f'{ROOT}/content/{EXAM}'
OUT = f'{SRC}/_bank_import'
ASSETS = f'{ROOT}/app/assets/content/{EXAM}'

# बैंक-विषय (sid का पहला भाग) → पैक-विषय; सबूत (मिले PYQ) न हो तब
PREFIX_SUBJECT = {
    'HIS': 'history', 'GEO': 'geography', 'ENV': 'geography', 'POL': 'polity', 'ECO': 'economy',
    'PHY': 'physics', 'CHE': 'chemistry', 'BIO': 'bio', 'STC': 'general_science', 'BHR': 'bihar_gk',
    'CA': 'current_affairs', 'MAT': 'maths', 'REA': 'reasoning', 'HIN': 'hindi', 'ENG': 'english',
    'SGK': 'misc', 'ART': 'misc', 'LAW': 'misc',
}
# बहु-अध्याय विषयों में अध्याय का सबूत न मिले तब केवल वहीं जहाँ अर्थ एक ही है
PREFIX_CHAPTER = {'ENV': 'geo-env', 'ART': 'misc-art'}
NO_EN_PREFIX = {'HIN'}
# पैक में छँटने के वे कारण जिनमें DAR का अपना (कुंजी-जाँचा) रूप जोड़ना सुरक्षित है
SAFE_REPLACE = {'answer_null'}
MIN_N, MIN_SHARE = 2, 0.6


def norm(s: str | None) -> str:
    s = (s or '').lower()
    s = re.sub(r'[\s\u200c\u200d]+', '', s)
    return re.sub(r'[\-–—_:;,.?!।\'"‘’“”()\[\]{}…]', '', s)


def read_jsonl(p):
    with open(p, encoding='utf-8') as f:
        return [json.loads(l) for l in f if l.strip()]


def write_jsonl_gz(p, rows):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, 'wb') as raw, gzip.GzipFile(fileobj=raw, mode='wb', compresslevel=9, mtime=0) as g:
        for r in rows:
            g.write((json.dumps(r, ensure_ascii=False, separators=(',', ':')) + '\n').encode('utf-8'))


def built_questions() -> dict:
    """पैक में अभी जो प्रश्न रखे गए (build.py का नतीजा, छँटाई के बाद) — id → (s, c, t)"""
    out = {}
    qdir = f'{ASSETS}/q'
    for s in sorted(os.listdir(qdir)):
        for f in sorted(os.listdir(f'{qdir}/{s}')):
            for r in json.load(gzip.open(f'{qdir}/{s}/{f}')):
                if r.get('id', '').startswith(f'{EXAM}-q-'):
                    out[r['id']] = (r['s'], r.get('c'), r.get('t'))
    return out


def majority(cnt: Counter):
    if not cnt:
        return None
    k, n = cnt.most_common(1)[0]
    tot = sum(cnt.values())
    return k if (n >= MIN_N and n >= MIN_SHARE * tot) else None


def main(argv):
    dar = argv[1] if len(argv) > 1 else '/mnt/project-files/exam_oneliners/DAR'
    olsrc = json.load(open(f'{dar}/DAR.oprep.json', encoding='utf-8'))
    mqsrc = json.load(open(f'{dar}/DAR_MCQ.oprep.json', encoding='utf-8'))
    manifest = json.load(open(f'{SRC}/manifest.json', encoding='utf-8'))
    subj_chapters = {s['id']: [c['id'] for c in s.get('chapters', [])] for s in manifest['subjects']}
    topic_chapter = {t['id']: c['id'] for s in manifest['subjects'] for c in s.get('chapters', []) for t in c.get('topics', [])}

    pack = read_jsonl(f'{SRC}/questions.jsonl')
    kept = built_questions()
    if not kept:
        sys.exit('पहले build.py daroga चलाएँ (app/assets/content/daroga/q ख़ाली)')
    by_text = defaultdict(list)
    for q in pack:
        by_text[norm(q.get('q_hi'))].append(q)

    # ---- 1) MCQ का पैक से मिलान
    rep = Counter()
    en_patch, new_q, conflicts, pairs = [], [], [], []
    excluded_seen = Counter()
    for it in mqsrc['items']:
        hi, en = it['hi'], it['en']
        a = 'abcd'.index(hi['answer'])
        hits = by_text.get(norm(hi['q'])) or []
        if not hits:
            new_q.append(it)
            continue
        h_opts = [norm(o['text']) for o in hi['options']]
        matched_kept = False
        for q in hits:
            if q['id'] not in kept:
                continue
            matched_kept = True
            s, c, t = kept[q['id']]
            if t:
                pairs.append((it['sid'], s, c, t))
            elif c:
                pairs.append((it['sid'], s, c, None))
            same_opts = [norm(o) for o in (q.get('options_hi') or [])] == h_opts
            if same_opts and q.get('answer') == a:
                if not q.get('q_en') and not it['sid'].startswith(tuple(NO_EN_PREFIX)):
                    en_patch.append(dict(id=q['id'], q_en=en['q'].strip(), options_en=[o['text'].strip() for o in en['options']],
                                         dar=it['mq']))
                    rep['en_patch'] += 1
            else:
                why = 'answer' if same_opts else ('options+answer' if q.get('answer') != a else 'options')
                rep[f'conflict_{why}'] += 1
                conflicts.append(dict(pack_id=q['id'], dar=it['mq'], why=why, q=hi['q'],
                                      pack_options=q.get('options_hi'), pack_answer=q.get('answer'),
                                      dar_options=[o['text'] for o in hi['options']], dar_answer=a))
        if not matched_kept:
            # पैक में यह प्रश्न छँटा हुआ है — केवल "उत्तर ही नहीं था" वाले में DAR का रूप
            reasons = {q.get('flag') or ('answer_null' if q.get('answer') is None else 'other') for q in hits}
            if all(q.get('answer') is None for q in hits):
                new_q.append(it)
                rep['replaces_answer_null'] += 1
            else:
                excluded_seen[';'.join(sorted(r[:40] for r in reasons))] += 1
                rep['skip_pack_excluded'] += 1
    rep['dar_mcq'] = len(mqsrc['items'])

    # ---- 2) sid → (s, c, t) सबूत से
    by_sid, by_topic, by_chap, subj_vote = defaultdict(Counter), defaultdict(Counter), defaultdict(Counter), defaultdict(Counter)
    for sid, s, c, t in pairs:
        parts = sid.split('-')
        if t:
            by_sid[sid][(s, c, t)] += 1
            by_topic['-'.join(parts[:3])][(s, c, t)] += 1
        by_chap['-'.join(parts[:2])][(s, c)] += 1
        subj_vote[parts[0]][s] += 1

    # बैंक-नाम (उपटॉपिक/टॉपिक) — पुराने टॉपिक के नाम से हूबहू मेल के लिए
    names = defaultdict(set)
    for st in olsrc['subtopics']:
        names[st['id']] |= {st['subtopic'], st['topic']}
    for it in mqsrc['items']:
        names[it['sid']] |= {it['subtopic'], it['topic']}
    old_topics = defaultdict(list)  # subject -> [(chapter, topic, {नाम-रूप})]
    for sj in manifest['subjects']:
        for cj in sj.get('chapters', []):
            for tj in cj.get('topics', []):
                nm = tj['name_hi']
                old_topics[sj['id']].append((cj['id'], tj['id'], {norm(nm), norm(re.sub(r'^[^-]+-', '', nm))}))

    def by_name(sid, s, c):
        want = {norm(n) for n in names.get(sid, ()) if n}
        hits = {(cc, tt) for cc, tt, forms in old_topics.get(s, []) if (c is None or cc == c) and want & forms}
        return hits.pop() if len(hits) == 1 else None

    def place(sid: str):
        parts = sid.split('-')
        k = majority(by_sid.get(sid, Counter()))
        if k:
            return k + ('subtopic',)
        chap = majority(by_chap.get('-'.join(parts[:2]), Counter()))
        s = chap[0] if chap else (majority(subj_vote.get(parts[0], Counter())) or PREFIX_SUBJECT.get(parts[0]))
        hit = by_name(sid, s, chap[1] if chap else None) if s else None
        if hit:
            return (s, hit[0], hit[1], 'name')
        tk = by_topic.get('-'.join(parts[:3]), Counter())
        k = majority(tk)
        if k and tk[k] >= 3 and tk[k] >= 0.7 * sum(tk.values()):
            return k + ('topic',)
        if chap:
            return (chap[0], chap[1], None, 'chapter')
        cc = by_chap.get('-'.join(parts[:2]), Counter())
        if cc:
            (cs, cid), n = cc.most_common(1)[0]
            if n >= 3 and n >= 0.45 * sum(cc.values()):
                return (cs, cid, None, 'chapter_plurality')
        s = PREFIX_SUBJECT.get(parts[0])
        if s not in subj_chapters:
            return (None, None, None, 'none')
        chs = subj_chapters[s]
        c = chs[0] if len(chs) == 1 else PREFIX_CHAPTER.get(parts[0])
        return (s, c, None, 'subject' if c is None else 'subject_chapter')

    placement = {}
    for sid in {st['id'] for st in olsrc['subtopics']} | {it['sid'] for it in mqsrc['items']}:
        p = place(sid)
        assert p[2] is None or topic_chapter.get(p[2]) == p[1], (sid, p)
        placement[sid] = p

    # ---- 3) नए प्रश्न (स्रोत-ढाँचा: content/SCHEMA.md)
    q_rows = []
    for it in new_q:
        s, c, t, how = placement[it['sid']]
        if not s:
            rep['q_no_subject'] += 1
            continue
        hi, en = it['hi'], it['en']
        no_en = it['sid'].split('-')[0] in NO_EN_PREFIX
        r = dict(id=f"{EXAM}-mq-{it['mq'].split('-')[-1].lower()}", exam=EXAM, subject=s, chapter=c, topic=t, type='mcq',
                 q_hi=hi['q'].strip(), q_en=None if no_en else en['q'].strip(),
                 options_hi=[o['text'].strip() for o in hi['options']],
                 options_en=None if no_en else [o['text'].strip() for o in en['options']],
                 answer='abcd'.index(hi['answer']), exp_hi=None, exp_en=None,
                 origin='pyq' if it['level'] == 1 else 'bank', difficulty=None,
                 source=dict(name=f"ALFA बैंक {mqsrc.get('qbank')} · {it['mq']} · {'; '.join(it.get('asked_in') or [])}"[:200]),
                 flag=None, bank_sid=it['sid'], placed=how)
        if it['level'] == 1 and str(it.get('last_year') or '').isdigit():
            r['pyq'] = dict(year=int(it['last_year']), exam_name=(it.get('asked_in') or ['BPSSC दरोगा'])[0].rsplit(' ', 1)[0])
        q_rows.append(r)
        rep[f'q_placed_{how}'] += 1
    rep['q_new'] = len(q_rows)

    # ---- 3b) प्रश्न-प्रकार/स्तर: वही नियम-आधारित टैगर (content/tags/tagger.py) और दरोगा की वही स्तर-सीमाएँ
    sys.path.insert(0, f'{ROOT}/content/tags')
    import tagger  # noqa: E402
    t1, t2 = json.load(open(f'{ROOT}/content/tags/_stats.json', encoding='utf-8'))['exams'][EXAM]['thresholds']
    tag_rows = []
    for r in q_rows:
        qt, conf, qsig, info = tagger.classify(r)
        info['qsig'] = qsig
        sc, dsig = tagger.difficulty_score(EXAM, r, qt, info)
        tag_rows.append(dict(id=r['id'], qtype=qt, difficulty=1 if sc < t1 else (2 if sc < t2 else 3),
                             signals=qsig + dsig + [f'score={sc}', 'bank_import'], confidence=round(conf, 2)))
        rep[f'q_type_{qt}'] += 1

    # ---- 4) वन-लाइनर
    ol_rows = []
    for st in olsrc['subtopics']:
        s, c, t, how = placement[st['id']]
        if not s:
            rep['ol_no_subject'] += 1
            continue
        no_en = st['id'].split('-')[0] in NO_EN_PREFIX
        for it in st['items']:
            text_hi = (it.get('hi') or '').strip()
            if not text_hi:
                continue
            text_en = None if no_en else ((it.get('en') or '').strip() or None)
            ol_rows.append(dict(id=f"{EXAM}-olb-{it['ol'].split(':', 1)[-1].lower()}", subject=s, chapter=c, topic=t,
                                subtopic=st['subtopic'], text_hi=text_hi, text_en=text_en,
                                tier='very_important' if it.get('level') == 1 else 'important',
                                source=dict(name=f"ALFA बैंक {olsrc.get('bank')} · {it['ol']}"), bank_sid=st['id'], placed=how))
            rep[f'ol_placed_{how}'] += 1
            rep['ol_en' if text_en else 'ol_hi_only'] += 1
    rep['ol_new'] = len(ol_rows)
    ids = [r['id'] for r in ol_rows] + [r['id'] for r in q_rows]
    assert len(ids) == len(set(ids)), 'id दोहराव'
    assert all(re.fullmatch(r'[a-z0-9-]+', i) for i in ids)

    write_jsonl_gz(f'{OUT}/en_patch.jsonl.gz', en_patch)
    write_jsonl_gz(f'{OUT}/questions.jsonl.gz', q_rows)
    write_jsonl_gz(f'{OUT}/oneliners.jsonl.gz', ol_rows)
    write_jsonl_gz(f'{OUT}/conflicts.jsonl.gz', conflicts)
    write_jsonl_gz(f'{OUT}/tags.jsonl.gz', tag_rows)
    stats = dict(source=dar, bank=olsrc.get('bank'), qbank=mqsrc.get('qbank'), counts=dict(sorted(rep.items())),
                 placement=dict(Counter(p[3] for p in placement.values())), skipped_pack_excluded=dict(excluded_seen))
    json.dump(stats, open(f'{OUT}/stats.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print(json.dumps(stats, ensure_ascii=False, indent=1))


if __name__ == '__main__':
    main(sys.argv)
