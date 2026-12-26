#!/usr/bin/env python3
"""अग्निवीर GD: ताज़ा समसामयिकी और अभ्यास मॉक (असली पुराने पेपर नहीं)।

--ca     सिपाही पैक के जाँचे हुए ALFA समसामयिकी प्रश्न (हिंदी, English, व्याख्या; बिहार छोड़कर) अग्निवीर में। अग्निवीर के अपने
         समसामयिकी प्रश्न 2022–25 के हैं। manifest की गिनती साथ बदलती है।
--mocks  35 अभ्यास मॉक। ढाँचा: सामान्य ज्ञान 15, विज्ञान 15, गणित 15, तर्कशक्ति 5 (12 असली GD पालियाँ 2023–26, हर पाली में यही)।
         विषय और टॉपिक का भार उन्हीं पालियों से: आधा 2023–25 का औसत, आधा 2026 का (WEIGHTS फ़ाइल)। एक प्रश्न एक ही मॉक में।
हर बार वही नतीजा। --ca व्याख्या लगाने के बाद और hide_questions से पहले; --mocks सबसे आख़िर में।
"""
import collections, hashlib, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_english import canon  # noqa: E402
from apply_fixes import PACK, ROOT, read, write  # noqa: E402
from hide_questions import count  # noqa: E402

BASE = os.path.join(PACK, 'agniveer')
WEIGHTS = os.path.join(ROOT, 'content', 'fixes', 'agniveer_weights.json')
N = 35
CA = {'1-1': 'nat-02', '1-2': 'nat-02', '1-3': 'nat-02', '1-4': 'nat-02', '1-5': 'int-01', '1-6': 'nat-01',
      '2-1': 'int-01', '2-2': 'def-01', '2-3': 'def-01', '2-4': 'int-01', '2-5': 'int-01', '2-6': 'int-01',
      '3-1': 'nat-04', '3-2': 'nat-03', '3-3': 'nat-04', '3-4': 'nat-05', '3-5': 'nat-04', '3-6': 'nat-03',
      '5-1': 'awd-01', '5-2': 'awd-01', '5-3': 'awd-01', '5-4': 'sci-01', '5-5': 'sci-01', '5-6': 'sci-01'}
# 2018–23 की पुरानी ख़बरें, जो "ताज़ा समसामयिकी" में नहीं गिनी जानी चाहिए (जाँच थ्रेड की सूची, 25 दिसंबर 2026)
OLD_CA = {f'agniveer-ca-{i:06d}' for i in (
    9526, 9531, 9532, 9533, 9564, 9650, 9651, 9684, 9729, 9883, 10001, 10040, 10112, 10113, 10271, 10272, 10273, 10274, 10314,
    10346, 10354, 10390, 10408, 10420, 10426, 10512, 10623)}
NOT_IN_MOCKS = {'agniveer-ca-009517'}  # विदेश सचिव 30 दिसंबर 2026 को बदल रहे हैं
# ग़लत उत्तर की कटौती 0 (निदेशक, 25 दिसंबर 2026)। आधार: सेना की ई-बुक 11-02-2026, पैरा 27.3; 2027 की अधिसूचना में ज़िक्र नहीं।
# 25% (0.5) वाला नियम 2024-25 की अधिसूचनाओं का था। बदलें तो app/lib/screens/game_practice.dart का kCommissionMarking भी।
NEG = 0
MARKING = {'correct': 2, 'wrong': NEG, 'basis': 'info_json', 'note': 'कटौती आधिकारिक अधिसूचना से मिलाएँ (2027 की अधिसूचना में ज़िक्र नहीं)'}
NOTE_HI = 'यह अभ्यास मॉक है, असली पुराना पेपर नहीं। ढाँचा असली GD परीक्षा जैसा: 50 प्रश्न, 60 मिनट। कटौती का नियम आधिकारिक अधिसूचना से मिलाएँ।'
NOTE_EN = 'This is a practice mock, not a real previous paper. Same structure as the GD exam: 50 questions, 60 minutes. Check the negative marking in the official notification.'
SECTIONS = (('GK', 15), ('SCI', 15), ('MAT', 15), ('REA', 5))


def order(i):
    return hashlib.md5(i.encode()).hexdigest()


def dated(q):
    """प्रश्न 2024 या उससे पहले की ख़बर या "… 2024 तक की स्थिति" पर है: मॉक में ताज़ा नहीं लगेगा"""
    years = [int(y) for y in re.findall(r'(?<!\d)20[0-2]\d(?!\d)', q['q'])]
    if q['s'] == 'current_affairs':
        return bool(years) and max(years) < 2025
    return bool(re.search(r'20(?:1\d|2[0-4])\)?\s*(?:तक|की स्थिति|के अनुसार)', q['q']))


def alike(a, b):
    """वही सवाल थोड़े बदले शब्दों में: उत्तर एक और आधे से ज़्यादा शब्द साझा"""
    if canon(a['o'][a['a']]) != canon(b['o'][b['a']]):
        return False
    x, y = (set(re.findall(r'[\w\u0900-\u097f]+', q['q'])) for q in (a, b))
    return len(x & y) >= .5 * len(x | y)


