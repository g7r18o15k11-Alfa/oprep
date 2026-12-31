#!/usr/bin/env python3
"""QA से पास English (26 दिसं 2026) नोट, वन-लाइनर और प्रश्नों में। केवल ख़ाली खाने भरता है; हिंदी, कुंजी और मौजूदा English नहीं छूता।

स्रोत content/english_26dec/{notes,oneliners,mcq}.json.gz (बनाना: --build <English_26dec फ़ोल्डर>)।
नोट: ऐप की हर हिंदी पंक्ति स्रोत की हिंदी पंक्ति से मिले तभी English लगती है। "अब तक: n प्रश्न" वाली गिनती ऐप में
नहीं दिखती (add_study_notes.py हटाता है), इसलिए English पंक्ति से भी हटती है। कोई पंक्ति न मिले तो नोट हिंदी ही रहता है और सूची में छपता है।
प्रश्न और वन-लाइनर: मिलान पूरे हिंदी पाठ से (केवल अक्षर-अंक देखकर), ID से नहीं, ताकि किसी और परीक्षा की प्रति में भी लगे।
दोबारा चलाने पर 0 बदलाव।   python3 -I tools/content_pack/add_pack_english.py   (apply_rates.py से पहले भी, भराई के बाद भी)
"""
import collections, csv, difflib, glob, gzip, json, os, re, subprocess, sys, unicodedata

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, ROOT, read, write  # noqa: E402
from apply_rates import rules  # noqa: E402

SRC = os.path.join(ROOT, 'content', 'english_26dec')
APP = {'grd': 'rrb_groupd', 'mts': 'ssc_mts', 'nt2': 'ntpc_cbt2', 'cgl1': 'ssc_cgl', 'chsl': 'ssc_chsl', 'cpo': 'ssc_cpo'}  # स्रोत का नाम -> ऐप का नाम
DEV = re.compile('[ऀ-ॿ]')
ROMAN = {'वैद्यनाथ मिश्र': 'Vaidyanath Mishra'}  # English नोट में छूटे हिंदी नाम
SKIP = set()  # जो परीक्षा अभी ऐप में नहीं


def canon(s):
    return re.sub(r'[^\wऀ-ॿ]+', '', unicodedata.normalize('NFC', s or ''))


def qkey(q):
    return canon(q.get('q')) + '|' + '|'.join(re.sub(r'\s+', '', unicodedata.normalize('NFC', o)) for o in q.get('o') or [])


def exact(q):
    """गणित में + और − या बिंदु का फ़र्क भी फ़र्क है: केवल ख़ाली जगह हटाकर मिलान"""
    return '|'.join(tight(x) for x in (q.get('q'), *(q.get('o') or [])))


def tight(s):
    return re.sub(r'\s+', '', unicodedata.normalize('NFC', s or ''))


def dump(name, d):
    os.makedirs(SRC, exist_ok=True)
    with open(f'{SRC}/{name}.json.gz', 'wb') as f:
        f.write(gzip.compress(json.dumps(d, ensure_ascii=False, sort_keys=True, separators=(',', ':')).encode(), 9, mtime=0))


def build_notes(src, only=None):
    fix = rules()[0]
    notes = collections.defaultdict(dict)
    for p in sorted(glob.glob(f'{src}/notes/*.json') + glob.glob(f'{src}/app_English/notes/*.json')):
        ex = os.path.basename(p)[:-5]
        if ex in SKIP or only and ex not in only:
            continue
        for t, n in json.load(open(p, encoding='utf-8')).items():
            assert n.get('md_en') and n.get('title_en'), (ex, t)
            assert len(n['md'].split('\n')) == len(n['md_en'].split('\n')), ('पंक्ति-गिनती', ex, t)
            r = notes[APP.get(ex, ex)][t] = {k: fix(n[k], True) for k in ('md', 'md_en', 'title_en')}
            for hi, en in ROMAN.items():
                r['md_en'] = r['md_en'].replace(hi, en)
    return keep_words(notes)


def keep_words(notes):
    """line_fix.json: हिंदी विषय में जो उत्तर-शब्द अंग्रेज़ी हो गए थे, वे वापस हिंदी में"""
    for ex, t, old, new in json.load(open(f'{SRC}/line_fix.json', encoding='utf-8'))['rows']:
        n = notes.get(ex, {}).get(t)
        if n:
            n['md_en'] = '\n'.join(new if x == old else x for x in n['md_en'].split('\n'))
    return notes


def build(src):
    notes = build_notes(src)
    dump('notes', notes)
    ol = {canon(r['x']): r['xe'] for r in json.load(open(f'{src}/app_English/oneliners.json', encoding='utf-8'))}
    dump('oneliners', ol)
    q, clash = {}, 0
    for r in json.load(open(f'{src}/app_English/mcq.json', encoding='utf-8')):
        e = {k: r[k] for k in ('qe', 'oe') if r.get(k)}
        assert len(e.get('oe', r['o'])) == len(r['o']), r['id']
        old = q.setdefault(qkey(r), {})
        clash += any(k in old and old[k] != e[k] for k in e)
        q[qkey(r)] = {**e, **old}
    dump('mcq', q)
    print('नोट', {k: len(v) for k, v in notes.items()}, 'वन-लाइनर', len(ol), 'प्रश्न', len(q), 'दो अनुवाद', clash)


