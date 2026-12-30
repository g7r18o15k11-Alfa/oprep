#!/usr/bin/env python3
"""ऐप के "+" बटन वाले नए अभ्यास मॉक का कच्चा माल: हर परीक्षा का practice.json.gz (app/assets/content/<exam>/)।

इसमें प्रश्न नहीं, केवल छँटी हुई सूची है: [id, खंड, टॉपिक, कठिनाई, दोहराव-समूह, वर्ष, निशान, भाषा, विषय, हिस्सा, स्रोत-परीक्षा?]।
मॉक फ़ोन पर ही बनता है (lib/engine/papergen/practice_mocks.dart, प्रश्न-पत्र जनरेटर वाला ही इंजन)।
मॉक में न आने वाले: बने-बनाए मॉक के प्रश्न, शक वाली कुंजी, बिना व्याख्या, पुरानी तारीख़ की ख़बर, "रेखांकित" पर बिना रेखा,
चित्र माँगने वाले पर बिना चित्र, दो एक-जैसे विकल्प। एक ही सवाल थोड़े बदले शब्दों में हो तो दोनों का समूह एक, इसलिए दोनों
कभी साथ या आगे-पीछे नहीं आते। run_fixes.sh की आख़िरी कड़ी; हर बार वही नतीजा।
"""
import collections, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from agniveer_practice import NEG, NOT_IN_MOCKS, OLD_CA, SECTIONS, WEIGHTS  # noqa: E402
from apply_english import canon  # noqa: E402
from apply_fixes import PACK, ROOT, read, write  # noqa: E402
from ca_events import events, phrases  # noqa: E402

DOUBT = os.path.join(ROOT, 'content', 'fixes', 'doubt_keys.json')
# हर परीक्षा के असली हाल के पेपरों से: करंट अफेयर्स कितने (n) और किस क्षेत्र का कितना भार (areas)
CA = json.load(open(os.path.join(ROOT, 'content', 'fixes', 'mock_ca.json'), encoding='utf-8'))
WHOLE = {'ntpc': 'general_awareness', 'sscgd': 'general_awareness', 'agniveer': 'GK'}  # यहाँ GK एक ही खंड है: करंट अफेयर्स उसी में से अलग गिना जाता है
# अपना ताज़ा बैंक छोटा: उसी स्तर की परीक्षा के जाँचे प्रश्न भी (RRB की दोनों परीक्षाएँ NTPC के 2025–26 के असली प्रश्नों से)
BORROW = {'sscgd': ('ssc_mts', 'current_affairs'), 'daroga': ('bssc', 'current_affairs'), 'rrb_groupd': ('ntpc', 'general_awareness'), 'ntpc_cbt2': ('ntpc', 'general_awareness'),
          # नई परीक्षाएँ: उसी आयोग की या उसी स्तर की परीक्षा से (दूसरी परीक्षा का नाम बदले तो repo.dart का lentQuestions भी)
          **{e: ('capf', 'current_affairs') for e in ('nda', 'cds', 'upsc_prelims')},
          **{e: ('bssc', 'current_affairs') for e in ('vidhan_parishad', 'patna_high_court', 'bssc_office_attendant', 'bssc_field_assistant', 'bssc_ldc_welfare')},
          'ssc_matric': ('ssc_mts', 'current_affairs'), 'ssc_steno': ('ssc_chsl', 'current_affairs')}
SCIENCE = {'physics', 'chemistry', 'bio', 'general_science'}
FIXED = {'rrb_groupd': SCIENCE, 'vidhan_parishad': SCIENCE, 'patna_high_court': {'general_science'}}  # इनका खंड आयोग ने अलग से बाँधा है: करंट अफेयर्स इनमें से नहीं घटता
AGN = {'GK': ('history', 'geography', 'polity', 'misc', 'art_culture', 'environment', 'current_affairs'),
       'SCI': ('physics', 'chemistry', 'bio'), 'MAT': ('maths',), 'REA': ('reasoning',)}
