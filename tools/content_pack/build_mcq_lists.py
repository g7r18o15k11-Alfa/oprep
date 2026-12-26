#!/usr/bin/env python3
"""QA से पास टॉपिक-वार MCQ सूचियाँ (परीक्षा-सामग्री थ्रेड, 26 दिसं 2026) → content/fill_mcq/lists.json.gz, और रोके हुए प्रश्न।

सूची में केवल मास्टर बैंक की ID है; प्रश्न, विकल्प, कुंजी और व्याख्या मास्टर बैंक से। यहाँ केवल छपाई की जाँच: मिटी भिन्न, बिना चित्र, टूटा पाठ।
रोक सूची (केवल "दोष"): content/fixes/mcq_block.json (पाठ की चाबियाँ; fill_mcq.py और add_exam.py मानते हैं) और
content/fixes/doubt_hold_2026-12-26_mcq.json (पुरानी परीक्षाओं के अभ्यास से छिपें, असली पेपर में रहें)।
चलाना (सूची बदले तभी): python3 -I tools/content_pack/build_mcq_lists.py <मास्टर पैक का full फ़ोल्डर>   फिर run_fixes.sh
"""
import collections, csv, glob, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from add_exam import DEV, ENG_ASK, FIG, FLAT, MNT, broken, fields, fixed, halves, lost_parts  # noqa: E402
from add_study_notes import write  # noqa: E402
from apply_fixes import PACK, ROOT, read  # noqa: E402
from fill_mcq import PAPER, plain  # noqa: E402
from fix_print_marks import fix  # noqa: E402

SRC = MNT + 'missing_topics_26dec/'
# जिस टॉपिक का अकेला प्रश्न रोक सूची में गया, उसके लिए हाथ से चुने (नोट के तथ्यों पर ही)
EXTRA = {'daroga': {'misc-art-9': ['MQ-001484', 'MQ-130993', 'MQ-012486', 'MQ-111721']}}
OLD = ('sipahi', 'daroga', 'ntpc', 'sscgd', 'agniveer')


def main(master):
    M = {q['id']: q for p in sorted(glob.glob(f'{master}/subjects/*/*.json.gz')) for q in read(p)['q']}
    block = [r for r in csv.DictReader(open(SRC + 'MCQ_रोक_सूची.tsv', encoding='utf-8'), delimiter='\t') if r['kind'] == 'दोष']
    keys = {plain(t) for r in block for t in (r['question'], (M.get(r['id']) or {}).get('q'), (M.get(r['id']) or {}).get('qe')) if len(plain(t)) > 12}
    out, stat = {}, collections.Counter()
    for ex in (*OLD, 'capf', 'ssc_cgl', 'rpf', 'alp'):
        out[ex] = {}
        for tid, ids in sorted({**EXTRA.get(ex, {}), **json.load(open(f'{SRC}{ {'ssc_cgl': 'cgl1'}.get(ex, ex)}/mcq_QA_बाकी.json', encoding='utf-8'))}.items()):
            for i in ids:
                m = M.get(i)
                if m and m['t'][:3] == 'ENG' and m.get('qe') and len(m.get('oe') or []) == 4 and not DEV.search(m['qe'] + ' '.join(m['oe'])) and plain(m['qe']) not in keys:
                    x = m.get('x') or (m.get('f') or [''])[0] or ''  # अंग्रेज़ी विषय: प्रश्न अंग्रेज़ी में ही
                    if not ENG_ASK.search(m['qe']) and '?' not in m['qe'] and '_' not in m['qe']:
                        stat[ex, 'निर्देश नहीं'] += 1
                        continue
                    out[ex].setdefault(tid, []).append(fix({'id': 'ml' + i[3:], 'qe': m['qe'], 'oe': m['oe'], 'a': m['a'], 'df': m.get('df') or 2, **({'x': x} if x else {}), **({'xe': m['xe']} if m.get('xe') else {})}))
                    stat[ex, 'अंग्रेज़ी विषय'] += 1
                    continue
                if not m or len(m.get('o') or []) != 4:
                    stat[ex, 'मास्टर में नहीं या अधूरा'] += 1
                    continue
                s, h, qe = m['t'][:3], [halves(fixed(x)) for x in m['o']], m.get('qe')
                if None in h or plain(m['q']) in keys:
                    stat[ex, 'विकल्प नहीं बँटे या रोका हुआ'] += 1
                    continue
                oe = m.get('oe') or ([b or a for a, b in h] if any(b for _, b in h) else m['o'])
                x = re.sub(r'^\([a-d]\)\s*', '', m.get('x') or (m.get('f') or [''])[0] or '')
                q = fix(fields(fixed(m['q']), [a for a, _ in h], m['a'], (qe, oe), x if len(x) > 8 else None, m.get('xe'), s, m.get('df') or 2))
                t = ' | '.join([q['q'], *q['o']])
                why = 'पाठ टूटा' if broken(q) or lost_parts(q) else 'चित्र या मिटी भिन्न' if FIG.search(q['q']) or s in ('MAT', 'REA', 'PHY', 'CHE') and FLAT.search(t) else \
                    'पेपर का नाम' if PAPER.search(q['q'] + q.get('x', '')) else None
                if why:
                    stat[ex, why] += 1
                    continue
                stat[ex, 'English सहित' if q.get('qe') else 'केवल हिंदी'] += 1
                out[ex].setdefault(tid, []).append({'id': 'ml' + i[3:], **q})
    write(f'{ROOT}/content/fill_mcq/lists.json.gz', out)
    hold = set()
    for ex in OLD:
        for p in sorted(glob.glob(f'{PACK}/{ex}/q/*/*.json.gz')):
            hold |= {q['id'] for q in read(p) if '-mqf-' not in q['id'] and (plain(q.get('q')) in keys or plain(q.get('qe')) in keys)}
    p = f'{ROOT}/content/fixes/doubt_hold_2026-12-26_mcq.json'
    if os.path.exists(p):  # पहले से छिपे प्रश्न पैक में नहीं दिखते
        hold |= set(json.load(open(p, encoding='utf-8'))['app']['paper_only'])
    json.dump({'note': 'QA की रोक सूची (MCQ_रोक_सूची.tsv, दोष): अभ्यास से छिपे, असली पेपर में रहें', 'app': {'hide': [], 'paper_only': sorted(hold)}}, open(p, 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
    json.dump(sorted(keys), open(f'{ROOT}/content/fixes/mcq_block.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
    for k, n in sorted(stat.items()):
        print(*k, n)
    print('छिपे', len(hold), 'रोक की चाबियाँ', len(keys))


if __name__ == '__main__':
    main(sys.argv[1])
