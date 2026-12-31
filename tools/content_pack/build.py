#!/usr/bin/env python3
"""OPrep v0.2 — content pack builder.

Reads the extracted content in /home/claude/oprep/content/<exam>/ and writes
gzip-compressed JSON chunks into app/assets/content/<exam>/ for the Flutter app.

    python3 -I tools/content_pack/build.py            # all exams
    python3 -I tools/content_pack/build.py sipahi     # one exam

Rules (director's decisions + ARCHITECTURE_v0.2.md):
  * Exam content is kept separate (one folder per exam).
  * Questions are EXCLUDED when: answer is null, the text or an option is empty,
    or the record's flag says picture-based / disputed key / source-doubtful.
    Every exclusion is counted in tools/content_pack/out/build_report.json.
  * Facts are copied as-is; nothing is rewritten.
  * Pro marking: per subject the first 2 chapters are "free", the rest "pro"
    (trial build: everything usable, app shows a small tag).

Output layout per exam (all *.json.gz):
  manifest.json.gz          subject -> chapter -> topic (+counts, stars meta, part map)
  info.json.gz              raw info.json + computed "rules" (written pattern, eligibility)
  blueprint.json.gz         daily-paper subject ratios (largest-remainder integers)
  notes/<topic>.json.gz     one topic's ALFA notes (markdown)
  ol/<subject>.json.gz      all one-liners of a subject
  q/<subject>/<n>.json.gz   question parts (<= PART_SIZE each, sorted by chapter/topic)
  mocks/index.json.gz       mock list (meta only)
  mocks/<id>.json.gz        mock meta + full question records (self-contained)
"""
from __future__ import annotations

import csv
import difflib
import glob
import gzip
import json
import os
import re
import shutil
import sys
import random

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import facts as factlib  # noqa: E402
import qlayout  # noqa: E402
import topic_links  # noqa: E402
from collections import Counter, OrderedDict, defaultdict

# OPREP_ROOT: worktree से बनाना हो तो (डिफ़ॉल्ट मुख्य checkout)
ROOT = os.environ.get('OPREP_ROOT', '/home/claude/oprep')
SRC = f'{ROOT}/content'
DST = f'{ROOT}/app/assets/content'
OUT = f'{ROOT}/tools/content_pack/out'
EXAMS = ['sipahi', 'daroga', 'ntpc', 'sscgd', 'agniveer']
# Android flavors (app/android/app/build.gradle.kts, app/lib/core/flavor.dart)
MAIN_FLAVOR = 'oprep'
# सारी परीक्षाओं वाले रूप: Play (oprep) और सीधा APK (direct, in.alfaacademy.oprep.direct)। 19 दिसं 2026: direct यहाँ
# नहीं था, इसलिए सीधे APK में दरोगा/NTPC/SSC GD की सामग्री ही नहीं थी (मिशन ख़ाली, "अभी यहाँ प्रश्न नहीं मिले।")।
FULL_FLAVORS = [MAIN_FLAVOR, 'direct']
CONSTABLE_EXAM = 'sipahi'
PART_SIZE = 600
FREE_CHAPTERS = 2
OVERRIDES = f'{ROOT}/tools/content_pack/overrides.json'
DIAGRAMS = f'{ROOT}/content/diagrams'
FACT_SAMPLES = []  # (exam, compact record) — facts_sample.md के लिए
MATCH_REPORT = f'{ROOT}/content/_match_layout_report.md'
MATCH_STATS = {}  # exam -> {hi: Counter, en: Counter, failed: [(id, lang, status, reason, text)]}


def add_match_layout(exam: str, rec: dict) -> None:
    """सुमेलन: प्रश्न-पाठ से दो सूचियाँ (qlayout.py) → rec['ml'] (हिंदी पाठ 'q') / rec['mle'] (English 'qe')।
    साफ़ न टूटे तो कुछ नहीं जोड़ते — ऐप मूल पाठ दिखाता है।"""
    st = MATCH_STATS.setdefault(exam, dict(total=0, hi=Counter(), en=Counter(), failed=[]))
    st['total'] += 1
    for lang, tk, ok, out in (('hi', 'q', 'o', 'ml'), ('en', 'qe', 'oe', 'mle')):
        text = rec.get(tk)
        if not text:
            st[lang]['no_text'] += 1
            continue
        status, res = qlayout.parse_match(text, rec.get(ok) or rec.get('o') or rec.get('oe'))
        st[lang][status] += 1
        if status == 'ok':
            rec[out] = res
        else:
            st['failed'].append((rec['id'], lang, status, res, text))


def write_match_report() -> None:
    if not MATCH_STATS:
        return
    L = ['# सुमेलन (match) प्रश्न — दो-स्तंभ लेआउट की कवरेज', '',
         'build.py (tools/content_pack/qlayout.py) हर `qt: match` प्रश्न के पाठ से सूची-I/सूची-II निकालता है और pack में',
         '`ml` (हिंदी पाठ) / `mle` (English पाठ) जोड़ता है: `{s: प्रश्न-वाक्य, h1, h2: शीर्षक, l1, l2: [[लेबल, पाठ]…], t: बाद की पंक्ति}`।',
         'जो साफ़ न टूटे (failed / ambiguous) उसका `ml` नहीं — ऐप मूल पाठ पंक्ति-विराम के साथ दिखाता है (अनुमान नहीं)।', '',
         '| परीक्षा | match प्रश्न | हिंदी: बने | हिंदी: failed | हिंदी: ambiguous | हिंदी पाठ नहीं | English: बने | English: failed | English: ambiguous | English पाठ अलग नहीं |',
         '|---|---|---|---|---|---|---|---|---|---|']
    tot = Counter()
    for exam in EXAMS:
        st = MATCH_STATS.get(exam)
        if not st:
            continue
        h, e = st['hi'], st['en']
        row = [st['total'], h['ok'], h['failed'], h['ambiguous'], h['no_text'], e['ok'], e['failed'], e['ambiguous'], e['no_text']]
        for k, v in zip(range(9), row):
            tot[k] += v
        L.append(f'| {exam} | ' + ' | '.join(str(x) for x in row) + ' |')
    L.append('| **कुल** | ' + ' | '.join(f'**{tot[k]}**' for k in range(9)) + ' |')
    L += ['', '"English पाठ अलग नहीं" = प्रश्न का English पाठ हिंदी जैसा/नहीं है; EN toggle पर हिंदी वाला लेआउट दिखता है।',
          '"हिंदी पाठ नहीं" = सिर्फ़ English पाठ है (जैसे NTPC); हिंदी में भी वही English लेआउट दिखता है।', '',
          '## जो नहीं बने (अधिकतम 30)', '',
          'कारण: `no_lists` सूचियों के लेबल क्रम से नहीं मिले · `dup` एक ही लेबल दो बार (जैसे "D. C. Khanduri") · '
          '`codes_mismatch` विकल्प-कूट सूची के लेबलों से मेल नहीं · `broken_text` PDF से टूटा/मिला पाठ · `header_in_item` शीर्षक आइटम में घुसा।', '']
    shown = 0
    for exam in EXAMS:
        for qid, lang, status, reason, text in (MATCH_STATS.get(exam) or {}).get('failed', []):
            if shown >= 30:
                break
            shown += 1
            one = text.replace('\n', ' ⏎ ')
            L.append(f'- `{qid}` ({lang}, {status}: {reason}) — {one[:400]}{"…" if len(one) > 400 else ""}')
    total_failed = sum(len(st['failed']) for st in MATCH_STATS.values())
    if total_failed > shown:
        L.append(f'- … और {total_failed - shown}')
    L.append('')
    open(MATCH_REPORT, 'w', encoding='utf-8').write('\n'.join(L))


def load_diagrams() -> list:
    """DIAGRAM agent का manifest (content/diagrams/manifest.json; न हो तो ख़ाली)।
    नियम (manifest.match_rule): प्रश्न का topic topics_by_exam[exam] में हो, या ≥2 keywords_hi
    q_hi+options_hi+exp_hi में हों। एक topic में कई चित्र हों तो सबसे ज़्यादा keyword वाला;
    नमूना देखने पर topic-मिलान + 1 keyword से मस्तिष्क-प्रश्न पर कान का चित्र लगा, इसलिए हमेशा ≥2 keyword।"""
    mp = f'{DIAGRAMS}/manifest.json'
    if not os.path.exists(mp):
        return []
    m = json.load(open(mp, encoding='utf-8'))
    items = m.get('diagrams', m.get('items', [])) if isinstance(m, dict) else m
    out = []
    items = items if isinstance(items, list) else []
    # DIAGRAM agent ने जाँचे हुए चिह्नित किए हों तो सिर्फ़ वही (checked: true); कोई चिह्नित नहीं तो सब
    if any(isinstance(d, dict) and d.get('checked') is True for d in items):
        items = [d for d in items if isinstance(d, dict) and d.get('checked') is True]
    for d in items:
        if not isinstance(d, dict):
            continue
        f = d.get('file') or d.get('path')
        if not d.get('id') or not f or not os.path.exists(os.path.join(DIAGRAMS, f)):
            continue
        tbe = d.get('topics_by_exam') or {}
        out.append(dict(
            id=d['id'], file=os.path.basename(f), src_path=os.path.join(DIAGRAMS, f),
            caption_hi=d.get('caption_hi') or d.get('title_hi') or '',
            caption_en=d.get('caption_en') or d.get('title_en'),
            source=d.get('source') or d.get('credit'), licence=d.get('licence') or d.get('license'),
            topics_by_exam={k: set(v) for k, v in tbe.items()}, topics=set(d.get('topics') or []),
            subjects=set(d.get('subjects') or []),
            keywords=[factlib.norm_text(k) for k in (d.get('keywords_hi') or d.get('keywords') or [])],
        ))
    return out


def kw_score(text: str, kws: list) -> int:
    """DIAGRAM README: लंबे keyword पहले, हर मिलान मिटाकर ("हृदय गति" + "हृदय" = 1)"""
    n = 0
    for k in sorted(kws, key=len, reverse=True):
        if k in text:
            n += 1
            text = text.replace(k, ' ')
    return n


def generic_keywords(diagrams: list, qs: list, share=0.02) -> set:
    """बहुत आम keyword (जैसे "संविधान", "अनुच्छेद") — परीक्षा के >2% प्रश्नों में हों तो चित्र-मिलान में नहीं गिने जाते"""
    texts = [factlib.norm_text(' '.join([q.get('q_hi') or '', q.get('exp_hi') or ''])) for q in qs]
    kws = {k for d in diagrams for k in d['keywords'] if k}
    lim = share * max(len(texts), 1)
    return {k for k in kws if sum(1 for t in texts if k in t) > lim}


