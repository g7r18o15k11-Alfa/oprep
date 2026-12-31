#!/usr/bin/env python3
"""सपाट हुए गणित को ठीक करता है: "2 2 5 दिन" → "2 2/5 दिन", "10 5" → "10√5", सारणी की पंक्तियाँ।

सूची: content/fixes/flat_math.json {id, a, q?, o?, o_old?, oe?, qe?, x_sub?, xe_sub?}, हर प्रश्न हल करके देखा हुआ।
उत्तर (a) या पुराने विकल्प न मिलें तो बदलाव नहीं होता और गिनती में आता है। दोबारा चलाने पर 0 बदलाव।
"""
import glob, json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, ROOT, read, write  # noqa: E402


def main():
    fixes = {r['id']: r for r in json.load(open(os.path.join(ROOT, 'content', 'fixes', 'flat_math.json'), encoding='utf-8'))}
    done, bad, found = 0, set(), set()
    for exam in sorted({i.split('-')[0] for i in fixes}):
        for p in sorted(glob.glob(f'{PACK}/{exam}/q/*/*.json.gz') + glob.glob(f'{PACK}/{exam}/mocks/*.json.gz')):
            doc, n = read(p), 0
            for q in doc if isinstance(doc, list) else doc.get('questions', []):
                r = fixes.get(q['id'])
                if not r or 'o' not in q:
                    continue
                found.add(q['id'])
                if q['a'] != r['a'] or 'o' in r and q['o'] not in (r['o'], r['o_old']):
                    bad.add(q['id'])
                    continue
                new = {f: r[f] for f in ('q', 'qe', 'o', 'oe') if f in r}
                for f in ('x', 'xe'):
                    if f + '_sub' in r and q.get(f):
                        new[f] = q[f].replace(*r[f + '_sub'])
                if any(q.get(f) != v for f, v in new.items()):
                    q.update(new)
                    n += 1
            if n:
                write(p, doc)
                done += n
    print('सपाट गणित ठीक:', done, '| नहीं मिले:', len(set(fixes) - found), sorted(set(fixes) - found)[:5], '| मेल नहीं:', len(bad), sorted(bad)[:5])


if __name__ == '__main__':
    main()
