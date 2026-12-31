#!/usr/bin/env python3
"""परीक्षा-पैक (exam_packs/subject_books) की तैयार हिंदी, व्याख्या और टॉपिक पुराने प्रश्नों में भरता है।

स्रोत: content/fixes/<exam>_from_books.jsonl.gz  {id, subject, chapter, topic, q?, o?, x?, needs_topic?}
       content/fixes/<exam>_from_bank.jsonl.gz   {id, mt?, q?, o?}  प्रश्न-बैंक v1.3.1: मास्टर टॉपिक-कोड + हिंदी अनुवाद
(English प्रश्न-पाठ, विकल्प और उत्तर तीनों मिलने पर ही पंक्ति बनी है; विकल्प पैक के क्रम में हैं।)
केवल ख़ाली खाना भरता है, लिखा हुआ कभी नहीं बदलता। पेपरों (mocks) की प्रति में भी वही हिंदी जाती है।
टॉपिक जुड़ने के बाद उसी टॉपिक के प्रश्न एक जगह की part-फ़ाइलों में आते हैं और manifest की गिनती दोबारा बनती है।
exam_coverage.py के बाद चलाएँ: python3 -I tools/content_pack/apply_from_books.py [ntpc sscgd]
"""
import collections, glob, gzip, io, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import qlayout  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
PACK = os.path.join(ROOT, 'app', 'assets', 'content')
PART = 600
SKIP = {'ntpc-q-008552'}  # हिंदी का चौथा विकल्प English से अलग है
DIGITS = str.maketrans('०१२३४५६७८९⁰¹²³⁴⁵⁶⁷⁸⁹₀₁₂₃₄₅₆₇₈₉', '012345678901234567890123456789')


def read(p):
    with gzip.open(p, 'rt', encoding='utf-8') as f:
        return json.load(f)


def write(p, d):
    buf = io.BytesIO()
    with gzip.GzipFile(filename='', fileobj=buf, mode='wb', compresslevel=9, mtime=0) as g:
        g.write(json.dumps(d, ensure_ascii=False, separators=(',', ':')).encode('utf-8'))
    with open(p, 'wb') as f:
        f.write(buf.getvalue())


def nums(s):
    return sorted(''.join(re.findall(r'\d', str(s).translate(DIGITS))))


def layout(q):
    """नया भरा पाठ सुमेलन का हो तो सूची-I/सूची-II का लेआउट भी (build.py के add_match_layout जैसा)"""
    n = 0
    for tk, ok, out in (('q', 'o', 'ml'), ('qe', 'oe', 'mle')) if q.get('qt') == 'match' else ():
        if q.get(tk) and not q.get(out):
            status, res = qlayout.parse_match(q[tk], q.get(ok) or q.get('o') or q.get('oe'))
            if status == 'ok':
                q[out], n = res, n + 1
    return n


def fill(q, r, c):
    """हिंदी + व्याख्या; विकल्पों के अंक English से न मिलें तो छोड़ो"""
    if r.get('q') and not q.get('q'):
        oe = q.get('oe') or []
        if len(oe) != len(r['o']) or [nums(a) for a in oe] != [nums(b) for b in r['o']]:
            c['विकल्प-अंक नहीं मिले'] += 1
        else:
            q['q'], q['o'] = r['q'].strip(), r['o']
            c['हिंदी'] += 1
    if r.get('x') and not q.get('x') and not q.get('f'):
        q['x'] = r['x'].strip()
        c['व्याख्या'] += 1


def add(acc, qt, df):
    acc.setdefault(qt, [0, 0, 0])[max(1, min(3, df)) - 1] += 1


def recount(s, parts, recent):
    """एक विषय की गिनती (exam_coverage.py के खाने: q, qtc, pyc, pyq, pyq5, parts, loose)"""
    topics = {t['id']: t for ch in s['chapters'] for t in ch['topics']}
    chaps = {ch['id']: ch for ch in s['chapters']}
    for t in topics.values():
        t.update(q=0, parts=[], qtc={}, pyc={}, pyq=0, pyq5=0)
    for ch in chaps.values():
        ch.update(q=0, qtc={}, pyq=0)
    s.update(q=0, qtc={}, pyc={}, loose=0, parts=len(parts))
    for pi, part in enumerate(parts):
        for r in part:
            qt, df, pyq = r.get('qt', 'simple'), r.get('df', 2), r.get('or') == 'pyq'
            s['q'] += 1
            add(s['qtc'], qt, df)
            if pyq:
                add(s['pyc'], qt, df)
            t, ch = topics.get(r.get('t')), chaps.get(r.get('c'))
            if t is None:
                s['loose'] += 1
            else:
                t['q'] += 1
                add(t['qtc'], qt, df)
                if pi not in t['parts']:
                    t['parts'].append(pi)
                if pyq:
                    t['pyq'] += 1
                    add(t['pyc'], qt, df)
                    t['pyq5'] += (r.get('y') or 0) >= recent
            if ch is not None:
                ch['q'] += 1
                add(ch['qtc'], qt, df)
                ch['pyq'] += pyq


