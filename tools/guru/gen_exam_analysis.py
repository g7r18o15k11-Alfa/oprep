#!/usr/bin/env python3
"""ऐप का "परीक्षा विश्लेषण" पन्ना: पाँचों परीक्षाओं में किस विषय और टॉपिक से एक पेपर में औसत कितने प्रश्न, ताज़ा बनाम पहले।

केवल असली पेपरों की गिनती, कोई अनुमान/AI नहीं। स्रोत (सब जाँच में पास):
  सिपाही, दरोगा   प्रश्न-बैंक_v1.3/ऐप-डेटा/*.jsonl.gz; ताज़ा 2024–26 और 2021–26 (analysis/परीक्षा-ट्रेंड_v2 वाली ही सीमा)
  NTPC, SSC GD   exam_packs/exam_analysis/tools/load.py: पास हुई पूरी-परीक्षा विश्लेषण PDF का ही डेटा, समूह और खंड (cfg.py)
  अग्निवीर GD      exam_packs/remaining/AGV2/agv_pyq_questions.json; 2026 बनाम 2023–25
प्रति पेपर = खंड के प्रश्नों में हिस्सा × खंड के प्रश्न। बढ़ा/घटा वही जाँच जो exam_an.py में: संयोग से बड़ा फ़र्क, पेपर-दर-पेपर उतार-चढ़ाव गिनकर भी।
लक्ष्य: app/assets/guru/exam_analysis.json
चलाना: python3 tools/guru/gen_exam_analysis.py   (मिलान न बैठे तो असफल)
"""
import collections, glob, gzip, json, math, os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
MNT = '/mnt/project-files/'
sys.dont_write_bytecode = True
sys.path.insert(0, f'{ROOT}/tools/content_pack')
sys.path.insert(0, MNT + 'exam_packs/exam_analysis/tools')
from cfg import CFG  # noqa: E402
from load import load  # noqa: E402
from own_codes import own_codes  # noqa: E402

NAMES = {'HIS': ('इतिहास', 'History'), 'GEO': ('भूगोल', 'Geography'), 'POL': ('राजव्यवस्था', 'Polity'), 'ECO': ('अर्थव्यवस्था', 'Economy'),
         'PHY': ('भौतिकी', 'Physics'), 'CHE': ('रसायन विज्ञान', 'Chemistry'), 'BIO': ('जीव विज्ञान', 'Biology'),
         'STC': ('विज्ञान-तकनीक और कंप्यूटर', 'Sci-Tech & Computer'), 'ENV': ('पर्यावरण', 'Environment'), 'BHR': ('बिहार विशेष', 'Bihar Special'),
         'ART': ('कला और संस्कृति', 'Art & Culture'), 'SGK': ('स्थिर GK और खेल', 'Static GK & Sports'), 'CA': ('समसामयिकी', 'Current Affairs'),
         'MAT': ('गणित', 'Maths'), 'REA': ('तर्कशक्ति', 'Reasoning'), 'ENG': ('अंग्रेज़ी', 'English'), 'HIN': ('हिंदी', 'Hindi'),
         'LAW': ('कानून और पुलिस', 'Law & Police')}
TOP = 15
# ऐप की किसी सूची में जिनका अंग्रेज़ी नाम नहीं
MORE = {'BHR-GEO-04': ('बिहार के वन और वन्यजीव', 'Forests and Wildlife of Bihar'), 'HIN-LIT-03': ('रचनाएँ और रचनाकार', 'Hindi Works and Authors'),
        'BHR-GEO-05': ('बिहार की कृषि, खनिज और उद्योग', 'Agriculture, Minerals and Industry of Bihar'),
        'SGK-MIS-03': ('समाजशास्त्र की मूल अवधारणाएँ', 'Basic Concepts of Sociology')}


def english():
    """टॉपिक-कोड → (हिंदी, English) नाम, ऐप के अपने manifest से"""
    out = dict(MORE)
    for p in sorted(glob.glob(f'{ROOT}/app/assets/content/*/manifest.json.gz')):
        m = json.load(gzip.open(p))
        for t in (t for s in m['subjects'] for c in s['chapters'] for t in c['topics']):
            if t.get('mt') and t.get('en') and t['id'] == 'mb-' + t['mt'].lower():
                out.setdefault(t['mt'], (t['hi'], t['en']))
    return out


