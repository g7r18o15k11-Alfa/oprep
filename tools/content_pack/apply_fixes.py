#!/usr/bin/env python3
"""जाँच में मिली ग़लतियाँ पैक में उसी जगह ठीक करता है (पैक दोबारा नहीं बनाता)।

content/fixes/*.json:
  answers:       {id, o, a_old, a, why}   सही उत्तर बदलता है। पुरानी व्याख्या पुराने (ग़लत) उत्तर के
                 पक्ष में थी, इसलिए x नई बनती है (या दी हुई x) और xe ख़ाली होती है (अनुवाद दोबारा आएगा)।
  option_order:  {id, o, oe_old, oe, a}   अंग्रेज़ी विकल्प हिंदी के क्रम में लाता है, "a" वही रहता है।
  text_*.json:   {id, field, i?, old, new}  टूटा पाठ (चिपकी संख्या, बिखरी भिन्न); पुराना पाठ हूबहू मिले तभी।
  हर पाठ पर clean_text.py के नियम ("`500" → "₹500", टूटी मात्राएँ, स्रोत-पेपर की पहचान)।
  essentials_why_en.json: Essential Kit की "क्यों ज़रूरी" पंक्ति का English।
  explain_notes.json, clean_notes.py: व्याख्या से भीतरी टिप्पणी।  split_words.json: बीच से टूटे शब्द (सब पाठ)।
  facts_*.json: {कटी या उलटी तथ्य-पंक्ति: सही पंक्ति या null}
  notes_*.json: {topic, old, new, old_en?, new_en?}  स्टडी नोट की एक पंक्ति
  oneliner_tail: {id, cut}                वन-लाइनर के अंत में PDF से चिपका फ़ालतू टुकड़ा हटाता है।

हर बदलाव से पहले विकल्प-पाठ मिलाया जाता है; न मिले तो बदलाव नहीं होता और गिनती में आता है।
दोबारा चलाने पर 0 बदलाव। चलाना: python3 tools/content_pack/apply_fixes.py [--check]
"""
import collections, glob, gzip, io, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import qlayout  # noqa: E402
import clean_text  # noqa: E402
from clean_notes import notes, notes_en  # noqa: E402
from clean_text import clean, clean_question  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
PACK = os.path.join(ROOT, 'app', 'assets', 'content')


def read(p):
    with gzip.open(p, 'rt', encoding='utf-8') as f:
        return json.load(f)


def write(p, d):
    buf = io.BytesIO()
    with gzip.GzipFile(filename='', fileobj=buf, mode='wb', compresslevel=9, mtime=0) as g:
        g.write(json.dumps(d, ensure_ascii=False, separators=(',', ':')).encode('utf-8'))
    with open(p, 'wb') as f:
        f.write(buf.getvalue())


def tidy(i, v, field):
    return notes(i, clean(v, field)) if field == 'x' else clean(v, field)


def short(b, limit=161):
    """प्रश्न के नीचे जगह कम है: पूरे वाक्य, जितने सीमा में आएँ (पहला वाक्य हमेशा पूरा)"""
    if len(b) <= limit:
        return b
    ends = [m.end() for m in re.finditer(r'[।?](?=\s)(?!\s*→)', b) if b[:m.end()].count('(') == b[:m.end()].count(')')] or [len(b)]
    return b[:max([e for e in ends if e <= limit] or ends[:1])]


HAND = {r['id']: r for r in json.load(open(os.path.join(ROOT, 'content', 'fixes', 'options_2026-12-25.json'), encoding='utf-8'))}


def pair_options(q):
    """हाथ से देखे विकल्प (हिंदी + English पूरी सूची); फिर "Smell /गंध" जैसी हिंदी सूची में केवल हिंदी, जब English अपने खाने में हो"""
    r = HAND.get(q['id'])
    if r and (q.get('o') != r['o'] or q.get('oe') != r['oe']) and (q.get('o') or None) in (r['old'], r['old'] and clean(r['old'], 'o'), r['o']):
        q['o'], q['oe'] = list(r['o']), list(r['oe'])
        return 1
    o, e, cut = q.get('o') or [], q.get('oe') or [], []
    if not o or len(o) != len(e) or not all('/' in str(a) for a in o):
        return 0
    for a, b in zip(o, e):
        m = re.match(re.escape(b.strip()) + r'\s*/\s*(.*[ऀ-ॿ].*)$', a.strip(), re.S)
        if not m or sorted(re.findall(r'\d+', m[1])) != sorted(re.findall(r'\d+', b)):
            return 0
        cut.append(m[1].strip())
    q['o'] = cut
    return 1