def run(exam):
    c = collections.Counter()
    with gzip.open(os.path.join(ROOT, 'content', 'fixes', f'{exam}_from_books.jsonl.gz'), 'rt', encoding='utf-8') as f:
        rows = {r['id']: r for r in map(json.loads, f) if r['id'] not in SKIP}
    with gzip.open(os.path.join(ROOT, 'content', 'fixes', f'{exam}_from_bank.jsonl.gz'), 'rt', encoding='utf-8') as f:
        for r in map(json.loads, f):
            rows[r['id']] = {**r, **rows.get(r['id'], {})} if r['id'] not in SKIP else {'id': r['id'], 'mt': r.get('mt')}
    base = os.path.join(PACK, exam)
    man = read(f'{base}/manifest.json.gz')
    for s in man['subjects']:
        place, by_mt = {}, {}
        for ch in s['chapters']:
            for t in ch['topics']:
                name = ch['hi'].split(' · ')
                if t.get('mt'):
                    by_mt.setdefault(t['mt'], (ch['id'], t['id']))
                place[(name[0] if len(name) > 1 else None, name[-1], t['hi'])] = (ch['id'], t['id'])
        parts = [read(f'{base}/q/{s["id"]}/{i}.json.gz') for i in range(s['parts'])]
        before = json.dumps(parts, ensure_ascii=False)
        moved = False
        for part in parts:
            for q in part:
                r = rows.get(q['id'])
                if not r:
                    continue
                fill(q, r, c)
                c['सुमेलन-लेआउट'] += layout(q)
                if (r.get('needs_topic') or r.get('mt')) and not q.get('t'):
                    p = by_mt.get(r.get('mt')) or place.get((r.get('subject'), r.get('chapter'), r.get('topic'))) \
                        or place.get((None, r.get('chapter'), r.get('topic')))
                    if p:
                        q['c'], q['t'], q['tg'] = p[0], p[1], 1
                        c['टॉपिक'] += 1
                        moved = True
                    else:
                        c['टॉपिक पैक में नहीं'] += 1
        if json.dumps(parts, ensure_ascii=False) == before:
            continue
        if moved:  # एक टॉपिक के प्रश्न पास-पास: टॉपिक खोलने पर कम फ़ाइलें पढ़ी जाएँ
            order = {t['id']: i for i, t in enumerate(t for ch in s['chapters'] for t in ch['topics'])}
            flat = sorted((q for part in parts for q in part), key=lambda q: order.get(q.get('t'), len(order)))
            parts = [flat[i:i + PART] for i in range(0, len(flat), PART)]
            for p in glob.glob(f'{base}/q/{s["id"]}/*.json.gz'):
                os.remove(p)
        for i, part in enumerate(parts):
            write(f'{base}/q/{s["id"]}/{i}.json.gz', part)
        recount(s, parts, man.get('pyq_recent_from') or 2022)
        c['विषय'] += 1
    if c['विषय']:
        write(f'{base}/manifest.json.gz', man)
    for p in glob.glob(f'{base}/mocks/*.json.gz'):
        if p.endswith('index.json.gz'):
            continue
        d, m = read(p), collections.Counter()
        for q in d['questions']:
            if q['id'] in rows:
                fill(q, rows[q['id']], m)
                m['लेआउट'] += layout(q)
        if m['हिंदी'] or m['व्याख्या'] or m['लेआउट']:
            write(p, d)
            c['पेपर-फ़ाइलें'] += 1
            c['पेपर में हिंदी'] += m['हिंदी']
    print(exam, {k: v for k, v in c.items() if v})


if __name__ == '__main__':
    for e in sys.argv[1:] or ['ntpc', 'sscgd']:
        run(e)
