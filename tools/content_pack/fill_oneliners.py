#!/usr/bin/env python3
"""जिस टॉपिक में एक भी वन-लाइनर नहीं (या 5 से कम), उसे पहले से जाँची सामग्री से भरता है। नया तथ्य नहीं लिखता।

निदेशक, 26 दिसं 2026: "RRB NTPC चुनने पर वन-लाइनर नहीं है… बाकी एग्ज़ाम में भी चेक कर लीजिएगा।"
स्रोत, इसी क्रम में:
  0क. उसी परीक्षा के विश्लेषण से बने QA-पास वन-लाइनर (exam_rows.json.gz, 26 दिसं 2026); पहले से भरे टॉपिक में भी. जिनकी English नहीं, वे English आने पर जुड़ेंगे
  0. उसी परीक्षा की QA-पास विषय-पुस्तिका के वन-लाइनर (books.json.gz); 15 से कम वाले टॉपिक में भी
  1. उसी टॉपिक के असली प्रश्न: "प्रश्न → उत्तर" (केवल सीधे, एक उत्तर वाले; "निम्न में से", नकारात्मक, गणना, बदलते तथ्य नहीं)
  2. उसी टॉपिक के प्रश्नों का जाँचा तथ्य (f / fe)
  3. उसी मास्टर-टॉपिक के वन-लाइनर ऐप की दूसरी परीक्षाओं से
  4. content/fill_oneliners/map.json: हाथ से मिलाए टॉपिक, ज़रूरत पर शब्द-छँटाई
  5. content/fill_oneliners/bank.json.gz: मास्टर बैंक के तथ्य, जिनकी English पहले से है
पंक्ति की ID में "-olf-" और पाठ का hash: दोबारा चलाने पर वही ID, इसलिए छात्र की प्रगति बनी रहती है।

चलाना: python3 -I tools/content_pack/fill_oneliners.py [--clear] [--report फ़ाइल]
"""
import collections, glob, hashlib, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, ROOT, read  # noqa: E402
from add_study_notes import write  # noqa: E402

EXAMS = ['sipahi', 'daroga', 'sscgd', 'agniveer', 'ntpc', 'bssc', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', 'rrb_groupd', 'ntpc_cbt2', 'ssc_mts', 'ssc_cpo', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court']
BOX = os.path.join(ROOT, 'content', 'fill_oneliners')
LOW, CAP, ASKED = 5, 40, 20
SKILL = {'maths', 'reasoning'}
LANG = {'hindi', 'english'}
DEV = re.compile('[ऀ-ॿ]')
BADQ = re.compile(r'निम्न|इनमें|इसमें|कथन|नहीं|ग़लत|गलत|असत्य|सत्य|सही|ऊपर|नीचे|दिए गए|दिये गये|दी गई|चित्र|सूची|विकल्प|युग्म|सुमेल|मेल|क्रम|रिक्त|____|\.\.\.|…|वर्तमान|हाल|अभी|आजकल|कुल कितने|अब तक|\n')
BADQE = re.compile(r'(?i)following|which of these|not |incorrect|current|recent|latest|given|statement|match|___')
BADA = re.compile(r'(?i)उपर्युक्त|उपरोक्त|इनमें|सभी|कोई नहीं|दोनों|केवल [A-D1-4]|all of|none of|both')
EXTRA = re.compile(r'परीक्षा में|परीक्षा का विकल्प|पूछा गया|आयोग-कुंजी|उत्तर-कुंजी|वाले प्रश्नों|\bMQ-|NCERT|SSC GD 20|अधिकतम 20 सदस्य')
STAR = re.compile(r'\s*★.*$')  # दूसरी परीक्षा का "★ 2025" इस परीक्षा में पूछे जाने का दावा न बने


BOOK = 15  # परीक्षा की अपनी पुस्तिका से इतने तक


def norm(s):
    return re.sub(r'[^\wऀ-ॿ]+', ' ', s).strip()


def near(a, seen):
    return any(len(a & b) >= .75 * min(len(a), len(b)) and len(a & b) >= .6 * max(len(a), len(b)) for b in seen)


def asked(q, sid):
    if sid in SKILL | LANG or q.get('qt', 'simple') != 'simple':
        return None
    h, a = q.get('q') or '', q['o'][q['a']] if q.get('o') else ''
    e, b = q.get('qe') or '', q['oe'][q['a']] if q.get('oe') and len(q['oe']) == len(q.get('o') or []) else ''
    if not (h.endswith('?') and e.endswith('?') and a and b and DEV.search(h)) or BADQ.search(h) or BADQE.search(e) or BADA.search(a) or BADA.search(b) or DEV.search(e + b):
        return None
    return None if len(h) > 150 or len(a) > 70 else (f'{h} → {a}', f'{e} → {b}')


