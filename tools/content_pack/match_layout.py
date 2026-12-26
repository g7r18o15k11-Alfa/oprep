#!/usr/bin/env python3
"""जिस सुमेलन प्रश्न में सूची-I/सूची-II की तालिका (ml/mle) नहीं है, उसमें जोड़ता है। नई परीक्षाओं और भरे गए प्रश्नों के लिए; कड़ी का आख़िरी कदम। दोहराना सुरक्षित है।
जिनकी सूची स्कैन में उलझी या छूटी थी, उनका साफ़ पाठ content/fixes/match_text.json {पुराना पाठ: नया}; हर परीक्षा की प्रति में लगता है।"""
import collections, glob, json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_from_books import PACK, ROOT, layout, read, write  # noqa: E402


TEXT = json.load(open(f'{ROOT}/content/fixes/match_text.json', encoding='utf-8'))


def clean(q):
    n = 0
    for k, out in (('q', 'ml'), ('qe', 'mle')):
        if q.get(k) in TEXT:
            q[k], n = TEXT[q[k]], n + 1
            q.pop(out, None)
    return n


def main():
    done = collections.Counter()
    for p in sorted(glob.glob(f'{PACK}/*/q/*/*.json.gz') + glob.glob(f'{PACK}/*/mocks/*.json.gz')):
        if p.endswith('index.json.gz'):
            continue
        d = read(p)
        n = sum(1 for q in (d['questions'] if isinstance(d, dict) else d) if clean(q) + layout(q))
        if n:
            write(p, d)
            done[os.path.relpath(p, PACK).split(os.sep)[0]] += n
    print('तालिका जुड़ी', dict(done))


if __name__ == '__main__':
    main()