def bank(bodies, exam, since):
    """प्रश्न-बैंक: हर असली उपस्थिति एक गिनती → (खंड, विषय, टॉपिक, पेपर, ताज़ा?)"""
    rows = []
    for fn in sorted(glob.glob(MNT + 'प्रश्न-बैंक_v1.3/ऐप-डेटा/*.jsonl.gz')):
        for line in gzip.open(fn, 'rt', encoding='utf-8'):
            j = json.loads(line)
            for e in j.get('exams') or []:
                if e.get('संस्था') in bodies and e.get('परीक्षा') == exam:
                    code = '-'.join(j['उप-टॉपिक कोड'].split('-')[:3])
                    y = int(e['वर्ष'])
                    rows.append(('ALL', code.split('-')[0], code, (y, e.get('तिथि'), e.get('पाली'), e.get('पद/स्तर')), y >= since, y))
    return rows


def passed(ex):
    k, rows = CFG[ex], []
    skip = second() if ex == 'BSC' else ()
    for q in load(ex):
        if q.get('qbank_id') in skip:
            continue
        g, un = k['group'](q), q['un'] or 'UNK' in q['code']
        sec = q['s'] if q['s'] in ('MAT', 'REA', 'ENG', 'HIN') else 'GK'
        old, new = k.get('secbase', {}).get(sec, (k['old'], k['new']))
        if un and not k['un_in'] or g not in old + new or sec not in k['secs']:
            continue
        rows.append((sec, None if un else q['s'], None if un else q['code'], q['paper'], g in new, q['year']))
    return rows


def agniveer():
    d = json.load(open(MNT + 'exam_packs/remaining/AGV2/agv_pyq_questions.json', encoding='utf-8'))
    return [('ALL', q['s'], q['code'], q['paper'], q['year'] == 2026, q['year']) for q in (d if isinstance(d, list) else d['questions'])]


def capf():
    """UPSC CAPF (AC) पेपर-1: 2017–20 और 2022–24 के 7 पेपर बनाम 2025 (पास हुई विषय-पुस्तिकाओं वाली ही सीमा)"""
    d = json.load(open(MNT + 'exam_packs/subject_books/CAP_COMMON/cap_pyq_questions.json', encoding='utf-8'))
    return [('ALL', q['s'], q['code'][:10], q['paper'], q['year'] == 2025, q['year']) for q in (d if isinstance(d, list) else d['questions'])]


def second():
    """BSSC: एक ही पाली का वही प्रश्न बैंक में दो बार; जोड़े का दूसरा नहीं गिना जाता (QA, 26 दिसं 2026)"""
    return {b for _, b in json.load(open(f'{ROOT}/content/fixes/duplicate_pyq.json', encoding='utf-8'))['bssc']}


def cgl():
    """SSC CGL टियर-1: छात्र-PDF वाली ही पूरी पालियाँ (दोहरे हटे हुए); ताज़ा = 2023"""
    out = []
    for s in ('gk', 'mat', 'rea', 'eng'):
        for q in json.load(open(MNT + f'exam_packs/subject_books/X5_COMMON/cgl1_{s}_pyq.json', encoding='utf-8'))['questions']:
            out.append((q, q['sec']))
    return out


X5 = {'rrb_groupd': ('grd', ('gk', 'mat', 'rea'), (2022,)), 'ntpc_cbt2': ('nt2', ('gk', 'mat', 'rea'), (2025, 2026)), 'ssc_mts': ('mts', ('gk', 'mat', 'rea', 'eng'), (2023,)), 'ssc_cpo': ('cpo', ('gk', 'eng'), (2017, 2019)), 'bpsc': (), 'bpsc_ldc': (), 'bpsc_aedo': (), 'bihar_civil_court': ()}


