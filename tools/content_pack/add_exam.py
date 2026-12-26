#!/usr/bin/env python3
"""नई परीक्षा का पैक बनाता है: विश्लेषण-पुस्तिकाओं (exam_packs/subject_books), स्टडी नोट्स और मास्टर बैंक से। नया तथ्य या प्रश्न नहीं लिखता।

निदेशक, 26 दिसं 2026: हर दिखने वाली परीक्षा का अपना विश्लेषण, ALFA नोट, वन-लाइनर और MCQ; पहले बिहार की परीक्षाएँ।
टॉपिक = जिनका QA-पास ALFA नोट है। बनता है:
  app/assets/content/<exam>/  manifest, q/, mocks/, ol/ (ख़ाली), blueprint, info, essentials
  content/fixes/study_notes_map.json, content/exam_notes/<exam>.json.gz, content/fill_oneliners/exam_rows.json.gz में उसी परीक्षा का हिस्सा
नोट, वन-लाइनर और कम MCQ वाले टॉपिक की भराई इसके बाद की कड़ी करती है:
  python3 -I tools/content_pack/add_exam.py bssc <मास्टर पैक का full फ़ोल्डर>
  python3 tools/guru/gen_topic_analysis.py bssc && tools/content_pack/run_fixes.sh
एक ही इनपुट पर हर बार वही नतीजा। पहले से छपी परीक्षा पर दोबारा न चलाएँ (छात्र की प्रगति प्रश्न-ID पर टिकी है; ID नहीं बदलतीं, पर प्रश्न घट सकते हैं)।
"""
import collections, glob, hashlib, json, math, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from add_study_notes import write  # noqa: E402
from apply_fixes import PACK, ROOT, read  # noqa: E402
from clean_text import clean  # noqa: E402
from fill_mcq import good, key, words  # noqa: E402

MNT = '/mnt/project-files/exam_packs/'
sys.path.append(MNT + 'exam_analysis/tools')
from forms import form  # noqa: E402

SUBJECTS = [  # पैक का विषय, हिंदी, English, मास्टर बैंक के विषय
    ('history', 'इतिहास', 'History', ['HIS']), ('geography', 'भूगोल', 'Geography', ['GEO']), ('polity', 'भारतीय राजव्यवस्था', 'Indian Polity', ['POL']),
    ('economy', 'अर्थव्यवस्था', 'Economy', ['ECO']), ('bihar_gk', 'बिहार सामान्य ज्ञान', 'Bihar GK', ['BHR']), ('physics', 'भौतिकी', 'Physics', ['PHY']),
    ('chemistry', 'रसायन विज्ञान', 'Chemistry', ['CHE']), ('bio', 'जीव विज्ञान', 'Biology', ['BIO']),
    ('general_science', 'पर्यावरण, कंप्यूटर और विज्ञान-तकनीक', 'Environment, Computer & Sci-Tech', ['ENV', 'STC']),
    ('misc', 'स्थिर सामान्य ज्ञान और कला-संस्कृति', 'Static GK, Art & Culture', ['SGK', 'ART']), ('current_affairs', 'समसामयिकी', 'Current Affairs', ['CA']),
    ('maths', 'गणित', 'Mathematics', ['MAT']), ('reasoning', 'तर्कशक्ति (मानसिक क्षमता)', 'Reasoning (Mental Ability)', ['REA']), ('hindi', 'हिंदी', 'Hindi', ['HIN'])]
