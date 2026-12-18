#!/usr/bin/env python3
"""ALFA मास्टर बैंक v1.2 → OPrep मास्टर-पैक (डाउनलोड होने वाले gzip JSON + catalog)।

चलाएँ:  PYTHONHASHSEED=0 python3 -I tools/master_pack/build.py
आउटपुट: /home/claude/oprep/out_packs/  (ढाँचा: tools/master_pack/SCHEMA.md)
        + ऐप का starter (app/assets/master/) — --no-starter से बंद

सिर्फ़ पढ़ता है: /home/claude/mb/{q12,sb12,occ11}.pkl, nmap/tree_codes.tsv, papers/, ऐप के पुराने पैक (व्याख्या/चित्र/सुमेलन
उन्हीं प्रश्नों के लिए जिनके विकल्प और उत्तर हूबहू मेल खाते हैं), content/tags/*.jsonl।
"""
import gzip  # noqa: I001
import sys as _sys
_sys.dont_write_bytecode = True
import hashlib
import io
import json
import os
import re
import shutil
import sys
from collections import Counter, defaultdict

if os.environ.get('PYTHONHASHSEED') != '0':
    os.environ['PYTHONHASHSEED'] = '0'
    os.execv(sys.executable, [sys.executable, '-I'] + sys.argv)

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, '..', 'content_pack'))
import pandas as pd  # noqa: E402

import registry as R  # noqa: E402

try:
    import qlayout  # noqa: E402
except Exception:  # pragma: no cover
    qlayout = None

ROOT = '/home/claude/oprep'
MB = os.environ.get('MB_DIR', '/home/claude/mb')
OUT = os.environ.get('OUT_DIR', f'{ROOT}/out_packs')
STARTER = f'{ROOT}/app/assets/master'
NOTES_IN = f'{ROOT}/content/master_notes'  # भविष्य के नोट्स: <alfa|ncert>/<कोड>.md (कोड = टॉपिक या उप-टॉपिक)
BANK_VERSION = '1.2'
BUILT = '2026-12-05'
SCHEMA = 1
PACK_VERSION = 'mb12.1'  # Hosting पर अभी mb12.2 (= mb12.1 + 209 NCERT नोट्स, deploy_rest.py देखें)
RECENT_FROM = 2022  # "पिछले 5 साल" (2022–2026)
MAX_YEAR = 2026