def diagram_for(diagrams: list, exam: str, rec: dict, text: str, generic: frozenset | set = frozenset()) -> str | None:
    t = factlib.norm_text(text)
    best, best_hits = None, 0
    for d in diagrams:
        # विषय मेल खाना ज़रूरी (समसामयिकी/बिहार के प्रश्न पर इतिहास का चित्र नहीं)
        if d['subjects'] and rec.get('s') not in d['subjects']:
            continue
        hits = kw_score(t, [k for k in d['keywords'] if k and k not in generic])
        # हमेशा ≥2 विशिष्ट keyword (topic-मिलान अकेले काफ़ी नहीं — एक topic में कई चित्र/अंग)
        if hits >= 2 and hits > best_hits:
            best, best_hits = d['id'], hits
    return best


def build_fact_index(exam: str, src: str, manifest: dict, sub, qs: list) -> factlib.FactIndex:
    chap_of = {}
    for sj in manifest['subjects']:
        for c in sj.get('chapters', []):
            for t in c.get('topics', []):
                chap_of[t['id']] = c['id']
    pool = []
    for o in read_oneliners(src):
        f = factlib.oneliner_fact(o)
        if f:
            pool.append(f)
    for p in sorted(glob.glob(f'{src}/notes/*.md')):
        n = parse_note(p)
        tid = n['topic'] or os.path.basename(p)[:-3]
        pool.extend(factlib.note_facts(n['md'], tid, chap_of.get(tid)))
    docs = [factlib.tokens((q.get('q_hi') or '') + ' ' + (q.get('q_en') or '')) for q in qs]
    return factlib.FactIndex(pool, docs)



TAGS = f'{ROOT}/content/tags'
QTYPES = ['simple', 'statement', 'negative', 'match', 'assertion', 'sequence', 'numeric']
OLD_TYPE = {'mcq': 'simple', 'statement': 'statement', 'match': 'match', 'numeric': 'numeric', 'assertion': 'assertion'}


def load_tags(exam: str) -> dict:
    """content/tags/<exam>.jsonl (टैगिंग agent): {id: {qtype, difficulty, signals, confidence}}"""
    p = f'{TAGS}/{exam}.jsonl'
    tags = {r['id']: r for r in read_jsonl(p)} if os.path.exists(p) else {}
    tags.update({r['id']: r for r in read_bank_import(f'{SRC}/{exam}', 'tags')})  # dar_import.py (वही tagger.py)
    return tags


def tag_for(q: dict, tags: dict) -> tuple[str, int, bool]:
    """(qtype, स्तर 1–3, टैग से मिला?) — टैग न हो तो पुराना type / स्रोत का E-M-H, वरना 2"""
    t = tags.get(q['id'])
    if t:
        qt = t.get('qtype') if t.get('qtype') in QTYPES else 'simple'
        return qt, int(t.get('difficulty') or 2), True
    d = {'E': 1, 'M': 2, 'H': 3}.get(str(q.get('difficulty') or '').upper()[:1], 2)
    return OLD_TYPE.get(q.get('type') or 'mcq', 'simple'), d, False


def qtc_add(acc: dict, qt: str, df: int):
    acc.setdefault(qt, [0, 0, 0])[max(1, min(3, df)) - 1] += 1


def pyq_recommend(items: dict, total_raw: int, cover=0.80) -> dict:
    """items: key -> (raw PYQ गिनती, वज़न-अंक: पिछले 5 साल ×2)। ऊपर से उतने key "ज़रूरी" जब तक ~80% PYQ ढक जाएँ।"""
    ranked = sorted(items.items(), key=lambda kv: (-kv[1][1], -kv[1][0], kv[0]))
    rec, acc = set(), 0
    for k, (raw, _) in ranked:
        if total_raw and acc >= cover * total_raw:
            break
        if raw <= 0:
            break
        rec.add(k)
        acc += raw
    return {k: (i + 1) for i, (k, _) in enumerate(ranked) if k in rec}


ROMAN = ['i', 'ii', 'iii', 'iv', 'v', 'vi']


def _code_parts(opt: str):
    """'A-2, B-4' / 'a - ii, b - i' → [(A, 2), …]"""
    return [(m.group(1), m.group(2)) for m in re.finditer(r'([A-Da-d])\s*-\s*([0-9]+|[ivx]+)', opt)]


def _valid_code(opt: str, n: int, roman: bool) -> bool:
    parts = _code_parts(opt)
    allowed = ROMAN[:n] if roman else [str(i) for i in range(1, n + 1)]
    vals = [v for _, v in parts]
    return len(parts) == n and all(v in allowed for v in vals) and len(set(vals)) == n


def _fix_code(opt: str, n: int, roman: bool, taken: set) -> str:
    """अमान्य कूट (दोहराया/अनुपस्थित अंक) — ग़लत मानों को बचे हुए मानों से भरें, ऐसा क्रमचय जो दूसरे विकल्पों से अलग हो"""
    from itertools import permutations
    parts = _code_parts(opt)
    allowed = ROMAN[:n] if roman else [str(i) for i in range(1, n + 1)]
    seen, bad = set(), []
    for i, (_, v) in enumerate(parts):
        if v not in allowed or v in seen:
            bad.append(i)
        else:
            seen.add(v)
    free = [v for v in allowed if v not in seen]
    sep = ' - ' if ' - ' in opt else '-'
    for perm in permutations(free, len(bad)):
        vals = [v for _, v in parts]
        for i, v in zip(bad, perm):
            vals[i] = v
        cand = ', '.join(f'{k}{sep}{v}' for (k, _), v in zip(parts, vals))
        key = tuple(vals)
        if key not in taken:
            return cand
    return opt


def apply_match_fix(exam: str, qs: list, rep: dict) -> tuple[set, dict, set]:
    """सिपाही सुमेलन-मरम्मत (content/sipahi/_match_fix): सूची-I/II वाला पूरा पाठ मिलाएँ।
    लौटाता है: (match_list_missing हटाने वाले ids, {id: बाहर करने का कारण}, समसामयिक (तारीख़ जाँचें) ids)"""
    d = f'{SRC}/{exam}/_match_fix'
    if not os.path.isdir(d):
        return set(), {}, set()
    patch = {r['id']: r for r in read_jsonl(f'{d}/patch.jsonl')} if os.path.exists(f'{d}/patch.jsonl') else {}
    flags = {r['id']: r for r in read_jsonl(f'{d}/flags.jsonl')} if os.path.exists(f'{d}/flags.jsonl') else {}
    clear, exclude, ts, log = set(), {}, set(), []
    by_id = {q['id']: q for q in qs}
    for qid, r in patch.items():
        q = by_id.get(qid)
        if not q:
            continue
        q['q_hi'] = r['q_hi_full']
        if r.get('q_en_full'):
            q['q_en'] = r['q_en_full']
        else:
            q['q_en'] = None  # English में सूची नहीं — toggle पर हिंदी दिखेगी (नोट के साथ)
        clear.add(qid)
        if q.get('subject') == 'current_affairs':
            ts.add(qid)
    for qid, f in flags.items():
        q = by_id.get(qid)
        if not q:
            continue
        if f.get('kind') == 'tag_false_positive':
            clear.add(qid)
        elif f.get('kind') != 'invalid_codes':
            exclude[qid] = 'source_list_invalid'
        else:
            # उत्तर मान्य; सिर्फ़ अमान्य distractor बदलें, फिर सूचियाँ जोड़ें
            n = len(f['list1'])
            roman = bool(re.search(r'\b[a-d]\s*-\s*[ivx]+', q['options_hi'][q['answer']]))
            if not _valid_code(q['options_hi'][q['answer']], n, roman):
                exclude[qid] = 'source_list_invalid'
                continue
            taken = {tuple(v for _, v in _code_parts(o)) for o in q['options_hi'] if _valid_code(o, n, roman)}
            new = list(q['options_hi'])
            for i, o in enumerate(new):
                if i == q['answer'] or _valid_code(o, n, roman):
                    continue
                fixed = _fix_code(o, n, roman, taken)
                if not _valid_code(fixed, n, roman):
                    exclude[qid] = 'source_list_invalid'
                    break
                taken.add(tuple(v for _, v in _code_parts(fixed)))
                log.append(dict(id=qid, option=i, old=o, new=fixed))
                new[i] = fixed
            if qid in exclude:
                continue
            if q.get('options_en') == q['options_hi']:
                q['options_en'] = list(new)
            q['options_hi'] = new
            l1 = [f'{(chr(97 + i) if roman else chr(65 + i))}. {x}' for i, x in enumerate(f['list1'])]
            l2 = [f'{(ROMAN[i] if roman else i + 1)}. {x}' for i, x in enumerate(f['list2'])]
            q['q_hi'] = '\n'.join([q['q_hi'].strip(), 'सूची-I', *l1, 'सूची-II', *l2])
            q['q_en'] = None  # English सूची नहीं निकली
            clear.add(qid)
    rep['match_fix'] = dict(patched=len([i for i in patch if i in by_id]), cleared=len(clear), excluded=exclude,
                            distractor_fixes=log, time_sensitive=len(ts))
    return clear, exclude, ts


def load_overrides() -> dict:
    return json.load(open(OVERRIDES, encoding='utf-8')) if os.path.exists(OVERRIDES) else {}


def apply_enrich(exam: str, qs: list, patch_path: str | None, rep: dict) -> None:
    """वेबसाइट (ALFA) की व्याख्या/English — सिर्फ़ ख़ाली fields भरें, कभी overwrite नहीं।"""
    if not patch_path or not os.path.exists(patch_path):
        return
    patch = {}
    for row in read_jsonl(patch_path):
        if row.get('exam') == exam:
            # एक ही id की दो पंक्तियाँ (वेबसाइट पर दो जगह): पहली को प्राथमिकता, बाद वाली सिर्फ़ ख़ाली field भरे
            tgt = patch.setdefault(row['id'], {})
            for k, v in row.items():
                if v not in (None, '', []):
                    tgt.setdefault(k, v)
    filled = Counter()
    for q in qs:
        row = patch.get(q['id'])
        if not row:
            continue
        for k in ('exp_hi', 'q_en', 'options_en', 'exp_en'):
            v = row.get(k)
            if v in (None, '', []) or not blank_field(q.get(k)):
                continue
            if k == 'options_en' and (not isinstance(v, list) or len(v) != len(q.get('options_hi') or v) or any(blank(x) for x in v)):
                continue
            q[k] = v
            filled[k] += 1
    rep['enrich_filled'] = dict(filled)
    rep['enrich_rows_for_exam'] = len(patch)


def blank_field(v) -> bool:
    return v is None or v == [] or (isinstance(v, str) and not v.strip())