def x5(ex):
    """Group-D, NTPC CBT-2, MTS: हर खंड की वही पूरी पालियाँ जो छात्र-PDF में (दोहरे हटे हुए)। [(प्रश्न, खंड, ताज़ा?)]"""
    if ex == 'bpsc':
        return bpsc()
    if ex == 'bpsc_ldc':
        return bpsc_ldc()
    if ex in ('bpsc_aedo', 'bihar_civil_court'):
        return set27(ex)
    ab, parts, new = X5[ex]
    out = cpo_maths() if ex == 'ssc_cpo' else []
    for s in parts:
        d = json.load(open(MNT + f'exam_packs/subject_books/X5_COMMON/{ab}_{s}_pyq.json', encoding='utf-8'))
        out += [(q, q['sec'], int(q['year']) in new) for q in (d if isinstance(d, list) else d['questions'])]
    return out


def bpsc():
    """BPSC प्रारंभिक: 60–62वीं से 71वीं तक के 11 असली पेपर, आयोग की अंतिम कुंजी; ताज़ा = 68वीं से (पुस्तिका वाली ही सीमा)"""
    out = []
    for f in ('bpsc/mcq.json', 'bpsc_economy_polity/mcq.json', 'bpsc_geography/mcq.json', 'bpsc_science_ca_maths/mcq.json', 'bpsc_जोड़/mcq_जोड़.json'):
        for r in json.load(open(MNT + 'exam_packs/missing_topics_26dec/' + f, encoding='utf-8')):
            if r['pyq']:
                code, y = r['t'][3:].upper(), int(r['y'])
                assert (y >= 2023) == (r['id'].split('-')[2] >= '68'), r['id']
                out.append(({'s': code.split('-')[0], 'code': code, 'paper': r['id'].split('-')[2], 'year': y, 'hq': r['q'], 'ho': r['o']}, 'ALL', y >= 2023))
    return out


def bpsc_ldc():
    """BPSC LDC, ASO, अंकेक्षक: 8 असली पेपर, 1,200 प्रश्न; ताज़ा = 2025–26 के 4 (पुस्तिका वाली ही सीमा)। ऐप में चित्र वाले प्रश्न नहीं, पर पुस्तिका की गिनती में हैं: वे केवल टॉपिक से"""
    out, left = [], collections.Counter()
    for p in glob.glob(MNT + 'exam_packs/bpsc_ldc_aso_analysis/*/data/*_analysis.json'):
        for t in json.load(open(p, encoding='utf-8'))['topics']:
            for paper, n in t['per_paper'].items():
                left[t['topic'].strip('-'), paper] += n
    row = lambda code, paper, y, r: ({'s': code.split('-')[0], 'code': code, 'paper': paper, 'year': y, 'hq': r.get('q') or '-', 'ho': r.get('o') or ['-'] * 4}, 'ALL', y >= 2025)
    for r in json.load(open(MNT + 'exam_packs/missing_topics_26dec/bpsc_ldc_aso/mcq.json', encoding='utf-8')):
        if r['pyq']:
            code = r['t'][3:].upper()
            left[code, r['paper']] -= 1
            out.append(row(code, r['paper'], int(r['y']), r))
    assert min(left.values()) >= 0, [k for k, n in left.items() if n < 0]
    for (code, paper), n in sorted(left.items()):
        out += [row(code, paper, int(paper.split()[-1]), {})] * n
    assert len(out) == 1200, len(out)
    return out