def build_math(src):
    """गणित-तर्क के qe/oe, और व्याख्याओं की English (app_व्याख्या_गणित, MCQ_4परीक्षा); प्रश्न हो या व्याख्या, पूरा हिंदी पाठ मिले तभी"""
    q, x, c = {}, {}, collections.Counter()
    for r in json.load(open(f'{src}/app_व्याख्या_गणित/mcq_गणित_तर्क.json', encoding='utf-8')):
        e = {k: r[k] for k in ('qe', 'oe') if r.get(k)}
        assert len(e.get('oe', r['o'])) == len(r['o']), r['id']
        c['प्रश्न के दो अनुवाद'] += exact(r) in q and q[exact(r)] != e
        q.setdefault(exact(r), e)
    rows = [json.loads(line) for p in sorted(glob.glob(f'{src}/app_व्याख्या_गणित/explanations_*_en.jsonl')) for line in open(p, encoding='utf-8')]
    for p in sorted(glob.glob(f'{src}/../MCQ_4परीक्षा/*.json')) + [f'{src}/../cpo_reasoning/mcq.json']:
        rows += [r for v in json.load(open(p, encoding='utf-8')).values() for r in v if r.get('xe')]
    for r in rows:
        if not r.get('x') or not r.get('xe') or DEV.search(r['xe']):
            c['व्याख्या छोड़ी'] += 1
            continue
        c['व्याख्या के दो अनुवाद'] += x.get(tight(r['x']), r['xe']) != r['xe']
        x.setdefault(tight(r['x']), r['xe'])
    dump('mcq_math', q)
    dump('explanations', x)
    print('गणित-तर्क', len(q), 'व्याख्या', len(x), dict(c))


def build_replace(src, base):
    """जिन नोटों की पुरानी English ही बदलनी है: हिंदी विषय (उदाहरण और उत्तर-शब्द देवनागरी में; सूची की पंक्ति-संख्या base commit के पैक की है),
    और छूटे 6 नोट। वन-लाइनर: पुरानी English का पूरा पाठ → नया।"""
    def tsv(name):
        return csv.DictReader(open(f'{src}/दरोगा_हिंदी_नोट/{name}.tsv', encoding='utf-8'), delimiter='\t', quoting=csv.QUOTE_NONE)

    def was(ex, t):
        z = subprocess.run(['git', '-C', ROOT, 'show', f'{base}:app/assets/content/{ex}/notes/{t}.json.gz'], capture_output=True, check=True).stdout
        n = json.loads(gzip.decompress(z))
        return {k: n[k] for k in ('md', 'md_en', 'title_en')}
    new = collections.defaultdict(dict)
    for r in tsv('अंतिम_नोट_पंक्तियाँ'):
        n = new[r['परीक्षा']].setdefault(r['टॉपिक'], None) or was(r['परीक्षा'], r['टॉपिक'])
        rows, i = n['md_en'].split('\n'), int(r['पंक्ति']) - 1
        assert rows[i] == r['पुरानी_en (e0d01e6)'], (r['परीक्षा'], r['टॉपिक'], i, rows[i])
        rows[i] = r['नई_en']
        new[r['परीक्षा']][r['टॉपिक']] = {**n, 'md_en': '\n'.join(rows)}
    for r in tsv('अंतिम_शीर्षक'):
        n = new[r['परीक्षा']].get(r['टॉपिक']) or was(r['परीक्षा'], r['टॉपिक'])
        assert n['title_en'] == r['पुराना_title_en'], n['title_en']
        new[r['परीक्षा']][r['टॉपिक']] = {**n, 'title_en': r['नया_title_en']}
    fix = rules()[0]
    for p in sorted(glob.glob(f'{src}/app_6_नोट/*.json')):
        for t, n in json.load(open(p, encoding='utf-8')).items():
            new[os.path.basename(p)[:-5]][t] = {k: fix(n[k], True) for k in ('md', 'md_en', 'title_en')}
    for ex, t, n in ((ex, t, n) for ex, v in new.items() for t, n in v.items()):
        assert len(n['md'].split('\n')) == len(n['md_en'].split('\n')), (ex, t)
    dump('notes_new', new)
    ol = {r['पुरानी_xe (e0d01e6)']: r['नई_xe'] for r in tsv('अंतिम_वनलाइनर')}
    dump('oneliners_new', ol)
    print('बदले नोट', {k: len(v) for k, v in new.items()}, 'वन-लाइनर', len(ol))


def line_pool():
    """ऐप के उन नोटों से, जिनमें दोनों भाषाएँ पंक्ति-दर-पंक्ति हैं: हिंदी पंक्ति → English (वही पंक्ति दूसरी परीक्षा के नोट में)"""
    pool = {}
    for p in sorted(glob.glob(f'{PACK}/*/notes/*.json.gz')):
        n = read(p)
        a, b = (n.get('md') or '').split('\n'), (n.get('md_en') or '').split('\n')
        if len(a) == len(b):
            for x, y in zip(a, b):
                if canon(x) and y:
                    pool.setdefault((os.path.basename(p), tight(x)), y)
    return pool