def add_ca():
    src, base = [], os.path.join(PACK, 'sipahi', 'q', 'current_affairs')
    for f in sorted(os.listdir(base)):
        if not f.startswith('index'):
            src += read(os.path.join(base, f))
    p, mp = os.path.join(BASE, 'q', 'current_affairs', '0.json.gz'), os.path.join(BASE, 'manifest.json.gz')
    rows, man, new, upd = read(p), read(mp), 0, 0
    old = [q for q in rows if q['id'] in OLD_CA]
    for q in old:
        count(man, 'current_affairs', q, -1)
    rows = [q for q in rows if q['id'] not in OLD_CA]
    at = {q['id']: n for n, q in enumerate(rows)}
    topics = {t['id']: t for s in man['subjects'] for c in s['chapters'] for t in c['topics']}
    for q in src:
        t = (q.get('t') or '').replace('current_affairs-', '')
        text = json.dumps([q.get(k) for k in ('q', 'o', 'x')], ensure_ascii=False)
        if q.get('or') != 'quiz' or q.get('qt', 'simple') != 'simple' or q.get('df', 2) > 2 or 'बिहार' in text or not all(q.get(k) for k in ('qe', 'oe', 'x', 'xe')):
            continue
        t = 'mb-ca-' + ('spt-01' if t[0] == '4' else CA[t])
        r = {**{k: v for k, v in q.items() if k not in ('f', 'fe', 'd')}, 'id': q['id'].replace('sipahi-q-', 'agniveer-ca-'), 'c': t[:-3], 't': t}
        if r['id'] in OLD_CA:
            continue
        if r['id'] in at:
            upd += rows[at[r['id']]] != r
            rows[at[r['id']]] = r
        else:
            rows.append(r)
            count(man, 'current_affairs', r, 1)
            topics[t]['parts'] = sorted({*topics[t]['parts'], 0})
            new += 1
    if new or upd or old:
        write(p, rows)
        write(mp, man)
    print('अग्निवीर समसामयिकी: जुड़े', new, 'बदले', upd, 'हटे', len(old), 'कुल', len(rows))


def make_mocks():
    w = json.load(open(WEIGHTS, encoding='utf-8'))
    man, pool, seen = read(os.path.join(BASE, 'manifest.json.gz')), collections.defaultdict(list), set()
    allq = [q for s in man['subjects'] for n in range(s['parts']) for q in read(os.path.join(BASE, 'q', s['id'], f'{n}.json.gz'))]
    for q in sorted(allq, key=lambda q: order(q['id'])):
        k = canon(q.get('q'))
        # बिना व्याख्या या बिना English का प्रश्न मॉक में नहीं; पुरानी (2022–24) समसामयिकी भी नहीं
        if k in seen or not all(q.get(f) for f in ('q', 'o', 'qe', 'x', 't')) or q['s'] == 'current_affairs' and not q['id'].startswith('agniveer-ca-'):
            continue
        t = q['t'][3:].upper()
        if q['id'] in NOT_IN_MOCKS or dated(q) or q['s'] != 'maths' and any(alike(q, b) for b in pool[t]):
            continue
        seen.add(k)
        pool[t].append(q)
    given_s, given_t = collections.Counter(), collections.Counter()
    index = []
    for m in range(1, N + 1):
        paper = []
        for sec, size in SECTIONS:
            subs, here = w[sec], collections.Counter()
            total, got = sum(sum(t.values()) for t in subs.values()), []
            for n in range(size):
                done = sum(given_s[sec, s] for s in subs) + 1

                def lack(s):  # इस विषय के जितने प्रश्न अब तक होने चाहिए, उससे कितने कम
                    return sum(subs[s].values()) / total * done - given_s[sec, s]
                live = [s for s in subs if any(pool[t] for t in pool if t.startswith(s + '-'))]
                s = max(live, key=lambda s: (round(lack(s), 6), s))
                ts = {t: subs[s].get(t, 0) for t in pool if t.startswith(s + '-') and pool[t] and here[t] < (1 if sec == 'REA' or sec == 'MAT' and subs[s].get(t, 0) < 1 else 2)}
                if not ts:
                    ts = {t: 0 for t in pool if t.startswith(s + '-') and pool[t]}
                tw, sd = sum(ts.values()) or 1, given_s[sec, s] + 1
                t = max(ts, key=lambda t: (round(ts[t] / tw * sd - given_t[sec, t], 6), len(pool[t]), t))
                q = pool[t].pop(0)
                given_s[sec, s] += 1
                given_t[sec, t] += 1
                here[t] += 1
                got.append(q)
            paper += sorted(got, key=lambda q: order(f'{m}{q["id"]}')) if sec != 'REA' else got
        i = f'agniveer-mock-practice-{m:02d}'
        meta = {'id': i, 'kind': 'practice_mock', 'hi': f'अभ्यास मॉक {m}: अग्निवीर GD', 'en': f'Practice Mock {m}: Agniveer GD', 'year': None, 'date': None,
                'n': 50, 'total_q': 50, 'dropped': 0, 'duration_min': 60, 'orig_duration_min': 60,
                'marking': MARKING,
                'complete': True, 'source': 'ALFA: ऐप के प्रश्नों से, 12 असली पालियों के भार पर',
                'note_hi': NOTE_HI,
                'note_en': NOTE_EN}
        assert len(paper) == 50 == len({q['id'] for q in paper}), i
        write(os.path.join(BASE, 'mocks', f'{i}.json.gz'), {**meta, 'questions': paper})
        index.append(meta)
    write(os.path.join(BASE, 'mocks', 'index.json.gz'), index)
    if man['counts'].get('mocks') != N:
        man['counts']['mocks'] = N
        write(os.path.join(BASE, 'manifest.json.gz'), man)
    print('अभ्यास मॉक:', N, '| प्रति मॉक:', {f'{a}/{b}': round(v / N, 2) for (a, b), v in sorted(given_s.items())})
    print('  बचे प्रश्न:', sum(map(len, pool.values())))


if __name__ == '__main__':
    os.makedirs(os.path.join(BASE, 'mocks'), exist_ok=True)
    add_ca() if '--ca' in sys.argv else make_mocks()