def web_extras(exam: str, ov: dict, rep: dict) -> list:
    """alfaacademy.in के नए प्रश्न (new_ids.json) — हमारे schema में। answer पहले से 0-आधारित।"""
    wi = ov.get('web_import') or {}
    qpath, idpath = wi.get('questions'), wi.get('new_ids')
    if not (qpath and idpath and os.path.exists(qpath) and os.path.exists(idpath)):
        return []
    new_ids = set(json.load(open(idpath, encoding='utf-8')))
    rows = {r['id']: r for r in read_jsonl(qpath) if r['id'] in new_ids}
    out, skipped = [], Counter()
    chap_map = (wi.get('daily_topic_chapter') or {}).get(exam)
    subj = (wi.get('daily_subject') or {}).get(exam)
    def rec(r, subject, chapter, topic, origin, typ='mcq', pyq=None):
        return {
            'id': f"{exam}-web-{r['id'].lower()}", 'exam': exam, 'subject': subject, 'chapter': chapter, 'topic': topic,
            'type': typ, 'q_hi': r.get('q_hi') or None, 'q_en': r.get('q_en') or None,
            'options_hi': r.get('options_hi') or None, 'options_en': r.get('options_en') or None,
            'answer': r.get('answer'), 'exp_hi': r.get('exp_hi') or None, 'exp_en': r.get('exp_en') or None,
            'origin': origin, 'pyq': pyq, 'difficulty': None, 'source': {'url': r.get('source'), 'web_id': r['id']}, 'flag': None,
        }
    if chap_map and subj:
        for r in rows.values():
            if r.get('origin') != 'daily':
                continue
            if wi.get('skip_changeable_fact') and r.get('changeable_fact') == 'हाँ':
                skipped['changeable_fact'] += 1
                continue
            out.append(rec(r, subj, chap_map.get(r.get('topic') or ''), None, 'alfa_daily'))
    for x in wi.get('extra') or []:
        r = rows.get(x['web_id'])
        if x.get('exam') != exam or not r:
            continue
        out.append(rec(r, x['subject'], x.get('chapter'), x.get('topic'), r.get('origin') or 'quiz', x.get('type', 'mcq'), x.get('pyq')))
    rep['web_added_candidates'] = len(out)
    rep['web_skipped'] = dict(skipped)
    return out

# Subject ids are normalised to the manifest's ids (sipahi questions/blueprint
# used gk/environment where the notes manifest used misc/general_science).
SUBJECT_ALIAS = {'sipahi': {'gk': 'misc', 'environment': 'general_science'}}

SUBJECT_EN = {
    'history': 'History', 'geography': 'Geography', 'polity': 'Polity', 'economy': 'Economy',
    'physics': 'Physics', 'chemistry': 'Chemistry', 'bio': 'Biology',
    'general_science': 'Environment & Everyday Science', 'bihar_gk': 'Bihar GK',
    'current_affairs': 'Current Affairs', 'misc': 'Static GK', 'maths': 'Mathematics',
    'reasoning': 'Reasoning', 'hindi': 'Hindi', 'english': 'English',
    'general_awareness': 'General Awareness',
}

# ---------------------------------------------------------------- exclusions
# A flag is "benign" (record kept) unless it contains one of these markers.
EXCLUDE_MARKERS = [
    ('picture', ['चित्र', 'Figure', 'chitra']),
    ('disputed_key', ['मेल नहीं', 'अंतर', 'पुस्तक उत्तर', 'कोई सही नहीं', 'कोई विकल्प', 'दो सही',
                      'रद्द', 'व्याख्या कहती', 'व्याख्या के अनुसार', 'व्याख्या में', 'छपे ही नहीं',
                      'विवादित', 'disputed', 'कुंजी ('] ),
    ('doubtful', ['संदिग्ध', 'शंका', 'संदेह', 'जाँचना बाकी', 'वेब मिलान बाकी', 'जाँचें', 'अस्पष्ट',
                  'PAGE-BREAK', 'PRINT DEFECT', 'doubt']),
    ('incomplete', ['खाली', 'अधूरा', 'अधूरे', 'दोहराए', 'दो एक जैसे', "दोनों 'MENTAL'", 'नहीं छपी', 'नहीं दिए']),
]


def classify_flag(flag: str | None) -> str | None:
    """Return the exclusion reason for a flag, or None if the flag is benign."""
    if not flag:
        return None
    for reason, words in EXCLUDE_MARKERS:
        for w in words:
            if w in flag:
                return reason
    return None


def blank(s) -> bool:
    return s is None or (isinstance(s, str) and not s.strip())


def other_script(text) -> bool:
    """Tamil/Bengali/Gujarati/… (न देवनागरी, न Latin) — ऐप हिंदी/English में है"""
    if not text:
        return False
    letters = [c for c in text if c.isalpha()]
    if not letters:
        return False
    other = sum(1 for c in letters if 0x0980 <= ord(c) <= 0x0DFF)
    return other / len(letters) > 0.3


def exclusion_reason(q: dict) -> str | None:
    if q.get('answer') is None:
        return 'answer_null'
    if other_script(q.get('q_hi')) or other_script(q.get('q_en')):
        return 'other_language'
    r = classify_flag(q.get('flag'))
    if r:
        return r
    if blank(q.get('q_hi')) and blank(q.get('q_en')):
        return 'empty_text'
    opts = q.get('options_hi') or q.get('options_en')
    if not opts or len(opts) < 2:
        return 'empty_option'
    for key in ('options_hi', 'options_en'):
        o = q.get(key)
        if o and any(blank(x) for x in o):
            return 'empty_option'
    if not isinstance(q['answer'], int) or not (0 <= q['answer'] < len(opts)):
        return 'answer_out_of_range'
    return None


# ---------------------------------------------------------------- helpers
def read_jsonl(path):
    if not os.path.exists(path) or os.path.getsize(path) == 0:
        return []
    with open(path, encoding='utf-8') as f:
        return [json.loads(l) for l in f if l.strip()]


# v0.3.6: सिपाही के कच्चे वन-लाइनर में PDF का पन्ना-footer चिपका था (103 पंक्तियाँ), जैसे
# "… → आयोडीन जीव विज्ञान — प्रश्न-बैंक (छात्र-संस्करण) • पृष्ठ 3 / 41" — दो में उसके बाद अगले पन्ने का
# शीर्षक भी। footer से अंत तक सब हटाते हैं (विषय-नाम समेत)। कच्ची फ़ाइल नहीं बदलती।
PDF_FOOTER = re.compile(
    r'\s*(?:जीव विज्ञान|रसायन विज्ञान|सामान्य ज्ञान|बिहार GK|दैनिक विज्ञान|भौतिकी|इतिहास|भूगोल|राजव्यवस्था|'
    r'अर्थव्यवस्था|गणित|हिंदी|समसामयिकी)?\s*—\s*प्रश्न-बैंक \(छात्र-संस्करण\)\s*•\s*पृष्ठ\s*\d+\s*/\s*\d+.*$', re.S)


def strip_pdf_footer(s):
    return PDF_FOOTER.sub('', s).rstrip() if isinstance(s, str) else s


# बैंक से जुड़ी सामग्री (दरोगा: tools/content_pack/dar_import.py) — content/<exam>/_bank_import/*.jsonl.gz
BANK_IMPORT = '_bank_import'


def read_bank_import(src, name):
    p = f'{src}/{BANK_IMPORT}/{name}.jsonl.gz'
    if not os.path.exists(p):
        return []
    with gzip.open(p, 'rt', encoding='utf-8') as f:
        return [json.loads(l) for l in f if l.strip()]


def apply_bank_en(qs: list, patch: list, rep: dict) -> None:
    """पैक के प्रश्न पर बैंक का English (q_en/options_en) — dar_import.py ने विकल्प+उत्तर मिलाकर ही दिया है।
    यहाँ फिर जाँच: विकल्पों की गिनती वही और प्रश्न में English पहले से न हो।"""
    by_id = {q['id']: q for q in qs}
    n = 0
    for r in patch:
        q = by_id.get(r['id'])
        if not q or q.get('q_en') or len(r.get('options_en') or []) != len(q.get('options_hi') or []):
            continue
        q['q_en'], q['options_en'] = r['q_en'], r['options_en']
        n += 1
    rep['bank_en_patched'] = n


def read_oneliners(src):
    rows = read_jsonl(f'{src}/oneliners.jsonl') + read_bank_import(src, 'oneliners')
    for o in rows:
        for k in ('text_hi', 'text_en'):
            if o.get(k):
                o[k] = strip_pdf_footer(o[k])
    return rows


def write_gz(path, obj):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = json.dumps(obj, ensure_ascii=False, separators=(',', ':')).encode('utf-8')
    with open(path, 'wb') as f:
        # mtime=0 -> reproducible bytes
        with gzip.GzipFile(fileobj=f, mode='wb', compresslevel=9, mtime=0) as g:
            g.write(data)
    return len(data)


def norm(s: str) -> str:
    s = s or ''
    s = re.sub(r'^\s*(अध्याय\s*)?\d+(\.\d+)*\s*[-–—:.]?\s*', '', s)
    s = re.sub(r'\([^)]*\)', '', s)
    s = re.sub(r'[\s\-–—:,।.;&/]+', '', s)
    return s.lower()


def largest_remainder(weights: dict, total: int) -> dict:
    w = {k: float(v) for k, v in weights.items() if v and float(v) > 0}
    s = sum(w.values())
    if s <= 0:
        return {}
    raw = {k: v * total / s for k, v in w.items()}
    out = {k: int(v) for k, v in raw.items()}
    rest = total - sum(out.values())
    for k in sorted(raw, key=lambda k: raw[k] - int(raw[k]), reverse=True)[:rest]:
        out[k] += 1
    return {k: v for k, v in out.items() if v > 0}


def info_ref(info: dict, *path):
    """Return (value, source_url, secondary) for a dotted path in info.json sections."""
    node = info['sections']
    for p in path:
        node = node[p]
    return node.get('value'), node.get('source_url'), bool(node.get('secondary'))


def must_contain(text, *needles):
    t = json.dumps(text, ensure_ascii=False)
    for n in needles:
        if str(n) not in t:
            raise SystemExit(f'info.json drift: expected "{n}" in {t[:200]}')


