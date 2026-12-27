#!/usr/bin/env python3
"""जिस टॉपिक में 10 से कम MCQ हैं, उसे 20 तक पहले से जाँचे प्रश्नों से भरता है। नया प्रश्न नहीं लिखता।

निदेशक, 26 दिसं 2026: ऐप में दिखने वाली हर परीक्षा के हर टॉपिक में नोट, वन-लाइनर और MCQ हों।
स्रोत, इसी क्रम में:
  0. content/fill_mcq/lists.json.gz: QA से पास टॉपिक-वार सूचियाँ (build_mcq_lists.py); इनमें गिनती की सीमा नहीं, English न हो तो भी
  1. उसी मास्टर-टॉपिक के प्रश्न ऐप की दूसरी परीक्षाओं से (हिंदी + English + व्याख्या वाले)
  2. फिर भी 5 से कम हों तो content/fill_mcq/bank.json.gz: प्रश्न-पत्र जनरेटर (v2.3, QA पास) के प्रश्न, English हो या न हो
दूसरी परीक्षा का साल और पेपर का नाम हट जाता है: वह इस परीक्षा में पूछे जाने का दावा न बने ("or" = bank)।
प्रश्न विषय के अपने नए हिस्से (आख़िरी part) में जाते हैं; ID में "-mqf-"। --clear से हटते हैं।

चलाना: python3 -I tools/content_pack/fill_mcq.py [--clear] [--report फ़ाइल]
"""
import collections, glob, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from add_study_notes import write  # noqa: E402
from apply_fixes import PACK, ROOT, read  # noqa: E402
from practice_pool import DOUBT, FIGURE, LANG, LINED, NOW, OFFICE, stale  # noqa: E402

EXAMS = ['sipahi', 'daroga', 'sscgd', 'agniveer', 'ntpc', 'bssc', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', 'rrb_groupd', 'ntpc_cbt2', 'ssc_mts', 'ssc_cpo', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court']
# किस परीक्षा का स्तर और ढंग सबसे पास है
NEAR = {'sipahi': ['agniveer', 'sscgd', 'ntpc', 'daroga'], 'daroga': ['sipahi', 'ntpc', 'sscgd', 'agniveer'],
        'sscgd': ['agniveer', 'sipahi', 'ntpc', 'daroga'], 'agniveer': ['sscgd', 'sipahi', 'ntpc', 'daroga'], 'ntpc': ['sscgd', 'sipahi', 'agniveer', 'daroga'],
        'bssc': ['ntpc', 'sipahi', 'daroga', 'sscgd', 'agniveer'], 'ssc_chsl': ['ntpc', 'sscgd', 'daroga', 'bssc', 'agniveer', 'sipahi'],
        'rpf': ['ntpc', 'sscgd', 'agniveer', 'ssc_chsl', 'ssc_cgl', 'sipahi', 'daroga', 'bssc'],
        'alp': ['ntpc', 'rpf', 'sscgd', 'agniveer', 'ssc_chsl', 'ssc_cgl', 'sipahi', 'daroga', 'bssc'],
        'rrb_groupd': ['ntpc', 'rpf', 'alp', 'sscgd', 'agniveer', 'ssc_chsl', 'sipahi', 'daroga', 'bssc'],
        'ntpc_cbt2': ['ntpc', 'rpf', 'alp', 'sscgd', 'ssc_chsl', 'ssc_cgl', 'agniveer', 'sipahi', 'daroga', 'bssc'],
        'ssc_cpo': ['ssc_cgl', 'ssc_chsl', 'sscgd', 'ntpc', 'capf', 'daroga', 'bssc', 'sipahi'],
        'bpsc': ['bssc', 'daroga', 'sipahi', 'ssc_cgl', 'capf', 'ssc_chsl', 'ntpc', 'agniveer'],
        'bpsc_ldc': ['bpsc', 'bssc', 'daroga', 'sipahi', 'ssc_cgl', 'ssc_chsl', 'ntpc', 'agniveer'],
        'bpsc_aedo': ['bpsc', 'bpsc_ldc', 'daroga', 'bssc', 'sipahi', 'ssc_cgl', 'ssc_chsl', 'ntpc', 'agniveer'],
        'bihar_civil_court': ['bpsc_ldc', 'bpsc_aedo', 'bpsc', 'daroga', 'bssc', 'sipahi', 'ssc_chsl', 'ssc_cgl', 'ntpc', 'agniveer'],
        'ssc_mts': ['ssc_chsl', 'sscgd', 'ntpc', 'ssc_cgl', 'agniveer', 'sipahi', 'daroga', 'bssc'],
        'ssc_cgl': ['ssc_chsl', 'ntpc', 'sscgd', 'daroga', 'bssc', 'agniveer', 'sipahi'],
        'capf': ['ntpc', 'daroga', 'ssc_chsl', 'bssc', 'sscgd', 'agniveer', 'sipahi']}