DEV = re.compile('[\u0900-\u097f]')
LANG = {'hindi', 'english'}
ENGLISH_FROM = {'sscgd': 'sipahi', 'ssc_matric': 'ssc_mts', 'ssc_steno': 'ssc_chsl'}  # अपने अंग्रेज़ी प्रश्न कम हैं: बाकी उसी स्तर की परीक्षा से
STMT = {'statement', 'match', 'assertion', 'sequence'}
FIGURE = re.compile(r'(दिए गए|दी गई|दिये गये|निम्न(?:लिखित|ांकित)?|नीचे(?: दिए गए| दी गई)?|उपरोक्त|इस) (?:चित्र|आकृति|आरेख|ग्राफ|रेखाचित्र|मानचित्र|प्रश्न आकृति)|(?:चित्र|आकृति) में (?:दिखाए|दिखाई|दिया|दी)|'
                    r'(?:the|given|following) (?:figure|diagram|graph|picture|image|map)\b', re.I)
LINED = re.compile(r'रेखांकित|underlined', re.I)
NOW = re.compile(r'वर्तमान|हाल ही|अभी हाल|मौजूदा|फिलहाल|इस समय|currently|recently|at present|present (?:chief|governor|president|prime)', re.I)
OFFICE = re.compile(r'(मंत्री|राज्यपाल|अध्यक्ष|निदेशक|सचिव|प्रमुख|न्यायाधीश|राष्ट्रपति|सेनापति|गवर्नर|कुलपति|सीईओ|राजदूत|आयुक्त|कप्तान|कोच)[^।?]*कौन (?:है|हैं)(?![ा-ू])|who is (?:the )?(?:current |present )?[^?]*(?:minister|governor|chairman|chairperson|director|secretary|chief|president|captain|coach|commissioner|ceo)', re.I)
LAW = re.compile(r'अधिनियम|संहिता|संशोधन|संविधान|जनगणना|\bAct\b|Census', re.I)
YEAR = re.compile(r'(?<!\d)20[0-2]\d(?!\d)')


def years(*s):
    return [int(y) for x in s for y in YEAR.findall(str(x or ''))]


def stale(q, news):
    """पुरानी ख़बर: समसामयिकी में 2025 या बाद का कोई प्रमाण चाहिए; बाकी सामान्य ज्ञान में 2010–24 की ख़बर या "वर्तमान" नहीं"""
    asked, y = years(q.get('q'), q.get('qe')), q.get('y') or 0
    if news:
        if asked:
            return max(asked) < 2025
        if y < 2025 and '-ca-' not in q['id'] and (NOW.search(f"{q.get('q')} {q.get('qe')}") or OFFICE.search(f"{q.get('q')} {q.get('qe')}")):
            return True  # बिना साल का "वर्तमान": व्याख्या में नया नाम हो तब भी उत्तर पुराना; जाँची तथ्य-सूची (-ca-) ताज़ा है
        return max([y, *years(*(q.get('o') or ()), q.get('x'))]) < 2025
    text = f"{q.get('q')} {q.get('qe')}"
    if NOW.search(text) or OFFICE.search(text):
        return True
    return bool(asked) and max(asked) >= 2010 and max(asked) < 2025 and not LAW.search(text)


def alike(a, b, much):
    """वही सवाल थोड़े बदले शब्दों में: उत्तर एक और आधे से ज़्यादा शब्द साझा (भाषा में .8: "रिक्त स्थान भरिए" जैसे निर्देश हर प्रश्न में)"""
    return a[0] == b[0] and len(a[1] & b[1]) >= much * len(a[1] | b[1])


def usable(q, lang, subject):
    """यह प्रश्न इस भाषा के पेपर में पूरा दिखेगा?"""
    if subject in LANG:
        return True
    t, o = (q.get('qe') or q.get('q'), q.get('oe') or q.get('o')) if lang == 'en' else (q.get('q'), q.get('o'))
    if not t or not o:
        return False
    if lang == 'en':
        return not DEV.search(t + ''.join(o))
    return bool(DEV.search(t))


