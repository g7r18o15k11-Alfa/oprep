#!/usr/bin/env python3
"""छूटे टॉपिकों के QA-पास नोट और वन-लाइनर (exam_packs/missing_topics_*) ऐप के पैक में रखता है।

लाना:   python3 -I tools/content_pack/add_new_topics.py --import <missing_topics फ़ोल्डर>/<exam> [ol_batch1.json …]
        → content/new_topics/<exam>.json.gz। केवल PASS_सूची.txt वाले टॉपिक; पहले से लाए टॉपिक बने रहते हैं।
लगाना:  python3 -I tools/content_pack/add_new_topics.py   (run_fixes.sh में; दोबारा चलाने पर 0 बदलाव)
दूसरे स्रोत के नोट को नहीं छूता। वही पंक्ति विषय के "बिना टॉपिक" ढेर में हो तो वहाँ से हटती है, ताकि दो बार न दिखे।
"""
import glob, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, ROOT, read  # noqa: E402
from add_study_notes import write  # noqa: E402

SRC = 'ALFA स्टडी नोट्स 2026-12-25'
BOX = os.path.join(ROOT, 'content', 'new_topics')
TITLES = {'bio-1-30': ('शृंखलाबंधन', 'Catenation and Concatenation')}  # पुराना नाम: "जीव-नक्षत्र?"
EN_LINE = {'ca-1-48': ('\nThe organization conducted **public hearings**', '\n- The Mazdoor Kisan Shakti Sangathan (MKSS) conducted **public hearings**')}
DUP = {  # वही पंक्ति उसी टॉपिक में पहले से है (QA, 25 दिसं)
    'daroga-olb-ca-bhr-01-01-t003-bihar-1-12', 'daroga-olb-his-med-03-05-t015-history-med-5',
    'sscgd-olb-mat-ari-01-04-t001-mb-mat-ari-01', 'sipahi-olb-eng-cmp-02-01-t001-mb-eng-cmp-02',
    'ntpc-olb-mat-geo-04-01-t001-mb-mat-geo-04', 'ntpc-olb-mat-geo-04-01-t002-mb-mat-geo-04', 'ntpc-olb-mat-geo-04-01-t004-mb-mat-geo-04',
    'ntpc-olb-mat-alg-01-02-t001-mb-mat-alg-01', 'ntpc-olb-mat-dat-02-02-t001-mb-mat-dat-02', 'ntpc-olb-mat-dat-02-02-t002-mb-mat-dat-02'}
DEV = re.compile('[ऀ-ॿ]')
LANG = re.compile('hindi-|mb-hin-|(mb-)?eng-')  # भाषा के विषय: उदाहरण के हिंदी शब्द English नोट में भी; बाकी में केवल '…' के भीतर (प्रश्न का शब्द)


def same(s):
    return re.sub(r'[^\wऀ-ॿ]+', '', s)


def bring(src, ols):
    exam = os.path.basename(src.rstrip('/'))
    p = os.path.join(BOX, f'{exam}.json.gz')
    box = read(p) if os.path.exists(p) else {'notes': {}, 'ol': {}}
    with open(os.path.join(src, 'PASS_सूची.txt'), encoding='utf-8') as f:
        ids = f.read().split()
    for i in ids:
        with open(os.path.join(src, 'notes', f'{i}.json'), encoding='utf-8') as f:
            n = json.load(f)
        if n['topic'] != i or n['source'] != SRC or not n.get('md_en') or DEV.search(n['title_en'] + ('' if LANG.match(i) else re.sub(r"'[^'\n]*'", '', n['md_en']))):
            raise SystemExit(f'{i}: नोट का ढाँचा या English अधूरी')
        if i in EN_LINE:
            n['md_en'] = n['md_en'].replace(*EN_LINE[i])
        box['notes'][i] = n
    for name in ols:
        with open(os.path.join(src, name), encoding='utf-8') as f:
            for i, rows in json.load(f).items():
                if i not in ids or any(r['t'] != i or not LANG.match(i) and (not r.get('xe') or DEV.search(r['xe'])) for r in rows):
                    raise SystemExit(f'{i}: PASS सूची में नहीं, या वन-लाइनर अधूरा')
                box['ol'][i] = rows
    os.makedirs(BOX, exist_ok=True)
    write(p, box)
    print(exam, 'नोट', len(box['notes']), '| वन-लाइनर', sum(map(len, box['ol'].values())), 'टॉपिक', len(box['ol']))


def put(exam, box):
    base, n = os.path.join(PACK, exam), 0
    man = read(f'{base}/manifest.json.gz')
    nodes = {t['id']: (s, ch, t) for s in man['subjects'] for ch in s['chapters'] for t in ch['topics']}
    for i, (hi, en) in TITLES.items() if exam == 'daroga' else ():
        nodes[i][2].update(hi=hi, en=en)
    for i, d in box['notes'].items():
        t, p = nodes[i][2], f'{base}/notes/{i}.json.gz'
        if t.get('nk') or os.path.exists(p) and read(p).get('source') != SRC:
            raise SystemExit(f'{exam}/{i}: नोट पहले से है')
        d = {**d, 'title': t['hi'], 'title_en': t['en'],
             'md': re.sub(r'\A# .*', lambda _: f"# {t['hi']}", d['md']), 'md_en': re.sub(r'\A# .*', lambda _: f"# {t['en']}", d['md_en'])}
        n += write(p, d)
        t['notes'] = True
    # हिंदी विषय के वन-लाइनर English मोड में भी हिंदी (व्याकरण का अनुवाद अर्थहीन)
    mine = [{k: v for k, v in r.items() if k != 'xe' or r['s'] != 'hindi'} for rows in box['ol'].values() for r in rows if r['id'] not in DUP]
    for r in mine:
        if (nodes[r['t']][0]['id'], nodes[r['t']][1]['id']) != (r['s'], r['c']):
            raise SystemExit(f"{r['id']}: विषय या अध्याय मेल नहीं")
    ids = {r['id'] for r in mine} | DUP
    for sid in sorted({r['s'] for rows in box['ol'].values() for r in rows}):
        p, new = f'{base}/ol/{sid}.json.gz', [r for r in mine if r['s'] == sid]
        text = {same(r['x']) for r in new}
        n += write(p, [o for o in read(p) if o['id'] not in ids and ('t' in o or same(o['x']) not in text)] + new)
    man['counts']['notes'] = sum(1 for *_, t in nodes.values() if t.get('notes'))  # वन-लाइनर की गिनती fix_oneliners.py में
    write(f'{base}/manifest.json.gz', man)
    print(f"{exam}: नए टॉपिक: नोट {len(box['notes'])}, वन-लाइनर {len(mine)} | बदली फ़ाइलें {n}")


if __name__ == '__main__':
    if sys.argv[1:2] == ['--import']:
        bring(sys.argv[2], sys.argv[3:])
    else:
        for f in sorted(glob.glob(os.path.join(BOX, '*.json.gz'))):
            put(os.path.basename(f)[:-8], read(f))