def set27(ex):
    """BPSC AEDO (अप्रैल 2026, 8 पेपर) और बिहार सिविल कोर्ट (2016–2026, 7 पेपर): QA PASS सेट के असली प्रश्न। खंड विषय से, क्योंकि पेपर अलग-अलग विषयों के हैं।
    AEDO के जो 41 प्रश्न ऐप में नहीं (चित्र, मतभेद), वे पुस्तिका की गिनती से, केवल टॉपिक सहित"""
    out, left = [], collections.Counter()
    sec = lambda s: s if s in ('MAT', 'REA', 'ENG', 'HIN') else 'GK'
    kind = lambda s: {'ENG': 'l', 'HIN': 'l', 'MAT': 'a', 'REA': 'a'}.get(s, 'g') if ex == 'bpsc_aedo' else ''
    row = lambda code, paper, y, r: ({'s': code.split('-')[0], 'code': code, 'paper': paper + kind(code.split('-')[0]), 'year': y, 'hq': r.get('q') or '-', 'ho': r.get('o') or ['-'] * 4}, sec(code.split('-')[0]), y >= 2024)
    if ex == 'bpsc_aedo':
        for p in glob.glob(MNT + 'exam_packs/bpsc_aedo_analysis/*/data/*_analysis.json'):
            for t in json.load(open(p, encoding='utf-8'))['topics']:
                for paper, n in t['per_paper'].items():
                    left[t['topic'].strip('-'), paper] += n
    for r in json.load(open(MNT + f'exam_packs/missing_topics_26dec/{ex}/mcq.json', encoding='utf-8')):
        if r['pyq']:
            code = r['t'][3:].upper()
            left[code if (code, r['paper']) in left else code[:7], r['paper']] -= ex == 'bpsc_aedo'
            out.append(row(code, r['paper'], int(r['y']), r))
    assert min(left.values(), default=0) >= 0, [k for k, n in left.items() if n < 0]
    for (code, paper), n in sorted(left.items()):
        out += [row(code, paper, 2026, {})] * n
    assert len(out) == {'bpsc_aedo': 800, 'bihar_civil_court': 600}[ex], len(out)
    return out


def cpo_maths():
    """SSC CPO गणित: पूरी पाली केवल 2 मिलीं, इसलिए बैंक के सभी असली गणित-प्रश्न (आंशिक पालियाँ भी, दोहरी प्रतियाँ हटाकर); ताज़ा = 2019 से"""
    skip, out = json.load(open(f'{ROOT}/content/fixes/bank_marks.json', encoding='utf-8')), []
    skip = {*skip['copies'], *skip['cut']}
    for fn in sorted(glob.glob(MNT + 'प्रश्न-बैंक_v1.3/ऐप-डेटा/MAT*.jsonl.gz')):
        for line in gzip.open(fn, 'rt', encoding='utf-8'):
            j = json.loads(line)
            for e in j.get('exams') or []:
                if e.get('संस्था') == 'SSC' and (e.get('परीक्षा') or '').startswith('CPO') and j['Q_ID'] not in skip and str(e.get('वर्ष')).isdigit():
                    y, sid = int(e['वर्ष']), j['उप-टॉपिक कोड']
                    out.append(({'s': 'MAT', 'code': sid[:10], 'sid': sid, 'paper': f"MAT-{y}-{e.get('तिथि')}-{e.get('पाली')}", 'year': y, 'hq': j['प्रश्न'], 'ho': [o['text'] or '' for o in j['options']]}, 'MAT', y >= 2019))
    return out


BIHAR = ('bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court')


def x5_rows(ex):
    return [(sec, None if q['s'] in ('HIN', 'BHR') and ex not in BIHAR else q['s'], q['code'][:10] if re.fullmatch(r'\w+-\w+-\d\d', q['code'][:10]) and (q['s'] not in ('HIN', 'BHR') or ex in BIHAR) else None, q['paper'], new, int(q['year'])) for q, sec, new in x5(ex)]


def own(ex):
    """RPF, RRB ALP CBT-1: अपनी रिस्पॉन्स-शीट वाली पालियाँ; ग़लत टॉपिक की सुधार-सूची लगी हुई। ताज़ा: RPF 2024–25, ALP नवंबर 2026"""
    fix = own_codes(ex)
    out = []
    for q in json.load(open(MNT + f'exam_packs/subject_books/{ex}_COMMON/{ex.lower()}_pyq_questions.json', encoding='utf-8'))['questions']:
        sid = fix.get(q['id'], q.get('sid') or q['code'])
        code = sid[:10]
        s = 'CA' if code.startswith('CA') else None if sid == 'OUT' else code[:3]  # OUT = पाठ टूटा: कुल में गिनो, किसी विषय में नहीं
        code = code if re.fullmatch(r'\w+-\w+-\d\d', code) else None
        out.append(({'MAT': 'MAT', 'REA': 'REA'}.get(s, 'GK') if ex == 'RPF' else 'ALL', s, code, q['paper'], q['year'] >= (2024 if ex == 'RPF' else 2026), q['year'], {**q, 'sid': sid}))
    return out


