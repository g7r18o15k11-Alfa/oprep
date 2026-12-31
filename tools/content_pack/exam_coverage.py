#!/usr/bin/env python3
"""हर परीक्षा में नोट्स · वन-लाइनर · MCQ · PYQ — बने हुए ऐप-पैक (app/assets/content/<exam>) पर बाद का पैच।

    python3 -I tools/content_pack/exam_coverage.py [exam ...]     # डिफ़ॉल्ट: ntpc sscgd agniveer sipahi daroga
    OPREP_ROOT=<worktree> … (build.py जैसा)

क्यों (निदेशक, फ़ोन-जाँच 3, 20 दिसं: "हमारे पास NCERT बेस्ड नोट्स और वन-लाइनर हैं, तो NTPC में क्यों नहीं?"):
  * NTPC / SSC GD के पैक में विषय ही थे, अध्याय-टॉपिक 0 (स्रोत manifest: "टॉपिक-टैगिंग चरण B अभी नहीं हुई") — इसलिए
    पढ़ाई टैब में भाग/टॉपिक ख़ाली, नोट्स/वन-लाइनर बंद। सिपाही के तर्कशक्ति/अंग्रेज़ी भी 0 अध्याय।
  * परीक्षा-वार वन-लाइनर (exam_oneliners: NT1 8,375 · NT2 6,526 · GD 4,008 · AGV-GD 1,380) और MCQ बन चुके थे पर पैक में
    कभी जुड़े ही नहीं (केवल दरोगा, dar_import.py)।
  * NCERT मास्टर नोट्स (master bank, 209 हिं+EN) पुराने पैक-टॉपिक से केवल सिपाही के 'alfa-sipahi-…' नामों से जुड़े थे —
    दरोगा के 746 टॉपिक में 1 नोट।
  * अग्निवीर: content/agniveer में manifest ही नहीं → build.py ने available=false लिखा।

क्या करता है (कुछ गढ़ा नहीं जाता, केवल मौजूदा सामग्री जोड़ी जाती है):
  1. 0-अध्याय वाले विषय में भाग/टॉपिक = मास्टर बैंक का पेड़ (विषय-कोड → अध्याय → टॉपिक), केवल वे अध्याय जिनमें इस परीक्षा
     के प्रश्न/तथ्य/वन-लाइनर हैं। सामान्य जागरूकता (कई मास्टर-विषय) में भाग का नाम "इतिहास · प्राचीन भारत"।
     id: अध्याय 'mb-<कोड>', टॉपिक 'mb-<कोड>' (छोटे अक्षर)। हर टॉपिक में 'mt' (मास्टर टॉपिक-कोड) + 'nk' (मास्टर नोट्स के
     प्रकार: ncert / alfa) — ऐप उसी मौजूदा NCERT रीडर (NotesScreen → master.note) से खोलता है।
  2. पुराने टॉपिक (दरोगा) → मास्टर टॉपिक: केवल सबूत से — dar_import.py ने जिन बैंक-उपटॉपिक (bank_sid) को उस पुराने टॉपिक
     में रखा, उनका बहुमत (≥ 2 और ≥ 60%)। तब उस टॉपिक में भी 'mt' + 'nk'।
  3. वन-लाइनर: परीक्षा-वार फ़ाइल (sid = बैंक उप-टॉपिक) → उसी मास्टर-टॉपिक वाला पैक-टॉपिक; ★ (इसी परीक्षा) tier 3, ☆ tier 2।
  4. MCQ: परीक्षा-वार फ़ाइल। पैक में वही प्रश्न (हिंदी/English पाठ सामान्यीकृत) पहले से हो और विकल्प+उत्तर मेल खाएँ तो
     नया नहीं जोड़ते, केवल उस पुराने (टॉपिक-रहित) प्रश्न को टॉपिक देते हैं ('tg':1)। उत्तर/विकल्प न मिलें तो कुछ नहीं।
     बाकी नए: ★ = origin pyq + "पूछा गया" लेबल — लेबल में इसी परीक्षा का नाम न हो (पुराना "दरोगा" बग) तो लेबल नहीं,
     origin bank (गिनती 'label_dropped'); ☆ = origin bank, लेबल नहीं (dar_import.py जैसा)।
  5. अग्निवीर: पूरा पैक नया — विषय = मास्टर-विषय, MCQ = 45+31 मॉडल पेपरों के app_ready प्रश्न (उत्तर Gemini-हल; origin bank,
     PYQ नहीं — असली पिछले पेपर सार्वजनिक नहीं), वन-लाइनर = AGV-GD।
  दोबारा चलाना सुरक्षित: पहले पिछली बार का जोड़ा हटता है (mb- अध्याय, -mx- प्रश्न, -olx- वन-लाइनर, 'tg' टैग, 'mt'/'nk')।
  build.py <exam> दोबारा चले तो उसके बाद यह भी।
"""
from __future__ import annotations

