#!/usr/bin/env python3
"""पढ़ाई पन्ने का "एग्ज़ाम ट्रेंड एंड एनालिसिस" बटन: हर परीक्षा के हर टॉपिक का विश्लेषण (निदेशक, 26 दिसंबर 2026)।

केवल असली पेपरों की गिनती, कोई अनुमान/AI नहीं। वही पंक्तियाँ और वही ताज़ा/पहले की सीमा जो gen_exam_analysis.py में (गिनती का मिलान होता है)।
सिपाही, दरोगा: प्रश्न-बैंक के असली प्रश्न ऐप के टॉपिक से जुड़ते हैं: 1) उसी प्रश्न के पाठ से, 2) उप-टॉपिक के बहुमत से, 3) मास्टर टॉपिक-कोड से।
"क्या पूछा" वाक्य: विषय-पुस्तिकाओं (exam_packs/subject_books/<EX>_*/data/notes.json) के, QA से पास; छात्र-भाषा में।

लक्ष्य: app/assets/guru/topics/<परीक्षा>.json.gz
 {win: {खंड: [[से, तक, पेपर], [से, तक, पेपर]]}      पहले, ताज़ा
  topics: {पैक-टॉपिक: {s: खंड, n: [पहले, ताज़ा], y: {वर्ष: गिनती}, p: कितने पेपरों में, t: रुझान 1/0/-1, r: विषय में क्रम, of: विषय के पूछे टॉपिक,
           k: 1 पहले पढ़ें / 2 फिर / 3 समय बचे तो / 0 नहीं पूछा, q: k = 0 पर भी ऐप में इस टॉपिक के असली प्रश्न, sub: [[हिंदी, English, पहले, ताज़ा]], no: [[हिंदी, English]], f: {प्रकार: गिनती}, w: "क्या पूछा"}}}
चलाना: python3 tools/guru/gen_topic_analysis.py [परीक्षा …]
"""
import collections, glob, gzip, io, json, os, re, sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_exam_analysis import CFG, MNT, NEW30, ROOT, X5, cgl, load, mean, own, post, sec30, second, trend, x5  # noqa: E402
from forms import form  # noqa: E402  (exam_packs/exam_analysis/tools)
from load import TAX  # noqa: E402

FORMS = ['सीधा तथ्य', 'रिक्त-स्थान', 'नकारात्मक (कौन नहीं)', 'कथन वाले', 'सुमेलन (जोड़ी)', 'क्रम / कालक्रम', 'अभिकथन-कारण', 'गणना']
EN = json.load(open(f'{ROOT}/app/assets/master/names_en.json', encoding='utf-8'))
MORE_EN = {'मौसम और जलवायु: परिभाषा और अंतर': 'Weather and Climate: Meaning and Difference', "भारत के नाम और 'हिंदू' शब्द की व्युत्पत्ति": "Names of India and Origin of the Word 'Hindu'",
           'दास-व्यापार, विद्रोह और उन्मूलन': 'Slave Trade, Revolts and Abolition', 'सार्वजनिक स्वास्थ्य व्यवस्था': 'Public Health System',
           'कंपनी की सेना (सिपॉय आर्मी)': "The Company's Army (Sepoy Army)", 'प्राचीन काल में यात्रा और आवागमन': 'Travel and Movement in Ancient Times'}
nz = lambda s: re.sub(r'[^\u0904-\u0939\u0958-\u0961a-z0-9]', '', (s or '').lower())  # noqa: E731


COUNT = re.compile(r'\d+(?: में)? ?(?:असली )?(?:प्रश्न|PYQ|पाली|पालियों|पेपर)|सबसे भारी|हर पाली|पालियों में|प्रति पेपर|गिने गए|कट से बाहर|◆|Excel|परत|टॉपिक अज्ञात|किसी टॉपिक में नहीं|\(पहले \d|[▲▼★●]|\d(?:\.\d+)? → \d\.|20\d\d(?:[–-]\d+)? (?:में|के) (?:बढ़ा|घटा|नया|\d|कम|ज़्यादा|शून्य|एक बार|दो बार|तीन बार)|भार\b|बैंक में|हर पेपर|पुराने पेपर|छपे (?:पेपर|दो|\d)')


def gz(p):
    with gzip.open(p, 'rt', encoding='utf-8') as f:
        return json.load(f)


def sec_of(code, ex):
    s = code.split('-')[0]
    if ex in NEW30:
        return sec30(ex, s)
    return 'ALL' if ex in ('sipahi', 'daroga', 'agniveer', 'capf', 'alp', 'bpsc', 'bpsc_ldc') else s if s in ('MAT', 'REA', 'ENG', 'HIN') else 'GK'