def main():
    man, ols, qs = {}, {}, {}
    for ex in EXAMS:
        man[ex] = read(f'{PACK}/{ex}/manifest.json.gz')
        ols[ex] = {os.path.basename(p)[:-8]: [r for r in read(p) if '-olf-' not in r['id']] for p in glob.glob(f'{PACK}/{ex}/ol/*.json.gz')}
        qs[ex] = collections.defaultdict(list)
        for p in sorted(glob.glob(f'{PACK}/{ex}/q/**/*.json.gz', recursive=True)):
            for q in read(p):
                qs[ex][q.get('t')].append(q)
    by_topic, by_mt = {}, collections.defaultdict(list)
    for ex in EXAMS:
        t2mt = {t['id']: t.get('mt') for s in man[ex]['subjects'] for c in s['chapters'] for t in c['topics']}
        for rows in ols[ex].values():
            for r in rows:
                if r.get('t') and (r.get('xe') or r['s'] in LANG):
                    by_topic.setdefault((ex, r['t']), []).append((r['x'], r.get('xe'), r['s']))
                    if t2mt.get(r['t']):
                        by_mt[t2mt[r['t']]].append((r['x'], r.get('xe'), r['s']))
    table = json.load(open(f'{BOX}/map.json', encoding='utf-8'))
    bank, books, fresh = (read(f'{BOX}/{f}.json.gz') for f in ('bank', 'books', 'exam_rows'))

    def mapped(key):
        for src in table.get(key, []):
            where, _, rx = src.partition('~')
            ex, _, tid = where.partition(':')
            if ex == 'mt':
                rows = by_mt[tid] + [(h, e, '') for h, e, _ in bank.get(tid, [])]
            else:
                rows = [r for (x, t), v in by_topic.items() if x == ex and (t == tid or t.startswith(tid + '-')) for r in v]
                if not rows:
                    rows = [r for (x, t), v in by_topic.items() if x == ex for r in v if r[2] == tid]
            for r in rows:
                if not rx or re.search(rx, r[0]):
                    yield r

    report, clear = [], '--clear' in sys.argv
    for ex in EXAMS:
        done = collections.Counter()
        for s in man[ex]['subjects']:
            rows = ols[ex].setdefault(s['id'], [])
            have = collections.defaultdict(list)
            for r in rows:
                have[r.get('t')].append(r)
            for c in s['chapters']:
                for t in c['topics']:
                    mine = have[t['id']]
                    own_rows = fresh.get(ex, {}).get(t['id'], [])
                    if clear or len(mine) >= BOOK and not own_rows:
                        continue
                    seen, new, count = [set(norm(r['x']).split()) for r in mine], [], collections.Counter()

                    def add(h, e, why, tier, whole=False):  # whole: QA से पास पूरी सूची, न सीमा, न मिलती-जुलती की छँटाई
                        if why in ('परीक्षा', 'नक्शा'):
                            h, e = STAR.sub('', h), STAR.sub('', e) if e else e
                        e = e if s['id'] not in LANG or e and not DEV.search(e) else None
                        w = set(norm(h).split())
                        if w in seen if whole else EXTRA.search(h) or EXTRA.search(e or '') or len(new) + len(mine) >= CAP or near(w, seen):
                            return
                        if s['id'] not in LANG and (not e or DEV.search(e)):
                            return
                        seen.append(w)
                        count[why] += 1
                        i = hashlib.md5(h.encode()).hexdigest()[:8]
                        new.append({'id': f"{ex}-olf-{t['id']}-{i}", 's': s['id'], 'c': c['id'], 't': t['id'], 'x': h, 'tier': tier, **({'xe': e} if e and s['id'] != 'hindi' else {})})

                    mt = t.get('mt')
                    for h, e, layer, *whole in own_rows:
                        if not whole:
                            add(h, e, 'विश्लेषण', layer)
                    if len(mine) >= BOOK:
                        mt = '-'
                    for h, e, layer, _ in books.get(ex, {}).get(mt, []):
                        add(h, e, 'पुस्तिका', layer)
                    if len(mine) + len(new) >= LOW and mine:
                        qs[ex][t['id']], mt = [], '-'
                    own = sorted(qs[ex][t['id']], key=lambda q: (q.get('or') != 'pyq', -(q.get('y') or 0), q['id']))
                    for q in own:
                        p = count['प्रश्न'] < ASKED and asked(q, s['id'])
                        if p:
                            add(*p, 'प्रश्न', 1)
                    for q in own:
                        if isinstance(q.get('f'), str) and isinstance(q.get('fe'), str) and q['f'] and q['fe']:
                            add(q['f'], q['fe'], 'तथ्य', 2)
                    for h, e, _ in by_mt.get(mt, []):
                        add(h, e, 'परीक्षा', 2)
                    for key in (t['id'], mt) if mt != '-' else ():
                        for h, e, _ in mapped(key):
                            add(h, e, 'नक्शा', 2)
                    for h, e, _ in bank.get(mt, []):
                        add(h, e, 'बैंक', 3)
                    for h, e, layer, *whole in own_rows:
                        if whole:
                            add(h, e, 'पूरी सूची', layer, True)
                    rows += new
                    if new or not mine:
                        done['भरे' if new else 'ख़ाली'] += 1
                        done['पंक्ति'] += len(new)
                        report.append((ex, t['id'], t['hi'], len(mine), dict(count), [r['x'] + ' ‖ ' + r.get('xe', '-') for r in new]))
            n = collections.Counter(r.get('t') for r in rows)
            for c in s['chapters']:
                for t in c['topics']:
                    t['ol'] = n[t['id']]
            s['ol'] = len(rows)
        man[ex]['counts']['ol'] = sum(s['ol'] for s in man[ex]['subjects'])
        for sid, rows in ols[ex].items():
            if rows or os.path.exists(f'{PACK}/{ex}/ol/{sid}.json.gz'):
                write(f'{PACK}/{ex}/ol/{sid}.json.gz', rows)
        write(f'{PACK}/{ex}/manifest.json.gz', man[ex])
        print(ex, 'साफ़' if clear else dict(done))
    if '--report' in sys.argv:
        with open(sys.argv[sys.argv.index('--report') + 1], 'w', encoding='utf-8') as f:
            for ex, i, hi, m, cnt, lines in report:
                f.write(f'## {ex} {i} {hi} (पहले {m}) {cnt}\n' + ''.join(f'  {x}\n' for x in lines))


if __name__ == '__main__':
    main()