def rows_of(exam, subject, parts):
    for n in range(parts):
        for q in read(os.path.join(PACK, exam, 'q', subject, f'{n}.json.gz')):
            yield n, q


def pattern(exam):
    """खंड → (प्रश्न, विषय); असली परीक्षा का ढाँचा blueprint से, अग्निवीर का 12 असली पालियों से"""
    if exam == 'agniveer':
        return {'n': 50, 'min': 60, 'mark': 2, 'neg': NEG, 'sec': {k: n for k, n in SECTIONS}}, {s: k for k, v in AGN.items() for s in v}
    b = read(os.path.join(PACK, exam, 'blueprint.json.gz'))
    p = {'n': b['total_q'], 'min': b['duration_min'], 'mark': b['marks_per_q'], 'neg': b['negative'], 'sec': {k: v for k, v in b['counts'].items() if v}}
    if b.get('part_d'):  # SSC GD भाग-D: हिंदी या अंग्रेज़ी
        p['sec_en'] = {('english' if k == 'hindi' else k): v for k, v in p['sec'].items()}
    return p, {k: k for k in {**p['sec'], **p.get('sec_en', {})}}


def share(counts, n):
    """n प्रश्न इसी अनुपात में (सबसे बड़े शेष से)"""
    tot = sum(counts.values())
    raw = {k: n * v / tot for k, v in counts.items()}
    out = {k: int(v) for k, v in raw.items()}
    for k in sorted(raw, key=lambda k: out[k] - raw[k])[:n - sum(out.values())]:
        out[k] += 1
    return {k: v for k, v in out.items() if v}


def with_ca(exam, sec):
    """खंडों की गिनती, करंट अफेयर्स असली पेपर जितने; बाकी सामान्य ज्ञान उसी अनुपात में घटे या बढ़े, गणित/तर्क/भाषा नहीं"""
    n = CA[exam]['n']
    if exam in WHOLE:
        return {a: b for k, v in sec.items() for a, b in (((k, v - n), ('current_affairs', n)) if k == WHOLE[exam] else ((k, v),))}
    if sec.get('current_affairs', 0) == n:
        return sec
    sec = {'current_affairs': 0, **sec}
    keep = {'maths', 'reasoning', 'hindi', 'english', 'current_affairs'} | FIXED.get(exam, set())
    gk = {k: v for k, v in sec.items() if k not in keep}
    new = share(gk, sum(gk.values()) + sec['current_affairs'] - n)
    return {k: n if k == 'current_affairs' else v if k in keep else new[k] for k, v in sec.items() if k in keep or k in new}