SUBJECT_EN = {
    'ART': 'Art & Culture', 'BHR': 'Bihar GK', 'BIO': 'Biology', 'CA': 'Current Affairs (dated)', 'CHE': 'Chemistry',
    'ECO': 'Economy', 'ENG': 'English', 'ENV': 'Environment & Ecology', 'GEO': 'Geography', 'HIN': 'Hindi', 'HIS': 'History',
    'LAW': 'Law & Police-specific', 'MAT': 'Mathematics', 'PHY': 'Physics', 'POL': 'Indian Polity', 'REA': 'Reasoning',
    'SGK': 'Static GK', 'STC': 'Science-Tech & Computer',
}
SUBJECT_ORDER = ['HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'STC', 'ENV', 'ART', 'SGK', 'BHR', 'CA', 'MAT', 'REA', 'HIN', 'ENG', 'LAW']
DF = {'E': 1, 'M': 2, 'H': 3}
DEV = re.compile(r'[ऀ-ॿ]')


def s(v):
    """NaN/खाली → None, वरना साफ़ str"""
    if v is None:
        return None
    if isinstance(v, float):
        return None if v != v else str(v)
    v = str(v).strip()
    return v or None


def year_of(v):
    v = s(v)
    if not v or not re.fullmatch(r'\d{4}', v):
        return None
    y = int(v)
    return y if 1950 <= y <= MAX_YEAR else None


def gz_bytes(obj) -> bytes:
    raw = json.dumps(obj, ensure_ascii=False, separators=(',', ':')).encode('utf-8')
    buf = io.BytesIO()
    with gzip.GzipFile(fileobj=buf, mode='wb', compresslevel=9, mtime=0, filename='') as g:
        g.write(raw)
    return buf.getvalue()


FILES = {}  # path -> (sha256, bytes, raw_len)


def write(path, obj):
    data = gz_bytes(obj)
    full = os.path.join(OUT, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    with open(full, 'wb') as f:
        f.write(data)
    FILES[path] = (hashlib.sha256(data).hexdigest(), len(data))
    return len(data)


# ------------------------------------------------------------------ लोड
def load():
    q = pd.read_pickle(f'{MB}/q12.pkl')
    allq = q[['Q_ID', 'उप-टॉपिक कोड', 'दोहराव-समूह', 'ऐप-योग्य']].copy()
    a = q[q['ऐप-योग्य'] == 'हाँ'].copy()
    occ = pd.read_pickle(f'{MB}/occ11.pkl')
    sb = pd.read_pickle(f'{MB}/sb12.pkl')
    tree = pd.read_csv(f'{MB}/nmap/tree_codes.tsv', sep='\t', dtype=str)
    return a, allq, occ, sb, tree


def legacy_questions():
    """पुराने पैकों के प्रश्न (id → rec): व्याख्या/चित्र/सुमेलन उठाने के लिए"""
    out = {}
    base = f'{ROOT}/app/assets/content'
    for exam in ('sipahi', 'daroga', 'ntpc', 'sscgd'):
        for dp, _, fs in os.walk(f'{base}/{exam}'):
            for fn in sorted(fs):
                if not fn.endswith('.json.gz') or '/notes' in dp or '/ol' in dp:
                    continue
                try:
                    j = json.loads(gzip.open(os.path.join(dp, fn)).read())
                except Exception:
                    continue
                items = j if isinstance(j, list) else (j.get('questions') if isinstance(j, dict) else None)
                if not isinstance(items, list):
                    continue
                for r in items:
                    if isinstance(r, dict) and isinstance(r.get('id'), str) and 'a' in r:
                        out.setdefault(r['id'], (exam, r))
    return out


def legacy_tags():
    out = {}
    for exam in ('sipahi', 'daroga', 'ntpc', 'sscgd'):
        p = f'{ROOT}/content/tags/{exam}.jsonl'
        if os.path.exists(p):
            for line in open(p, encoding='utf-8'):
                try:
                    r = json.loads(line)
                    out[r['id']] = r
                except Exception:
                    pass
    return out


QTYPES = {'simple', 'statement', 'negative', 'match', 'assertion', 'sequence', 'numeric'}


def guess_qt(text):
    """टैग न हो तो सीधा, सावधान अनुमान — सिर्फ़ साफ़ संकेत पर; वरना simple"""
    t = text or ''
    if re.search(r'सूची[- ]?(I|1|।)\b|List[- ]?(I|1)\b|सुमेलित|Match the', t):
        return 'match'
    if re.search(r'अभिकथन|Assertion', t):
        return 'assertion'
    if re.search(r'(कथन|Statement)\s*(1|I|१)\b', t):
        return 'statement'
    return 'simple'


# ------------------------------------------------------------------ मुख्य
def main(argv):
    starter = '--no-starter' not in argv
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    os.makedirs(OUT)
    a, allq, occ, sb, tree = load()
    report = {'bank_version': BANK_VERSION, 'built': BUILT, 'pack_version': PACK_VERSION}

    # ---- पेड़
    tree = tree.sort_values('code')
    codes = list(tree.code)
    code_set = set(codes)
    node = {r.code: r for r in tree.itertuples()}
    chap_name, topic_name, subj_name = {}, {}, {}
    for r in tree.itertuples():
        p = r.code.split('-')
        subj_name[p[0]] = r.subject
        chap_name['-'.join(p[:2])] = r.chapter
        topic_name['-'.join(p[:3])] = r.topic

    # ---- occurrences → परीक्षा-ID
    occ = occ.copy()
    occ['eid'] = [R.exam_id(o, e) for o, e in zip(occ['संस्था'], occ['परीक्षा'])]
    app_ids = set(a.Q_ID)

    # PYQ-आवृत्ति: सारे प्रश्न (वन-लाइनर रूप समेत) — दोहराव-समूह + पेपर से एक बार
    qinfo = allq.set_index('Q_ID')
    o2 = occ[occ.eid.notna()].join(qinfo, on='Q_ID')
    o2['yr'] = [year_of(y) for y in o2['वर्ष']]
    o2['key'] = (o2['दोहराव-समूह'].astype(str) + '|' + o2['संस्था'].astype(str) + '|' + o2['परीक्षा'].astype(str) + '|' +
                 o2['वर्ष'].astype(str) + '|' + o2['तिथि'].astype(str) + '|' + o2['पाली'].astype(str) + '|' + o2['चरण'].astype(str))
    o2 = o2.drop_duplicates('key')
    freq = defaultdict(lambda: defaultdict(lambda: [0, 0, 0]))  # eid -> code -> [सब, 2022+, आख़िरी वर्ष]
    subj_occ = defaultdict(Counter)
    for eid, code, yr in zip(o2.eid, o2['उप-टॉपिक कोड'], o2.yr):
        if code not in code_set:
            continue
        f = freq[eid][code]
        f[0] += 1
        if yr and yr >= RECENT_FROM:
            f[1] += 1
        if yr and yr > f[2]:
            f[2] = yr
        subj_occ[eid][code.split('-')[0]] += 1
    report['freq_rows'] = int(len(o2))

    # हर ऐप-योग्य प्रश्न की occurrences
    occ_by_q = defaultdict(list)
    oa = occ[occ.Q_ID.isin(app_ids)]
    seen = set()
    for r in oa.itertuples(index=False):
        qid, org, ex, post, stage, yr, date, shift = r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7]
        eid = R.exam_id(org, ex)
        label = ' '.join(x for x in [org if org != '?' else '', ex if ex != '?' else 'परीक्षा'] if x)
        if s(stage) and stage != '-' and not stage.startswith('अस्पष्ट'):
            label += f' {stage}'
        if s(post) and post != '-':
            label += f' ({post})'
        y = year_of(yr)
        d = s(date)
        if d and not re.fullmatch(r'\d{2}\.\d{2}\.\d{4}', d):
            d = None
        if d and year_of(d[-4:]) is None:
            d = None
        sh = s(shift)
        sh = sh if sh and sh != '-' else None
        k = (qid, eid, label, y, d, sh)
        if k in seen:
            continue
        seen.add(k)
        occ_by_q[qid].append([eid, label, y, d, sh])

    # ---- तथ्य
    sb = sb.copy()
    bad_fact = sb['स्थिति'].astype(str).str.contains('अनिर्णीत|पुनर्जाँच')
    report['facts_dropped'] = {'अनिर्णीत/पुनर्जाँच': int(bad_fact.sum())}
    sb = sb[~bad_fact]
    facts_by_code = defaultdict(list)
    fact_text = {}
    q_facts = defaultdict(list)
    link_total = link_kept = 0
    for r in sb.itertuples(index=False):
        fid = r[0]
        code = fid.rsplit('-', 1)[0]
        qs_raw = [x.strip() for x in str(r[11] if s(r[11]) else '').split(',') if x.strip()]
        link_total += len(qs_raw)
        qs = [x for x in qs_raw if x in app_ids]
        link_kept += len(qs)
        ex = Counter()
        for part in str(s(r[8]) or '').split('|'):
            m = re.match(r'\s*(.+?)\s*\((\d+)\)\s*$', part)
            if m:
                eid = R.family_label_id(m.group(1))
                if eid:
                    ex[eid] += int(m.group(2))
        st = str(r[10])
        rec = {'id': fid, 'u': code, 'x': r[4].strip(), 'ty': s(r[5]), 'd': s(r[6]), 'n': int(s(r[7]) or 0)}
        if ex:
            rec['ex'] = dict(sorted(ex.items()))
        if s(r[9]):
            rec['yr'] = s(r[9])
        if st.startswith('बदलने योग्य'):
            rec['ts'] = 1
        if 'web' in st:
            rec['wc'] = 1  # web से जाँचा/सुधारा (3 दिसंबर 2026)
        if s(r[12]):
            rec['src'] = s(r[12])
        if qs:
            rec['qs'] = qs
        facts_by_code[code].append(rec)
        fact_text[fid] = rec['x']
        for qid in qs:
            q_facts[qid].append(fid)
    report['fact_links'] = {'कुल': link_total, 'ऐप-योग्य प्रश्न से': link_kept, 'हटे (प्रश्न ऐप-योग्य नहीं)': link_total - link_kept}

    # ---- पुरानी सामग्री (व्याख्या आदि) — सिर्फ़ हूबहू मेल पर
    leg = legacy_questions()
    tags = legacy_tags()
    carried = Counter()

    # ---- प्रश्न
    def opts_of(r):
        out = []
        for k in 'abcde':
            v = s(r[f'विकल्प {k}'])
            if v is not None:
                out.append(v)
        return out

    questions = {}
    by_topic = defaultdict(list)
    lang_count = Counter()
    for r in a.sort_values('Q_ID').to_dict('records'):
        qid = r['Q_ID']
        code = r['उप-टॉपिक कोड']
        p = code.split('-')
        lang = r['भाषा']
        o = opts_of(r)
        ans = 'abcde'.index(r['उत्तर'])
        rec = {'id': qid, 's': p[0], 'c': '-'.join(p[:2]), 't': '-'.join(p[:3]), 'u': code}
        c2 = s(r['दूसरा कोड'])
        if c2 and c2 in code_set and c2 != code:
            rec['u2'] = c2
        rec['l'] = lang
        if s(r['निर्देश/गद्यांश']):
            rec['p'] = s(r['निर्देश/गद्यांश'])
        stem = s(r['प्रश्न'])
        en = s(r['Question (English)'])
        if lang == 'hi':
            rec['q'] = stem
            if en and not DEV.search(en):
                rec['qe'] = en
            rec['o'] = o
        else:
            rec['qe'] = stem
            rec['oe'] = o
        rec['a'] = ans
        typ = r['प्रकार']
        rec['or'] = 'pyq' if typ == 'PYQ' else 'alfa'
        rec['ty'] = typ
        rec['d'] = r['कठिनाई']
        rec['df'] = DF.get(r['कठिनाई'], 2)
        st = r['उत्तर-स्थिति'] or ''
        if 'सुधारी' in st:
            rec['ks'] = 'fixed'
        if r['बदलने योग्य'] == 'हाँ':
            rec['ts'] = 1
        oc = occ_by_q.get(qid, [])
        ys = [x[2] for x in oc if x[2]]
        y = max(ys) if ys else year_of(r['वर्ष'])
        if rec['or'] == 'pyq' and y:
            rec['y'] = y
        if oc:
            rec['oc'] = sorted(oc, key=lambda x: (-(x[2] or 0), x[3] or '', x[1]))
        fl = []
        fv = s(r['तथ्य-वाक्य'])
        if fv:
            fl.append(fv)
        fids = q_facts.get(qid, [])
        for fid in fids:
            t = fact_text[fid]
            if t not in fl and len(fl) < 3:
                fl.append(t)
        if fl:
            rec['f'] = fl
        if fids:
            rec['fi'] = fids
        rec['dg'] = s(r['दोहराव-समूह'])
        # पुरानी सामग्री से (हूबहू विकल्प + वही उत्तर)
        uid = s(r['स्रोत-uid']) or ''
        lg = leg.get(uid)
        qt = None
        if lg:
            _, L = lg
            lo = L.get('o') if lang == 'hi' else (L.get('oe') or L.get('o'))
            if isinstance(lo, list) and [x.strip() for x in lo] == o and L.get('a') == ans:
                for k in ('x', 'xe', 'img', 'ml', 'mle'):
                    if L.get(k):
                        rec[k] = L[k]
                        carried[k] += 1
                if L.get('qt') in QTYPES:
                    qt = L['qt']
            else:
                carried['बेमेल (नहीं उठाया)'] += 1
        tg = tags.get(uid)
        if not qt and tg and tg.get('qtype') in QTYPES:
            qt = tg['qtype']
        if not qt:
            qt = guess_qt(f"{rec.get('q') or ''}\n{rec.get('qe') or ''}")
        if qt != 'simple':
            rec['qt'] = qt
        if qt == 'match' and qlayout and 'ml' not in rec and 'mle' not in rec:
            for tk, ok, out in (('q', 'o', 'ml'), ('qe', 'oe', 'mle')):
                if rec.get(tk):
                    try:
                        status, res = qlayout.parse_match(rec[tk], rec.get(ok) or rec.get('o') or rec.get('oe'))
                    except Exception:
                        status, res = 'failed', None
                    if status == 'ok':
                        rec[out] = res
                        carried['ml (qlayout)'] += 1
        questions[qid] = rec
        by_topic[rec['t']].append(rec)
        lang_count['hi' if lang == 'hi' else 'en'] += 1
        if lang == 'hi' and 'qe' in rec:
            lang_count['hi+qe'] += 1
    report['carried_from_legacy'] = dict(carried)
    report['questions'] = len(questions)
    report['lang'] = dict(lang_count)

    # ---- प्रति उप-टॉपिक गिनती
    q_by_code = defaultdict(list)
    for rec in questions.values():
        q_by_code[rec['u']].append(rec)

    # ---- नोट्स (स्लॉट + पुराने सिपाही ALFA नोट्स)
    notes_by_node = defaultdict(list)
    note_report = []
    legacy_topic_of = {}
    for uid, (exam, L) in leg.items():
        if exam == 'sipahi' and L.get('t'):
            legacy_topic_of[uid] = L['t']
    topic_votes = defaultdict(Counter)
    for r in a[['स्रोत-uid', 'उप-टॉपिक कोड']].itertuples(index=False):
        lt = legacy_topic_of.get(s(r[0]) or '')
        if lt:
            topic_votes[lt]['-'.join(r[1].split('-')[:3])] += 1
    ndir = f'{ROOT}/app/assets/content/sipahi/notes'
    for fn in sorted(os.listdir(ndir)) if os.path.isdir(ndir) else []:
        j = json.loads(gzip.open(f'{ndir}/{fn}').read())
        lt = j['topic']
        votes = topic_votes.get(lt, Counter())
        tot = sum(votes.values())
        # एक पुराना टॉपिक कई मास्टर-टॉपिकों पर फैला हो सकता है: हर उस टॉपिक से जोड़ें जिसमें उसके ≥25% (और ≥5) प्रश्न हैं
        targets = sorted(c for c, n in votes.items() if n >= 5 and n / tot >= 0.25)
        if targets:
            nid = f'alfa-sipahi-{lt}'
            write(f'notes/alfa/{nid}.json.gz', {'id': nid, 'kind': 'alfa', 'codes': targets, 'title': j.get('title') or '',
                                                 'lang': 'hi', 'source': j.get('source'), 'from': f'sipahi/notes/{fn}',
                                                 'md': j['md']})
            for best in targets:
                notes_by_node[best].append({'k': 'alfa', 'id': nid, 'title': j.get('title') or '', 'l': 'hi'})
            note_report.append((lt, targets, [votes[c] for c in targets], tot, 'जुड़ा'))
        else:
            note_report.append((lt, votes.most_common(2), 0, tot, 'नहीं जुड़ा (मिलान कमज़ोर)'))
    for kind in ('alfa', 'ncert'):
        d = f'{NOTES_IN}/{kind}'
        if os.path.isdir(d):
            for fn in sorted(os.listdir(d)):
                if not fn.endswith('.md'):
                    continue
                code = fn[:-3]
                if code not in code_set and code not in topic_name:
                    note_report.append((fn, None, 0, 0, f'{kind}: कोड पेड़ में नहीं'))
                    continue
                md = open(f'{d}/{fn}', encoding='utf-8').read()
                title = (re.match(r'#\s*(.+)', md) or [None, code])[1]
                nid = f'{kind}-{code}'
                rec = {'id': nid, 'kind': kind, 'codes': [code], 'title': title, 'lang': 'hi', 'md': md}
                en_p = f'{NOTES_IN}/{kind}_en/{fn}'
                if os.path.exists(en_p):  # अंग्रेज़ी प्रति (उसी ID पर, मशीन-अनुवाद ऐप में नहीं)
                    rec['md_en'] = open(en_p, encoding='utf-8').read()
                write(f'notes/{kind}/{nid}.json.gz', rec)
                notes_by_node[code].append({'k': kind, 'id': nid, 'title': title, 'l': 'hi'})
    report['notes'] = note_report

    # ---- विषय-पैक: टॉपिक-फ़ाइलें
    topics = sorted({'-'.join(c.split('-')[:3]) for c in codes})
    topic_files = {}
    for t in topics:
        qs = sorted(by_topic.get(t, []), key=lambda r: r['id'])
        fs = [f for c in codes if c.startswith(t + '-') for f in sorted(facts_by_code.get(c, []), key=lambda x: x['id'])]
        if not qs and not fs:
            continue
        path = f'subjects/{t.split("-")[0]}/{t}.json.gz'
        write(path, {'v': PACK_VERSION, 'topic': t, 'q': qs, 'f': fs})
        topic_files[t] = path

    # ---- पेड़ (सारे उप-टॉपिक + कुल गिनती + नोट्स-स्लॉट)
    subjects = []
    for sc in SUBJECT_ORDER:
        chs = []
        for ch in sorted({c.rsplit('-', 2)[0] for c in codes if c.startswith(sc + '-')}):
            tps = []
            for t in sorted({c.rsplit('-', 1)[0] for c in codes if c.startswith(ch + '-')}):
                subs = []
                for c in [c for c in codes if c.startswith(t + '-')]:
                    n = {'code': c, 'hi': node[c].subtopic, 'q': len(q_by_code.get(c, [])), 'f': len(facts_by_code.get(c, []))}
                    if notes_by_node.get(c):
                        n['nt'] = notes_by_node[c]
                    subs.append(n)
                tn = {'code': t, 'hi': topic_name[t], 'file': topic_files.get(t), 'subs': subs}
                if notes_by_node.get(t):
                    tn['nt'] = notes_by_node[t]
                tps.append(tn)
            chs.append({'code': ch, 'hi': chap_name[ch], 'topics': tps})
        if chs:
            subjects.append({'code': sc, 'hi': subj_name[sc], 'en': SUBJECT_EN[sc], 'chapters': chs})
    write('tree.json.gz', {'v': PACK_VERSION, 'bank': BANK_VERSION, 'subjects': subjects,
                           'note_kinds': {'alfa': {'hi': 'ALFA स्टडी नोट्स', 'en': 'ALFA Study Notes'},
                                          'ncert': {'hi': 'NCERT आधारित स्टडी नोट्स', 'en': 'NCERT-based Study Notes'}}})

    # ---- पेपर (पाली-वार) — papers/ तैयार हो तो
    papers_by_exam = defaultdict(list)
    pidx = f'{MB}/papers/papers_index.json'
    paper_report = Counter()
    legacy_timing = legacy_paper_timing()
    if os.path.exists(pidx):
        pi = json.load(open(pidx, encoding='utf-8'))
        files = sorted({p.get('फ़ाइल (JSON)') for p in pi['पेपर'] if p.get('फ़ाइल (JSON)')})
        for fn in files:
            j = json.load(open(f'{MB}/papers/{fn}', encoding='utf-8'))
            for P in j.get('पेपर', []):
                meta, rows = P['पेपर'], P['प्रश्न']
                eid = R.exam_id(meta['संस्था'], meta['परीक्षा'])
                if not eid:
                    paper_report['परीक्षा रजिस्टर में नहीं'] += 1
                    continue
                if meta['पूर्ण/अपूर्ण'] != 'पूर्ण':
                    paper_report[f"छोड़ा: {meta['पूर्ण/अपूर्ण']}"] += 1
                    continue
                expected = int(meta['अपेक्षित कुल'] or 0)
                seen_q, qs = set(), []
                dropped = 0
                for row in rows:
                    qid = row['Q_ID']
                    if row.get('पेपर में दोहराव') or qid in seen_q:
                        continue
                    seen_q.add(qid)
                    if qid in questions:
                        qs.append(questions[qid])
                    else:
                        dropped += 1
                if not expected or len(qs) < 0.9 * expected:
                    paper_report['छोड़ा: ऐप-योग्य 90% से कम'] += 1
                    continue
                pid = meta['पेपर-ID']
                ordered = meta['क्रम-स्थिति'].startswith('मूल क्रम (')
                title_parts = [f"{meta['संस्था']} {meta['परीक्षा']}"]
                if meta['पद/स्तर'] not in ('-', ''):
                    title_parts.append(meta['पद/स्तर'])
                if meta['चरण'] not in ('-', ''):
                    title_parts.append(meta['चरण'])
                title = ' · '.join(title_parts) + f" — {meta['तिथि']}" + (f", पाली {meta['पाली']}" if meta['पाली'] not in ('-', '') else '')
                tm = legacy_timing.get((eid, expected))
                m = {'id': pid, 'kind': 'pyq_paper', 'hi': title, 'en': None, 'year': year_of(meta['वर्ष']), 'date': meta['तिथि'],
                     'shift': meta['पाली'] if meta['पाली'] not in ('-', '') else None, 'n': len(qs), 'total_q': expected,
                     'dropped': max(0, expected - len(qs)), 'ordered': ordered, 'complete': len(qs) >= expected,
                     'duration_min': tm[0] if tm else None, 'marking': tm[1] if tm else None}
                write(f'papers/{eid}/{pid}.json.gz', dict(m, questions=qs))
                papers_by_exam[eid].append(m)
                paper_report['शामिल'] += 1
        for eid, lst in papers_by_exam.items():
            lst.sort(key=lambda m: (m['date'][6:] + m['date'][3:5] + m['date'][:2], m['shift'] or '', m['id']), reverse=True)
            write(f'papers/{eid}/index.json.gz', lst)
    else:
        paper_report['papers_index.json नहीं मिला — बाद में दोबारा चलाएँ'] = 1
    report['papers'] = dict(paper_report)

    # ---- परीक्षा-प्रोफ़ाइल
    reg_out = []
    exam_report = {}
    for E in R.EXAMS:
        eid = E['id']
        langs = E.get('langs', ['hi', 'en'])
        so = subj_occ.get(eid, Counter())
        tot = sum(so.values())
        if E.get('subjects'):
            subj = list(E['subjects'])
            basis = 'syllabus'
        else:
            subj = [sc for sc in SUBJECT_ORDER if tot and so.get(sc, 0) / tot >= 0.01]
            for sc in E.get('always', []):
                if sc not in subj:
                    subj.append(sc)
            subj = [sc for sc in SUBJECT_ORDER if sc in subj and sc not in E.get('never', [])]
            basis = 'pyq'
        nodes = {}
        lang_cov = Counter()
        subj_sum = {}
        fr = freq.get(eid, {})
        excl = tuple(E.get('exclude', []))
        for sc in subj:
            sq = sf = sown = sfr = 0
            for c in [c for c in codes if c.startswith(sc + '-') and not (excl and c.startswith(excl))]:
                qs = [r for r in q_by_code.get(c, []) if (r['l'] in langs)]
                own = sum(1 for r in qs if any(o[0] == eid for o in r.get('oc', [])))
                nf = len(facts_by_code.get(c, []))  # सारे तथ्य हिंदी में
                if 'hi' not in langs:
                    nf = 0
                f = fr.get(c, [0, 0, 0])
                if not qs and not nf:
                    continue
                nodes[c] = [len(qs), own, nf, f[0], f[1], f[2]]
                sq += len(qs)
                sf += nf
                sown += own
                sfr += f[0]
                for r in qs:
                    has_hi = r['l'] == 'hi'
                    has_en = r['l'] == 'en' or 'qe' in r
                    lang_cov['q'] += 1
                    lang_cov['hi'] += has_hi
                    lang_cov['en_full'] += r['l'] == 'en'
                    lang_cov['en_stem'] += has_en
                    lang_cov['both'] += has_hi and has_en
                    lang_cov['hi_only'] += has_hi and not has_en
                    lang_cov['en_only'] += (not has_hi) and has_en
            if sq or sf:
                subj_sum[sc] = [sq, sown, sf, sfr]
        subj = [sc for sc in subj if sc in subj_sum]
        pp = papers_by_exam.get(eid, [])
        prof = {'id': eid, 'v': PACK_VERSION, 'langs': langs, 'basis': basis, 'subjects': subj, 'sum': subj_sum, 'u': nodes,
                'lang': dict(lang_cov), 'pyq_total': tot, 'recent_from': RECENT_FROM,
                'papers': len(pp)}
        write(f'exams/{eid}.json.gz', prof)
        own_total = sum(v[1] for v in subj_sum.values())
        entry = {'id': eid, 'hi': E['hi'], 'en': E['en'], 'group': E['group'], 'langs': langs, 'subjects': subj,
                 'counts': {'q': sum(v[0] for v in subj_sum.values()), 'own': own_total, 'f': sum(v[2] for v in subj_sum.values()),
                            'sub': len(nodes), 'pyq_freq': tot, 'papers': len(pp)}}
        if excl:
            entry['exclude'] = list(excl)
        for k in ('note_hi', 'syllabus'):
            if E.get(k):
                entry[k] = E[k]
        reg_out.append(entry)
        exam_report[eid] = dict(entry, lang=dict(lang_cov), sum=subj_sum)
    write('registry.json.gz', {'v': PACK_VERSION, 'bank': BANK_VERSION, 'groups': [
        {'id': g, 'hi': h, 'en': e} for g, h, e in R.GROUPS], 'exams': reg_out})
    report['exams'] = exam_report

    # ---- catalog (manifest)
    packs = defaultdict(lambda: {'files': [], 'bytes': 0})
    for path, (_, size) in sorted(FILES.items()):
        if path.startswith('subjects/'):
            k = 'subject:' + path.split('/')[1]
        elif path.startswith('papers/'):
            k = 'papers:' + path.split('/')[1]
        elif path.startswith('notes/'):
            k = 'notes'
        else:
            k = 'core'
        packs[k]['files'].append(path)
        packs[k]['bytes'] += size
    catalog = {'schema': SCHEMA, 'v': PACK_VERSION, 'bank': BANK_VERSION, 'built': BUILT,
               'files': {p: {'sha256': h, 'bytes': n} for p, (h, n) in sorted(FILES.items())},
               'packs': dict(sorted(packs.items()))}
    raw = json.dumps(catalog, ensure_ascii=False, indent=1, sort_keys=True).encode('utf-8')
    with open(f'{OUT}/catalog.json', 'wb') as f:
        f.write(raw)
    report['total_bytes'] = sum(n for _, n in FILES.values())
    report['files'] = len(FILES)
    report['packs'] = {k: {'files': len(v['files']), 'bytes': v['bytes']} for k, v in sorted(packs.items())}

    # ---- starter (APK में): catalog, registry, tree, सारे exam-प्रोफ़ाइल + थोड़े टॉपिक
    if starter:
        starter_files = ['registry.json.gz', 'tree.json.gz'] + sorted(p for p in FILES if p.startswith('exams/'))
        starter_topics = pick_starter_topics(subjects, FILES, budget=1_600_000)
        starter_files += starter_topics
        if os.path.isdir(STARTER):
            shutil.rmtree(STARTER)
        for p in starter_files:
            os.makedirs(os.path.dirname(f'{STARTER}/{p}'), exist_ok=True)
            shutil.copyfile(f'{OUT}/{p}', f'{STARTER}/{p}')
        shutil.copyfile(f'{OUT}/catalog.json', f'{STARTER}/catalog.json')
        with open(f'{STARTER}/starter.json', 'w', encoding='utf-8') as f:
            json.dump({'v': PACK_VERSION, 'files': starter_files}, f, ensure_ascii=False, indent=1)
        update_pubspec(starter_files)
        report['starter'] = {'files': len(starter_files), 'bytes': sum(FILES[p][1] for p in starter_files), 'topics': starter_topics}

    with open(f'{OUT}/build_report.json', 'w', encoding='utf-8') as f:
        json.dump(report, f, ensure_ascii=False, indent=1, default=str)
    print(json.dumps({k: report[k] for k in ('questions', 'lang', 'files', 'total_bytes', 'papers', 'carried_from_legacy',
                                              'fact_links')}, ensure_ascii=False, indent=1))
    if starter:
        print('starter', report['starter']['files'], report['starter']['bytes'])


def update_pubspec(starter_files):
    """app/pubspec.yaml में "# BEGIN master assets … # END master assets" — starter की हर directory (Flutter asset
    directory recursive नहीं होती)। मास्टर बैंक दोनों ऐप-रूपों में (सिपाही-ऐप में सिर्फ़ सिपाही दिखता है)।"""
    p = f'{ROOT}/app/pubspec.yaml'
    dirs = sorted({'assets/master/'} | {f'assets/master/{os.path.dirname(f)}/' for f in starter_files if '/' in f})
    block = ['    # BEGIN master assets (tools/master_pack/build.py लिखता है)'] + [f'    - {d}' for d in dirs] + ['    # END master assets']
    t = open(p, encoding='utf-8').read()
    if '# BEGIN master assets' in t:
        t = re.sub(r'    # BEGIN master assets.*?# END master assets', '\n'.join(block), t, flags=re.S)
    else:
        t = t.replace('    # END content assets\n', '    # END content assets\n' + '\n'.join(block) + '\n', 1)
    open(p, 'w', encoding='utf-8').write(t)


def pick_starter_topics(subjects, files, budget):
    """हर विषय का सबसे ज़्यादा प्रश्न वाला टॉपिक (बड़े से छोटे), budget तक — ताकि पहली बार बिना इंटरनेट भी हर विषय में कुछ चले"""
    cands = []
    for sj in subjects:
        best = None
        for ch in sj['chapters']:
            for tp in ch['topics']:
                if not tp['file']:
                    continue
                q = sum(x['q'] for x in tp['subs'])
                size = files[tp['file']][1]
                if size > 250_000:
                    continue
                if best is None or q > best[0]:
                    best = (q, tp['file'], size)
        if best:
            cands.append(best)
    out, used = [], 0
    for q, path, size in sorted(cands, key=lambda x: x[2]):
        if used + size > budget:
            continue
        out.append(path)
        used += size
    return sorted(out)


def legacy_paper_timing():
    """पुराने पैकों के PYQ-पेपर (info.json आधारित) से (exam, प्रश्न-संख्या) → (मिनट, अंक-योजना)"""
    out = {}
    for exam in ('sipahi', 'daroga', 'ntpc', 'sscgd'):
        p = f'{ROOT}/app/assets/content/{exam}/mocks/index.json.gz'
        if not os.path.exists(p):
            continue
        c = Counter()
        for m in json.loads(gzip.open(p).read()):
            if m.get('kind') == 'pyq_paper' and m.get('duration_min') and m.get('marking'):
                c[(m.get('total_q') or m['n'], m['duration_min'], json.dumps(m['marking'], ensure_ascii=False, sort_keys=True))] += 1
        best = {}
        for (n, dur, mk), k in c.most_common():
            best.setdefault(n, (dur, json.loads(mk)))
        for n, v in best.items():
            out[(exam, n)] = v
    return out


if __name__ == '__main__':
    main(sys.argv[1:])
