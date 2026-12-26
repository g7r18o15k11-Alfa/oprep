#!/usr/bin/env python3
"""छपी किताब के निशान प्रश्नों से हटाता है: प्रकाशक का कोड ("SMH–390"), पिछले पेपर का बचा शीर्षक ("03.2018) 20. …"),
और पंक्ति के अंत पर टूटे अंग्रेज़ी शब्द ("par- ticular" → "particular"; सूची content/fixes/print_marks.json)। दोबारा चलाने पर कुछ नहीं बदलता।

चलाना: python3 -I tools/content_pack/fix_print_marks.py
"""
import glob, gzip, io, json, os, re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
MAP = json.load(open(f'{ROOT}/content/fixes/print_marks.json', encoding='utf-8'))['hyphen']
CODE = re.compile(r'\s*\b(?:SMH|SGAH|SEH)\s?[–-]\s?\d+(?:\s+RORS)?(?:\s*(?:गए प्रश्न )?उपलब्ध है)?')
TAG = re.compile(r'\s*\b(?:SSC|RRB) [A-Za-z -]{2,20}\(?Tier[ -]*I{1,3}\)?[ ,–-]*\d[\d ./-]*\s*$')  # प्रश्न के अंत में छपा परीक्षा का नाम
PHRASE = json.load(open(f'{ROOT}/content/fixes/phrases.json', encoding='utf-8'))  # कटे शब्द, हाथ से पढ़कर (26 दिसं 2026)
HEAD = re.compile(r'^[\d.]*\d{4}[^)]{0,45}\)+ ?\d+\. ')
WORD = re.compile('(?<![ऀ-ॿ])(' + '|'.join(sorted(map(re.escape, PHRASE['word']), key=lambda w: (-len(w), w))) + ')(?![ऀ-ॿ])')
CUT = re.compile(r"(?<![A-Za-z])([A-Za-z]+- [a-z]+)")


def one(s):
    if not isinstance(s, str):
        return s
    s = TAG.sub('', HEAD.sub('', CODE.sub('', s)))
    for a, b in PHRASE['phrase'].items():
        s = s.replace(a, b)
    s = PHRASE['whole'].get(s, s)
    return CUT.sub(lambda m: MAP.get(m[1], m[1]), s)


def deep(v, hindi):
    if isinstance(v, str):
        return one(v if hindi else WORD.sub(lambda m: PHRASE['word'][m[1]], v))
    return [deep(x, hindi) for x in v] if isinstance(v, list) else {k: deep(x, hindi) for k, x in v.items()} if isinstance(v, dict) else v


def fix(q):
    for k in ('ml', 'mle'):  # सुमेलन की दो सूचियाँ: वही पाठ, इसलिए वही सुधार
        if q.get(k):
            q[k] = deep(q[k], q.get('s') == 'hindi')
    if q.get('s') != 'hindi':  # हिंदी की शुद्ध-अशुद्ध वर्तनी में ग़लत रूप विकल्प होता है
        for k in ('q', 'x'):
            if q.get(k):
                q[k] = WORD.sub(lambda m: PHRASE['word'][m[1]], q[k])
        if q.get('o'):
            q['o'] = [WORD.sub(lambda m: PHRASE['word'][m[1]], x) for x in q['o']]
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