import gzip
import json
import os
import re
import sys
from collections import Counter, OrderedDict, defaultdict

ROOT = os.environ.get('OPREP_ROOT', '/home/claude/oprep')
DST = f'{ROOT}/app/assets/content'
MASTER = f'{ROOT}/app/assets/master'
SRC = f'{ROOT}/content'
OL_DIR = os.environ.get('EXAM_OL_DIR', '/mnt/project-files/exam_oneliners')
PACKS_DIR = os.environ.get('EXAM_PACKS_DIR', '/mnt/project-files/exam_packs')
PART = 600
NO_FACT_SUBJECTS = {'maths', 'hindi', 'english', 'reasoning'}
DONOR_CAP = 12  # दाता-फ़ाइल से प्रति टॉपिक अधिकतम वन-लाइनर

GA_EXCLUDE = {'MAT', 'REA', 'ENG', 'HIN'}

# परीक्षा → (वन-लाइनर स्रोत, MCQ स्रोत, ★-लेबल में ज़रूरी शब्द, 0-अध्याय विषय → मास्टर-कोड)
EXAMS = {
    'ntpc': dict(ol=['NT1/NT1.oprep.json', 'NT2/NT2.oprep.json'], donor=['CH/CH.oprep.json', 'CGL1/CGL1.oprep.json'], mcq=['NT1/NT1_MCQ.oprep.json', 'NT2/NT2_MCQ.oprep.json'],
                 key='NTPC', map={'general_awareness': 'GA', 'maths': ['MAT'], 'reasoning': ['REA']}),
    'sscgd': dict(ol=['GD/GD.oprep.json'], donor=['CH/CH.oprep.json', 'CGL1/CGL1.oprep.json', 'MTS/MTS.oprep.json'], mcq=['GD/GD_MCQ.oprep.json'], key='GD',
                  map={'general_awareness': 'GA', 'maths': ['MAT'], 'reasoning': ['REA'], 'english': ['ENG'], 'hindi': ['HIN']}),
    'sipahi': dict(ol=['SIP/SIP.oprep.json'], donor=['MTS/MTS.oprep.json', 'CH/CH.oprep.json'], mcq=['SIP/SIP_MCQ.oprep.json'], key='सिपाही',
                   map={'reasoning': ['REA'], 'english': ['ENG']}),
    'daroga': dict(ol=[], mcq=[], key='दरोगा', map={}),
    'agniveer': dict(ol=['AGV-GD/AGV-GD.oprep.json'], donor=['GD/GD.oprep.json', 'MTS/MTS.oprep.json'], mcq=[], agv=f'{PACKS_DIR}/AGV-GD/mcq.json', key=None, map={}, fresh=True,
                     tags_like='sscgd'),
}

# नए पैक (अग्निवीर) के विषय-id — मौजूदा पैकों के नाम ही
CODE_ID = {'HIS': 'history', 'GEO': 'geography', 'POL': 'polity', 'ECO': 'economy', 'PHY': 'physics', 'CHE': 'chemistry',
           'BIO': 'bio', 'STC': 'general_science', 'ENV': 'environment', 'ART': 'art_culture', 'SGK': 'misc',
           'BHR': 'bihar_gk', 'CA': 'current_affairs', 'MAT': 'maths', 'REA': 'reasoning', 'HIN': 'hindi',
           'ENG': 'english', 'LAW': 'law'}


def jload_gz(p):
    with gzip.open(p, 'rt', encoding='utf-8') as f:
        return json.load(f)


