#!/usr/bin/env python3
"""अनुवाद की खेप (प्रश्न, जुड़े तथ्य, नोट्स) ऐप के पैक में लगाता है। हिंदी पाठ से मिलान; लिखी हुई English कभी नहीं बदलती।

स्रोत (content/ol_en/, न हो तो छोड़ देता है):
  mcq_<exam>.jsonl   {"id", "hi": {q, o, x}, "en": {q, o, x}}   en में केवल पैक के ख़ाली खाने
  facts_en.jsonl     {"hi", "en"}                               प्रश्न के "f" → "fe"
  notes_en/<topic>.json  {"topic", "title_en", "md_en", "md_sha"}   md_sha = हिंदी md का sha1

हर खाने की अपनी जाँच: हिंदी वही हो, विकल्प उतने ही हों, English में देवनागरी न बची हो (हिंदी-विषय छोड़कर),
और विकल्पों के अंक हिंदी से मिलें। जो न मिले वह छोड़कर /tmp/apply_english_skip.json में लिखता है।
पेपरों (mocks) की प्रति में भी वही जाता है। दोबारा चलाने पर 0 बदलाव।
python3 -I tools/content_pack/apply_english.py [--check]
"""
import collections, glob, gzip, hashlib, io, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import qlayout  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
PACK = os.path.join(ROOT, 'app', 'assets', 'content')
SRC = os.path.join(ROOT, 'content', 'ol_en')
DIGITS = str.maketrans('०१२३४५६७८९⁰¹²³⁴⁵⁶⁷⁸⁹₀₁₂₃₄₅₆₇₈₉', '012345678901234567890123456789')
DEV = re.compile('[\u0904-\u0963\u0971-\u097f]')


def read(p):
    with gzip.open(p, 'rt', encoding='utf-8') as f:
        return json.load(f)


def write(p, d):
    buf = io.BytesIO()
    with gzip.GzipFile(filename='', fileobj=buf, mode='wb', compresslevel=9, mtime=0) as g:
        g.write(json.dumps(d, ensure_ascii=False, separators=(',', ':')).encode('utf-8'))
    with open(p, 'wb') as f:
        f.write(buf.getvalue())


def rows(name):
    p = os.path.join(SRC, name)
    if not os.path.exists(p):
        return []
    with open(p, encoding='utf-8') as f:
        return [json.loads(x) for x in f if x.strip()]


def norm(s):
    return ' '.join(str(s or '').split())


def nums(s):
    return sorted(re.findall(r'\d+', str(s).translate(DIGITS)))


def empty(v):
    return not v or (isinstance(v, list) and not any(norm(a) for a in v))


def layout(q):
    """नया भरा पाठ सुमेलन का हो तो सूची-I/सूची-II का लेआउट भी (build.py के add_match_layout जैसा)"""
    n = 0
    for tk, ok, out in (('q', 'o', 'ml'), ('qe', 'oe', 'mle')) if q.get('qt') == 'match' else ():
        if q.get(tk) and not q.get(out):
            status, res = qlayout.parse_match(q[tk], q.get(ok) or q.get('o') or q.get('oe'))
            if status == 'ok':
                q[out], n = res, n + 1
    return n


def fill_facts(q, facts, c):
    f = q.get('f')
    if not f or not isinstance(f, list) or not facts:
        return 0
    old = q.get('fe') if isinstance(q.get('fe'), list) else []
    new = [(old[i] if i < len(old) and old[i] else facts.get(norm(a))) for i, a in enumerate(f)]
    # सब पंक्तियों की English हो तभी, ताकि एक ही सूची में दो भाषाएँ न मिलें
    if not all(new) or new == old:
        return 0
    q['fe'] = new
    c['तथ्य'] += len(new)
    return 1


