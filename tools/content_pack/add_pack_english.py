#!/usr/bin/env python3
"""QA से पास English (26 दिसं 2026) नोट, वन-लाइनर और प्रश्नों में। केवल ख़ाली खाने भरता है; हिंदी, कुंजी और मौजूदा English नहीं छूता।

स्रोत content/english_26dec/{notes,oneliners,mcq}.json.gz (बनाना: --build <English_26dec फ़ोल्डर>)।
नोट: ऐप की हर हिंदी पंक्ति स्रोत की हिंदी पंक्ति से मिले तभी English लगती है। "अब तक: n प्रश्न" वाली गिनती ऐप में
नहीं दिखती (add_study_notes.py हटाता है), इसलिए English पंक्ति से भी हटती है। कोई पंक्ति न मिले तो नोट हिंदी ही रहता है और सूची में छपता है।
प्रश्न और वन-लाइनर: मिलान पूरे हिंदी पाठ से (केवल अक्षर-अंक देखकर), ID से नहीं, ताकि किसी और परीक्षा की प्रति में भी लगे।
दोबारा चलाने पर 0 बदलाव।   python3 -I tools/content_pack/add_pack_english.py   (apply_rates.py से पहले भी, भराई के बाद भी)
"""
import collections, difflib, glob, gzip, json, os, re, sys, unicodedata

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, ROOT, read, write  # noqa: E402
from apply_rates import rules  # noqa: E402

SRC = os.path.join(ROOT, 'content', 'english_26dec')
APP = {'cgl1': 'ssc_cgl', 'chsl': 'ssc_chsl'}  # स्रोत का नाम -> ऐप का नाम
ROMAN = {'वैद्यनाथ मिश्र': 'Vaidyanath Mishra'}  # English नोट में छूटे हिंदी नाम
SKIP = {'grd', 'mts', 'nt2', 'cpo'}  # अभी ऐप में नहीं


def canon(s):
    return re.sub(r'[^\wऀ-ॿ]+', '', unicodedata.normalize('NFC', s or ''))


def qkey(q):
    return canon(q.get('q')) + '|' + '|'.join(re.sub(r'\s+', '', unicodedata.normalize('NFC', o)) for o in q.get('o') or [])


def dump(name, d):
    os.makedirs(SRC, exist_ok=True)
    with open(f'{SRC}/{name}.json.gz', 'wb') as f:
        f.write(gzip.compress(json.dumps(d, ensure_ascii=False, sort_keys=True, separators=(',', ':')).encode(), 9, mtime=0))


def build(src):
    fix = rules()[0]
    notes = collections.defaultdict(dict)
    for p in sorted(glob.glob(f'{src}/notes/*.json') + glob.glob(f'{src}/app_English/notes/*.json')):
        ex = os.path.basename(p)[:-5]
        if ex in SKIP:
            continue
        for t, n in json.load(open(p, encoding='utf-8')).items():
            assert n.get('md_en') and n.get('title_en'), (ex, t)
            assert len(n['md'].split('\n')) == len(n['md_en'].split('\n')), ('पंक्ति-गिनती', ex, t)
            r = notes[APP.get(ex, ex)][t] = {k: fix(n[k], True) for k in ('md', 'md_en', 'title_en')}
            for hi, en in ROMAN.items():
                r['md_en'] = r['md_en'].replace(hi, en)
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


def note_en(md, s):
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
                else:
                    bad.append(line)
        else:
            bad += [f'+{x}' for x in hi[k:l] if canon(x) and 'सीधे नहीं पूछा गया' not in x]
    return '\n'.join(out), bad


def main():
    if '--build' in sys.argv:
        return build(sys.argv[sys.argv.index('--build') + 1])
    notes, ol, mcq = (read(f'{SRC}/{n}.json.gz') for n in ('notes', 'oneliners', 'mcq'))
    c, left = collections.Counter(), []
    for ex, by in sorted(notes.items()):
        for t, s in sorted(by.items()):
            p = f'{PACK}/{ex}/notes/{t}.json.gz'
            if not os.path.exists(p):
                c['नोट की फ़ाइल नहीं'] += 1
                continue
            n = read(p)
            if n.get('md_en'):
                continue
            en, bad = note_en(n['md'], s)
            if bad:
                left.append((ex, t, bad[:3]))
                continue
            n['md_en'], n['title_en'] = en, s['title_en']
            write(p, n)
            c['नोट'] += 1
    for p in sorted(glob.glob(f'{PACK}/*/ol/*.json.gz')):
        d, hit = read(p), 0
        for o in d:
            e = None if o.get('xe') else ol.get(canon(o['x']))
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
            if q.get('qe') and q.get('oe'):
                continue
            e = mcq.get(qkey(q)) or {}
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