QT = {'नकारात्मक (कौन नहीं)': 'negative', 'कथन वाले': 'statement', 'सुमेलन (जोड़ी)': 'match', 'क्रम / कालक्रम': 'sequence', 'अभिकथन-कारण': 'assertion', 'गणना': 'numeric'}
CHAPTER_EN = {'STC-COM': 'Computer and Information Technology'}
TOPIC_EN = {}
CFG = {
    'bssc': {
        'ab': 'BSC', 'src': ('subject_books/BSC_COMMON/bsc_pyq_questions.json', 'subject_books/BSC_COMMON/bsc_pyq_hin.json'), 'missing': 'missing_topics_25dec/bssc',
        'recent': 2020, 'updated': '2026-12-26', 'n': 150, 'min': 135, 'mark': 4, 'neg': 1,
        'sections': [(50, ['HIS', 'GEO', 'POL', 'ECO', 'BHR', 'SGK', 'ART', 'CA']), (50, ['PHY', 'CHE', 'BIO', 'ENV', 'STC', 'MAT']), (50, ['REA'])],
        'like': 'inter',  # विषय-अनुपात इंटर स्तर की प्रारंभिक पालियों से
        # 15 में से केवल वे पालियाँ जिनका असली रूप साफ़ है: 16.02.2015 में दो सेट मिले हैं और 24.12.2022 की पाली दर्ज नहीं
        'papers': {
            'BSSC-2020-12-25-S1-HIN': ('BSSC प्रथम इंटर स्तरीय मुख्य परीक्षा: हिंदी, 25.12.2020', 'BSSC 1st Inter Level Mains: Hindi, 25.12.2020', 100, 135),
            'BSSC-2018-12-08-S1': ('BSSC प्रथम इंटर स्तरीय (पुनर्परीक्षा) 08.12.2018, पाली 1', 'BSSC 1st Inter Level (re-exam) 08.12.2018, Shift 1', 150, 135),
            'BSSC-2018-12-08-S2': ('BSSC प्रथम इंटर स्तरीय (पुनर्परीक्षा) 08.12.2018, पाली 2', 'BSSC 1st Inter Level (re-exam) 08.12.2018, Shift 2', 150, 135),
            'BSSC-2018-12-09-S1': ('BSSC प्रथम इंटर स्तरीय (पुनर्परीक्षा) 09.12.2018, पाली 1', 'BSSC 1st Inter Level (re-exam) 09.12.2018, Shift 1', 150, 135),
            'BSSC-2018-12-09-S2': ('BSSC प्रथम इंटर स्तरीय (पुनर्परीक्षा) 09.12.2018, पाली 2', 'BSSC 1st Inter Level (re-exam) 09.12.2018, Shift 2', 150, 135),
            'BSSC-2018-12-10-S1': ('BSSC प्रथम इंटर स्तरीय (पुनर्परीक्षा) 10.12.2018, पाली 1', 'BSSC 1st Inter Level (re-exam) 10.12.2018, Shift 1', 150, 135),
            'BSSC-2016-03-27-S1-GS': ('BSSC द्वितीय स्नातक स्तरीय मुख्य परीक्षा: सामान्य ज्ञान, 27.03.2016', 'BSSC 2nd Graduate Level Mains: General Knowledge, 27.03.2016', 150, 135),
            'BSSC-2013-01-27-S1-GS': ('BSSC संयुक्त स्नातक स्तरीय मुख्य परीक्षा: सामान्य ज्ञान, 27.01.2013', 'BSSC Graduate Level Mains: General Knowledge, 27.01.2013', 150, 135)},
        'label': {'2011-12-18': 'BSSC सचिवालय सहायक प्रारंभिक परीक्षा', '2013-01-27': 'BSSC संयुक्त स्नातक स्तरीय मुख्य परीक्षा',
                  **dict.fromkeys(('2015-02-16', '2015-02-23'), 'BSSC द्वितीय स्नातक स्तरीय प्रारंभिक परीक्षा'), '2016-03-27': 'BSSC द्वितीय स्नातक स्तरीय मुख्य परीक्षा',
                  **dict.fromkeys(('2017-01-29', '2017-02-05'), 'BSSC प्रथम इंटर स्तरीय प्रारंभिक परीक्षा'),
                  **dict.fromkeys(('2018-12-08', '2018-12-09', '2018-12-10'), 'BSSC प्रथम इंटर स्तरीय (पुनर्परीक्षा)'),
                  '2020-12-25': 'BSSC प्रथम इंटर स्तरीय मुख्य परीक्षा', '2022-12-24': 'BSSC तृतीय स्नातक स्तरीय प्रारंभिक परीक्षा'},
        # बिना चित्र के हल न होने वाले या मिटे/ग़लत छपे प्रश्न
        'drop': {'MQ-097042', 'MQ-097041', 'MQ-107460', 'MQ-091025'},
        'ca': 'agniveer', 'ca_more': ('ntpc', 'mb-ca-bhr-01')},
}
TOP = 40  # हर टॉपिक में कम से कम इतने प्रश्न, जहाँ तक बैंक में हिंदी + English + व्याख्या वाले हों
DEV = re.compile('[ऀ-ॿ]')
JUNK = re.compile(r'\d{1,3}\s*\.\s*(?=\S.*(?:\(\s*1\s*\)|\?))')  # विकल्प में घुसा अगला प्रश्न: "स्वामी अग्निवेश134.1860 में…(1)…"
OLD = [('पेफ', 'फे'), ('पुफ', 'फु'), ('पैफ', 'फै'), ('पफ', 'फ'), ('वुफ', 'कु'), ('आॅ', 'ऑ'), ('अॅ', 'ऑ'), ('अॉ', 'ऑ')]  # पुराने फ़ॉन्ट के टूटे अक्षर

