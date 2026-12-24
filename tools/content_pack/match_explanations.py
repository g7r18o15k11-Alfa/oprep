#!/usr/bin/env python3
"""ख़ाली व्याख्याएँ जाँचे हुए डेटा से ढूँढता है और content/fixes/explanations.json.gz लिखता है (apply_explanations.py लगाता है)।

स्रोत, इसी क्रम में: प्रश्न-पत्र जनरेटर का QA-पास डेटा (build_v2.12: <विषय>/mcq.json), ऐप के ही दूसरे पैक में वही प्रश्न,
विषय-पुस्तिकाओं की हाथ से लिखी व्याख्याएँ (an_expl.tsv) और प्रश्न-बैंक v1.3 का तथ्य-वाक्य।
मिलान तभी: प्रश्न का पाठ एक (OCR की सफ़ाई भर का फ़र्क़), गणित-चिह्न एक, चारों विकल्प एक और सही विकल्प का पाठ एक।
विकल्पों का क्रम अलग हो तो वह व्याख्या नहीं लगती जिसमें "(b)" जैसा अक्षर लिखा हो।
python3 -I tools/content_pack/match_explanations.py <जनरेटर-डेटा फ़ोल्डर> <सूची के लिए ऐप का content फ़ोल्डर> \
       <प्रश्न-बैंक का ऐप-डेटा फ़ोल्डर> <पुस्तिकाओं के *_pyq_questions.json और an.tsv (सब an_expl.tsv जोड़कर) वाला फ़ोल्डर>
"""
import collections, glob, gzip, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_english import ROOT, canon, read, same, write  # noqa: E402

LETTER = re.compile(r'\(\s*[a-dA-D1-4]\s*\)|विकल्प\s*[-–]?\s*[(]?[A-Da-d1-4अबसद]\b|\b[Oo]ption\s*[(]?[A-Da-d1-4]\b|कूट\s*[A-Da-d1-4]\b')
GENERIC = re.compile(r'सभी|कोई नहीं|केवल|दोनों|^[\d\W]*$|न तो|इनमें|उपर्युक्त')
DOUBT = re.compile('⚠|संदेह:')
SYMBOL = re.compile(r'[+×÷=<>≥≤@#$£€&*%Ω©√²³⁴±∩∪→★■●◆△▲∆σγαβδθ]')


def signs(s):
    """canon केवल अक्षर-अंक देखता है; चिह्न अलग से, ताकि "A + B" और "A − B" या दो चिह्न-श्रेणियाँ एक न मानी जाएँ"""
    s = str(s or '')
    return SYMBOL.findall(s), len(re.findall(r'(?<=[\w)\]²³]) ?[−–-] ?(?=[\d(a-zA-Z])', s))


def main(gen, pack, bank, books):
    rows, by_text, by_opts = [], collections.defaultdict(list), collections.defaultdict(list)

    def add(i, q, o, a, x, xe):
        if not (q and o and x) or a >= len(o) or DOUBT.search(x):
            return
        co = [canon(z) for z in o]
        if len(set(co)) < len(co) or not all(co):
            return
        r = {'id': i, 'q': q, 'o': co, 'a': co[a], 'x': x.strip(), 'xe': (xe or '').strip()}
        by_text[canon(q)].append(r)
        by_opts[tuple(sorted(co)), co[a]].append(r)

    for p in sorted(glob.glob(os.path.join(gen, '*', 'mcq.json'))):
        for r in json.load(open(p, encoding='utf-8')):
            en = r[12] or {}
            add(r[0], r[2], r[3], r[4], r[10], en.get('e'))
            add(r[0], en.get('q'), en.get('o'), r[4], r[10], en.get('e'))
    for p in sorted(glob.glob(os.path.join(pack, '*', 'q', '*', '*.json.gz'))):
        rows += [(p.split(os.sep)[-4], q) for q in read(p) if not p.endswith('index.json.gz')]
    mine = len(by_text)
    for _, q in rows:
        if q.get('x'):
            add(q['id'], q.get('q'), q.get('o'), q['a'], q['x'], q.get('xe'))

    with open(os.path.join(books, 'an.tsv'), encoding='utf-8') as f:
        hand = dict(ln.rstrip('\n').split('\t')[:2] for ln in f if ln.strip() and ln[0] != '#')
    for p in sorted(glob.glob(os.path.join(books, '*_pyq_questions.json'))):
        d = json.load(open(p, encoding='utf-8'))
        for r in d['questions'] if isinstance(d, dict) else d:
            for k, o in (('hq', 'ho'), ('eq', 'eo')):
                if r['id'] in hand and r.get(k) and isinstance(r.get('a'), int):
                    add(r['id'], r[k], r.get(o), r['a'] - 1, hand[r['id']], None)
    for p in sorted(glob.glob(os.path.join(bank, '*.jsonl.gz'))):
        for ln in gzip.open(p, 'rt', encoding='utf-8'):
            r = json.loads(ln)
            o = [r[f'विकल्प {z}'] for z in 'abcde' if r.get(f'विकल्प {z}')]
            fact = r.get('तथ्य-वाक्य') or ''
            if len(fact) >= 15 and '…' not in fact and r.get('उत्तर') in tuple('abcde'):
                for t in (r.get('प्रश्न'), r.get('Question (English)')):
                    add(r['Q_ID'], t, o, 'abcde'.index(r['उत्तर']), fact, None)

    def find(q):
        best = None
        for k, ok in (('q', 'o'), ('qe', 'oe')):
            t, o = q.get(k), q.get(ok)
            if not t or not o:
                continue
            co = [canon(z) for z in o]
            right, sg = co[q['a']], signs(t)
            fits = lambda r: r['o'] == co or not LETTER.search(r['x'])  # noqa: B023
            hit = [r for r in by_text.get(canon(t), ()) if sorted(r['o']) == sorted(co) and r['a'] == right and fits(r) and signs(r['q']) == sg]
            hit = hit or [r for r in by_opts.get((tuple(sorted(co)), right), ()) if fits(r) and signs(r['q']) == sg and same(t, r['q'])]
            if not hit and len(canon(t)) >= 25 and not GENERIC.search(o[q['a']]):  # किसी ग़लत विकल्प की वर्तनी भर अलग
                hit = [r for r in by_text.get(canon(t), ()) if r['a'] == right and signs(r['q']) == sg and not LETTER.search(r['x'])
                       and sum(z not in co for z in r['o']) <= 1 and not any(z not in co and len(z) > 2 and z in canon(r['x']) for z in r['o'])]
            for r in hit:
                if best is None or bool(r['xe']) > bool(best['xe']):
                    best = r
        return best

    out, c = {}, collections.Counter()
    for ex, q in rows:
        if q.get('x'):
            continue
        r = find(q)
        c[ex, 'मिली' if r else 'बाकी'] += 1
        if r:
            # k = प्रश्न और सही उत्तर की कुंजी: बाद में इनमें से कुछ बदला तो व्याख्या नहीं लगेगी
            out[q['id']] = {'k': key(q), 'x': r['x'], **({'xe': r['xe']} if r['xe'] else {}), 'src': r['id']}
    write(os.path.join(ROOT, 'content', 'fixes', 'explanations.json.gz'), out)
    print(mine, dict(sorted(c.items())), 'English साथ:', sum('xe' in v for v in out.values()))


def key(q):
    return canon(q.get('q') or q.get('qe')) + '|' + canon((q.get('o') or q.get('oe'))[q['a']])


if __name__ == '__main__':
    main(*sys.argv[1:5])