LOW, CAP, MIN = 10, 20, 5
DEV = re.compile('[ऀ-ॿ]')
PAPER = re.compile(r'(?i)BPSC|CSBC|दारोगा|दरोगा|सिपाही|NTPC|SSC|UPSC|प्रश्न-पत्र|आयोग|उत्तर-कुंजी|विलोपित')
KEEP = ('q', 'qe', 'o', 'oe', 'a', 'df', 'qt', 'x', 'xe', 'f', 'fe', 'ml', 'mle')
BOX = os.path.join(ROOT, 'content', 'fill_mcq')


def key(q):
    return re.sub(r'[^\wऀ-ॿ]+', '', (q.get('q') or q.get('qe') or '') + '|' + str(q['o'][q['a']] if q.get('o') else ''))


def plain(s):
    return re.sub(r'[^\wऀ-ॿ]+', '', s or '')


def words(q):
    return set(re.findall(r'[\wऀ-ॿ]+', q.get('q') or q.get('qe') or ''))


def good(q, sid):
    o, oe, h, e = q.get('o') or [], q.get('oe'), q.get('q') or '', q.get('qe') or ''
    if len(o) != 4 or len({str(x).strip() for x in o}) != 4 or q.get('img') or not q.get('x') or PAPER.search(h + str(q['x'])):
        return False
    if FIGURE.search(h + ' ' + e) or LINED.search(h + ' ' + e) or NOW.search(h + ' ' + e) or OFFICE.search(h + ' ' + e) or stale(q, False):
        return False
    return sid in LANG or bool(e and not DEV.search(e) and (oe or not DEV.search(' '.join(map(str, o)))))