# ---------------------------------------------------------------- rules from info.json
def written_rules(exam: str, info: dict) -> dict | None:
    """Pattern used for the auto-built daily paper + PYQ exam mode."""
    s = info['sections'].get('written_exam', {})
    if exam == 'sipahi':
        v, url, sec = info_ref(info, 'written_exam', 'pattern')
        must_contain(v, '"questions": 100', '"marks": 100', '2 घंटे')
        nv, nurl, _ = info_ref(info, 'written_exam', 'negative_marking')
        must_contain(nv, 'negative marking का कोई उल्लेख नहीं')
        return dict(questions=100, marks_per_q=1, duration_min=120, negative=0.0,
                    stage_hi='लिखित परीक्षा', stage_en='Written exam',
                    negative_note_hi='विज्ञापन में negative marking का उल्लेख नहीं', negative_note_en='No negative marking mentioned in the notification',
                    source_url=url, negative_source_url=nurl, secondary=sec)
    if exam == 'daroga':
        v, url, sec = info_ref(info, 'written_exam', 'mains_paper2')
        must_contain(v, '"questions": 100', '"marks": 200', '2 घंटे')
        nv, nurl, _ = info_ref(info, 'written_exam', 'negative_marking')
        must_contain(nv, '0.2')
        return dict(questions=100, marks_per_q=2, duration_min=120, negative=0.2,
                    stage_hi='मुख्य परीक्षा पेपर-2 (सामान्य अध्ययन)', stage_en='Mains Paper-2 (General Studies)',
                    negative_note_hi='हर गलत उत्तर पर 0.2 अंक कटेगा', negative_note_en='0.2 mark deducted per wrong answer',
                    source_url=url, negative_source_url=nurl, secondary=sec)
    if exam == 'ntpc':
        v, url, sec = info_ref(info, 'written_exam', 'cbt1')
        must_contain(v, '"questions": 100', '"duration_min": 90', '"marks_each": 1')
        nv, nurl, nsec = info_ref(info, 'written_exam', 'negative_marking')
        must_contain(nv, '1/3')
        return dict(questions=100, marks_per_q=1, duration_min=90, negative=1 / 3,
                    stage_hi='CBT-1', stage_en='CBT-1',
                    negative_note_hi='हर गलत उत्तर पर 1/3 अंक कटेगा', negative_note_en='1/3 mark deducted per wrong answer',
                    source_url=url, negative_source_url=nurl, secondary=sec or nsec)
    if exam == 'sscgd':
        v, url, sec = info_ref(info, 'written_exam', 'pattern')
        must_contain(v, '"questions": 80', '"marks": 160', '"marks_each": 2', '"duration_min": 60')
        nv, nurl, _ = info_ref(info, 'written_exam', 'negative_marking')
        must_contain(nv, '0.25')
        return dict(questions=80, marks_per_q=2, duration_min=60, negative=0.25,
                    stage_hi='कंप्यूटर आधारित परीक्षा (CBE)', stage_en='Computer Based Exam (CBE)',
                    negative_note_hi='हर गलत उत्तर पर 0.25 अंक कटेगा', negative_note_en='0.25 mark deducted per wrong answer',
                    source_url=url, negative_source_url=nurl, secondary=sec)
    return None  # agniveer: no content yet


CATS = ['UR', 'EWS', 'BC', 'EBC', 'SC', 'ST']


def eligibility_rules(exam: str, info: dict) -> list:
    """Machine-checkable rules, every number asserted against info.json text."""
    E = info['sections']['eligibility']
    P = info['sections'].get('physical_standards', {})
    out = []
    if exam == 'sipahi':
        ages = E['age_limits']['value']
        must_contain(ages, '"max": 25', '"max": 27', '"max": 28', '"max": 30', '"min": 18')
        must_contain(E['age_reckoning_dates']['value'], '01.08.2025', '01.08.2023')
        hc = P['height_chest']['value']
        must_contain(hc, '"height_cm": 165', '"height_cm": 160', '"height_cm": 155', '"chest_unexpanded_cm": 81', '"chest_unexpanded_cm": 79', '"min_weight_kg": 48')
        must_contain(E['education']['value'], 'इंटरमीडिएट (10+2)')
        out.append(dict(
            id='sipahi', label_hi='बिहार पुलिस सिपाही (विज्ञापन 01/2025 के नियम)', label_en='Bihar Police Constable (rules of Advt 01/2025)',
            education='12', genders=['M', 'F', 'T'], bihar_reservation=True,
            age=dict(min=18, min_on='2025-08-01', max_on='2023-08-01',
                     max={'M': {'UR': 25, 'EWS': 25, 'BC': 27, 'EBC': 27, 'SC': 30, 'ST': 30},
                          'F': {'UR': 25, 'EWS': 25, 'BC': 28, 'EBC': 28, 'SC': 30, 'ST': 30},
                          'T': {'UR': 30, 'EWS': 30, 'BC': 30, 'EBC': 30, 'SC': 30, 'ST': 30}}),
            height={'M': {'UR': 165, 'EWS': 165, 'BC': 165, 'EBC': 160, 'SC': 160, 'ST': 160},
                    'F': {c: 155 for c in CATS}, 'T': {c: 155 for c in CATS}},
            chest_m={'UR': 81, 'EWS': 81, 'BC': 81, 'EBC': 81, 'SC': 79, 'ST': 79},
            weight_min={'F': 48, 'T': 48},
            notes_hi=['आयु: न्यूनतम 01.08.2025 और अधिकतम 01.08.2023 के अनुसार (पिछला विज्ञापन)। नए विज्ञापन में तिथियाँ बदलेंगी।',
                      'दूसरे राज्य के आरक्षित अभ्यर्थी UR माने जाते हैं।', 'ट्रांसजेंडर: आयु SC/ST जैसी (30), माप महिलाओं जैसे।'],
            notes_en=['Age: minimum as on 01.08.2025, maximum as on 01.08.2023 (last advt). Dates change with a new advt.',
                      'Reserved candidates from other states are treated as UR.', 'Transgender: age like SC/ST (30), measurements like women.'],
            sources=dict(education=E['education']['source_url'], age=E['age_limits']['source_url'], physical=P['height_chest']['source_url']),
            secondary=False))
    elif exam == 'daroga':
        ages = E['age_limits']['value']
        must_contain(ages, '"max": 37', '"max": 40', '"max": 42', '"min": 20')
        must_contain(E['age_reckoning_dates']['value'], '01.08.2025', '01.08.2024')
        must_contain(P['height']['value'], '"height_cm": 165', '"height_cm": 160', '"height_cm": 155')
        must_contain(P['chest_male']['value'], '"unexpanded_cm": 81', '"unexpanded_cm": 79')
        must_contain(E['education']['value'], 'स्नातक')
        out.append(dict(
            id='daroga', label_hi='बिहार दरोगा / SI (विज्ञापन 05/2025 के नियम)', label_en='Bihar Police SI (rules of Advt 05/2025)',
            education='graduate', genders=['M', 'F', 'T'], bihar_reservation=True,
            age=dict(min=20, min_on='2025-08-01', max_on='2024-08-01',
                     max={'M': {'UR': 37, 'EWS': 37, 'BC': 40, 'EBC': 40, 'SC': 42, 'ST': 42},
                          'F': {'UR': 40, 'EWS': 40, 'BC': 40, 'EBC': 40, 'SC': 42, 'ST': 42},
                          'T': {c: 42 for c in CATS}}),
            height={'M': {'UR': 165, 'EWS': 165, 'BC': 165, 'EBC': 160, 'SC': 160, 'ST': 160},
                    'F': {c: 155 for c in CATS}, 'T': {c: 155 for c in CATS}},
            chest_m={'UR': 81, 'EWS': 81, 'BC': 81, 'EBC': 81, 'SC': 79, 'ST': 79},
            weight_min={'F': 48, 'T': 48},
            notes_hi=['आयु: न्यूनतम 01.08.2025 और अधिकतम 01.08.2024 के अनुसार। EWS के लिए अलग आयु-छूट का उल्लेख नहीं (UR जैसी मानी)।',
                      'दूसरे राज्य के आरक्षित अभ्यर्थी UR माने जाते हैं।'],
            notes_en=['Age: minimum as on 01.08.2025, maximum as on 01.08.2024. No separate EWS relaxation listed (treated like UR).',
                      'Reserved candidates from other states are treated as UR.'],
            sources=dict(education=E['education']['source_url'], age=E['age_limits']['source_url'], physical=P['height']['source_url']),
            secondary=False))
    elif exam == 'ntpc':
        must_contain(E['graduate_age']['value'], '18–33', '01.01.2027')
        must_contain(E['undergraduate_age']['value'], '18–30', '01.01.2027')
        must_contain(E['age_relaxation']['value'], 'SC/ST', '5 वर्ष', 'OBC-NCL', '3 वर्ष')
        relax = {'UR': 0, 'EWS': 0, 'BC': 3, 'EBC': 3, 'SC': 5, 'ST': 5}
        common_notes_hi = ['OBC छूट केवल केंद्रीय OBC-NCL सूची वालों को (बिहार की BC/EBC सूची से अलग हो सकती है)।', 'स्रोत: अधिसूचना की प्रति (secondary) — RRB साइट से मिलान बाकी।']
        common_notes_en = ['OBC relaxation only for the central OBC-NCL list (may differ from Bihar BC/EBC).', 'Source: copy of the notice (secondary) — not yet matched with the RRB site.']
        out.append(dict(id='ntpc_grad', label_hi='RRB NTPC स्नातक (CEN 06/2026)', label_en='RRB NTPC Graduate (CEN 06/2026)',
                        education='graduate', genders=['M', 'F', 'T'], bihar_reservation=False,
                        age=dict(min=18, min_on='2027-01-01', max_on='2027-01-01', max_base=33, relax=relax),
                        notes_hi=common_notes_hi, notes_en=common_notes_en,
                        sources=dict(education=E['graduate_education']['source_url'], age=E['graduate_age']['source_url']),
                        secondary=True))
        out.append(dict(id='ntpc_ug', label_hi='RRB NTPC 12वीं स्तर (CEN 07/2026)', label_en='RRB NTPC Undergraduate (CEN 07/2026)',
                        education='12', genders=['M', 'F', 'T'], bihar_reservation=False,
                        age=dict(min=18, min_on='2027-01-01', max_on='2027-01-01', max_base=30, relax=relax),
                        notes_hi=common_notes_hi + ['12वीं में 50% अंक ज़रूरी (SC/ST व 12वीं से ऊँची योग्यता वालों को छूट) — यह ऐप अंक नहीं जाँचता।'],
                        notes_en=common_notes_en + ['50% marks in 12th required (relaxed for SC/ST and higher qualification) — the app does not check marks.'],
                        sources=dict(education=E['undergraduate_education']['source_url'], age=E['undergraduate_age']['source_url']),
                        secondary=True))
    elif exam == 'sscgd':
        must_contain(E['age']['value'], '18–23', '01.01.2026')
        must_contain(E['age_relaxation']['value'], 'SC/ST', '5 वर्ष', 'OBC', '3 वर्ष')
        must_contain(E['education']['value'], 'मैट्रिक/10वीं')
        must_contain(P['height']['value'], '"height_cm": 170', '"height_cm": 157', '"male_cm": 162.5', '"female_cm": 150.0')
        must_contain(P['chest_male']['value'], '"unexpanded_cm": 80', '"unexpanded_cm": 76')
        out.append(dict(id='sscgd', label_hi='SSC GD कांस्टेबल (परीक्षा 2026 के नियम)', label_en='SSC GD Constable (rules of exam 2026)',
                        education='10', genders=['M', 'F'], bihar_reservation=False,
                        age=dict(min=18, min_on='2026-01-01', max_on='2026-01-01', max_base=23,
                                 relax={'UR': 0, 'EWS': 0, 'BC': 3, 'EBC': 3, 'SC': 5, 'ST': 5}),
                        height={'M': {'UR': 170, 'EWS': 170, 'BC': 170, 'EBC': 170, 'SC': 170, 'ST': 162.5},
                                'F': {'UR': 157, 'EWS': 157, 'BC': 157, 'EBC': 157, 'SC': 157, 'ST': 150.0}},
                        chest_m={'UR': 80, 'EWS': 80, 'BC': 80, 'EBC': 80, 'SC': 80, 'ST': 76},
                        notes_hi=['बिहार के लिए सामान्य ऊँचाई (पुरुष 170, महिला 157 से.मी.); ST को छूट।', 'OBC छूट केवल केंद्रीय OBC सूची वालों को।'],
                        notes_en=['General height applies for Bihar (men 170, women 157 cm); ST relaxed.', 'OBC relaxation only for the central OBC list.'],
                        sources=dict(education=E['education']['source_url'], age=E['age']['source_url'], physical=P['height']['source_url']),
                        secondary=False))
    elif exam == 'agniveer':
        must_contain(E['age']['value'], '01 जुलाई 2005', '01 जुलाई 2009')
        must_contain(E['education_gd']['value'], '10वीं', '45%')
        must_contain(E['marital_status']['value'], 'अविवाहित पुरुष')
        bh = P['bihar_region']
        must_contain(bh['value'], '169', '77')
        out.append(dict(id='agniveer', label_hi='सेना अग्निवीर GD (भर्ती वर्ष 2027 के नियम)', label_en='Army Agniveer GD (recruitment year 2027)',
                        education='10', genders=['M'], unmarried_only=True, bihar_reservation=False,
                        age=dict(dob_from='2005-07-01', dob_to='2009-07-01'),
                        height={'M': {c: 169 for c in CATS}}, chest_m={c: 77 for c in CATS},
                        weight_min={'M': 50},
                        notes_hi=['10वीं में कुल 45% और हर विषय में 33% ज़रूरी — यह ऐप अंक नहीं जाँचता।', 'केवल अविवाहित पुरुष।',
                                  'बिहार (पूर्वी मैदानी क्षेत्र) की ऊँचाई 169 से.मी. — यह आँकड़ा दूसरे स्रोत से है; बिहार की सेना-भर्ती अधिसूचना से पुष्टि करें।'],
                        notes_en=['10th with 45% aggregate and 33% in each subject — the app does not check marks.', 'Unmarried men only.',
                                  'Bihar (Eastern Plains) height 169 cm — secondary source, not confirmed from a Bihar ARO notice.'],
                        sources=dict(education=E['education_gd']['source_url'], age=E['age']['source_url'], physical=bh['source_url']),
                        secondary=False, physical_secondary=True))
    return out