def post(paper):
    """RPF: सब-इंस्पेक्टर और सिपाही का भार बराबर, चाहे पालियाँ कम-ज़्यादा हों (पास हुई पुस्तिकाओं का नियम)"""
    return paper[4:7]


def mean(cnt, papers, of=None):
    """प्रति पेपर औसत; of हो तो पहले हर पद का औसत, फिर उनका औसत"""
    g = collections.defaultdict(list)
    for p in papers:
        g[of(p) if of else ''].append(cnt[p])
    return sum(sum(x) / len(x) for x in g.values()) / len(g)


def trend(a, b, na, nb, da, db, pa, pb):
    """exam_an.py का verdict + steady: 1 बढ़ा, -1 घटा, 0 लगभग वही"""
    if not da or not db or max(na, nb) < 4 or b > a and nb < 4:
        return 0
    p, d = (na + nb) / (da + db), b - a
    z = abs(d) / 100 / math.sqrt(max(p * (1 - p), 1e-9) * (1 / da + 1 / db))
    big = na == 0 and b >= .5 or nb == 0 and a >= .8 or abs(d) >= 2 or abs(d) >= .7 and (b >= 2 * a or b <= a / 2)
    if z <= 1.96 or not big:
        return 0
    if min(len(pa), len(pb)) >= 4:
        m = lambda x: sum(x) / len(x)
        v = lambda x: sum((y - m(x)) ** 2 for y in x) / (len(x) - 1) / len(x)
        se = math.sqrt(v(pa) + v(pb))
        if se and abs(m(pa) - m(pb)) / se <= 1.96:
            return 0
    return 1 if d > 0 else -1


def build(rows, sizes, names, of=None):
    den, cnt, papers, pc = collections.Counter(), collections.Counter(), collections.defaultdict(set), collections.defaultdict(collections.Counter)
    sec_of, size = {}, collections.Counter()
    for sec, s, code, paper, new, _ in rows:
        den[sec, new] += 1
        papers[sec, new].add(paper)
        size[sec, paper] += 1
        for k in {s, code} - {None}:
            assert sec_of.setdefault(k, sec) == sec, k
            cnt[k, new] += 1
            pc[k][paper] += 1

    def line(k):
        sec = sec_of[k]
        na, nb, da, db = cnt[k, False], cnt[k, True], den[sec, False], den[sec, True]
        a, b = 100 * na / da if da else 0, 100 * nb / db if db else 0
        if of:
            a, b = (100 * mean(pc[k], papers[sec, n], of) / mean({p: size[sec, p] for p in papers[sec, n]}, papers[sec, n], of) for n in (False, True))
        t = trend(a, b, na, nb, da, db, *([pc[k][p] for p in papers[sec, n]] for n in (False, True)))
        return [round(b * sizes[sec] / 100, 2), round(a * sizes[sec] / 100, 2), t]
    subs = sorted((k for k in sec_of if '-' not in k), key=lambda k: -line(k)[0])
    tops = sorted((k for k in sec_of if '-' in k and k in names), key=lambda k: (-line(k)[0], k))[:TOP]
    lost = [k for k in sec_of if '-' in k and k not in names and line(k)[0] >= line(tops[-1])[0]]
    assert not lost, f'बड़े टॉपिक का नाम नहीं: {lost}'
    main_ = [r for r in rows if r[0] != 'HIN']  # SSC GD की हिंदी के वर्ष अलग हैं (नीचे note)

    def win(new):
        x = [r for r in main_ if r[4] == new]
        if not x:  # AEDO: एक ही दौर, पहले का कोई पेपर नहीं
            y = min(r[5] for r in main_)
            return {'from': y, 'to': y, 'papers': 0, 'questions': 0}
        return {'from': min(r[5] for r in x), 'to': max(r[5] for r in x), 'papers': len({r[3] for r in x}), 'questions': len(x)}
    return {'recent': win(True), 'before': win(False),
            'subjects': [[*NAMES[k], *line(k)] for k in subs if line(k)[0] >= .05 or line(k)[2] < 0],
            'topics': [[*names[k], *NAMES[k.split('-')[0]], *line(k)] for k in tops]}