def note_en(md, s, more):
    """ऐप की हिंदी md के लिए English md, या न मिली पंक्तियाँ"""
    a, hi, en = md.split('\n'), s['md'].split('\n'), s['md_en'].split('\n')
    out, bad = [], []
    m = difflib.SequenceMatcher(None, [canon(x) for x in a], [canon(x) for x in hi], autojunk=False)
    for op, i, j, k, l in m.get_opcodes():
        if op == 'equal':
            out += en[k:l]
        elif op in ('replace', 'delete'):
            for n, line in enumerate(a[i:j]):
                e = en[k + n] if k + n < l else ''
                if 'अब तक' in (hi[k + n] if k + n < l else '') and canon(line) and canon(hi[k + n]).endswith(canon(line)):
                    out.append('> ' + re.sub(r'^>\s*\*\*.*?\*\*\s*(\([^)]*\))?\.?\s*', '', e))
                elif not canon(line):
                    out.append(line)
                elif more(line):
                    out.append(more(line))
                else:
                    bad.append(line)
        else:
            bad += [f'+{x}' for x in hi[k:l] if canon(x) and 'सीधे नहीं पूछा गया' not in x]
    return '\n'.join(out), bad


def main():
    if '--add' in sys.argv:  # --add <English_26dec फ़ोल्डर> grd mts …: केवल इन परीक्षाओं के नोट जोड़ो, बाकी वैसे ही
        i, old = sys.argv.index('--add'), read(f'{SRC}/notes.json.gz')
        return dump('notes', {**keep_words(old), **build_notes(sys.argv[i + 1], set(sys.argv[i + 2:]))})
    if '--more' in sys.argv:  # --more <English_26dec फ़ोल्डर> <commit>: गणित-तर्क, व्याख्याएँ और बदले नोट
        return build_math(sys.argv[2]), build_replace(sys.argv[2], sys.argv[3])
    if '--build' in sys.argv:
        return build(sys.argv[sys.argv.index('--build') + 1])
    notes, ol, mcq = (read(f'{SRC}/{n}.json.gz') for n in ('notes', 'oneliners', 'mcq'))
    math, why, new, ol_new = (read(f'{SRC}/{n}.json.gz') for n in ('mcq_math', 'explanations', 'notes_new', 'oneliners_new'))
    c, left, pool = collections.Counter(), [], None
    rate = rules()[0]
    hand = {tight(k): v for k, v in json.load(open(f'{SRC}/lines_more.json', encoding='utf-8')).items()}
    for ex, by in [*sorted(notes.items()), *sorted(new.items())]:
        for t, s in sorted(by.items()):
            p = f'{PACK}/{ex}/notes/{t}.json.gz'
            if not os.path.exists(p):
                c['नोट की फ़ाइल नहीं'] += 1
                continue
            n = read(p)
            if n.get('md_en') and by is not new.get(ex):
                continue
            s = {**s, 'md': rate(s['md']), 'md_en': rate(s['md_en'])}  # rates_*.json बाद में बदली हो तो भी पंक्तियाँ मिलें
            en, bad = note_en(n['md'], s, lambda x: None)
            if bad:
                pool = pool or line_pool()
                en, bad = note_en(n['md'], s, lambda x: pool.get((f'{t}.json.gz', tight(x))) or hand.get(tight(x)))
            if bad:
                left.append((ex, t, bad[:3]))
                continue
            if (n.get('md_en'), n.get('title_en')) != (en, s['title_en']):
                n['md_en'], n['title_en'] = en, s['title_en']
                write(p, n)
                c['नोट'] += 1
    for p in sorted(glob.glob(f'{PACK}/*/ol/*.json.gz')):
        d, hit = read(p), 0
        for o in d:
            e = ol_new.get(o['xe']) if o.get('xe') else ol.get(canon(o['x']))
            e = ol_new.get(e, e)
            if e:
                o['xe'] = e
                hit += 1
        if hit:
            write(p, d)
            c['वन-लाइनर'] += hit
    for p in sorted(glob.glob(f'{PACK}/*/q/*/*.json.gz') + glob.glob(f'{PACK}/*/mocks/*.json.gz')):
        if p.endswith('index.json.gz'):
            continue
        d, hit = read(p), 0
        for q in d['questions'] if isinstance(d, dict) else d:
            e = {} if q.get('qe') and q.get('oe') else math.get(exact(q)) or mcq.get(qkey(q)) or {}
            if q.get('x') and not q.get('xe') and tight(q['x']) in why:
                e = {**e, 'xe': why[tight(q['x'])]}
            new = {k: v for k, v in e.items() if not q.get(k)}
            if new:
                q.update(new)
                hit += 1
        if hit:
            write(p, d)
            c['प्रश्न'] += hit
    print('English लगी:', dict(c), '| पंक्ति न मिलने से छूटे नोट:', len(left))
    for x in left[:40]:
        print('  ', *x)


if __name__ == '__main__':
    main()