# ---------------------------------------------------------------- topic matching (sipahi)
class TopicMatcher:
    def __init__(self, exam: str, manifest: dict):
        self.by_subject = defaultdict(list)     # subject -> [(topic_id, chapter_id, names...)]
        self.ids = {}
        self.chapters = defaultdict(dict)       # subject -> chapter_no -> chapter_id
        idx_path = f'{SRC}/{exam}/topic_index.csv'
        rows = list(csv.DictReader(open(idx_path, encoding='utf-8'))) if os.path.exists(idx_path) else []
        aliases = {r.get('topic_id'): [a.strip() for a in (r.get('aliases') or '').split(';') if a.strip()] for r in rows}
        for s in manifest['subjects']:
            for ci, c in enumerate(s.get('chapters', []), 1):
                m = re.search(r'-(\d+)$', c['id'])
                if m:
                    self.chapters[s['id']][int(m.group(1))] = c['id']
                for t in c.get('topics', []):
                    names = [t['name_hi']] + aliases.get(t['id'], [])
                    if t.get('name_en'):
                        names.append(t['name_en'])
                    self.by_subject[s['id']].append((t['id'], c['id'], [norm(n) for n in names if n]))
                    self.ids[t['id']] = c['id']
        self.chapter_names = {}
        self.chapter_tokens = {}
        self.topic_tokens = {}
        for s in manifest['subjects']:
            for c in s.get('chapters', []):
                self.chapter_names[(s['id'], norm(c['name_hi']))] = c['id']
                self.chapter_tokens[c['id']] = self.tokens(c['name_hi'])
                for t in c.get('topics', []):
                    tt = self.tokens(t['name_hi'])
                    for a in aliases.get(t['id'], []):
                        tt |= self.tokens(a)
                    self.topic_tokens[t['id']] = tt

    STOP = {'और', 'एवं', 'तथा', 'शब्द', 'का', 'की', 'के', 'में', 'से', 'व', 'the', 'and', 'of'}
    # Old 28-chapter PRAHAR Polity series -> manifest topic (mapping documented in
    # content/sipahi/REPORT_notes.md for the same series' one-liners).
    OLD_POLITY = {1: 'polity-1-2', 5: 'polity-1-1', 6: 'polity-1-4', 7: 'polity-1-3', 8: 'polity-1-6',
                  19: 'polity-3-5', 21: 'polity-4-4', 25: 'polity-1-5'}

    @classmethod
    def tokens(cls, s: str) -> set:
        s = re.sub(r'^\s*(अध्याय\s*)?\d+(\.\d+)*\s*[-–—:.]?\s*', '', s or '')
        s = re.sub(r'\([^)]*\)', ' ', s)
        return {t for t in re.split(r'[\s\-–—:,।.;&/]+', s.lower()) if t and t not in cls.STOP}

    def match(self, subject: str, q: dict) -> tuple[str | None, str | None, str]:
        """Return (chapter_id, topic_id, method)."""
        if q.get('topic') and q['topic'] in self.ids:
            return self.ids[q['topic']], q['topic'], 'given'
        if q.get('chapter') and q['chapter'] in set(self.ids.values()) | set(self.chapter_names.values()):
            return q['chapter'], None, 'given_chapter'
        cands = self.by_subject.get(subject, [])
        tname = q.get('topic_name_hi') or ''
        cname = q.get('chapter_name_hi') or ''
        # 0) old Polity series (chapter number of the old series)
        if 'पुरानी 28' in (q.get('series') or ''):
            mo = re.match(r'^\s*अध्याय\s*(\d+)(\s*भाग\s*(\d+))?', cname)
            if mo:
                n = int(mo.group(1))
                tid = 'polity-1-5' if (n == 28 and mo.group(3) == '6') else self.OLD_POLITY.get(n)
                if tid in self.ids:
                    return self.ids[tid], tid, 'old_series'
            return None, None, 'none'
        # 1) "N.M name" numbering == topic id <subject>-N-M (quiz files share the notes numbering)
        m = re.match(r'^\s*(\d+)\.(\d+)\b', tname)
        if m:
            tid = f'{subject}-{m.group(1)}-{m.group(2)}'
            if tid in self.ids:
                return self.ids[tid], tid, 'number'
        # 2) exact normalised name / alias
        n = norm(tname)
        if n:
            for tid, cid, names in cands:
                if n in names:
                    return cid, tid, 'name'
            # 3) fuzzy within subject (high threshold to avoid wrong tags)
            best, best_r = None, 0.0
            for tid, cid, names in cands:
                for nm in names:
                    r = difflib.SequenceMatcher(None, n, nm).ratio()
                    if r > best_r:
                        best, best_r = (cid, tid), r
            if best and best_r >= 0.88:
                return best[0], best[1], 'fuzzy'
        # 4) chapter given as "अध्याय N - …"
        mc = re.match(r'^\s*अध्याय\s*(\d+)', cname)
        if mc and int(mc.group(1)) in self.chapters.get(subject, {}):
            return self.chapters[subject][int(mc.group(1))], None, 'chapter'
        cid = self.chapter_names.get((subject, norm(cname)))
        if cid:
            return cid, None, 'chapter'
        # 5) bank-style names ("भौतिकी – प्रकाश", "संधि"): token containment, chapter first
        bank_style = bool(re.search(r'\s[–—]\s', tname))
        core = re.sub(r'^[^–—]+[–—]\s*', '', tname) if bank_style else tname
        qt = self.tokens(core)
        if qt:
            sub_ch = [c for (sj, _), c in self.chapter_names.items() if sj == subject]
            full = [c for c in sub_ch if qt <= self.chapter_tokens.get(c, set())]
            if len(full) == 1:
                return full[0], None, 'chapter_tokens'
            if bank_style:
                scored = sorted(((len(qt & self.chapter_tokens.get(c, set())), c) for c in sub_ch), reverse=True)
                if scored and scored[0][0] >= max(1, len(qt) / 2) and (len(scored) == 1 or scored[1][0] < scored[0][0]):
                    return scored[0][1], None, 'chapter_tokens'
            else:
                hits = [(tid, cid) for tid, cid, _ in cands if qt <= self.topic_tokens.get(tid, set())]
                chs = {c for _, c in hits}
                if len(hits) == 1:
                    return hits[0][1], hits[0][0], 'tokens'
                if len(chs) == 1:
                    return chs.pop(), None, 'chapter_tokens'
        return None, None, 'none'


# ---------------------------------------------------------------- record compaction
def compact_q(q: dict, subject: str, chapter, topic) -> dict:
    r = OrderedDict()
    r['id'] = q['id']
    r['s'] = subject
    if chapter:
        r['c'] = chapter
    if topic:
        r['t'] = topic
    if q.get('type') and q['type'] != 'mcq':
        r['ty'] = q['type']
    if not blank(q.get('q_hi')):
        r['q'] = q['q_hi'].strip()
    if not blank(q.get('q_en')) and q.get('q_en') != q.get('q_hi'):
        r['qe'] = q['q_en'].strip()
    if q.get('options_hi'):
        r['o'] = [x.strip() for x in q['options_hi']]
    if q.get('options_en') and q.get('options_en') != q.get('options_hi'):
        r['oe'] = [x.strip() for x in q['options_en']]
    r['a'] = q['answer']
    if not blank(q.get('exp_hi')):
        r['x'] = q['exp_hi'].strip()
    if not blank(q.get('exp_en')):
        r['xe'] = q['exp_en'].strip()
    r['or'] = q.get('origin') or 'bank'
    pyq = q.get('pyq') or {}
    if pyq.get('year'):
        r['y'] = pyq['year']
        label = ' '.join(str(x) for x in [pyq.get('exam_name'), pyq.get('date') or pyq.get('year')] if x)
        if label:
            r['pl'] = label
    if q.get('difficulty'):
        r['d'] = q['difficulty']
    src = q.get('source') or {}
    if isinstance(src, dict) and src.get('url'):
        r['src'] = src['url']
    return r


def compact_ol(o: dict, subject: str) -> dict:
    r = OrderedDict(id=o['id'], s=subject)
    if o.get('chapter'):
        r['c'] = o['chapter']
    if o.get('topic'):
        r['t'] = o['topic']
    r['x'] = o['text_hi'].strip()
    if not blank(o.get('text_en')):
        r['xe'] = o['text_en'].strip()
    if o.get('tier'):
        r['tier'] = {'very_important': 3, 'important': 2, 'normal': 1}.get(o['tier'], 0)
    return r


def parse_note(path: str) -> dict:
    raw = open(path, encoding='utf-8').read()
    meta, body = {}, raw
    m = re.match(r'^---\n(.*?)\n---\n', raw, re.S)
    if m:
        for line in m.group(1).splitlines():
            if ':' in line:
                k, v = line.split(':', 1)
                meta[k.strip()] = v.split('#')[0].strip() if k.strip() == 'kind' else v.strip()
        body = raw[m.end():]
    return dict(topic=meta.get('topic'), title=meta.get('title'), kind=meta.get('kind', 'alfa'),
                source=meta.get('source'), md=body.strip())