def write_gz(p, obj):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    data = json.dumps(obj, ensure_ascii=False, separators=(',', ':')).encode('utf-8')
    with open(p, 'wb') as raw, gzip.GzipFile(fileobj=raw, mode='wb', compresslevel=9, mtime=0) as g:
        g.write(data)


def norm(s) -> str:
    s = (s or '').lower()
    s = re.sub(r'[\s\u200c\u200d]+', '', s)
    return re.sub(r'[\-–—_:;,.?!।\'"‘’“”()\[\]{}…`]', '', s)


def slug(code: str) -> str:
    return 'mb-' + re.sub(r'[^a-z0-9-]', '', code.lower())


def topic_code(sid: str) -> str:
    return '-'.join(sid.split('-')[:3])


def qtc_add(acc: dict, qt: str, df: int):
    row = acc.setdefault(qt, [0, 0, 0])
    row[max(1, min(3, df)) - 1] += 1


class Master:
    def __init__(self):
        t = jload_gz(f'{MASTER}/tree.json.gz')
        self.subjects = {s['code']: s for s in t['subjects']}
        self.topic = {}
        self.chapter_of = {}
        for s in t['subjects']:
            for c in s['chapters']:
                for tp in c['topics']:
                    self.topic[tp['code']] = tp
                    self.chapter_of[tp['code']] = (s, c)

    def note_kinds(self, code: str) -> list:
        tp = self.topic.get(code) or {}
        kinds = []
        for n in tp.get('nt') or []:
            if n['k'] not in kinds:
                kinds.append(n['k'])
        return kinds


def profile(exam: str) -> dict:
    p = f'{MASTER}/exams/{exam}.json.gz'
    return jload_gz(p) if os.path.exists(p) else {'u': {}, 'subjects': []}


def load_ol(exam_cfg, rels=None, codes=None) -> list:
    """[(sid, ol-id, hi, en, level)] — कई स्रोत हों (NT1 + NT2) तो एक तथ्य एक बार, ऊँचा स्तर।
    [codes] = केवल इन मास्टर-विषयों के (दाता-फ़ाइल से उधार; तब स्तर हमेशा 2 = ☆)"""
    seen = OrderedDict()
    for rel in (exam_cfg['ol'] if rels is None else rels):
        d = json.load(open(f'{OL_DIR}/{rel}', encoding='utf-8'))
        for st in d['subtopics']:
            if codes is not None and st['id'].split('-')[0] not in codes:
                continue
            for it in st['items']:
                hi = (it.get('hi') or '').strip()
                if not hi:
                    continue
                k = it['ol']
                lvl = (it.get('level') or 2) if codes is None else 2
                if k in seen:
                    old = seen[k]
                    seen[k] = (old[0], k, old[2], old[3] or (it.get('en') or '').strip() or None, min(old[4], lvl))
                else:
                    seen[k] = (st['id'], k, hi, (it.get('en') or '').strip() or None, lvl)
    return list(seen.values())


def load_mcq(exam_cfg) -> list:
    seen = OrderedDict()
    for rel in exam_cfg['mcq']:
        d = json.load(open(f'{OL_DIR}/{rel}', encoding='utf-8'))
        for it in d['items']:
            if it['mq'] in seen:
                if it['level'] < seen[it['mq']]['level']:
                    seen[it['mq']] = it
                continue
            seen[it['mq']] = it
    if exam_cfg.get('agv'):
        d = json.load(open(exam_cfg['agv'], encoding='utf-8'))
        for it in d['items']:
            if not it.get('app_ready') or it.get('figure') or not it.get('sid'):
                continue
            it = dict(it, level=2, asked_in=[], model_paper=True)  # मॉडल पेपर — PYQ नहीं
            seen[it['mq']] = it
    return list(seen.values())