def fix_facts(o, facts):
    """जुड़े तथ्य: बीच वाक्य में "…" पर कटी पंक्ति पूरी, उलटी तालिका-पंक्ति सीधी, null = पंक्ति हटे"""
    f = o.get('f')
    if not isinstance(f, list) or not f:
        return 0
    new, keep = [], []
    for n, a in enumerate(f):
        b = clean_text.join_split(a)
        b = facts.get(b, b)
        if b:
            # "… → प्लांटी मद्य 2026", "(वन 2020)": किस पर्चे में आया, यह तथ्य का हिस्सा नहीं
            b = re.sub(r'\s*\((?:मद्य|वन|अग्नि|होमगार्ड)\s*20\d\d\)|\s*★?\s*(?:मद्य|वन|अग्नि|होमगार्ड)\s*20\d\d$', '', b)
        if b and 'o' in o:
            b = short(b)
        b = clean_text.powers(b) if b else b
        if b and b not in new and b != o.get('x'):
            new.append(b)
            keep.append((n, b == a))
    if new == f:
        return 0
    fe = o.get('fe')
    if isinstance(fe, list) and len(fe) == len(f) and all(same for _, same in keep):
        o['fe'] = [fe[n] for n, _ in keep]
    else:
        o.pop('fe', None)  # हिंदी बदली: अनुवाद दोबारा आएगा
    o['f'] = new
    if not new:
        del o['f']
        o.pop('fe', None)
    return 1


def join_all(v):
    """पूरे JSON में टूटे शब्द जोड़ता है"""
    if isinstance(v, str):
        return clean_text.join_split(v)
    if isinstance(v, list):
        return [join_all(a) for a in v]
    if isinstance(v, dict):
        return {k: join_all(a) for k, a in v.items()}
    return v


def opts(i, o, oe=None):
    """विकल्प उसी तरह साफ़ करके, जैसे पैक में हुए; (o, oe)"""
    d = {'id': i, 'o': list(o), 'oe': list(oe or [])}
    clean_question(d)
    return d['o'], d['oe']


def layout(q):
    """पाठ बदला तो सुमेलन का सूची-I/सूची-II लेआउट भी उसी पाठ से (वरना पन्ने पर पुराना टूटा पाठ दिखता)"""
    n = 0
    for tk, ok, out in (('q', 'o', 'ml'), ('qe', 'oe', 'mle')):
        if not q.get(tk):
            continue
        status, res = qlayout.parse_match(q[tk], q.get(ok) or q.get('o') or q.get('oe'))
        if status == 'ok' and q.get(out) != res:
            q[out], n = res, n + 1
        elif status != 'ok' and out in q:
            del q[out]
            n += 1
    return n


def new_x(o, a, why):
    opt = re.sub(r'\s+', ' ', o[a]).strip()
    s = f'({"abcde"[a]}) सही उत्तर: {opt}'
    return s.rstrip('।. ') + '।' + (f' {why.strip().rstrip("।")}।' if why else '')


