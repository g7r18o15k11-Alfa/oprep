#!/usr/bin/env python3
"""छपी किताब के निशान प्रश्नों से हटाता है: प्रकाशक का कोड ("SMH–390"), पिछले पेपर का बचा शीर्षक ("03.2018) 20. …"),
और पंक्ति के अंत पर टूटे अंग्रेज़ी शब्द ("par- ticular" → "particular"; सूची content/fixes/print_marks.json)। दोबारा चलाने पर कुछ नहीं बदलता।

चलाना: python3 -I tools/content_pack/fix_print_marks.py
"""
import glob, gzip, io, json, os, re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
MAP = json.load(open(f'{ROOT}/content/fixes/print_marks.json', encoding='utf-8'))['hyphen']
CODE = re.compile(r'\s*\b(?:SMH|SGAH|SEH)\s?[–-]\s?\d+(?:\s+RORS)?(?:\s*(?:गए प्रश्न )?उपलब्ध है)?')
HEAD = re.compile(r'^[\d.]*\d{4}[^)]{0,45}\)+ ?\d+\. ')
CUT = re.compile(r"(?<![A-Za-z])([A-Za-z]+- [a-z]+)")


def one(s):
    if not isinstance(s, str):
        return s
    s = HEAD.sub('', CODE.sub('', s))
    return CUT.sub(lambda m: MAP.get(m[1], m[1]), s)


def fix(q):
    for k in ('q', 'qe', 'x', 'xe'):
        if q.get(k):
            q[k] = one(q[k])
    for k in ('o', 'oe'):
        if q.get(k):
            q[k] = [one(x) for x in q[k]]
    return q


def main():
    n = 0
    for p in sorted(glob.glob(f'{ROOT}/app/assets/content/*/q/**/*.json.gz', recursive=True) + glob.glob(f'{ROOT}/app/assets/content/*/mocks/*.json.gz')):
        j = json.load(gzip.open(p, 'rt', encoding='utf-8'))
        qs = j if isinstance(j, list) else j.get('q') or j.get('questions') or []
        before = json.dumps(j, ensure_ascii=False, sort_keys=True)
        hit = 0
        for q in qs:
            if isinstance(q, dict):
                a = json.dumps(q, ensure_ascii=False)
                hit += json.dumps(fix(q), ensure_ascii=False) != a
        if json.dumps(j, ensure_ascii=False, sort_keys=True) != before:
            n += hit
            b = io.BytesIO()
            with gzip.GzipFile(fileobj=b, mode='wb', compresslevel=9, mtime=0) as f:
                f.write(json.dumps(j, ensure_ascii=False, separators=(',', ':')).encode())
            open(p, 'wb').write(b.getvalue())
    print('छपाई के निशान साफ़:', n)


if __name__ == '__main__':
    main()