def strip_previous(man: dict, ol_files: dict, q_files: dict):
    """पिछली बार का जोड़ा हटाओ (दोबारा चलाना सुरक्षित)"""
    for s in man['subjects']:
        s['chapters'] = [c for c in s.get('chapters', []) if not c['id'].startswith('mb-')]
        for c in s['chapters']:
            for t in c['topics']:
                t.pop('mt', None)
                t.pop('nk', None)
        if 'parts0' in s:
            s['parts'] = s.pop('parts0')
    for k in list(ol_files):
        ol_files[k] = [o for o in ol_files[k] if '-olx-' not in o['id']]
    for sid in list(q_files):
        parts = q_files[sid]
        clean = []
        for part in parts:
            keep = []
            for r in part:
                if '-mx-' in r['id']:
                    continue
                if r.pop('tg', None):
                    r.pop('c', None)
                    r.pop('t', None)
                keep.append(r)
            clean.append(keep)
        while clean and not clean[-1]:
            clean.pop()
        q_files[sid] = clean


def main(argv):
    exams = argv[1:] or ['ntpc', 'sscgd', 'agniveer', 'sipahi', 'daroga']
    master = Master()
    index = jload_gz(f'{DST}/index.json.gz')
    report = {}
    for exam in exams:
        report[exam] = patch_exam(exam, EXAMS[exam], master, index)
    write_gz(f'{DST}/index.json.gz', index)
    os.makedirs(f'{ROOT}/tools/content_pack/out', exist_ok=True)
    rp = f'{ROOT}/tools/content_pack/out/exam_coverage_report.json'
    old = json.load(open(rp, encoding='utf-8')) if os.path.exists(rp) else {}
    old.update(report)
    json.dump(old, open(rp, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    update_pubspec()
    for e, r in report.items():
        print(e, json.dumps(r['counts'], ensure_ascii=False))


def _build():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    os.environ.setdefault('OPREP_ROOT', ROOT)
    import build  # noqa: E402
    return build


def update_pubspec():
    _build().update_pubspec()  # वही नियम: हर सामग्री-फ़ोल्डर pubspec में, flavor सहित


def patch_exam(exam: str, cfg: dict, master: Master, index: list) -> dict:
    rep = Counter()
    dst = f'{DST}/{exam}'
    prof = profile(exam)
    pnodes = prof.get('u') or {}
    fresh = cfg.get('fresh')
    if fresh:
        man = dict(exam=exam, available=True, updated='2026-12-20', stars={'1': 'notes', '2': 'oneliners', '3': 'quiz80'},
                   free_chapters=2, counts={}, qtc={}, pyq_recent_from=2022, subjects=[])
    else:
        man = jload_gz(f'{dst}/manifest.json.gz')
    recent = man.get('pyq_recent_from') or 2022

    # ---- मौजूदा पैक-फ़ाइलें
    ol_files, q_files = {}, {}
    for s in man['subjects']:
        p = f'{dst}/ol/{s["id"]}.json.gz'
        ol_files[s['id']] = jload_gz(p) if os.path.exists(p) else []
        q_files[s['id']] = [jload_gz(f'{dst}/q/{s["id"]}/{i}.json.gz') for i in range(s['parts'])
                            if os.path.exists(f'{dst}/q/{s["id"]}/{i}.json.gz')]
    strip_previous(man, ol_files, q_files)

    ol_items = load_ol(cfg) if cfg['ol'] else []
    mcq_items = load_mcq(cfg) if (cfg['mcq'] or cfg.get('agv')) else []
    ol_by_topic = Counter(topic_code(o[0]) for o in ol_items)
    mq_by_topic = Counter(topic_code(i['sid']) for i in mcq_items if i.get('sid'))

    def relevant_chapter(c) -> bool:
        for tp in c['topics']:
            if ol_by_topic[tp['code']] or mq_by_topic[tp['code']]:
                return True
            for u in tp['subs']:
                n = pnodes.get(u['code'])
                if n and (n[0] > 0 or n[1] > 0):
                    return True
        return False

    # ---- 1) 0-अध्याय विषय (या नया पैक) → मास्टर पेड़
    code_to_subject = {}  # मास्टर-विषय कोड → पैक-विषय id (केवल पेड़ से भरे विषय)
    if fresh:
        codes = [c for c in prof.get('subjects') or [] if c in master.subjects]
        n_by_code = Counter([o[0].split('-')[0] for o in ol_items] + [i['sid'].split('-')[0] for i in mcq_items])
        for code, n in sorted(n_by_code.items()):
            # प्रोफ़ाइल से बाहर का विषय तभी, जब उसमें कम-से-कम 20 चीज़ें हों (1–3 प्रश्न वाला अलग विषय नहीं)
            if code in master.subjects and code not in codes and n >= 20:
                codes.append(code)
        for code in codes:
            ms = master.subjects[code]
            man['subjects'].append(dict(id=CODE_ID[code], hi=ms['hi'], en=ms['en'], q=0, ol=0, parts=0, loose=0,
                                        chapters=[], rec_basis='none'))
            ol_files[CODE_ID[code]] = []
            q_files[CODE_ID[code]] = []
        mapping = {CODE_ID[c]: [c] for c in codes}
    else:
        mapping = dict(cfg['map'])
    for s in man['subjects']:
        want = mapping.get(s['id'])
        if want is None or s.get('chapters'):
            continue
        if want == 'GA':
            seen_codes = {topic_code(o[0]).split('-')[0] for o in ol_items} | {i['sid'].split('-')[0] for i in mcq_items}
            want = [c for c in master.subjects if c not in GA_EXCLUDE and (c in (prof.get('subjects') or []) or c in seen_codes)]
        multi = len(want) > 1
        for code in want:
            code_to_subject[code] = s['id']
            ms = master.subjects[code]
            for c in ms['chapters']:
                if not relevant_chapter(c):
                    rep['chapter_skipped_irrelevant'] += 1
                    continue
                cj = dict(id=slug(c['code']), hi=(f"{ms['hi']} · {c['hi']}" if multi else c['hi']),
                          en=(f"{ms['en']} · {c['hi']}" if multi else None), pro=False, q=0, topics=[])
                for tp in c['topics']:
                    cj['topics'].append(dict(id=slug(tp['code']), hi=tp['hi'], en=None, notes=False, ol=0, q=0, parts=[],
                                             mt=tp['code'], nk=master.note_kinds(tp['code'])))
                s['chapters'].append(cj)
                rep['chapters_added'] += 1
                rep['topics_added'] += len(cj['topics'])

    # ---- 1b) जिस मास्टर-विषय का इस परीक्षा में अपना एक भी वन-लाइनर नहीं (जैसे SSC GD अंग्रेज़ी) — उसी मास्टर बैंक के उसी
    # टॉपिक के वन-लाइनर, समान-स्तर परीक्षा की छँटी फ़ाइल से (☆)। नया तथ्य नहीं; केवल पेड़ से भरे विषयों में।
    own_codes = Counter(o[0].split('-')[0] for o in ol_items)
    filled_codes = set(code_to_subject) | ({c for v in mapping.values() for c in v} if fresh else set())
    need = {c for c in filled_codes if not own_codes[c]}
    if need and cfg.get('donor'):
        have = {o[1] for o in ol_items}
        per_topic = Counter()
        for rel in cfg['donor']:
            got = []
            for o in load_ol(cfg, [rel], need):
                # उधार सीमित: हर टॉपिक में अधिकतम DONOR_CAP (दाता-फ़ाइल का क्रम = उसकी प्राथमिकता)
                if o[1] in have or per_topic[topic_code(o[0])] >= DONOR_CAP:
                    continue
                per_topic[topic_code(o[0])] += 1
                got.append(o)
            ol_items += got
            have |= {o[1] for o in got}
            rep['ol_donor_' + rel.split('/')[0]] += len(got)
            need -= {o[0].split('-')[0] for o in got}
            if not need:
                break

    # ---- 2) पुराने टॉपिक → मास्टर टॉपिक (केवल सबूत: dar_import का bank_sid)
    legacy_mt = {}
    bi = f'{SRC}/{exam}/_bank_import'
    if os.path.isdir(bi):
        votes = defaultdict(Counter)
        for name in ('oneliners', 'questions'):
            p = f'{bi}/{name}.jsonl.gz'
            if not os.path.exists(p):
                continue
            with gzip.open(p, 'rt', encoding='utf-8') as f:
                for line in f:
                    r = json.loads(line)
                    if r.get('topic') and r.get('bank_sid'):
                        votes[r['topic']][topic_code(r['bank_sid'])] += 1
        for tid, cnt in votes.items():
            code, n = cnt.most_common(1)[0]
            if n >= 2 and n >= 0.6 * sum(cnt.values()) and code in master.topic:
                legacy_mt[tid] = code
    for s in man['subjects']:
        for c in s['chapters']:
            for t in c['topics']:
                if t['id'].startswith('mb-'):
                    continue
                code = legacy_mt.get(t['id'])
                if code:
                    t['mt'] = code
                    kinds = master.note_kinds(code)
                    if kinds:
                        t['nk'] = kinds
                    rep['legacy_topic_linked'] += 1

    # मास्टर-टॉपिक → पैक (विषय, अध्याय, टॉपिक) — केवल पेड़ से भरे टॉपिक (पुराने टॉपिक में नई सामग्री नहीं डालते)
    place = {}
    for s in man['subjects']:
        for c in s['chapters']:
            for t in c['topics']:
                if t['id'].startswith('mb-'):
                    place[t['mt']] = (s['id'], c['id'], t['id'])

    # ---- 3) वन-लाइनर
    added_ol = Counter()
    for sid, olid, hi, en, lvl in ol_items:
        p = place.get(topic_code(sid))
        if not p:
            rep['ol_not_placed'] += 1
            continue
        s_id, c_id, t_id = p
        r = OrderedDict(id=f"{exam}-olx-{re.sub(r'[^a-z0-9-]', '', olid.split(':', 1)[-1].lower())}", s=s_id, c=c_id, t=t_id, x=hi)
        if en:
            r['xe'] = en
        r['tier'] = 3 if lvl == 1 else 2
        ol_files[s_id].append(r)
        added_ol[s_id] += 1
        rep['ol_added'] += 1

    # ---- 4) MCQ
    tags_exam = cfg.get('tags_like', exam)
    sys.path.insert(0, f'{SRC}/tags')
    import tagger  # noqa: E402
    thr = json.load(open(f'{SRC}/tags/_stats.json', encoding='utf-8'))['exams'].get(tags_exam, {}).get('thresholds')
    by_text = defaultdict(list)  # सामान्यीकृत पाठ → [(विषय, part-index, record)]
    for s_id, parts in q_files.items():
        for pi, part in enumerate(parts):
            for r in part:
                for k in ('q', 'qe'):
                    if r.get(k):
                        by_text[norm(r[k])].append((s_id, r))
    new_q = defaultdict(list)
    for it in mcq_items:
        sid = it.get('sid')
        p = place.get(topic_code(sid)) if sid else None
        if not p:
            rep['q_not_placed'] += 1
            continue
        s_id, c_id, t_id = p
        hi, en = it['hi'], it.get('en') or {}
        ans = 'abcd'.index(hi['answer']) if hi.get('answer') in ('a', 'b', 'c', 'd') else None
        if ans is None:
            rep['q_no_answer'] += 1
            continue
        hopts = [o['text'].strip() for o in hi['options']]
        eopts = en.get('options')
        if isinstance(eopts, dict):
            eopts = [eopts.get(k) for k in 'abcd'[:len(hopts)]]
        elif isinstance(eopts, list):
            eopts = [(o['text'] if isinstance(o, dict) else o) for o in eopts]
        eopts = [str(o).strip() for o in eopts] if eopts and all(eopts) and len(eopts) == len(hopts) else None
        eq = (en.get('q') or '').strip() or None
        hits = by_text.get(norm(hi['q'])) or (by_text.get(norm(eq)) if eq else None) or []
        if hits:
            done = False
            for hs, r in hits:
                ropts = [norm(o) for o in (r.get('o') or r.get('oe') or [])]
                same = ropts in ([norm(o) for o in hopts], [norm(o) for o in (eopts or [])])
                if hs == s_id and same and r.get('a') == ans:
                    if not r.get('t'):
                        r['c'], r['t'], r['tg'] = c_id, t_id, 1
                        rep['q_legacy_tagged'] += 1
                    else:
                        rep['q_legacy_already_tagged'] += 1
                    done = True
                    break
            if not done:
                rep['q_dup_conflict_skipped'] += 1
            continue
        passage = (hi.get('passage') or '').strip()
        r = OrderedDict(id=f"{exam}-mx-{re.sub(r'[^a-z0-9-]', '', it['mq'].split(':', 1)[-1].lower())}", s=s_id, c=c_id, t=t_id)
        r['q'] = (passage + '\n\n' if passage else '') + hi['q'].strip()
        if eq:
            r['qe'] = eq
        r['o'] = hopts
        if eopts and eopts != hopts:
            r['oe'] = eopts
        r['a'] = ans
        lvl1 = it['level'] == 1 and not it.get('model_paper')
        label = None
        if lvl1:
            yrs = sorted(it.get('asked_in') or [], key=lambda x: x[-4:])
            label = yrs[-1] if yrs else None
            if label and cfg['key'] and cfg['key'] not in label:
                rep['label_dropped'] += 1
                label = None
        if label:
            r['or'] = 'pyq'
            if str(it.get('last_year') or '').isdigit():
                r['y'] = int(it['last_year'])
            r['pl'] = label
        else:
            r['or'] = 'bank'
        fact = (hi.get('fact') or '').strip()
        # build.py की वही सीमाएँ (test/v024_test.dart): गणित/भाषा/तर्क में तथ्य नहीं, ≤161 अक्षर, "?" नहीं, प्रश्न-संदर्भ नहीं
        if fact and s_id not in NO_FACT_SUBJECTS and len(fact) <= 161 and '?' not in fact and 'प्रश्न के समय' not in fact \
                and not re.search(r'\((वन|मद्य|अग्नि)\s*20\d\d\)', fact):
            r['f'] = [fact]
        # प्रकार/स्तर — वही नियम-आधारित टैगर (dar_import.py जैसा)
        src = dict(q_hi=r['q'], q_en=r.get('qe'), options_hi=hopts, options_en=eopts, answer=ans, subject=s_id,
                   origin=r['or'], exam=exam, pyq=dict(year=r.get('y')) if r.get('y') else None)
        try:
            qt, _conf, _qsig, info = tagger.classify(src)
            df = 2
            if thr:
                sc, _ = tagger.difficulty_score(tags_exam, src, qt, info)
                df = 1 if sc < thr[0] else (2 if sc < thr[1] else 3)
        except Exception:  # noqa: BLE001 — टैगर न चले तो सादा/मध्यम
            qt, df = 'simple', 2
            rep['tagger_fallback'] += 1
        if qt != 'simple':
            r['qt'] = qt
        if qt == 'match':
            _build().add_match_layout(exam, r)  # सुमेलन की दो सूचियाँ — build.py/qlayout.py का वही parser
        r['df'] = df
        new_q[s_id].append(r)
        by_text[norm(hi['q'])].append((s_id, r))
        rep['q_added'] += 1
        rep['q_added_pyq' if r['or'] == 'pyq' else 'q_added_bank'] += 1

    # ---- 5) फ़ाइलें लिखो + गिनती दोबारा (केवल बदले विषय)
    touched = {s['id'] for s in man['subjects'] if any(c['id'].startswith('mb-') for c in s['chapters'])}
    os.makedirs(dst, exist_ok=True)
    for s in man['subjects']:
        sid = s['id']
        if sid not in touched:
            continue
        parts = q_files.get(sid, [])
        if new_q[sid]:
            s.setdefault('parts0', s['parts'])
            nq = new_q[sid]
            for i in range(0, len(nq), PART):
                parts.append(nq[i:i + PART])
        for i, part in enumerate(parts):
            write_gz(f'{dst}/q/{sid}/{i}.json.gz', part)
        # पिछली बार की बची अतिरिक्त part-फ़ाइलें
        i = len(parts)
        while os.path.exists(f'{dst}/q/{sid}/{i}.json.gz'):
            os.remove(f'{dst}/q/{sid}/{i}.json.gz')
            i += 1
        s['parts'] = len(parts)
        if ol_files.get(sid):
            write_gz(f'{dst}/ol/{sid}.json.gz', ol_files[sid])
        # गिनती
        topics = {t['id']: t for c in s['chapters'] for t in c['topics']}
        chap = {c['id']: c for c in s['chapters']}
        tq, tqtc, tpyc, tparts, tpyq, tpyq5 = Counter(), defaultdict(dict), defaultdict(dict), defaultdict(set), Counter(), Counter()
        cq, cqtc, cpyq = Counter(), defaultdict(dict), Counter()
        sq, sqtc, spyc, loose = 0, {}, {}, 0
        for pi, part in enumerate(parts):
            for r in part:
                qt, df = r.get('qt', 'simple'), r.get('df', 2)
                sq += 1
                qtc_add(sqtc, qt, df)
                pyq = r.get('or') == 'pyq'
                if pyq:
                    qtc_add(spyc, qt, df)
                t = r.get('t')
                c = r.get('c')
                if t in topics:
                    tq[t] += 1
                    qtc_add(tqtc[t], qt, df)
                    tparts[t].add(pi)
                    if pyq:
                        qtc_add(tpyc[t], qt, df)
                        tpyq[t] += 1
                        if (r.get('y') or 0) >= recent:
                            tpyq5[t] += 1
                else:
                    loose += 1
                if c in chap:
                    cq[c] += 1
                    qtc_add(cqtc[c], qt, df)
                    if pyq:
                        cpyq[c] += 1
        tol = Counter(o.get('t') for o in ol_files.get(sid, []))
        for c in s['chapters']:
            c['q'] = cq[c['id']]
            c['qtc'] = cqtc[c['id']]
            c['pyq'] = cpyq[c['id']]
            for t in c['topics']:
                t['q'] = tq[t['id']]
                t['ol'] = tol[t['id']]
                t['parts'] = sorted(tparts[t['id']])
                t['qtc'] = tqtc[t['id']]
                t['pyc'] = tpyc[t['id']]
                t['pyq'] = tpyq[t['id']]
                t['pyq5'] = tpyq5[t['id']]
        s['q'] = sq
        s['qtc'] = sqtc
        s['pyc'] = spyc
        s['loose'] = loose
        s['ol'] = len(ol_files.get(sid, []))
        # ख़ाली अध्याय/टॉपिक नहीं (न नोट्स, न वन-लाइनर, न प्रश्न)
        full = [dict(c, topics=list(c['topics'])) for c in s['chapters']]
        for c in s['chapters']:
            if c['id'].startswith('mb-'):
                c['topics'] = [t for t in c['topics'] if t['q'] or t['ol'] or t.get('nk')]
        s['chapters'] = [c for c in s['chapters'] if c['topics']]
        if not s['chapters'] and s['q']:
            # विषय के किसी टॉपिक में अपनी सामग्री नहीं (प्रश्न केवल विषय-स्तर पर) — फिर भी भाग/टॉपिक चुनाव ख़ाली न रहे;
            # बटन पूरे विषय के MCQ पर जाते हैं (study_pick.dart → fallbackTabs)
            s['chapters'] = full
            rep['subject_kept_empty_topics'] += 1
    # नए पैक: बिना सामग्री वाले विषय हटाओ
    man['subjects'] = [s for s in man['subjects'] if s['q'] or s['ol']]

    # manifest-स्तर गिनती (बदले पैक में दोबारा; दरोगा जैसे केवल-लिंक वाले में build.py की गिनती वही)
    tps = [t for s in man['subjects'] for c in s['chapters'] for t in c['topics']]
    counts = dict(man.get('counts') or {}, notes=sum(1 for t in tps if t.get('notes')), master_notes=sum(1 for t in tps if t.get('nk')))
    if touched or fresh:
        qtc = {}
        for s in man['subjects']:
            for k, row in (s.get('qtc') or {}).items():
                acc = qtc.setdefault(k, [0, 0, 0])
                for i in range(3):
                    acc[i] += row[i]
        man['qtc'] = qtc
        counts.update(q=sum(s['q'] for s in man['subjects']), ol=sum(s['ol'] for s in man['subjects']))
    man['counts'] = counts
    man['counts'].setdefault('mocks', 0)
    write_gz(f'{dst}/manifest.json.gz', man)
    for e in index:
        if e['exam'] == exam:
            e['available'] = True
            e['counts'] = dict(man['counts'])
    rep_counts = dict(subjects=len(man['subjects']), topics=len(tps), **man['counts'],
                      topics_with_notes=sum(1 for t in tps if t.get('notes') or t.get('nk')),
                      pyq=sum(sum(r.get('or') == 'pyq' for part in q_files.get(s['id'], []) for r in part)
                              for s in man['subjects'] if s['id'] in touched))
    return dict(counts=rep_counts, log=dict(sorted(rep.items())))


if __name__ == '__main__':
    main(sys.argv)