LIST = re.compile(r'(?<=[ऀ-ॿ:])([1-9])\.(?=[ऀ-ॿA-Z])')  # "करें:1.गरीबी2.जनसंख्या" की पंक्तियाँ अलग
GLUE = re.compile(r'(?<=\d)(?=[अ-ह])(?!(?:वें|वीं|वाँ|वां|वी|वा|रा|री|ला|ली|था|थी|ठा|ठी)(?![ऀ-ॿ]))|(?<![A-Za-z])(?<=[A-Z])(?=[क-ह])')  # "50रुपए", "Bखोल"


def tidy(s):
    s = clean(str(s))
    for a, b in OLD:
        s = s.replace(a, b)
    s = LIST.sub(lambda m: f'\n{m[1]}. ', s) if len(LIST.findall(s)) > 2 else s
    return GLUE.sub(' ', s).strip()


def option(s):
    return tidy(JUNK.split(str(s), maxsplit=1)[0]) or tidy(s)


def word_row(it):
    """हिंदी की शब्द-सूची की पंक्ति: "अंत का विलोम: आदि", "सप्ताह → साप्ताहिक (विशेषण)" """
    w, a, h = it['word'], it['answer'], it['head'][1]
    if h in ('पर्याय', 'विलोम', 'एक अर्थ'):
        return f'{w} का {h}: {a}'
    if h in ('विशेषण', 'स्त्रीलिंग'):
        return f'{w} → {a} ({h})'
    return f'शुद्ध रूप: {w} (अशुद्ध: {a})' if it['head'][0] == 'शुद्ध' else f'{w}: {a}'


def texts(x):
    return [o['text'] if isinstance(o, dict) else str(o) for o in x.get('options') or []]


def broken(q):
    t = q['q'] + ' '.join(q['o'])
    return len({re.sub(r'\s', '', x) for x in q['o']}) < 4 or any(not x for x in q['o']) or any(len(x) > 160 for x in q['o']) or '�' in t or re.search('[ा-ौ][ा-ौ]|(?<![ऀ-ॿ])[ा-ौ]', t)


def fields(hq, ho, a, en, x, xe, s, d):
    q = {'q': tidy(hq), 'o': [option(o) for o in ho], 'a': a}
    if en and en[0] and len(en[1]) == 4 and not DEV.search(en[0] + ' '.join(en[1])):
        q['qe'] = clean(en[0]).strip()
        if [clean(o).strip() for o in en[1]] != q['o']:
            q['oe'] = [clean(o).strip() for o in en[1]]
    q['df'] = d
    f = QT.get(form({'T': q['q'], 'O': q['o'], 's': s}))
    if s == 'MAT':
        f = f or 'numeric'
    if f:
        q['qt'] = f
    if x:
        q['x'] = tidy(x)
        if xe and not DEV.search(xe):
            q['xe'] = xe
    return q