FORM = {'कई कथन / संयोजन': 'कथन वाले', 'कितने सही (कितने कथन/युग्म)': 'कथन वाले', 'दो कथन (I, II)': 'कथन वाले', 'सुमेलन': 'सुमेलन (जोड़ी)', 'गणना / तर्क-हल': 'गणना'}  # CAPF के लेबल
AB = {'ntpc': 'NT1', 'sscgd': 'SGD', 'bssc': 'BSC', 'ssc_chsl': 'CHL'}


def rows_master(ex):
    """(खंड, मास्टर टॉपिक, उप-टॉपिक, पेपर, ताज़ा?, वर्ष, प्रकार)"""
    if ex in ('agniveer', 'capf'):
        d = json.load(open(MNT + 'exam_packs/' + ('remaining/AGV2/agv_pyq_questions.json' if ex == 'agniveer' else 'subject_books/CAP_COMMON/cap_pyq_questions.json'), encoding='utf-8'))
        return [('ALL', q['code'][:10], (q.get('sid') or '') if len(q.get('sid') or '') > 10 else '', q['paper'], q['year'] == (2026 if ex == 'agniveer' else 2025), q['year'], FORM.get(q['f'], q['f'] if q['f'] in FORMS else None))
                for q in (d if isinstance(d, list) else d['questions'])]
    if ex == 'ssc_cgl':
        return [(sec, q['code'][:10], q.get('sid') or '', q['paper'], q['year'] == 2023, q['year'], form({'T': q['hq'] or q['eq'], 'O': q['ho'] or q['eo'] or q['o_raw'], 's': q['s']})) for q, sec in cgl()]
    if ex in X5:
        return [(sec, q['code'][:10], q.get('sid') or '', q['paper'], new, int(q['year']), form({'T': q['hq'] or q['eq'], 'O': q['ho'] or q.get('eo') or q.get('o_raw'), 's': q['s']}) if q['hq'] or ex not in NEW30 else None, q.get('sure', True)) for q, sec, new in x5(ex)]
    if ex in ('rpf', 'alp'):
        return [(sec, code, q.get('sid') if code and (q.get('sid') or '')[:10] == code and len(q['sid']) > 10 else '', p, new, y, form({'T': q['hq'] or q['eq'], 'O': q['ho'] or q['eo'] or q['o_raw'], 's': q['s']})) for sec, _, code, p, new, y, q in own(ex.upper())]
    k, out, skip = CFG[AB[ex]], [], second() if ex == 'bssc' else ()
    for q in load(AB[ex]):  # gen_exam_analysis.passed() वाली ही छँटाई
        if q.get('qbank_id') in skip:
            continue
        g, un = k['group'](q), q['un'] or 'UNK' in q['code']
        sec = q['s'] if q['s'] in ('MAT', 'REA', 'ENG', 'HIN') else 'GK'
        old, new = k.get('secbase', {}).get(sec, (k['old'], k['new']))
        if un and not k['un_in'] or g not in old + new or sec not in k['secs']:
            continue
        out.append((sec, None if un else q['code'][:10], '' if un else q.get('sid') or '', q['paper'], g in new, q['year'], form(q)))
    if ex == 'bssc':  # हिंदी मुख्य परीक्षा का अलग प्रश्न-पत्र: 2013, 2016 बनाम 2020
        d = json.load(open(MNT + 'exam_packs/subject_books/BSC_COMMON/bsc_pyq_hin.json', encoding='utf-8'))
        out += [('HIN', q['code'][:10], q.get('sid') or '', q['paper'], q['year'] >= 2020, q['year'], form({'T': q['hq'], 'O': q['ho'], 's': 'HIN'}))
                for q in (d if isinstance(d, list) else d['questions']) if q['code'].startswith('HIN')]
    return out