def fill(q, r, facts, c, skip):
    lang = (q.get('s') or '') in ('hindi', 'general_hindi')
    hi, en = (r or {}).get('hi') or {}, (r or {}).get('en') or {}

    def bad(k, why):
        skip[(q['id'], k)] = why

    def ok(k, v):
        if DEV.search(' '.join(v) if isinstance(v, list) else v) and not lang:
            return bad(k, 'देवनागरी बची')
        return True

    n = 0
    if en.get('q') and empty(q.get('qe')):
        if norm(hi.get('q')) != norm(q.get('q')):
            bad('q', 'हिंदी अलग')
        elif ok('q', en['q']):
            q['qe'], n = en['q'].strip(), n + 1
            c['प्रश्न'] += 1
    if en.get('o') and empty(q.get('oe')):
        o = q.get('o') or []
        if [norm(a) for a in hi.get('o') or []] != [norm(a) for a in o] or len(en['o']) != len(o):
            bad('o', 'विकल्प अलग')
        elif any(empty(a) for a in en['o']) or [nums(a) for a in en['o']] != [nums(a) for a in o]:
            bad('o', 'विकल्प के अंक अलग')
        elif ok('o', en['o']):
            q['oe'], n = [a.strip() for a in en['o']], n + 1
            c['विकल्प'] += 1
    if en.get('x') and empty(q.get('xe')):
        if norm(hi.get('x')) != norm(q.get('x')):
            bad('x', 'हिंदी अलग')
        elif ok('x', en['x']):
            q['xe'], n = en['x'].strip(), n + 1
            c['व्याख्या'] += 1
    return n + fill_facts(q, facts, c) + (layout(q) if n else 0)


def main():
    check, c, skip = '--check' in sys.argv, collections.Counter(), {}
    facts = {norm(r['hi']): r['en'].strip() for r in rows('facts_en.jsonl') if r.get('en') and not DEV.search(r['en'])}
    for exam in sorted(os.listdir(PACK)):
        base = os.path.join(PACK, exam)
        mcq = {r['id']: r for r in rows(f'mcq_{exam}.jsonl')}
        if not os.path.isdir(os.path.join(base, 'q')) or not (mcq or facts):
            continue
        for p in sorted(glob.glob(f'{base}/q/**/*.json.gz', recursive=True)) + sorted(glob.glob(f'{base}/mocks/**/*.json.gz', recursive=True)):
            d, hit, stack = read(p), 0, []
            stack.append(d)
            while stack:
                x = stack.pop()
                if isinstance(x, list):
                    stack.extend(x)
                elif isinstance(x, dict):
                    if 'id' in x and 'a' in x and ('q' in x or 'qe' in x):
                        hit += fill(x, mcq.get(x['id']), facts, c, skip)
                    else:
                        stack.extend(x.values())
            if hit and not check:
                write(p, d)
    for p in sorted(glob.glob(os.path.join(PACK, '*', 'ol', '*.json.gz'))) if facts else []:
        d = read(p)
        if sum(fill_facts(o, facts, c) for o in d) and not check:
            write(p, d)
    for p in sorted(glob.glob(os.path.join(SRC, 'notes_en', '*.json'))):
        with open(p, encoding='utf-8') as f:
            r = json.load(f)
        for np in sorted(glob.glob(os.path.join(PACK, '*', 'notes', glob.escape(r['topic']) + '.json.gz'))):
            n = read(np)
            if n.get('md_en'):
                continue
            if hashlib.sha1(n['md'].encode('utf-8')).hexdigest() != r.get('md_sha'):
                skip[(np.split('/')[-3] + '/' + r['topic'], 'note')] = 'हिंदी नोट बदल चुका'
                continue
            if not norm(r.get('md_en')):
                continue
            n['md_en'] = r['md_en']
            if r.get('title_en'):
                n['title_en'] = r['title_en']
            c['नोट्स'] += 1
            if not check:
                write(np, n)
    print('बदलाव:', dict(c) or 0, '| छोड़े:', dict(collections.Counter(skip.values())) or 0)
    with open('/tmp/apply_english_skip.json', 'w', encoding='utf-8') as f:
        json.dump([[a, b, w] for (a, b), w in skip.items()], f, ensure_ascii=False, indent=0)


if __name__ == '__main__':
    main()
