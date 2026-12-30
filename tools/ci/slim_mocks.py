#!/usr/bin/env python3
"""बिल्ड से ठीक पहले (केवल बिल्ड की प्रति में): मॉक में जो प्रश्न उसी परीक्षा के q/ में हूबहू हैं, वहाँ उनका पता रखना, दूसरी प्रति नहीं।

क्यों: असली पेपर के प्रश्न ऐप में दो बार जाते थे (टॉपिक में और मॉक में), ≈15 MB; Play की सीमा 200 MB है।
"विषय/हिस्सा/क्रम" = वही पंक्ति; {"@": पता, …} = वही पंक्ति, पर ये खाने अलग (null = वह खाना नहीं)। ऐप में ContentRepo.mock खोलता है; पुराना रूप भी चलता है।
कुछ खोता नहीं: लिखने से पहले हर मॉक वापस खोलकर मिलाया जाता है (test/slim_mocks_test.dart ऐप की तरफ़ से)। repo की फ़ाइलें पूरी ही रहती हैं।
चलाना: python3 tools/ci/slim_mocks.py [सामग्री का फ़ोल्डर]
"""
import glob, gzip, io, json, os, sys


def read(p):
    with gzip.open(p, 'rt', encoding='utf-8') as f:
        return json.load(f)


def write(p, j):
    buf = io.BytesIO()
    with gzip.GzipFile(filename='', fileobj=buf, mode='wb', compresslevel=9, mtime=0) as g:
        g.write(json.dumps(j, ensure_ascii=False, separators=(',', ':')).encode())
    with open(p, 'wb') as f:
        f.write(buf.getvalue())


def opened(r, at):
    if isinstance(r, str):
        return at[r]
    if '@' not in r:
        return r
    d = {**at[r['@']], **r}
    return {k: v for k, v in d.items() if v is not None and k != '@'}


def bare(q):
    return {k: v for k, v in q.items() if v is not None}  # ऐप में null और खाना न होना एक ही बात


def main(root):
    before = after = n = 0
    for exam in sorted(os.listdir(root)):
        files = [p for p in sorted(glob.glob(f'{root}/{exam}/mocks/*.json.gz')) if not p.endswith('/index.json.gz')]
        at, where = {}, {}
        for p in sorted(glob.glob(f'{root}/{exam}/q/*/*.json.gz')) if files else ():
            sub, part = p.split('/')[-2], os.path.basename(p).split('.')[0]
            for i, q in enumerate(read(p)):
                at[f'{sub}/{part}/{i}'] = q
                assert '@' not in q, q['id']
                where.setdefault(q['id'], f'{sub}/{part}/{i}')
        for p in files:
            m, out = read(p), []
            if any(isinstance(q, str) or '@' in q for q in m['questions']):
                sys.exit(f'पहले से छोटा: {p}')
            for q in m['questions']:
                a = where.get(q['id'])
                if a is None:
                    out.append(q)
                    continue
                base = at[a]
                diff = {k: q.get(k) for k in {**base, **q} if q.get(k) != base.get(k)}
                out.append({'@': a, **diff} if diff else a)
            assert [bare(opened(r, at)) for r in out] == [bare(q) for q in m['questions']], p
            before += os.path.getsize(p)
            write(p, {**m, 'questions': out})
            after += os.path.getsize(p)
            n += 1
    print(f'मॉक {n}: {before / 1e6:.1f} MB से {after / 1e6:.1f} MB')


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'app', 'assets', 'content'))