def rows_bank(ex, man):
    bodies, name, since, want = {'sipahi': (['CSBC'], 'बिहार पुलिस सिपाही', 2024, (1500, 3091)), 'daroga': (['BPSSC', 'BPSC'], 'बिहार पुलिस दरोगा (SI)', 2021, (1100, 2240))}[ex]
    text, mt = {}, collections.defaultdict(list)
    for p in sorted(glob.glob(f'{ROOT}/app/assets/content/{ex}/q/**/*.gz', recursive=True)):
        j = gz(p)
        for q in j if isinstance(j, list) else j.get('q') or j.get('questions'):
            if q.get('t'):
                for x in (q.get('q'), q.get('qe')):
                    if isinstance(x, str) and len(nz(x)) > 8:
                        text.setdefault(nz(x), q['t'])
    for t in topics(man):
        if t[1].get('mt'):
            mt[t[1]['mt']].append(t[1]['id'])
    vote, raw = collections.defaultdict(collections.Counter), []
    for fn in sorted(glob.glob(MNT + 'प्रश्न-बैंक_v1.3/ऐप-डेटा/*.jsonl.gz')):
        for line in gzip.open(fn, 'rt', encoding='utf-8'):
            j = json.loads(line)
            code = j['उप-टॉपिक कोड']
            t = text.get(nz(j['प्रश्न'])) or text.get(nz(j.get('Question (English)')))
            if t:
                vote[code][t] += 1
            for e in j.get('exams') or []:
                if e.get('संस्था') in bodies and e.get('परीक्षा') == name:
                    y = int(e['वर्ष'])
                    q = {'T': ' '.join(filter(None, [j.get('निर्देश/गद्यांश'), j['प्रश्न']])), 'O': [o['text'] or '' for o in j['options']], 's': code[:3]}
                    raw.append((code, t, (y, e.get('तिथि'), e.get('पाली'), e.get('पद/स्तर')), y >= since, y, form(q)))
    assert (sum(r[3] for r in raw), sum(not r[3] for r in raw)) == want, (ex, sum(r[3] for r in raw), len(raw))
    out, lost = [], 0
    for code, t, paper, new, y, f in raw:
        if not t:
            top = vote[code].most_common(1)
            t = top[0][0] if top and top[0][1] / sum(vote[code].values()) >= .6 else mt[code[:10]][0] if len(mt[code[:10]]) == 1 else None
        lost += not t
        out.append(('ALL', t, code if len(code) > 10 else '', paper, new, y, f))
    print(f'  {ex}: {len(raw)} में से {lost} प्रश्न किसी एक टॉपिक में साफ़ नहीं बैठे (किसी टॉपिक में नहीं गिने)')
    return out


def topics(man):
    return [(s['id'], t) for s in man['subjects'] for c in s['chapters'] for t in c['topics']]


def books(ex):
    out = {}
    for p in sorted(glob.glob(MNT + 'exam_packs/subject_books/' + {'agniveer': 'AGV', 'capf': 'CAP', 'ssc_cgl': 'CGL1', 'rpf': 'RPF', 'alp': 'ALP', 'rrb_groupd': 'GRD', 'ntpc_cbt2': 'NT2', 'ssc_mts': 'MTS', **AB}.get(ex, '-') + '_*/data/notes.json')):
        for k, v in json.load(open(p, encoding='utf-8')).items():
            if re.match(r'\w+-\w+-\d+$', k) and isinstance(v, str):
                out[k] = student(v)
    return out


BOX = {'bpsc': 'bpsc_analysis', 'bpsc_ldc': 'bpsc_ldc_aso_analysis', 'bpsc_aedo': 'bpsc_aedo_analysis', 'bihar_civil_court': 'bihar_civil_court_analysis', **{e: f'{e}_analysis' for e in NEW30}}


def bpsc_book(box):
    """BPSC की पास हुई विश्लेषण-पुस्तिका: टॉपिक → उप-टॉपिक की गिनती, और "क्या पूछा" """
    out = {}
    for p in sorted(glob.glob(MNT + f'exam_packs/{box}/*/data/*_analysis.json')):
        for t in json.load(open(p, encoding='utf-8'))['topics']:
            out[t['topic'].strip('-')] = ({x['id']: (x.get('old', 0), x['recent']) for x in t['subtopics'] if x['id'] in TAX}, student(' '.join(filter(None, [t.get('asks'), t.get('study')]))))
    return out


