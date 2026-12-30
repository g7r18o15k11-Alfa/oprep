#!/usr/bin/env python3
"""QA से पास हिंदी सुधार प्रश्न और विकल्पों में: छपाई की भूल, चिपका अध्याय-शीर्षक, टूटा शब्द।

content/fixes/qa_text_*.json: [{q: प्रश्न का पुराना पाठ, new?: नया पाठ, o?: [[पुराना विकल्प, नया], …], oe?: वैसे ही, qe?, qe_new?, set?: {खाना: नया मान}}]
मिलान पूरे पाठ से, ID से नहीं, इसलिए वही प्रश्न किसी और परीक्षा या मॉक में हो तो वहाँ भी सुधरता है।
उत्तर की कुंजी (a) कभी नहीं छूता। दोबारा चलाने पर 0 बदलाव।
python3 -I tools/content_pack/fix_qa_text.py
"""
import glob, json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_from_books import PACK, ROOT, read, write  # noqa: E402


def main():
    fix = {}
    for p in sorted(glob.glob(os.path.join(ROOT, 'content', 'fixes', 'qa_text_*.json'))):
        for r in json.load(open(p, encoding='utf-8')):
            for k in {r['q'], r.get('new', r['q'])}:  # सुधर चुका प्रश्न भी, ताकि छूटा विकल्प मिले
                fix.setdefault(k, r)
    n = 0
    for p in sorted(glob.glob(f'{PACK}/*/q/*/*.json.gz') + glob.glob(f'{PACK}/*/mocks/*.json.gz')):
        if p.endswith('index.json.gz'):
            continue
        d, hit = read(p), 0
        for q in d['questions'] if isinstance(d, dict) else d:
            r = fix.get(q.get('q'))
            if not r:
                continue
            was = json.dumps(q, ensure_ascii=False)
            q['q'] = r.get('new', q['q'])
            if q.get('o'):
                swap = dict(map(tuple, r.get('o', [])))
                q['o'] = [swap.get(o, o) for o in q['o']]
                assert len(set(q['o'])) == len(q['o']), (q['id'], q['o'])
            if q.get('oe') and r.get('oe'):
                swap = dict(map(tuple, r['oe']))
                q['oe'] = [swap.get(o, o) for o in q['oe']]
            if r.get('qe') and q.get('qe') == r['qe']:
                q['qe'] = r['qe_new']
            q.update(r.get('set', {}))
            en = r.get('en')  # घात सुधरने से हिंदी बदली, इसलिए पुराने मिलान से English नहीं लगती: विकल्प पाठ से, क्रम से नहीं
            if en and not q.get('qe'):
                q['qe'] = en['qe']
            if en and not q.get('oe') and q.get('o') and all(o in en['o'] for o in q['o']):
                q['oe'] = [en['o'][o] for o in q['o']]
            hit += json.dumps(q, ensure_ascii=False) != was
        if hit:
            write(p, d)
            n += hit
    print('QA के पाठ-सुधार:', n)


if __name__ == '__main__':
    main()