def make(exam, doubt):
    man = read(os.path.join(PACK, exam, 'manifest.json.gz'))
    pat, section = pattern(exam)
    ca = CA[exam]
    for k in ('sec', 'sec_en'):
        if k in pat:
            pat[k] = with_ca(exam, pat[k])
    topics = {t['id']: (c['hi'], t.get('pyq') or 0, t.get('pyq5') or 0) for s in man['subjects'] for c in s['chapters'] for t in c['topics']}
    built, out = set(), collections.Counter()
    for m in read(os.path.join(PACK, exam, 'mocks', 'index.json.gz')):
        if m['kind'] != 'pyq_paper':
            for q in read(os.path.join(PACK, exam, 'mocks', m['id'] + '.json.gz'))['questions']:
                built |= {q['id'], canon(q.get('q') or q.get('qe')) + '|' + canon((q.get('o') or q.get('oe'))[q['a']])}
    src = [(exam, s['id'], s['parts']) for s in man['subjects'] if s['id'] in section]
    if exam in ENGLISH_FROM:
        home = ENGLISH_FROM[exam]
        src += [(home, 'english', next(s['parts'] for s in read(os.path.join(PACK, home, 'manifest.json.gz'))['subjects'] if s['id'] == 'english'))]
    if exam in BORROW:
        home, sub = BORROW[exam]
        src += [(home, sub, next(s['parts'] for s in read(os.path.join(PACK, home, 'manifest.json.gz'))['subjects'] if s['id'] == sub))]
        section.setdefault(sub, 'current_affairs')
    items = []
    for home, sub, parts in src:
        for n, q in rows_of(home, sub, parts):
            o, oe = q.get('o') or q.get('oe'), q.get('oe') or q.get('o')
            if (home, sub) == BORROW.get(exam) and (not (q.get('t') or '').startswith('mb-ca-') or q['id'].split('-')[1] != 'ca' and (q.get('y') or 0) < 2025):
                continue  # उधार केवल 2025–26 के समसामयिकी प्रश्न: जाँची तथ्य-सूची के या असली पेपर के
            t = q.get('t') or f"{q.get('c') or sub}#{len(items) % 8}"  # टॉपिक न जुड़ा हो: आठ हिस्से, ताकि एक पेपर में दो से ज़्यादा भी आ सकें
            news = sub == 'current_affairs' or (home, sub) == BORROW.get(exam) or 'समसामयिक' in topics.get(q.get('t'), ('',))[0]
            text = f"{q.get('q')} {q.get('qe')}"
            key = canon(q.get('q') or q.get('qe')) + '|' + canon(o[q['a']])
            # अंग्रेज़ी व्याकरण के असली प्रश्न बिना व्याख्या भी (कुंजी आयोग की): नहीं तो असली पेपर का चौथाई हिस्सा मॉक से छूट जाता
            why = ('बने मॉक में' if q['id'] in built or key in built else 'शक वाली कुंजी' if q['id'] in doubt else
                   'बिना व्याख्या' if not (q.get('x') or sub == 'english' and (q.get('xe') or q.get('or') == 'pyq')) else 'पुरानी अग्निवीर ख़बर' if q['id'] in OLD_CA | NOT_IN_MOCKS or exam == 'agniveer' and news and not q['id'].startswith('agniveer-ca-') else
                   'पुरानी ख़बर' if sub not in ('maths', 'reasoning', 'hindi', 'english') and stale(q, news) else
                   'रेखा नहीं' if LINED.search(text) and not re.search('[_“‘"\'<(]', text) else
                   'चित्र नहीं' if FIGURE.search(text) and 'बोधांश' not in text and '|' not in text else
                   'एक-जैसे विकल्प' if len(o) != 4 or len({re.sub(r'\s', '', x) for x in o}) < 4 or len({re.sub(r'\s', '', x) for x in oe}) < 4 else '')
            langs = ''.join(l[0] for l in ('hi', 'en') if usable(q, l, sub))
            if 'e' in langs and sub not in LANG and (not q.get('xe') or DEV.search(q['xe'])):
                langs = langs.replace('e', 'x')  # प्रश्न English में है, व्याख्या अभी नहीं: ऐसे प्रश्न बाद में चुने जाएँ
            if not why and not langs:
                why = 'भाषा अधूरी'
            out[why or 'ठीक'] += 1
            if why:
                continue
            flag = (1 if q.get('qt') in STMT or q.get('ty') in STMT else 0) + (4 if news else 0) + (8 if q.get('or') == 'pyq' else 0)
            items.append((home, sub, n, q, t, flag, langs, key))
    # दोहराव-समूह: एक ही पाठ+उत्तर कहीं भी, या उसी टॉपिक में एक-जैसा सवाल
    par = list(range(len(items)))

    def root(i):
        while par[i] != i:
            par[i] = par[par[i]]
            i = par[i]
        return i
    first, bucket = {}, collections.defaultdict(list)
    for i, it in enumerate(items):
        q = it[3]
        en = canon(q.get('qe')) + '|' + canon((q.get('oe') or q.get('o'))[q['a']]) if q.get('qe') else it[7]
        for k in {it[7], en}:
            if k in first:
                par[root(i)] = root(first[k])
            first.setdefault(k, i)
        if it[1] not in ('maths', 'reasoning'):  # गणित/तर्क में एक-जैसे शब्द, अलग संख्या = अलग सवाल
            a = canon((q.get('o') or q.get('oe'))[q['a']])
            w = set(re.findall('[\\w\u0900-\u097f]+', q.get('q') or q.get('qe')))
            for j, b in bucket[a]:
                if alike((a, w), b, .8 if it[1] in LANG else .5):
                    par[root(i)] = root(j)
            bucket[a].append((i, (a, w)))
    names, rows, seen = {}, [], {}
    twin = collections.Counter(m for it in items if it[5] & 4 for m in phrases(it[3]))
    marks = [events(it[3]) | {m for m in phrases(it[3]) if twin[m] <= 5} if it[5] & 4 else () for it in items]
    often = collections.Counter(m for ms in marks for m in ms)
    num = {m: i for i, m in enumerate(sorted(m for m, k in often.items() if k > 1))}  # दो या ज़्यादा प्रश्नों में आया नाम ही रोक के काम का
    for i, (home, sub, n, q, t, flag, langs, _) in enumerate(items):
        g = seen.setdefault(root(i), len(seen))
        r = [q['id'], 'current_affairs' if flag & 4 and exam in WHOLE else section[sub], names.setdefault(t, len(names)), min(max(q.get('df') or 2, 1), 3), g, q.get('y') or 0, flag, langs, sub, n]
        ev = sorted(num[m] for m in marks[i] if m in num)
        rows.append(r + ([home] if home != exam else ['']) + [ev] if ev else r + ([home] if home != exam else []))
    if exam == 'agniveer':
        w = json.load(open(WEIGHTS, encoding='utf-8'))
        real = {t.lower(): v for sec in w.values() for s in sec.values() for t, v in s.items()}
        weight = {t: real.get(t[3:].lower(), 0) for t in names}
    else:  # पिछले पेपर: हाल के 5 साल दोगुने
        weight = {t: topics.get(t, ('', 0, 0))[1] + topics.get(t, ('', 0, 0))[2] for t in names}
        for _, _, _, q, t, *_ in items:
            if '#' in t and q.get('y'):
                weight[t] += 2 if q['y'] >= 2021 else 1
    # करंट अफेयर्स: टॉपिक का क्षेत्र, और क्षेत्र का भार उसके टॉपिकों में प्रश्नों के हिसाब से
    of = {}
    for r in rows:
        if r[1] == 'current_affairs':
            of[r[2]] = of.get(r[2], 0) + 1
    keys = list(names)
    area = {t: keys[t].rsplit('-', 1)[0] if ca.get('by') == 'chapter' else ca.get('topics', {}).get(keys[t], keys[t]) for t in of}
    if 'areas' in ca:
        tot = collections.Counter()
        for t, k in of.items():
            tot[area[t]] += k
        for t, k in of.items():
            weight[keys[t]] = round(ca['areas'].get(area[t], 0) * k / tot[area[t]], 3)
    data = {'v': 1, **pat, 'topics': [[t, weight[t], area[i]] if i in area else [t, weight[t]] for i, t in enumerate(names)], 'q': rows}
    path = os.path.join(PACK, exam, 'practice.json.gz')
    new = not os.path.exists(path) or read(path) != data
    if new:
        write(path, data)
    print(exam, 'बदला' if new else 'वही', dict(out), 'समूह', len(seen), 'हिंदी', sum('h' in r[7] for r in rows), 'English', sum('e' in r[7] or 'x' in r[7] for r in rows), 'English व्याख्या सहित', sum('e' in r[7] for r in rows), os.path.getsize(path) // 1024, 'KB')


if __name__ == '__main__':
    from new_exams import NEW  # add_exam → fill_mcq → यही फ़ाइल: ऊपर हो तो चक्कर
    doubt = set(json.load(open(DOUBT, encoding='utf-8')))
    for e in ('sipahi', 'daroga', 'ntpc', 'sscgd', 'agniveer', 'bssc', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', 'rrb_groupd', 'ntpc_cbt2', 'ssc_mts', 'ssc_cpo', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court', *NEW):
        make(e, doubt)