def student(s):
    for a, b in (('नोट पढ़वाएँ कि', 'ध्यान रखें कि'), ('पढ़वाएँ', 'पढ़ें'), ('पढ़ाएँ', 'पढ़ें'), ('बनवाएँ', 'बनाएँ'), ('रटवाएँ', 'रट लें'), ('लिखवाएँ', 'लिखकर दोहराएँ'), ('दिखाएँ', 'देखें'), ('पढ़ाएं', 'पढ़ें'), ('सिखाएँ', 'सीखें'), ('याद कराएँ', 'याद करें'), ('करवाएँ', 'करें'), ('कराएँ', 'करें'), ('बताएँ', 'याद रखें'), ('पढ़ाइए', 'पढ़ें'), ('समझाएँ', 'समझें'), ('लगवाएँ', 'लगाकर देखें'), ('डलवाएँ', 'डालें'), ('बुलवाएँ', 'बोलकर देखें')):
        s = s.replace(a, b)
    # गिनती और रुझान पन्ना ख़ुद दिखाता है (असली पंक्तियों से); यहाँ केवल "क्या पूछा"
    s = re.sub(r'\([^()]*(?:बैंक|पाली|पेपर|PYQ)[^()]*\)', '', s.replace('पढ़ाने का क्रम', 'पढ़ने का क्रम'))
    s = re.sub(r'\s*\(\d+ बार\)', '', re.sub(r'^सबसे (?:बड़ा|भरोसेमंद) टॉपिक:\s*', '', s)).replace('दिखा दें', 'देख लें')
    m = re.match(r'[^:।;]{0,110}:\s', s)
    if m and COUNT.search(m[0]):
        s = s[m.end():]
    s = '। '.join(x.strip() for x in s.split('।') if x.strip() and not COUNT.search(x))
    s = re.sub(r'\s+([,;:।])', r'\1', re.sub(r'\s+', ' ', s)).strip()
    return s + '।' if s and s[-1] not in '।.?!)' else s


def pair(code):
    hi = TAX[code]
    return [hi, EN.get(hi) or MORE_EN[hi]]


