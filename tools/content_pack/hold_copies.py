#!/usr/bin/env python3
"""पुराने पैकों में एक ही पेपर के दोहरे और कटे पाठ वाले प्रश्न अभ्यास और बने मॉक से हटें, असली पेपर में रहें।

सूची: content/fixes/bank_marks.json (बैंक थ्रेड, QA PASS)। प्रति तभी हटे जब उसका मुख्य उसी परीक्षा में दिखता हो।
"कुंजी अलग" वाले जोड़े के उत्तर ऐप में अलग हों तो दोनों हटें। नई परीक्षाओं में यही काम add_exam.py करता है।
नतीजा: content/fixes/doubt_hold_copies.json, जिसे hide_questions.py पढ़ता है। छिपे प्रश्न भी गिनता है, इसलिए दोबारा चलाने पर वही नतीजा।
python3 -I tools/content_pack/hold_copies.py
"""
import glob, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_from_books import PACK, ROOT, read  # noqa: E402

OUT = os.path.join(ROOT, 'content', 'fixes', 'doubt_hold_copies.json')


def main():
    marks = json.load(open(os.path.join(ROOT, 'content', 'fixes', 'bank_marks.json'), encoding='utf-8'))
    copies, cut = marks['copies'], set(marks['cut'])
    old = set(json.load(open(OUT, encoding='utf-8'))['app']['paper_only']) if os.path.exists(OUT) else set()
    # किसी और वजह से छिपा प्रश्न "दिख रहा मुख्य" नहीं
    other = set()
    for f in glob.glob(os.path.join(ROOT, 'content', 'fixes', 'doubt_hold_*.json')):
        if f != OUT:
            a = json.load(open(f, encoding='utf-8'))['app']
            other |= set(a['hide']) | set(a['paper_only'])
    hidden = read(os.path.join(ROOT, 'content', 'fixes', 'hidden_rows.json.gz'))['rows']
    hold, count = set(), {}
    for e in ('sipahi', 'daroga', 'ntpc', 'sscgd', 'agniveer'):
        by = {}
        for p in glob.glob(f'{PACK}/{e}/q/*/*.json.gz'):
            rows = read(p) + [q for _, q in hidden.get(os.path.relpath(p, PACK), []) if q['id'] in old]
            for q in rows:
                m = re.search(r'mq-(\d{6})$', q['id'])
                if m and '-mqf-' not in q['id'] and q['id'] not in other:  # -mqf- बाद में, छँटे हुए स्रोत से भरते हैं
                    by['MQ-' + m[1]] = q
        gone = {i for i in marks['cut_sure'] if i in by}  # स्कैन में अक्षर कटे: साफ़ प्रति से मिलाए बिना अभ्यास में नहीं
        for i, main_id in copies.items():
            if i in by and main_id in by:
                gone.add(main_id if main_id in cut and i not in cut else i)
        for group in marks['conflict']:
            seen = [i for i in group if i in by]
            if len({re.sub(r'\W', '', str((by[i].get('o') or by[i]['oe'])[by[i]['a']])) for i in seen}) > 1:
                gone |= set(seen)
        count[e] = len(gone)
        hold |= {by[i]['id'] for i in gone}
    json.dump({'note': 'एक ही पेपर के दोहरे और कटे पाठ वाले प्रश्न (बैंक की साझा सूची v1.4.3): अभ्यास से छिपे, असली पेपर में रहें। hold_copies.py बनाता है।',
               'app': {'hide': [], 'paper_only': sorted(hold)}}, open(OUT, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print('दोहरे और कटे:', count)


if __name__ == '__main__':
    main()