# ---------------------------------------------------------------- build one exam
def build_exam(exam: str, report: dict):
    src = f'{SRC}/{exam}'
    dst = f'{DST}/{exam}'
    if os.path.isdir(dst):
        shutil.rmtree(dst)
    os.makedirs(dst, exist_ok=True)
    rep = report.setdefault(exam, {})
    alias = SUBJECT_ALIAS.get(exam, {})
    sub = lambda s: alias.get(s, s)  # noqa: E731

    info = json.load(open(f'{src}/info.json', encoding='utf-8'))
    rules = dict(written=written_rules(exam, info), eligibility=eligibility_rules(exam, info))
    info_out = dict(info)
    info_out['rules'] = rules
    write_gz(f'{dst}/info.json.gz', info_out)

    if not os.path.exists(f'{src}/manifest.json'):
        rep['status'] = 'no_content'
        write_gz(f'{dst}/manifest.json.gz', dict(exam=exam, available=False, subjects=[]))
        return dict(exam=exam, name_hi=info['name_hi'], name_en=info['name_en'], available=False)

    manifest = json.load(open(f'{src}/manifest.json', encoding='utf-8'))
    for s in manifest['subjects']:
        s['id'] = sub(s['id'])
    matcher = TopicMatcher(exam, manifest)
    links = topic_links.load(exam) if topic_links.ENABLED else {}

    # ---- questions
    ov = load_overrides()
    qs_raw = read_jsonl(f'{src}/questions.jsonl')
    apply_bank_en(qs_raw, read_bank_import(src, 'en_patch'), rep)
    bank_q = read_bank_import(src, 'questions')
    qs_raw = qs_raw + bank_q
    rep['bank_questions_in'] = len(bank_q)
    apply_enrich(exam, qs_raw, (ov.get('web_import') or {}).get('enrich_patch'), rep)
    override_ex = {x['id']: x['reason'] for x in ov.get('exclude', []) if x.get('exam') == exam}
    mf_clear, mf_exclude, mf_ts = apply_match_fix(exam, qs_raw, rep)
    override_ex.update(mf_exclude)
    # content/_repair: स्रोत में ही दोष (कथन/सूची/तालिका ग़ायब, कूट बिना आधार) — "कम" गंभीरता वाले रखें
    rp = f'{SRC}/_repair/{exam}/flags.jsonl'
    if os.path.exists(rp):
        defects = [r for r in read_jsonl(rp) if str(r.get('severity')).strip() not in ('कम', 'low')]
        for r in defects:
            override_ex.setdefault(r['id'], 'source_defect')
        rep['source_defect_flagged'] = sorted(r['id'] for r in defects)
    extras = web_extras(exam, ov, rep)
    qs_raw = qs_raw + extras
    fidx = build_fact_index(exam, src, manifest, sub, qs_raw)
    diagrams = load_diagrams()
    generic_kw = generic_keywords(diagrams, qs_raw) if diagrams else set()
    rep['diagram_generic_keywords'] = sorted(generic_kw)
    rep['topic_links'] = topic_links.STATS.get(exam, {})  # Counter — लूप में भरता है
    fact_hist = Counter()
    img_count = 0
    excluded = Counter()
    excluded_ids = set()
    tags = load_tags(exam)
    if not tags:
        rep['tags_missing'] = True
    tag_fallback = 0
    qtc_topic, qtc_chap, qtc_subj, qtc_exam = defaultdict(dict), defaultdict(dict), defaultdict(dict), {}
    pyc_topic, pyc_subj = defaultdict(dict), defaultdict(dict)  # सिर्फ़ PYQ (PYQ-अभ्यास के फ़िल्टर-गिनती)
    match_stats = Counter()
    kept_flags = Counter()
    by_subject = defaultdict(list)
    q_by_id = {}
    for q in qs_raw:
        reason = override_ex.get(q['id']) or exclusion_reason(q)
        if not reason and q['id'] not in mf_clear and 'match_list_missing' in ((tags.get(q['id']) or {}).get('signals') or []):
            reason = 'match_list_missing'  # सूची-I/II का पाठ ही नहीं — उत्तर असंभव
        if reason:
            excluded[reason] += 1
            excluded_ids.add(q['id'])
            continue
        if q.get('flag'):
            kept_flags[re.sub(r'\d+', '#', q['flag'])[:60]] += 1
        s = sub(q['subject'])
        cid, tid, how = matcher.match(s, q)
        cid, tid, how = topic_links.apply(links, q['id'], s, cid, tid, how, matcher.ids)
        match_stats[how] += 1
        rec = compact_q(q, s, cid, tid)
        qt, df, tagged = tag_for(q, tags)
        tag_fallback += 0 if tagged else 1
        if qt != 'simple':
            rec['qt'] = qt
        if qt == 'match':
            add_match_layout(exam, rec)
        if q['id'] in mf_ts:
            # समसामयिक जोड़ियाँ (2025–26): "आसान" स्तर में नहीं, और "तारीख़ जाँचें" नोट
            df = max(df, 2)
            rec['ts'] = 1
        rec['df'] = df
        for acc in ([qtc_topic[tid]] if tid else []) + ([qtc_chap[cid]] if cid else []) + [qtc_subj[s], qtc_exam]:
            qtc_add(acc, qt, df)
        if rec.get('or') == 'pyq':
            for acc in ([pyc_topic[tid]] if tid else []) + [pyc_subj[s]]:
                qtc_add(acc, qt, df)
        opts = q.get('options_hi') or q.get('options_en') or []
        ans = opts[q['answer']] if 0 <= q['answer'] < len(opts) else ''
        qtext = q.get('q_hi') or q.get('q_en') or ''
        picked = fidx.pick(qtext, ans, q.get('exp_hi') or q.get('exp_en') or '', tid, cid) if factlib.wants_facts(s, ans) else []
        if picked:
            rec['f'] = [f.text for f in picked]
            if any(f.text_en for f in picked):
                rec['fe'] = [f.text_en for f in picked]
        fact_hist[min(len(picked), 2)] += 1
        if picked:
            FACT_SAMPLES.append((exam, rec, qtext, ans))
        if diagrams:
            # सिर्फ़ प्रश्न + सही विकल्प + व्याख्या: ग़लत विकल्पों के अंग-नाम (वृक्क, कान…) से ग़लत चित्र न जुड़े
            dg = diagram_for(diagrams, exam, rec, ' '.join([qtext, ans, q.get('exp_hi') or '']), generic_kw)
            if dg:
                rec['img'] = dg
                img_count += 1
        by_subject[s].append(rec)
        q_by_id[q['id']] = rec
    rep['web_added'] = sum(1 for q in extras if q['id'] in q_by_id)
    rep['override_excluded'] = sorted(i for i in override_ex if i in excluded_ids)
    rep['facts'] = {'0': fact_hist[0], '1': fact_hist[1], '>=2': fact_hist[2],
                    'pct_ge2': round(100 * fact_hist[2] / max(sum(fact_hist.values()), 1), 1)}
    rep['images_attached'] = img_count
    rep['questions_in'] = len(qs_raw)
    rep['questions_kept'] = len(q_by_id)
    rep['questions_excluded'] = dict(excluded)
    rep['match_list_missing_excluded'] = excluded.get('match_list_missing', 0)
    rep['tags_fallback'] = tag_fallback
    rep['qtype_x_level'] = qtc_exam
    rep['topic_match'] = dict(match_stats)
    rep['kept_with_benign_flag'] = dict(kept_flags.most_common())

    # ---- one-liners
    ol_by_subject = defaultdict(list)
    ol_fact_hist = Counter()
    for o in read_oneliners(src):
        if blank(o.get('text_hi')):
            continue
        s = sub(o['subject'])
        rec = compact_ol(o, s)
        # v0.3.1: वन-लाइनर छूने पर "जुड़े तथ्य" — उसी टॉपिक के वन-लाइनर/नोट्स से, सख़्त नियम
        # (उत्तर के मुख्य शब्द तथ्य में ज़रूर हों); कोई तथ्य गढ़ा नहीं जाता, न मिले तो कुछ नहीं।
        picked = ol_facts(fidx, o) if o.get('subject') not in factlib.NO_FACT_SUBJECTS else []
        if picked:
            rec['f'] = [f.text for f in picked]
            if any(f.text_en for f in picked):
                rec['fe'] = [f.text_en for f in picked]
            OL_FACT_SAMPLES.append((exam, rec['x'], rec['f']))
        ol_fact_hist[min(len(picked), 2)] += 1
        ol_by_subject[s].append(rec)
    rep['oneliners'] = sum(len(v) for v in ol_by_subject.values())
    rep['ol_facts'] = {'0': ol_fact_hist[0], '1': ol_fact_hist[1], '>=2': ol_fact_hist[2]}

    # ---- notes
    notes = {}
    for p in sorted(glob.glob(f'{src}/notes/*.md')):
        n = parse_note(p)
        tid = n['topic'] or os.path.basename(p)[:-3]
        notes[tid] = n
        write_gz(f'{dst}/notes/{tid}.json.gz', n)
    rep['notes'] = len(notes)

    # ---- topic order + counts
    topic_order = {}
    chapter_order = {}
    for s in manifest['subjects']:
        for ci, c in enumerate(s.get('chapters', [])):
            chapter_order[c['id']] = ci
            for ti, t in enumerate(c.get('topics', [])):
                topic_order[t['id']] = (ci, ti)

    # ---- question parts per subject (sorted so a topic's questions are contiguous)
    topic_parts = defaultdict(set)
    topic_q = Counter()
    chapter_q = Counter()
    subject_parts = {}
    subj_loose = Counter()
    for s, recs in by_subject.items():
        recs.sort(key=lambda r: (topic_order.get(r.get('t'), (chapter_order.get(r.get('c'), 999), 999)), r['id']))
        parts = [recs[i:i + PART_SIZE] for i in range(0, len(recs), PART_SIZE)]
        subject_parts[s] = len(parts)
        for n, part in enumerate(parts):
            write_gz(f'{dst}/q/{s}/{n}.json.gz', part)
            for r in part:
                if r.get('t'):
                    topic_parts[r['t']].add(n)
                    topic_q[r['t']] += 1
                if r.get('c'):
                    chapter_q[r['c']] += 1
                if not r.get('t'):
                    subj_loose[s] += 1

    ol_topic = Counter()
    for s, recs in ol_by_subject.items():
        recs.sort(key=lambda r: (topic_order.get(r.get('t'), (chapter_order.get(r.get('c'), 999), 999)), r['id']))
        write_gz(f'{dst}/ol/{s}.json.gz', recs)
        for r in recs:
            if r.get('t'):
                ol_topic[r['t']] += 1

    # ---- "परीक्षा के लिए ज़रूरी": PYQ आवृत्ति (हमारे बैंक के origin=pyq) — पिछले 5 साल ×2
    years = [r.get('y') for recs in by_subject.values() for r in recs if r.get('or') == 'pyq' and r.get('y')]
    recent_from = (max(years) - 4) if years else 0
    rec_topic, rec_chap, rec_basis, pyq_topic, pyq_chap, pyq_recent = {}, {}, {}, Counter(), Counter(), Counter()
    for s_id, recs in by_subject.items():
        tcount, ccount, tw, cw = Counter(), Counter(), Counter(), Counter()
        n_pyq = n_topic = 0
        for r in recs:
            if r.get('or') != 'pyq':
                continue
            n_pyq += 1
            w = 2 if (r.get('y') or 0) >= recent_from else 1
            if r.get('t'):
                n_topic += 1
                tcount[r['t']] += 1
                tw[r['t']] += w
                if w == 2:
                    pyq_recent[r['t']] += 1
            if r.get('c'):
                ccount[r['c']] += 1
                cw[r['c']] += w
        pyq_topic.update(tcount)
        pyq_chap.update(ccount)
        if n_pyq == 0:
            rec_basis[s_id] = 'none'
        elif n_topic >= 0.5 * n_pyq:
            rec_basis[s_id] = 'topic'
            rec_topic.update(pyq_recommend({k: (tcount[k], tw[k]) for k in tcount}, n_topic))
        elif ccount:
            rec_basis[s_id] = 'chapter'  # टॉपिक-टैगिंग कमज़ोर — अध्याय-स्तर
            rec_chap.update(pyq_recommend({k: (ccount[k], cw[k]) for k in ccount}, sum(ccount.values())))
        else:
            rec_basis[s_id] = 'none'
    rep['recommend_basis'] = rec_basis
    rep['recommended_topics'] = len(rec_topic)
    rep['recommended_chapters'] = len(rec_chap)
    rep['pyq_recent_from'] = recent_from

    # ---- manifest out
    subjects_out = []
    all_subject_ids = [s['id'] for s in manifest['subjects']]
    for s in manifest['subjects']:
        chapters_out = []
        for ci, c in enumerate(s.get('chapters', [])):
            topics_out = []
            for t in c.get('topics', []):
                tid = t['id']
                tq, tol, tn = topic_q.get(tid, 0), ol_topic.get(tid, 0), tid in notes
                if not (tq or tol or tn):
                    continue
                to = dict(id=tid, hi=t['name_hi'], en=t.get('name_en'),
                          notes=tn, ol=tol, q=tq, parts=sorted(topic_parts.get(tid, [])))
                if qtc_topic.get(tid):
                    to['qtc'] = qtc_topic[tid]
                if pyc_topic.get(tid):
                    to['pyc'] = pyc_topic[tid]
                if pyq_topic.get(tid):
                    to['pyq'] = pyq_topic[tid]
                    to['pyq5'] = pyq_recent.get(tid, 0)
                if tid in rec_topic:
                    to['rec'] = rec_topic[tid]  # क्रम (1 = सबसे ज़्यादा)
                topics_out.append(to)
            if not topics_out and not chapter_q.get(c['id']):
                continue
            co = dict(id=c['id'], hi=c['name_hi'], en=c.get('name_en'),
                      pro=len(chapters_out) >= FREE_CHAPTERS, q=chapter_q.get(c['id'], 0),
                      topics=topics_out)
            if qtc_chap.get(c['id']):
                co['qtc'] = qtc_chap[c['id']]
            if pyq_chap.get(c['id']):
                co['pyq'] = pyq_chap[c['id']]
            if c['id'] in rec_chap:
                co['rec'] = rec_chap[c['id']]
            chapters_out.append(co)
        nq = len(by_subject.get(s['id'], []))
        nol = len(ol_by_subject.get(s['id'], []))
        if not (nq or nol or chapters_out):
            continue
        subjects_out.append(dict(id=s['id'], hi=s['name_hi'], en=s.get('name_en') or SUBJECT_EN.get(s['id'], s['id']),
                                 q=nq, ol=nol, parts=subject_parts.get(s['id'], 0), loose=subj_loose.get(s['id'], 0),
                                 chapters=chapters_out, qtc=qtc_subj.get(s['id'], {}), pyc=pyc_subj.get(s['id'], {}),
                                 rec_basis=rec_basis.get(s['id'], 'none')))
    # subjects present in questions but missing from the manifest
    for s in by_subject:
        if s not in all_subject_ids:
            subjects_out.append(dict(id=s, hi=s, en=SUBJECT_EN.get(s, s), q=len(by_subject[s]), ol=0,
                                     parts=subject_parts[s], loose=subj_loose[s], chapters=[],
                                     qtc=qtc_subj.get(s, {}), pyc=pyc_subj.get(s, {}), rec_basis=rec_basis.get(s, 'none')))
            rep.setdefault('warnings', []).append(f'subject {s} not in manifest')

    # ---- mocks
    mocks_index = []
    mock_drop = Counter()
    for p in sorted(glob.glob(f'{src}/mocks/*.json')):
        m = json.load(open(p, encoding='utf-8'))
        ids = m.get('question_ids', [])
        recs = [q_by_id[i] for i in ids if i in q_by_id]
        dropped = len(ids) - len(recs)
        mock_drop['dropped'] += dropped
        if len(recs) < 10:
            mock_drop['mocks_skipped'] += 1
            continue
        kind = m.get('kind') or ('pyq_paper' if '-pyq-' in m['id'] else 'prahar_mock')
        w = rules['written'] or {}
        mk = m.get('marking') or {}
        if kind == 'prahar_mock' and mk.get('correct') is not None:
            marking = dict(correct=mk['correct'], wrong=abs(mk.get('wrong') or 0), basis='mock_file', note=mk.get('note'))
        else:
            marking = dict(correct=w.get('marks_per_q', 1), wrong=round(w.get('negative', 0), 4),
                           basis='info_json', note=w.get('negative_note_hi'))
        # असली पेपर का आकार: स्रोत का total_q अधूरे स्रोत में छोटा हो सकता है (CSBC 09-12-2012: 14) — परीक्षा-नियम का आकार भी देखें
        orig_total = max(m.get('total_q') or len(ids), int(w.get('questions') or 0))
        if len(recs) < 0.8 * orig_total:  # 80% से कम बचे तो "पूरा पेपर" नहीं (ऐप भी यही नियम लगाता है)
            mock_drop['mocks_skipped'] += 1
            continue
        orig_dur = m.get('duration_min') or (w.get('duration_min') if w else None) or 120
        dur = max(1, -(-orig_dur * len(recs) // max(orig_total, 1)))  # ceil, prorated to kept questions
        meta = dict(id=m['id'], kind=kind, hi=m.get('title_hi') or m['id'], en=m.get('title_en'),
                    year=m.get('year'), date=m.get('date'), n=len(recs), total_q=orig_total, dropped=dropped,
                    duration_min=dur, orig_duration_min=orig_dur, marking=marking,
                    complete=(m.get('complete') is not False) and dropped == 0,
                    source=(m.get('source') or {}).get('name') if isinstance(m.get('source'), dict) else m.get('source'))
        for mn in ov.get('mock_notes', []):
            if mn.get('exam') == exam and m['id'] in mn.get('ids', []):
                meta['note_hi'], meta['note_en'] = mn.get('note_hi'), mn.get('note_en')
        mocks_index.append(meta)
        write_gz(f'{dst}/mocks/{m["id"]}.json.gz', dict(meta, questions=recs))
    # newest PYQ first, PRAHAR mocks in number order first
    mocks_index.sort(key=lambda x: (0 if x['kind'] == 'prahar_mock' else 1, x['id'] if x['kind'] == 'prahar_mock' else '', -(x.get('year') or 0), x['id']))
    write_gz(f'{dst}/mocks/index.json.gz', mocks_index)
    rep['mocks'] = len(mocks_index)
    rep['mock_questions_dropped'] = dict(mock_drop)

    # ---- blueprint
    bp_path = f'{src}/blueprint.json'
    w = rules['written']
    if os.path.exists(bp_path):
        bp = json.load(open(bp_path, encoding='utf-8'))
        weights = {sub(k): v for k, v in bp['subjects'].items()}
        basis = bp.get('basis')
        bsrc = bp.get('source')
    elif exam == 'sscgd':
        v, url, _ = info_ref(info, 'written_exam', 'pattern')
        must_contain(v, 'Part-A General Intelligence', 'Part-D English/Hindi', '20 प्रश्न')
        weights = {'reasoning': 20, 'general_awareness': 20, 'maths': 20, 'hindi': 20}
        basis = 'info.json written_exam.pattern: 4 भाग × 20 प्रश्न (भाग-D अंग्रेज़ी या हिंदी — ऐप भाषा के अनुसार)'
        bsrc = url
    else:
        weights, basis, bsrc = {}, None, None
    available = {s: len(v) for s, v in by_subject.items()}
    weights = {k: v for k, v in weights.items() if available.get(k)}
    counts = largest_remainder(weights, w['questions']) if (w and weights) else {}
    blueprint = dict(exam=exam, total_q=w['questions'] if w else 0, duration_min=w['duration_min'] if w else 0,
                     marks_per_q=w['marks_per_q'] if w else 1, negative=w['negative'] if w else 0,
                     weights=weights, counts=counts, basis=basis, source=bsrc,
                     part_d={'hi': 'hindi', 'en': 'english'} if exam == 'sscgd' else None)
    write_gz(f'{dst}/blueprint.json.gz', blueprint)
    rep['blueprint_counts'] = counts

    man_out = dict(exam=exam, available=True, updated=manifest.get('updated'),
                   stars={'1': 'notes', '2': 'oneliners', '3': 'quiz80'}, free_chapters=FREE_CHAPTERS,
                   counts=dict(q=len(q_by_id), ol=rep['oneliners'], notes=len(notes), mocks=len(mocks_index)),
                   qtc=qtc_exam, pyq_recent_from=recent_from, subjects=subjects_out)
    # blueprint के विषय-भार (पढ़ाई टैब में विषय-क्रम/"ज़रूरी" के लिए)
    for so in subjects_out:
        if counts.get(so['id']):
            so['bp'] = counts[so['id']]
    write_gz(f'{dst}/manifest.json.gz', man_out)
    return dict(exam=exam, name_hi=info['name_hi'], name_en=info['name_en'], available=True,
                counts=man_out['counts'])


def bundle_diagrams():
    d = f'{DST}/diagrams'
    if os.path.isdir(d):
        shutil.rmtree(d)
    ds = load_diagrams()
    if not ds:
        return
    os.makedirs(d, exist_ok=True)
    for x in ds:
        shutil.copy(x['src_path'], f"{d}/{x['file']}")
    write_gz(f'{d}/index.json.gz', [{k: x[k] for k in ('id', 'file', 'caption_hi', 'caption_en', 'source', 'licence')} for x in ds])


ESSENTIALS = f'{ROOT}/content/essentials'
# पढ़ाई टैब में किट-क्रम (निदेशक): Maths, Reasoning, English, हिंदी, Science, Polity, History, Bihar GK, Computer, GK, Geography
KIT_ORDER = ['maths', 'reasoning', 'english', 'hindi', 'science', 'polity', 'history', 'bihar', 'computer', 'gk', 'geography']
# REPORT.md §2 — नए छात्र (शुरुआत) के पहले 2 हफ़्ते; दिन 11–14 परीक्षा के अनुसार
START_PLAN = [
    ('1-3', ['maths-tables-1-10', 'maths-squares-1-25', 'maths-frac-pct-basic', 'maths-pct-frac', 'reasoning-alphabet-forward',
             'reasoning-alphabet-anchors', 'reasoning-opposite-letters']),
    ('4-6', ['maths-tables-11-20', 'maths-cubes-1-15', 'maths-divisibility', 'maths-units', 'maths-speed-table', 'reasoning-direction',
             'reasoning-relations']),
    ('7-10', ['science-vitamins', 'science-human-body', 'science-si-units', 'science-instruments', 'polity-numbers', 'polity-schedules',
              'polity-articles-beginner']),
]
START_PLAN_11_14 = {
    'sipahi': ['hindi-sandhi', 'hindi-samas', 'bihar-at-a-glance', 'history-freedom-movement', 'english-irregular-verbs', 'english-articles'],
    'daroga': ['hindi-sandhi', 'hindi-samas', 'bihar-at-a-glance', 'history-freedom-movement'],
    'sscgd': ['english-irregular-verbs', 'english-articles'],
}


def essentials_valid() -> bool:
    """essentials.json हो और VALIDATE_log में errors=0"""
    lp = f'{ESSENTIALS}/VALIDATE_log.txt'
    if not (os.path.exists(f'{ESSENTIALS}/essentials.json') and os.path.exists(lp)):
        return False
    return bool(re.search(r'^errors=0\s*$', open(lp, encoding='utf-8').read(), re.M))


def bundle_essentials(report: dict):
    """OP Essentials — हर परीक्षा के लिए अलग gz (exams[] से; बिना exam-टैग वाले डेक सबमें)। ऐप को ज़रूरी फ़ील्ड ही।"""
    rep = report.setdefault('_essentials', {})
    if not essentials_valid():
        rep['status'] = 'not_ready'
        return
    j = json.load(open(f'{ESSENTIALS}/essentials.json', encoding='utf-8'))
    kit_key = lambda k: k.replace('-essential-kit', '')  # noqa: E731
    for exam in EXAMS:
        decks = [d for d in j['decks'] if not d.get('exams') or exam in d['exams']]
        if not decks:
            continue
        out_decks = []
        for d in decks:
            cards = []
            for c in d['cards']:
                cc = dict(id=c['id'], f=c['front_hi'], b=c['back_hi'])
                if c.get('front_en') and c['front_en'] != c['front_hi']:
                    cc['fe'] = c['front_en']
                if c.get('back_en') and c['back_en'] != c['back_hi']:
                    cc['be'] = c['back_en']
                if c.get('tags'):
                    cc['t'] = c['tags']
                if c.get('source') and c['source'] != d.get('source'):
                    cc['src'] = c['source']
                if c.get('changeable'):
                    cc['ch'] = 1
                if c.get('checked_on'):
                    cc['on'] = c['checked_on']
                cards.append(cc)
            out_decks.append(dict(id=d['id'], kit=kit_key(d['kit']), subject=d.get('subject'), hi=d['title_hi'], en=d.get('title_en'),
                                  level=d['level'], mode=d.get('mode', 'flash'), why=d.get('why_hi'), why_en=d.get('why_en'),
                                  priority=d.get('priority', 3), src=d.get('source'), cards=cards))
        ids = {d['id'] for d in out_decks}
        kits = []
        for k in sorted(j['kits'], key=lambda k: KIT_ORDER.index(kit_key(k['kit'])) if kit_key(k['kit']) in KIT_ORDER else 99):
            kd = [x for x in k['decks'] if x in ids]
            if kd:
                kits.append(dict(id=kit_key(k['kit']), hi=k['name_hi'], en=k['name_en'], decks=kd))
        plan = [dict(days=dd, decks=[x for x in ds if x in ids]) for dd, ds in START_PLAN]
        if START_PLAN_11_14.get(exam):
            plan.append(dict(days='11-14', decks=[x for x in START_PLAN_11_14[exam] if x in ids]))
        plan = [p for p in plan if p['decks']]
        os.makedirs(f'{DST}/{exam}', exist_ok=True)
        write_gz(f'{DST}/{exam}/essentials.json.gz', dict(version=j.get('version'), generated=j.get('generated'), kits=kits, plan=plan, decks=out_decks))
        rep[exam] = dict(kits=len(kits), decks=len(out_decks), cards=sum(len(d['cards']) for d in out_decks),
                         plan_decks=sum(len(p['decks']) for p in plan))


OL_FACT_SAMPLES: list = []


def ol_facts(fidx, o: dict) -> list:
    """एक वन-लाइनर के जुड़े तथ्य (0–3)। "प्रश्न → उत्तर" में बाँटकर FactIndex.pick(require_ans=True);
    अपना-आप और बिल्कुल वही पाठ हटाकर।"""
    f = factlib.oneliner_fact(o)
    if not f:
        return []
    txt = f.text
    m = re.split(r'\s*[→—]\s*', txt, maxsplit=1)
    q, a = (m[0], m[1]) if len(m) == 2 else (txt, '')
    self_key = factlib.norm_text(txt)
    return [p for p in fidx.pick(q, a, '', o.get('topic'), o.get('chapter'), require_ans=True) if factlib.norm_text(p.text) != self_key]


def write_ol_fact_sample(n=40, seed=11):
    """जाँच के लिए नमूना-फ़ाइल: out/_ol_facts_sample.md"""
    if not OL_FACT_SAMPLES:
        return
    rnd = random.Random(seed)
    rows = rnd.sample(OL_FACT_SAMPLES, min(n, len(OL_FACT_SAMPLES)))
    lines = ['# वन-लाइनर के जुड़े तथ्य — नमूना (build.py, require_ans)', '']
    for exam, x, fs in rows:
        lines.append(f'- **[{exam}]** {x}')
        lines += [f'    - {f}' for f in fs]
    open(f'{OUT}/_ol_facts_sample.md', 'w', encoding='utf-8').write('\n'.join(lines) + '\n')


def write_fact_sample(n=50, seed=7):
    if not FACT_SAMPLES:
        return
    rnd = random.Random(seed)
    pick = rnd.sample(FACT_SAMPLES, min(n, len(FACT_SAMPLES)))
    lines = ['# जुड़े तथ्य — 50 प्रश्नों का यादृच्छिक नमूना (build.py)', '']
    for i, (exam, r, qtext, ans) in enumerate(pick, 1):
        lines.append(f"## {i}. [{exam}] {r['id']} · {r.get('t') or r.get('c') or r['s']}")
        lines.append(f'**प्र.** {qtext}')
        lines.append(f'**उत्तर:** {ans}')
        if r.get('x'):
            lines.append(f"**व्याख्या:** {r['x'][:300]}")
        for f in r.get('f', []):
            lines.append(f'- {f}')
        lines.append('')
    open(f'{OUT}/facts_sample.md', 'w', encoding='utf-8').write('\n'.join(lines))


def update_pubspec():
    """Flutter does not recurse asset folders: list every content folder in pubspec.yaml."""
    dirs = []
    for dp, dns, fs in os.walk(DST):
        dns.sort()
        if any(f.endswith('.gz') for f in fs):
            dirs.append(os.path.relpath(dp, f'{ROOT}/app') + '/')
    dirs.sort()
    p = f'{ROOT}/app/pubspec.yaml'
    s = open(p, encoding='utf-8').read()
    # सिपाही-ऐप (Android flavor "constable", in.oprep.constable) में सिर्फ़ सिपाही की सामग्री: बाकी परीक्षाओं के फ़ोल्डर
    # सिर्फ़ मुख्य ऐप ("oprep") में। साझा (index, diagrams, essentials) सबमें। pubspec में `default-flavor: oprep`
    # (बिना --flavor के build/test = पूरा ऐप)।
    def entry(d):
        parts = d.split('/')  # assets/content/<exam>/...
        if len(parts) > 3 and parts[2] in [*EXAMS, 'bssc', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', 'rrb_groupd', 'ntpc_cbt2', 'ssc_mts', 'ssc_cpo', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court', 'nda', 'cds', 'upsc_prelims', 'vidhan_parishad', 'patna_high_court', 'bihar_fireman_homeguard', 'bssc_office_attendant', 'bssc_field_assistant', 'bssc_ldc_welfare', 'ssc_matric', 'ssc_steno'] and parts[2] != CONSTABLE_EXAM:
            return f'    - path: {d}\n      flavors: [{", ".join(FULL_FLAVORS)}]\n'
        return f'    - {d}\n'
    block = '    # BEGIN content assets (tools/content_pack/build.py लिखता है)\n' + ''.join(entry(d) for d in dirs) + '    # END content assets\n'
    if '# BEGIN content assets' in s:
        s = re.sub(r'    # BEGIN content assets.*?# END content assets\n', lambda m: block, s, flags=re.S)
    else:
        s = s.replace('  assets:\n', '  assets:\n' + block, 1)
    open(p, 'w', encoding='utf-8').write(s)


def main(argv):
    exams = argv[1:] or EXAMS
    os.makedirs(OUT, exist_ok=True)
    rpath = f'{OUT}/build_report.json'
    report = json.load(open(rpath)) if (os.path.exists(rpath) and argv[1:]) else {}
    index = []
    for e in EXAMS:
        if e in exams:
            index.append(build_exam(e, report))
        else:
            # keep previous index entry
            prev = json.load(gzip.open(f'{DST}/index.json.gz')) if os.path.exists(f'{DST}/index.json.gz') else []
            index += [x for x in prev if x['exam'] == e]
    write_gz(f'{DST}/index.json.gz', index)
    bundle_diagrams()
    bundle_essentials(report)
    write_fact_sample()
    write_ol_fact_sample()
    write_match_report()
    sizes = {}
    for e in EXAMS:
        tot = 0
        for dp, _, fs in os.walk(f'{DST}/{e}'):
            tot += sum(os.path.getsize(os.path.join(dp, f)) for f in fs)
        sizes[e] = tot
    report['_asset_bytes'] = sizes
    update_pubspec()
    json.dump(report, open(rpath, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    for e in exams:
        r = report.get(e, {})
        print(f"{e:9s} kept {r.get('questions_kept', 0):6d}/{r.get('questions_in', 0):6d}  excluded {r.get('questions_excluded')}  "
              f"match {r.get('topic_match')}  ol {r.get('oneliners')}  notes {r.get('notes')}  mocks {r.get('mocks')}  "
              f"{sizes.get(e, 0) / 1e6:.2f} MB")


if __name__ == '__main__':
    main(sys.argv)