def build(ex):
    man = gz(f'{ROOT}/app/assets/content/{ex}/manifest.json.gz')
    bank = ex in ('sipahi', 'daroga')
    if not bank:  # मास्टर-पेड़ में न होने वाले कोड (NDA/CDS के अपने) manifest में 'mt' नहीं रखते; कोड id में है
        for _, t in topics(man):
            t.setdefault('mt', t['id'][3:].upper())
    rows = rows_bank(ex, man) if bank else rows_master(ex)
    papers, den, win = collections.defaultdict(set), collections.Counter(), {}
    pp = collections.defaultdict(collections.Counter)
    by = collections.defaultdict(list)
    for r in rows:
        papers[r[0], r[4]].add(r[3])
        den[r[0], r[4]] += 1
        if r[1]:
            by[r[1]].append(r)
            pp[r[1]][r[3]] += 1
    for sec in sorted({r[0] for r in rows}):
        w = []
        for new in (False, True):
            ys = [r[5] for r in rows if r[0] == sec and r[4] == new] or [min(r[5] for r in rows if r[0] == sec)]  # AEDO: पहले का कोई पेपर नहीं
            w.append([min(ys), max(ys), len(papers[sec, new])])
        win[sec] = w
    for k in NEW30.get(ex, (0, 0, {}))[2]:  # पैटर्न से तय खंड; असली पेपर नहीं
        win[k] = [[0, 0, 0], [0, 0, 0]]
    if ex == 'ssc_cpo':  # तर्क के असली पेपर नहीं: ऐप "गिनती अभी नहीं" दिखाता है
        win['REA'] = [[0, 0, 0], [0, 0, 0]]
    note, out, weight = books(ex), {}, {}
    extra = bpsc_book(BOX[ex]) if ex in BOX else {}
    note.update({k: v[1] for k, v in extra.items()})
    used = set()
    for sub, t in topics(man):
        key = t['id'] if bank else t['mt']
        used.add(key)
        rs = by.get(key, [])
        sec = rs[0][0] if rs else sec_of(t.get('mt') or 'X', ex)
        if sec not in win:
            sec = 'GK'
        a, b = sum(not r[4] for r in rs), sum(r[4] for r in rs)
        d = {'s': sec, 'n': [a, b]}
        if rs:
            da, db = den[sec, False], den[sec, True]
            d['y'] = {str(y): n for y, n in sorted(collections.Counter(r[5] for r in rs).items())}
            sure = all(r[7] for r in rs if len(r) > 7)  # पेपर पक्का न हो तो "कितने पेपरों में" नहीं
            if sure:
                d['p'] = len({r[3] for r in rs})
            d['t'] = trend(100 * a / da if da else 0, 100 * b / db if db else 0, a, b, da, db, *([pp[key][p] for p in papers[sec, n]] if sure else [] for n in (False, True)))
            f = collections.Counter(r[6] for r in rs if r[6])
            d['f'] = {str(FORMS.index(k)): n for k, n in f.most_common()}
            c = collections.defaultdict(lambda: [0, 0])
            for r in rs:
                if r[2] in TAX:
                    c[r[2]][r[4]] += 1
            for k, v in extra.get(key, ({},))[0].items():
                if sum(v):
                    c[k] = list(v)
            if sum(map(sum, c.values())) > a + b:  # प्रश्न का टॉपिक बाद में बदला: बँटवारा भरोसे का नहीं
                c = {}
            d['sub'] = [[*pair(k), *v] for k, v in sorted(c.items(), key=lambda x: (-sum(x[1]), -x[1][1], x[0]))]
            old, new = len(papers[sec, False]), len(papers[sec, True])
            # ताज़ा पेपर 3 से कम (BSSC, CAPF): एक-दो प्रश्न से क्रम न पलटे, इसलिए सब पेपरों का सीधा औसत; X5 में छात्र-PDF भी यही भार लेती है
            if ex == 'rpf':
                weight[t['id']] = sum(mean(pp[key], papers[sec, n], post) for n in (False, True)) / 2
                da, db = (100 * mean(pp[key], papers[sec, n], post) / {'GK': 50}.get(sec, 35) for n in (False, True))
                d['t'] = trend(da, db, a, b, den[sec, False], den[sec, True], *([pp[key][p] for p in papers[sec, n]] for n in (False, True)))
            else:
                weight[t['id']] = (a + b) / (old + new) if min(old, new) < 3 and ex in ('bpsc_aedo', 'bihar_civil_court', *NEW30) or new < 3 or ex in X5 and ex not in BOX else (a / old + b / new) / 2
        # पूरा मास्टर टॉपिक हो तभी "अब तक नहीं पूछा" कहना सही है; अग्निवीर के प्रश्नों पर उप-टॉपिक दर्ज नहीं
        if t['id'] == 'mb-' + (t.get('mt') or '').lower() and (not rs or d['sub']) and rs:
            d['no'] = [pair(k) for k in sorted(TAX) if k.startswith(t['mt'] + '-') and k not in ({r[2] for r in rs} | {x for x, v in extra.get(key, ({},))[0].items() if sum(v)})]
        if not bank and len(note.get(t['mt'], '')) > 25 and rs:
            d['w'] = note[t['mt']]
        out[t['id']] = d
    # विषय के भीतर क्रम और "पहले पढ़ें": प्रति पेपर औसत (पहले और ताज़ा बराबर भार; ताज़ा पेपर 3 से कम हों तो सीधा औसत); 60% भार तक पहले, 85% तक फिर
    for sub in {s for s, _ in topics(man)}:
        ids = sorted((t['id'] for s, t in topics(man) if s == sub and t['id'] in weight), key=lambda i: (-weight[i], i))
        tot, cum = sum(weight[i] for i in ids), 0
        for r, i in enumerate(ids, 1):
            out[i].update(r=r, of=len(ids), k=1 if cum < .6 * tot else 2 if cum < .85 * tot else 3)
            cum += weight[i]
    asked = collections.Counter(q['t'] for p in glob.glob(f'{ROOT}/app/assets/content/{ex}/q/*/*.json.gz') for q in gz(p) if q.get('or') == 'pyq' and q.get('t'))
    for i, d in out.items():
        d.setdefault('k', 0)
        if not d['k'] and asked[i]:  # गिनती वाले पेपरों के बाहर का, या विश्लेषण में दूसरे टॉपिक में गिना प्रश्न: "नहीं पूछा गया" ग़लत होगा
            d['q'] = asked[i]
    miss = sum(len(v) for k, v in by.items() if k not in used)
    buf = io.BytesIO()
    with gzip.GzipFile(filename='', fileobj=buf, mode='wb', compresslevel=9, mtime=0) as g:
        g.write(json.dumps({'win': win, 'topics': out}, ensure_ascii=False, separators=(',', ':')).encode())
    p = f'{ROOT}/app/assets/guru/topics/{ex}.json.gz'
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, 'wb').write(buf.getvalue())
    print(ex, win, 'टॉपिक', len(out), 'पूछे गए', len(weight), '"क्या पूछा"', sum('w' in d for d in out.values()), 'स्तर', dict(collections.Counter(d['k'] for d in out.values())),
          'ऐप में टॉपिक नहीं:', miss, sorted((k for k in by if k not in used), key=lambda k: -len(by[k]))[:6], len(buf.getvalue()))


if __name__ == '__main__':
    for x in sys.argv[1:] or ['sipahi', 'daroga', 'ntpc', 'sscgd', 'agniveer', 'bssc', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', *(e for e in X5 if e not in NEW30)]:
        build(x)