def main():
    clear, man, qs = '--clear' in sys.argv, {}, {}
    doubt = json.dumps(json.load(open(DOUBT, encoding='utf-8')))
    doubt = set(re.findall(r'"([a-z]+-[^"]+)"', doubt))
    for ex in EXAMS:
        man[ex], qs[ex] = read(f'{PACK}/{ex}/manifest.json.gz'), []
        for s in man[ex]['subjects']:
            for n in range(s['parts']):
                rows = read(f"{PACK}/{ex}/q/{s['id']}/{n}.json.gz")
                if n == s['parts'] - 1 and rows and all('-mqf-' in q['id'] for q in rows):  # पिछली बार की भराई
                    bump(man[ex], s, rows, n, -1)
                    s['parts'] -= 1
                    os.remove(f"{PACK}/{ex}/q/{s['id']}/{n}.json.gz")
                else:
                    qs[ex] += rows
    by_mt = collections.defaultdict(lambda: collections.defaultdict(list))
    for ex in EXAMS:
        t2mt = {t['id']: t.get('mt') for s in man[ex]['subjects'] for c in s['chapters'] for t in c['topics']}
        for q in qs[ex]:
            if t2mt.get(q.get('t')) and q['id'] not in doubt:
                by_mt[t2mt[q['t']]][ex].append(q)
    bank = {} if clear else read(f'{BOX}/bank.json.gz')
    lists = {} if clear else read(f'{BOX}/lists.json.gz')
    thin = {} if clear else read(f'{BOX}/thin.json.gz')  # 26 दिसं: 15 से कम प्रश्न वाले टॉपिक के लिए QA-पास जोड़
    block = set(json.load(open(os.path.join(ROOT, 'content', 'fixes', 'mcq_block.json'), encoding='utf-8')))
    report = []
    for ex in EXAMS:
        done, seen = collections.Counter(), {key(q) for q in qs[ex]}
        have = collections.defaultdict(list)
        for q in qs[ex]:
            have[q.get('t')].append(q)
        for s in man[ex]['subjects'] if not clear else ():
            new = []
            for c in s['chapters']:
                for t in c['topics']:
                    mine = have[t['id']]
                    given, more = lists.get(ex, {}).get(t['id'], []), thin.get(ex, {}).get(t['id'], [])
                    if len(mine) >= LOW and not given and not more:
                        continue
                    near, got = [words(q) for q in mine], []

                    def add(q, src, cap=CAP, whole=False):
                        w, k = words(q), key(q)
                        if len(mine) + len(got) >= cap or plain(q.get('q')) in block or plain(q.get('qe')) in block or k in seen or not whole and any(len(w & b) >= .75 * min(len(w), len(b)) for b in near):
                            return
                        seen.add(k)
                        near.append(w)
                        got.append({'id': f"{ex}-mqf-{q['id']}", 's': s['id'], 'c': c['id'], 't': t['id'], **{x: q[x] for x in KEEP if q.get(x) is not None}, 'or': 'bank'})
                        done[src] += 1

                    for q in given:
                        add(q, 'पास सूची', 10 ** 6)
                    for other in NEAR[ex] if len(mine) + len(got) < LOW else ():
                        for q in sorted(by_mt[t.get('mt')][other] if t.get('mt') else [], key=lambda q: (q.get('or') != 'pyq', q.get('df', 1), q['id'])):
                            if good(q, s['id']):
                                add(q, other)
                    if len(mine) + len(got) < MIN:
                        for q in bank.get(t.get('mt') or f"{ex}:{t['id']}", []):
                            add(q, 'जनरेटर')
                    for q in more:
                        add(q, 'पतले टॉपिक', 10 ** 6, True)
                    new += got
                    if not mine:
                        done['ख़ाली थे'] += 1
                    if not mine and not got:
                        done['अब भी ख़ाली'] += 1
                    report.append((ex, t['id'], t['hi'], len(mine), got))
            if new:
                n = s['parts']
                write(f"{PACK}/{ex}/q/{s['id']}/{n}.json.gz", new)
                s['parts'] += 1
                bump(man[ex], s, new, n, 1)
        write(f'{PACK}/{ex}/manifest.json.gz', man[ex])
        print(ex, 'साफ़' if clear else dict(done))
    if '--report' in sys.argv:
        with open(sys.argv[sys.argv.index('--report') + 1], 'w', encoding='utf-8') as f:
            for ex, i, hi, m, got in report:
                f.write(f'## {ex} {i} {hi}: {m} + {len(got)}\n' + ''.join(f"  {q['id']} {q.get('q') or q['qe']} → {(q.get('o') or q['oe'])[q['a']]} ‖ {q.get('qe', '-')}\n" for q in got))


def bump(man, s, rows, part, step):
    """manifest की गिनतियाँ: q, qtc (प्रकार × कठिनाई) और टॉपिक के parts"""
    chs = {c['id']: c for c in s['chapters']}
    tps = {t['id']: t for c in s['chapters'] for t in c['topics']}
    man['counts']['q'] += step * len(rows)
    for q in rows:
        t = tps[q['t']]
        for x in (man, s, chs[q['c']], t):
            if x is not man:
                x['q'] += step
            if 'qtc' in x:
                qt = q.get('qt') or 'simple'
                x['qtc'].setdefault(qt, [0, 0, 0])[min(max(q.get('df', 1), 1), 3) - 1] += step
                if not any(x['qtc'][qt]):
                    del x['qtc'][qt]
        t['parts'] = sorted({*t['parts'], part}) if step > 0 else [p for p in t['parts'] if p != part]


if __name__ == '__main__':
    main()