def main():
    names = english()
    out = {'sipahi': {'size': 100, **build(bank(['CSBC'], 'बिहार पुलिस सिपाही', 2024), {'ALL': 100}, names)},
           'daroga': {'size': 100, **build(bank(['BPSSC', 'BPSC'], 'बिहार पुलिस दरोगा (SI)', 2021), {'ALL': 100}, names)},
           'ntpc': {'size': 100, **build(passed('NT1'), CFG['NT1']['size'], names)},
           'sscgd': {'size': 80, **build(passed('SGD'), CFG['SGD']['size'], names)},
           'agniveer': {'size': 50, **build(agniveer(), {'ALL': 50}, names)},
           'bssc': {'size': 150, **build(passed('BSC'), CFG['BSC']['size'], names)},
           'ssc_chsl': {'size': 100, **build(passed('CHL'), CFG['CHL']['size'], names)},
           'ssc_cgl': {'size': 100, **build([(sec, q['s'], q['code'], q['paper'], q['year'] == 2023, q['year']) for q, sec in cgl()], CFG['CHL']['size'], names)},
           'rpf': {'size': 120, **build([r[:6] for r in own('RPF')], {'GK': 50, 'MAT': 35, 'REA': 35}, names, post)},
           'alp': {'size': 75, **build([r[:6] for r in own('ALP')], {'ALL': 75}, names)},
           'capf': {'size': 125, **build(capf(), {'ALL': 125}, names)},
           'rrb_groupd': {'size': 100, **build(x5_rows('rrb_groupd'), {'GK': 45, 'MAT': 25, 'REA': 30}, names)},
           'ntpc_cbt2': {'size': 120, **build(x5_rows('ntpc_cbt2'), {'GK': 50, 'MAT': 35, 'REA': 35}, names)},
           'ssc_mts': {'size': 90, **build(x5_rows('ssc_mts'), {'GK': 25, 'MAT': 20, 'REA': 20, 'ENG': 25}, names)},
           'ssc_cpo': {'size': 100, **build(x5_rows('ssc_cpo'), {'GK': 25, 'MAT': 25, 'ENG': 25}, names)},
           'bpsc': {'size': 150, **build(x5_rows('bpsc'), {'ALL': 150}, names)},
           'bpsc_ldc': {'size': 150, **build(x5_rows('bpsc_ldc'), {'ALL': 150}, names)},
           'bpsc_aedo': {'size': 300, **build(x5_rows('bpsc_aedo'), {'HIN': 70, 'ENG': 30, 'GK': 100, 'MAT': 55, 'REA': 45}, names)},
           # एक जैसे 4 लिपिक पेपर ही: परिचारी और मुख्य परीक्षा के विषय अलग हैं, मिलाने पर औसत बेमतलब होता
           'bihar_civil_court': {'size': 90, **build([('ALL', *r[1:]) for r in x5_rows('bihar_civil_court') if r[3].startswith(('लिपिक जुलाई', 'लिपिक अगस्त', 'लिपिक प्रा.'))], {'ALL': 90}, names)}}
    # पास हुई गिनतियों से मिलान
    assert (out['sipahi']['recent']['questions'], out['sipahi']['before']['questions']) == (1500, 3091)
    assert (out['daroga']['recent']['questions'], out['daroga']['before']['questions']) == (1100, 2240)
    out['sscgd']['note'] = ['अंग्रेज़ी और हिंदी में से एक ही भाषा देनी होती है। हिंदी के आँकड़े 2025 (पहले: 2024) के हैं, 2026 के हिंदी प्रश्न अभी हमारे पास नहीं।',
                            'You take either English or Hindi. The Hindi figures are for 2025 (before: 2024); we do not have the 2026 Hindi questions yet.']
    out['capf']['note'] = ['पेपर-1 के असली प्रश्न। ताज़ा = 2025 का एक पेपर, इसलिए बढ़ा या घटा केवल संकेत है। 2021 और 2026 का प्रश्न-पत्र अभी हमारे पास नहीं।',
                           'Real Paper I questions. Latest = the single 2025 paper, so a rise or fall is only a hint. We do not have the 2021 and 2026 papers yet.']
    out['rpf']['note'] = ['सब-इंस्पेक्टर और सिपाही के 90 असली पेपर; दोनों पदों का भार बराबर रखा है। समसामयिकी बहुत बढ़ी है, इसलिए बाक़ी सामान्य ज्ञान कम दिखता है। अगली भर्ती SSC करा सकता है, तब पैटर्न बदल सकता है।',
                          'From 90 real Sub-Inspector and Constable papers, with equal weight for both posts. Current affairs has grown a lot, so the rest of general awareness looks smaller. SSC may hold the next recruitment, and the pattern may then change.']
    out['alp']['note'] = ['CBT-1 के 45 असली पेपर। ताज़ा = नवंबर 2026 की 9 पालियाँ, जिनमें तर्क बहुत बढ़ा और विज्ञान, राजव्यवस्था घटे। RRB खंडों की संख्या पहले से नहीं बताता।',
                          'From 45 real CBT-1 papers. Latest = the 9 shifts of November 2026, where reasoning grew a lot while science and polity shrank. RRB does not announce section sizes in advance.']
    out['ssc_cgl']['note'] = ['टियर-1 के असली प्रश्न। हर खंड में केवल वे पालियाँ गिनी हैं जिनके उस खंड के लगभग सारे प्रश्न मिले। ताज़ा = 2023। 2024 से 2026 के पेपर अभी हमारे पास नहीं; अंग्रेज़ी में 2023 की केवल 2 पालियाँ हैं।',
                              'Real Tier-1 questions. For each section we count only the shifts where nearly all of its questions were found. Latest = 2023. We do not have the 2024 to 2026 papers yet; for English there are only 2 shifts from 2023.']
    out['bssc']['note'] = ['प्रारंभिक परीक्षा के असली प्रश्न। 24 दिसंबर 2022 के प्रश्नों पर पाली दर्ज नहीं; संख्या दो पालियों जितनी है, इसलिए उन्हें 2 पेपर गिना गया है। 2022 के बाद का असली पेपर अभी हमारे पास नहीं।',
                           'Real preliminary-exam questions. The shift is not recorded for the 24 December 2022 questions; there are enough for two shifts, so they are counted as 2 papers. We do not have a real paper after 2022 yet.']
    only = 'हर खंड में केवल वे पालियाँ गिनी हैं जिनके उस खंड के लगभग सारे प्रश्न मिले।', 'For each section we count only the shifts where nearly all of its questions were found.'
    out['rrb_groupd']['note'] = [f'असली पालियों के प्रश्न, 2018 और 2022। {only[0]} ताज़ा = 2022 की 7 पालियाँ; उसके बाद के Group-D पेपर अभी हमारे पास नहीं।',
                                 f'Questions from real shifts of 2018 and 2022. {only[1]} Latest = 7 shifts of 2022; we do not have the later Group-D papers yet.']
    out['ntpc_cbt2']['note'] = ['CBT-2 के 31 असली पेपर: 2017 (8), 2022 (18) और 2025–26 (5)। ताज़ा = 2025–26 की केवल 5 पालियाँ, इसलिए बढ़ा या घटा को संकेत मानें।',
                                'From 31 real CBT-2 papers: 2017 (8), 2022 (18) and 2025-26 (5). Latest = only 5 shifts of 2025-26, so treat a rise or fall as a hint.']
    out['ssc_mts']['note'] = [f'असली पालियों के प्रश्न, 2013 से 2023। {only[0]} ताज़ा = 2023। 2024 और 2025 के पेपर अभी हमारे पास नहीं।',
                              f'Questions from real shifts, 2013 to 2023. {only[1]} Latest = 2023. We do not have the 2024 and 2025 papers yet.']
    out['ssc_cpo']['subjects'].insert(0, [*NAMES['REA'], 25, 25, 0])  # पैटर्न से तय; असली तर्क-पेपर नहीं
    out['ssc_cpo']['subjects'].sort(key=lambda r: -r[2])
    out['ssc_cpo']['note'] = ['अंक 2026 के नए पैटर्न (पेपर-1, 100 प्रश्न) पर हैं। सामान्य जागरूकता की 23 पालियाँ 2003 से 2017 की हैं; गणित के प्रश्न अधूरी पालियों से भी हैं। तर्क के असली पेपर हमारे पास नहीं, इसलिए उसके 25 प्रश्न पैटर्न से लिखे हैं और उसका कोई टॉपिक इस सूची में नहीं।',
                              'Figures are on the new 2026 pattern (Paper 1, 100 questions). The 23 General Awareness shifts are from 2003 to 2017; maths questions also come from incomplete shifts. We do not have real reasoning papers, so its 25 questions come from the pattern and none of its topics are in this list.']
    out['bpsc']['note'] = ['60–62वीं से 71वीं तक के 11 असली पेपर, आयोग की अंतिम कुंजी से। ताज़ा = 68वीं से 71वीं के 5 पेपर, इसलिए बढ़ा या घटा को संकेत मानें।',
                           'From 11 real papers, 60-62nd to 71st, with the final answer keys of the Commission. Latest = the 5 papers from 68th to 71st, so treat a rise or fall as a hint.']
    out['bpsc_ldc']['note'] = ['LDC, ASO और अंकेक्षक के सामान्य ज्ञान के 8 असली पेपर (2021–2026), आयोग की कुंजी से। ताज़ा = 2025–26 के 4 पेपर, इसलिए बढ़ा या घटा को संकेत मानें। हिंदी का अलग प्रश्न-पत्र इस गिनती में नहीं।',
                               'From 8 real General Knowledge papers of LDC, ASO and Auditor (2021-2026), with the answer keys of the Commission. Latest = the 4 papers of 2025-26, so treat a rise or fall as a hint. The separate Hindi paper is not counted here.']
    out['bpsc_aedo']['recent']['questions'] = 800  # win() हिंदी नहीं गिनता
    out['bpsc_aedo']['note'] = ['अप्रैल 2026 के 8 असली पेपर, 800 प्रश्न: सामान्य भाषा (3), सामान्य अध्ययन (3), सामान्य योग्यता (2)। हर पेपर 100 प्रश्न का, इसलिए तीनों का जोड़ 300। भाषा वाला पेपर केवल पास करना है। यह परीक्षा एक ही बार हुई है, इसलिए बढ़ा या घटा नहीं दिखाते। आयोग की कुंजी सार्वजनिक नहीं, उत्तर ALFA ने हल किए।',
                                'From the 8 real papers of April 2026, 800 questions: General Language (3), General Studies (3), General Aptitude (2). Each paper has 100 questions, so the three add up to 300. The language paper is only qualifying. The exam has been held only once, so no rise or fall is shown. The official key is not public; ALFA solved the answers.']
    out['bihar_civil_court']['note'] = ['लिपिक के 4 असली पेपर: 2016 के 2 और 2024 प्रारंभिक के 2। कंप्यूटर और तर्क 2024 में नए खंड बने, इसलिए बाकी विषय घटे दिखते हैं। लिपिक मुख्य 2025 और परिचारी 2026 के प्रश्न टॉपिक वाले विश्लेषण में गिने हैं, इस पन्ने पर नहीं।',
                                        'From 4 real Clerk papers: 2 of 2016 and 2 of the 2024 prelims. Computer and reasoning became separate sections in 2024, so the other subjects look smaller. Questions of Clerk Mains 2025 and Peon 2026 are counted in the topic analysis, not on this page.']
    p = f'{ROOT}/app/assets/guru/exam_analysis.json'
    with open(p, 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, separators=(',', ':'))
    for e, x in out.items():
        print(e, x['recent'], x['before'], 'जोड़', round(sum(s[2] for s in x['subjects']), 1))


if __name__ == '__main__':
    main()