def main(exam, master):
    k, base = CFG[exam], os.path.join(PACK, exam)
    names_en = json.load(open(f'{ROOT}/app/assets/master/names_en.json', encoding='utf-8'))
    tree = read(f'{ROOT}/app/assets/master/tree.json.gz')
    chap = {c['code']: c for s in tree['subjects'] for c in s['chapters']}
    top = {t['code']: t['hi'] for c in chap.values() for t in c['topics']}
    known = {}  # ऐप में पहले से चल रहे नाम
    for p in sorted(glob.glob(f'{PACK}/*/manifest.json.gz')):
        if f'/{exam}/' not in p:
            for t in (t for s in read(p)['subjects'] for c in s['chapters'] for t in c['topics']):
                if t.get('mt') and t['id'] == 'mb-' + t['mt'].lower():
                    known.setdefault(t['mt'], (t['hi'], t['en']))

    # ---- नोट: विषय-पुस्तिकाओं वाले (नक़्शे से) और छूटे टॉपिक वाले (पाठ सहित)
    note_map, ready = {}, {}
    for p in sorted(glob.glob(f"{MNT}study_notes/2026-12-24/{k['ab']}/json/*.json")):
        for b in json.load(open(p, encoding='utf-8'))['blocks']:
            for t in b.get('topics') or []:
                note_map.setdefault('mb-' + t['key'].lower(), []).append([f"{k['ab']}/json/{os.path.basename(p)}", t['key']])
    for i in open(f"{MNT}{k['missing']}/PASS_सूची.txt", encoding='utf-8').read().split():
        n = json.load(open(f"{MNT}{k['missing']}/notes/{i}.json", encoding='utf-8'))
        ready[i] = {'md': n['md'], **({'md_en': n['md_en']} if n.get('md_en') else {})}
    # समसामयिकी: वही ताज़ा नोट, जिनमें किसी दूसरी परीक्षा में पूछे जाने का दावा नहीं
    for p in sorted(glob.glob(f"{PACK}/{k['ca']}/notes/mb-ca-*.json.gz")):
        n = read(p)
        ready[n['topic']] = {f: n[f] for f in ('md', 'md_en') if n.get(f)}
    ex2, tid = k['ca_more']
    md = read(f'{PACK}/{ex2}/notes/{tid}.json.gz')['md']
    ready[tid] = {'md': re.sub(r' \(202\d(?:, 202\d)*\)', '', re.sub(r'^> \*\*[^\n]*वर्ष वाली[^\n]*\n\n|^> वर्ष वाली[^\n]*\n\n', '', md, flags=re.M))}
    assert not set(note_map) & set(ready), set(note_map) & set(ready)
    codes = {i[3:].upper() for i in (*note_map, *ready)}

    # ---- प्रश्न
    M = {}
    for p in sorted(glob.glob(f'{master}/subjects/*/*.json.gz')):
        for q in read(p)['q']:
            M[q['id']] = q
    book = {}
    ab = k['ab'].lower()
    for p in sorted(glob.glob(f"{MNT}subject_books/{k['ab']}_*/{ab}_*_mcq.json")):
        for m in json.load(open(p, encoding='utf-8'))['items']:
            book.setdefault('MQ-' + m['mq'].split('MQ-')[-1], m)
    sub_of = {c: s for s, _, _, cs in SUBJECTS for c in cs}
    real, papers, stat = {}, collections.defaultdict(list), collections.Counter()
    for src in k['src']:
        d = json.load(open(MNT + src, encoding='utf-8'))
        for r in d if isinstance(d, list) else d['questions']:
            i, code = r['qbank_id'], r['code'][:10]
            if i in k['drop']:
                stat['चित्र के बिना या टूटे'] += 1
                continue
            m, b = M.get(i), book.get(i)
            if not m or not m.get('o') or len(m['o']) != 4 or b and 'संदिग्ध' in str(b.get('verified')):
                stat['मास्टर बैंक से बाहर (अधूरा/चित्र)'] += 1
                continue
            hq, ho, a, x, en, xe = m['q'], m['o'], m['a'], m.get('x') or r.get('fact'), (m.get('qe'), m.get('oe') or m['o']), m.get('xe')
            if b:
                h, e = b['hi'], b.get('en')
                opts = texts(h)
                if len(opts) == 4 and 'abcd'.index(h['answer']) == a:  # पुस्तिका का साफ़ किया पाठ
                    hq, ho = '\n'.join(filter(None, [h.get('passage'), h['q']])), opts
                    x = h.get('solution') or h.get('fact') or x
                    if e and len(texts(e)) == 4:
                        en = ('\n'.join(filter(None, [e.get('passage'), e['q']])), texts(e))
                        xe = e.get('solution') or e.get('fact') or xe
            q = fields(hq, ho, a, en, x if x and len(x) > 8 else None, xe, r['s'], m.get('df') or 2)
            if broken(q):
                stat['टूटा पाठ'] += 1
                continue
            s = sub_of[code.split('-')[0]]
            q = {'id': f'{exam}-q-{i[3:]}', 's': s, **q, 'or': 'pyq', 'y': r['year'], 'pl': k['label'][r['date']] + ' ' + r['date'] + (f", पाली {r['shift'][1:]}" if r['date'].startswith('2018') else '')}
            if code in codes:
                q.update(c='mb-' + code[:7].lower(), t='mb-' + code.lower())
            if q['id'] not in real:
                real[q['id']] = q
                stat['असली'] += 1
            papers[r['paper']].append(real[q['id']])
    rows = collections.defaultdict(list)
    seen = set()
    for q in real.values():
        if q.get('t') and not q['t'].startswith('mb-ca-') and key(q) not in seen:  # 2011–2022 की ख़बरें केवल असली पेपर में, अभ्यास में नहीं
            seen.add(key(q))
            rows[q['t']].append(q)
    near = {t: [words(q) for q in v] for t, v in rows.items()}

    def add(code, i, q, src):
        t = 'mb-' + code.lower()
        w = words(q)
        if key(q) in seen or t not in rows and code not in codes or any(len(w & b) >= .75 * min(len(w), len(b)) for b in near.setdefault(t, [])) and code[:3] not in ('MAT', 'REA'):
            return
        seen.add(key(q))
        near[t].append(w)
        rows[t].append({'id': f'{exam}-{i}', 's': sub_of[code.split('-')[0]], 'c': t[:-3], 't': t, **q, 'or': 'bank'})
        stat[src] += 1

    for i, m in sorted(book.items()):  # पुस्तिका के बाकी MCQ (दूसरी परीक्षाओं के, नाम हटाकर)
        code, h, e = m['sid'][:10], m['hi'], m.get('en')
        if f'{exam}-q-{i[3:]}' in real or code not in codes or len(texts(h)) != 4 or 'BSSC' in m['kind'] or m['mq'].startswith('MQ:BSSC'):
            continue
        q = fields('\n'.join(filter(None, [h.get('passage'), h['q']])), texts(h), 'abcd'.index(h['answer']),
                   ('\n'.join(filter(None, [e.get('passage'), e['q']])), texts(e)) if e else None,
                   h.get('solution') or h.get('fact'), (e or {}).get('solution') or (e or {}).get('fact') or (M.get(i) or {}).get('xe'), code[:3], (M.get(i) or {}).get('df') or 2)
        if not broken(q):
            add(code, 'bk-' + i[3:], q, 'पुस्तिका')
    by = collections.defaultdict(list)
    for i, m in M.items():
        if m['or'] == 'alfa' and m['t'] in codes and not m['t'].startswith('CA-') and m.get('x') and m.get('xe') and len(m.get('o') or []) == 4:
            by[m['t']].append(m)
    for code in sorted(by):
        for m in sorted(by[code], key=lambda m: (hashlib.md5(m['id'].encode()).hexdigest())):
            if len(rows['mb-' + code.lower()]) >= TOP:
                break
            q = fields(m['q'], m['o'], m['a'], (m.get('qe'), m.get('oe') or m['o']), re.sub(r'^\([a-d]\)\s*', '', m['x']), m['xe'], code[:3], m.get('df') or 2)
            if good(q, sub_of[code.split('-')[0]]) and not broken(q):
                add(code, 'al-' + m['id'][3:], q, 'मास्टर बैंक')
    caman = read(f"{PACK}/{k['ca']}/manifest.json.gz")
    for n in range(next(s['parts'] for s in caman['subjects'] if s['id'] == 'current_affairs')):
        for q in read(f"{PACK}/{k['ca']}/q/current_affairs/{n}.json.gz"):
            if q.get('t') in ready and q.get('or') != 'pyq' and '-ca-' in q['id']:
                j = q['id'].split('-ca-')[-1]
                add(q['t'][3:].upper(), 'ca-' + j, {f: q[f] for f in ('q', 'qe', 'o', 'oe', 'a', 'df', 'qt', 'x', 'xe') if q.get(f) is not None}, 'समसामयिकी')

    # ---- वन-लाइनर: परीक्षा की पुस्तिका (hi + en) और छूटे टॉपिक; भराई fill_oneliners.py में
    ol = collections.defaultdict(list)
    for p in sorted(glob.glob(f"{MNT}subject_books/{k['ab']}_*/{ab}_*_oneliners.json")):
        for st in json.load(open(p, encoding='utf-8'))['subtopics']:
            for it in st['items']:
                if it.get('head') == ['पूरा मुहावरा', 'रिक्त में आया शब्द']:  # छपी सूची का रूप; अकेली पंक्ति में अर्थ नहीं बनता
                    continue
                ol['mb-' + st['id'][:10].lower()].append([tidy(it.get('hi') or word_row(it)), it.get('en') or '', int(it.get('layer') or 2)])
    for t, v in json.load(open(f"{MNT}{k['missing']}/ol.json", encoding='utf-8')).items():
        ol[t] += [[tidy(r['x']), r.get('xe') or '', r['tier']] for r in v]
    for r in read(f"{PACK}/{k['ca']}/ol/current_affairs.json.gz"):
        if r.get('t') in ready:
            ol[r['t']].append([r['x'], r.get('xe') or '', r.get('tier') or 2])
    ol = {t: v for t, v in sorted(ol.items()) if t[3:].upper() in codes}

    # ---- पैक
    man = {'exam': exam, 'available': True, 'updated': k['updated'], 'stars': {'1': 'notes', '2': 'oneliners', '3': 'quiz80'}, 'free_chapters': 2,
           'counts': {'q': 0, 'ol': 0, 'notes': 0, 'mocks': 0, 'master_notes': 0}, 'qtc': {}, 'pyq_recent_from': k['recent'], 'subjects': []}

    def tally(acc, q):
        acc.setdefault(q.get('qt', 'simple'), [0, 0, 0])[q['df'] - 1] += 1

    real_w = collections.Counter(r['s'] for r in json.load(open(MNT + k['src'][0], encoding='utf-8'))['questions'] if r['level'] == k['like'] and r['stage'] == 'prelim')
    bp = collections.Counter()
    for n, ss in k['sections']:  # खंड के भीतर बड़े शेष से पूर्णांक
        tot = sum(real_w[s] for s in ss)
        raw = {s: n * real_w[s] / tot for s in ss}
        got = {s: math.floor(v) for s, v in raw.items()}
        for s in sorted(ss, key=lambda s: (got[s] - raw[s], s))[:n - sum(got.values())]:
            got[s] += 1
        for s, v in got.items():
            bp[sub_of[s]] += v
    for sid, hi, en, cs in SUBJECTS:
        S = {'id': sid, 'hi': hi, 'en': en, 'q': 0, 'ol': 0, 'parts': 0, 'loose': 0, 'chapters': [], 'qtc': {}, 'pyc': {}, 'rec_basis': 'none'}
        flat = []
        for c in (c for x in cs for c in sorted(chap) if c.startswith(x + '-') and any(t.startswith(c + '-') for t in codes)):
            C = {'id': 'mb-' + c.lower(), 'hi': chap[c]['hi'], 'en': CHAPTER_EN.get(c) or names_en[chap[c]['hi']], 'pro': len(S['chapters']) >= 2, 'q': 0, 'topics': [], 'qtc': {}, 'pyq': 0}
            for t in sorted(t for t in codes if t.startswith(c + '-')):
                tid = 'mb-' + t.lower()
                hi2, en2 = known.get(t) or (top[t], TOPIC_EN.get(t) or names_en[top[t]])
                T = {'id': tid, 'hi': hi2, 'en': en2, 'notes': False, 'ol': 0, 'q': 0, 'parts': [], 'mt': t, 'qtc': {}, 'pyc': {}, 'pyq': 0, 'pyq5': 0}
                qs = sorted(rows[tid], key=lambda q: (q['or'] != 'pyq', -(q.get('y') or 0), q['id']))
                for q in qs:
                    T['parts'] = sorted({*T['parts'], len(flat) // 600})
                    flat.append(q)
                    for x in (man, S, C, T):
                        tally(x['qtc'], q)
                    for x in (S, C, T):
                        x['q'] += 1
                    if q['or'] == 'pyq':
                        tally(S['pyc'], q), tally(T['pyc'], q)
                        C['pyq'] += 1
                        T['pyq'] += 1
                        T['pyq5'] += q['y'] >= k['recent']
                C['topics'].append(T)
            S['chapters'].append(C)
        for n in range(0, len(flat), 600):
            write(f'{base}/q/{sid}/{n // 600}.json.gz', flat[n:n + 600])
        S['parts'] = math.ceil(len(flat) / 600)
        man['counts']['q'] += len(flat)
        if bp[sid]:
            S['bp'] = bp[sid]
        man['subjects'].append(S)
        write(f'{base}/ol/{sid}.json.gz', [])
    index = []
    for pid, (hi, en, total, mins) in k['papers'].items():
        qs = papers[pid]
        assert len(qs) >= .75 * total, (pid, len(qs))
        y = int(pid.split('-')[1])
        meta = {'id': f'{exam}-mock-pyq-' + pid[5:].lower(), 'kind': 'pyq_paper', 'hi': hi + ' (PYQ)', 'en': en + ' (PYQ)', 'year': y, 'date': pid[5:15], 'n': len(qs), 'total_q': total, 'dropped': total - len(qs),
                'duration_min': math.ceil(mins * len(qs) / total), 'orig_duration_min': mins,
                'marking': {'correct': k['mark'], 'wrong': k['neg'], 'basis': 'info_json', 'note': 'हर ग़लत उत्तर पर 1 अंक कटेगा'}, 'complete': False, 'source': 'ALFA प्रश्न-बैंक v1.3 (BSSC)'}
        index.append(meta)
        write(f"{base}/mocks/{meta['id']}.json.gz", {**meta, 'questions': qs})
    index.sort(key=lambda m: (-m['year'], m['id']))
    write(f'{base}/mocks/index.json.gz', index)
    man['counts']['mocks'] = len(index)
    write(f'{base}/manifest.json.gz', man)
    counts = {s: bp[s] for s, *_ in SUBJECTS if bp[s]}
    info = json.load(open(f'{ROOT}/content/{exam}/info.json', encoding='utf-8'))
    write(f'{base}/info.json.gz', info)
    write(f'{base}/blueprint.json.gz', {'exam': exam, 'total_q': k['n'], 'duration_min': k['min'], 'marks_per_q': k['mark'], 'negative': k['neg'], 'weights': {s: float(v) for s, v in counts.items()}, 'counts': counts,
                                        'basis': 'खंड: सामान्य अध्ययन 50, सामान्य विज्ञान और गणित 50, मानसिक क्षमता 50; खंड के भीतर इंटर स्तर की असली प्रारंभिक पालियों (2017–18) का अनुपात', 'source': info.get('source'), 'part_d': None})
    write(f'{base}/essentials.json.gz', read(f"{PACK}/{k.get('kit', 'daroga')}/essentials.json.gz"))
    # ---- कड़ी के इनपुट
    p = f'{ROOT}/content/fixes/study_notes_map.json'
    plan = json.load(open(p, encoding='utf-8'))
    plan[exam] = dict(sorted(note_map.items()))
    with open(p, 'w', encoding='utf-8') as f:
        json.dump(plan, f, ensure_ascii=False, indent=0)
    write(f'{ROOT}/content/exam_notes/{exam}.json.gz', dict(sorted(ready.items())))
    p = f'{ROOT}/content/fill_oneliners/exam_rows.json.gz'
    write(p, {**read(p), exam: ol})
    p = f'{PACK}/index.json.gz'
    ix = [e for e in read(p) if e['exam'] != exam]
    write(p, ix + [{'exam': exam, 'name_hi': info['name_hi'], 'name_en': info['name_en'], 'available': True, 'counts': man['counts']}])
    print(exam, man['counts'], dict(stat), 'टॉपिक', len(codes), 'नोट', len(note_map), '+', len(ready), 'वन-लाइनर', sum(map(len, ol.values())), 'English', sum(bool(r[1]) for v in ol.values() for r in v))
    print('blueprint', counts)
    n = sorted((len(rows['mb-' + c.lower()]), c) for c in codes)
    print('कम प्रश्न', n[:25], 'व्याख्या बिना', sum(not q.get('x') for v in rows.values() for q in v), 'English बिना', sum(not q.get('qe') for v in rows.values() for q in v))


if __name__ == '__main__':
    main(*sys.argv[1:3])
