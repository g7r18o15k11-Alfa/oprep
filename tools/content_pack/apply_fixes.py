#!/usr/bin/env python3
"""जाँच में मिली ग़लतियाँ पैक में उसी जगह ठीक करता है (पैक दोबारा नहीं बनाता)।

content/fixes/*.json:
  answers:       {id, o, a_old, a, why}   सही उत्तर बदलता है। पुरानी व्याख्या पुराने (ग़लत) उत्तर के
                 पक्ष में थी, इसलिए x नई बनती है और xe ख़ाली होती है (अनुवाद दोबारा आएगा)।
  option_order:  {id, o, oe_old, oe, a}   अंग्रेज़ी विकल्प हिंदी के क्रम में लाता है, "a" वही रहता है।
  oneliner_tail: {id, cut}                वन-लाइनर के अंत में PDF से चिपका फ़ालतू टुकड़ा हटाता है।

हर बदलाव से पहले विकल्प-पाठ मिलाया जाता है; न मिले तो बदलाव नहीं होता और गिनती में आता है।
दोबारा चलाने पर 0 बदलाव। चलाना: python3 tools/content_pack/apply_fixes.py [--check]
"""
import collections, glob, gzip, io, json, os, re, sys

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
            if i in ans:
                x = ans[i]
                seen.add(i)
                if x['o'] not in (q.get('o'), q.get('oe')) or q['a'] not in (x['a_old'], x['a']):
                    bad.append(i)
                    continue
                want = new_x(x['o'], x['a'], x['why'])
                if q['a'] != x['a'] or q.get('x') != want:
                    q['a'], q['x'], hit = x['a'], want, True
                    if q.get('xe'):
                        q['xe'] = ''
                    c['उत्तर'] += 1
            if i in order:
                x = order[i]
                seen.add(i)
                if q.get('oe') == x['oe']:
                    continue
                if q.get('o') != x['o'] or q.get('oe') != x['oe_old'] or q['a'] != x['a']:
                    bad.append(i)
                    continue
                q['oe'], hit = x['oe'], True
                c['विकल्प-क्रम'] += 1
        if hit:
            c['फ़ाइलें'] += 1
            if not check:
                write(p, doc)
    for p in sorted(glob.glob(os.path.join(PACK, '*', 'ol', '*.json.gz'))) if tail else []:
        rows, hit = read(p), False
        for o in rows:
            cut = tail.get(o['id'])
            if cut and o['x'].endswith(cut):
                o['x'], hit = o['x'][:-len(cut)].rstrip(), True
                c['वन-लाइनर'] += 1
        if hit and not check:
            write(p, rows)
    print('बदलाव:', dict(c) or 0, '| नहीं मिले:', len((set(ans) | set(order)) - seen), '| मेल नहीं:', len(bad), bad[:8])
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