def main():
    check = '--check' in sys.argv
    ans, order, tail = {}, {}, {}
    for f in sorted(glob.glob(os.path.join(ROOT, "content", "fixes", "audit_*.json"))):
        d = json.load(open(f, encoding='utf-8'))
        ans.update({x['id']: x for x in d.get('answers', [])})
        tail.update({x['id']: x['cut'] for x in d.get('oneliner_tail', [])})
        order.update({x['id']: x for x in d.get('option_order', [])})
    text = collections.defaultdict(list)
    for f in sorted(glob.glob(os.path.join(ROOT, 'content', 'fixes', 'text_*.json'))):
        for x in json.load(open(f, encoding='utf-8')):
            # वही खाना पहले भी सुधरा हो तो दोनों कदम एक में, ताकि दोबारा चलाने पर कुछ न बदले
            before = [y for y in text[x['id']] if (y['field'], y.get('i')) == (x['field'], x.get('i'))]
            if before and before[-1]['new'] == x['old']:
                before[-1].setdefault('mid', []).append(x['old'])  # पैक बीच वाले रूप में हो सकता है
                before[-1]['new'] = x['new']
            else:
                text[x['id']].append(x)
    note_fix = collections.defaultdict(list)
    for x in json.load(open(os.path.join(ROOT, 'content', 'fixes', 'notes_2026-12-25.json'), encoding='utf-8')):
        note_fix[x['topic']].append(x)
    facts = {}
    for f in sorted(glob.glob(os.path.join(ROOT, 'content', 'fixes', 'facts_*.json'))):
        facts.update(json.load(open(f, encoding='utf-8')))
    c, seen, bad = collections.Counter(), set(), []
    files = glob.glob(os.path.join(PACK, '*', 'q', '**', '*.json.gz'), recursive=True)
    files += glob.glob(os.path.join(PACK, '*', 'mocks', '*.json.gz'))  # पेपरों में प्रश्नों की अपनी प्रति है
    for p in sorted(files):
        if p.endswith('index.json.gz'):
            continue
        doc, hit = read(p), False
        rows = doc['questions'] if isinstance(doc, dict) else doc
        for q in rows:
            i = q['id']
            n = clean_question(q)
            c['साफ़ पाठ'] += n
            for k, f in (('x', notes), ('xe', notes_en)):
                v = f(i, q.get(k))
                if v != q.get(k):
                    q[k], n = v, n + 1
                    c['भीतरी टिप्पणी'] += 1
            if fix_facts(q, facts):
                n += 1
                c['तथ्य (प्रश्न)'] += 1
            hit = hit or n > 0
            for x in text.get(i, ()):
                seen.add(i)
                box, k = (q, x['field']) if 'i' not in x else (q.get(x['field']) or [], x['i'])
                cur = (box.get(k) if isinstance(box, dict) else box[k] if k < len(box) else None)
                if cur == tidy(i, x['new'], x['field']):
                    continue
                if (cur or '') not in [tidy(i, v, x['field']) for v in [x['old'], *x.get('mid', ())]]:
                    bad.append(f"{i}.{x['field']}")
                    continue
                box[k], hit = tidy(i, x['new'], x['field']), True
                c['पाठ'] += 1
            if pair_options(q):
                hit = True
                c['विकल्प-सूची'] += 1
            if i in ans:
                x = ans[i]
                seen.add(i)
                if opts(i, x['o'])[0] not in (q.get('o'), q.get('oe')) or q['a'] not in (x['a_old'], x['a']):
                    bad.append(i)
                    continue
                want = tidy(i, x.get('x') or new_x(q.get('o') or x['o'], x['a'], x['why']), 'x')
                if q['a'] != x['a'] or q.get('x') != want:
                    q['a'], q['x'], hit = x['a'], want, True
                    if q.get('xe'):
                        q['xe'] = ''
                    c['उत्तर'] += 1
            if i in order:
                x = order[i]
                seen.add(i)
                o, oe = opts(i, x['o'], x['oe'])
                if q.get('oe') == oe:
                    continue
                if q.get('o') != o or sorted(q.get('oe') or []) != sorted(opts(i, o, x['oe_old'])[1]) or q['a'] != x['a']:
                    bad.append(i)
                    continue
                q['oe'], hit = oe, True
                c['विकल्प-क्रम'] += 1
        for q in rows:
            n = layout(q) if q.get('qt') == 'match' else 0
            c['सुमेलन-लेआउट'] += n
            hit = hit or n > 0
        if hit:
            c['फ़ाइलें'] += 1
            if not check:
                write(p, doc)
    for p in sorted(glob.glob(os.path.join(PACK, '*', 'ol', '*.json.gz'))):
        old = read(p)
        rows, hit = join_all(old), False
        hit = rows != old
        for o in rows:
            cut = tail.get(o['id'])
            if cut and o['x'].endswith(cut):
                o['x'], hit = o['x'][:-len(cut)].rstrip(), True
                c['वन-लाइनर'] += 1
            for k in ('x', 'xe'):
                if o.get(k) and clean_text.powers(o[k]) != o[k]:
                    o[k], hit = clean_text.powers(o[k]), True
                    c['घात'] += 1
            if fix_facts(o, facts):
                hit = True
                c['तथ्य (वन-लाइनर)'] += 1
        if hit:
            c['वन-लाइनर फ़ाइलें'] += 1
            if not check:
                write(p, rows)
    for p in sorted(glob.glob(os.path.join(PACK, '*', 'notes', '*.json.gz'))):
        old = read(p)
        new = join_all(old)
        for x in note_fix.get(os.path.basename(p)[:-len('.json.gz')], ()):
            new['md'] = new['md'].replace(clean_text.join_split(x['old']), x['new']) if x['new'] not in new['md'] else new['md']
            if x.get('new_en') and new.get('md_en') and x['new_en'] not in new['md_en']:
                new['md_en'] = new['md_en'].replace(x['old_en'], x['new_en'])
        if new != old:
            c['नोट्स'] += 1
            if not check:
                write(p, new)
    # Essential Kit की "क्यों ज़रूरी" पंक्ति: English, और जहाँ हिंदी में भीतर की टिप्पणी रह गई थी वहाँ साफ़ हिंदी
    why = {x['why']: x for x in json.load(open(os.path.join(ROOT, 'content', 'fixes', 'essentials_why_en.json'), encoding='utf-8'))}
    for p in sorted(glob.glob(os.path.join(PACK, '*', 'essentials.json.gz'))):
        doc, hit = read(p), False
        for d in doc['decks']:
            x = why.get(d.get('why'))
            if x and (d.get('why_en') != x['en'] or 'hi' in x):
                d['why'], d['why_en'], hit = x.get('hi', d['why']), x['en'], True
                c['किट-पंक्ति'] += 1
        if hit and not check:
            write(p, doc)
    print('बदलाव:', dict(+c) or 0, '| नहीं मिले:', len((set(ans) | set(order) | set(text)) - seen), '| मेल नहीं:', len(bad), bad[:8])
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
