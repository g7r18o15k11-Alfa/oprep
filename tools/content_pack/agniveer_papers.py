#!/usr/bin/env python3
"""अग्निवीर GD: सेना के नमूना पेपर और परीक्षा में पूछे गए (याद पर आधारित) प्रश्न (निदेशक, 27 दिसंबर 2026: "ब्लैंक रहना सही नहीं है")।

--clear  कड़ी के शुरू में: याद वाले प्रश्न हटाओ, ताकि बाकी कदमों (मॉक, भराई, विश्लेषण) का नतीजा इनसे न बदले
(बिना)   कड़ी के सबसे आख़िर में, agniveer_practice.py --mocks के बाद:
  • sample_paper: सेना के अपने GD नमूना पेपर, पेपर-वार। पाठ, उत्तर और व्याख्या ऐप के जाँचे प्रश्नों से। जो प्रश्न ऐप में नहीं
    (चित्र वाले, या जिनके उत्तर की जाँच बाकी) वे बाहर; तब नाम "अभ्यास सेट", पेपर नहीं।
  • pyq_paper: 2023–26 की पालियाँ, परीक्षार्थियों की याद से (सेना प्रश्न-पत्र नहीं छापती)। चित्र वाले, संदिग्ध और बिना हिंदी वाले बाहर।
    कुंजी स्रोत की, ALFA ने हल करके मिलाई। व्याख्या केवल तब, जब वही प्रश्न नमूना पेपर में व्याख्या सहित हो।
हर बार वही नतीजा।"""
import collections, glob, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from agniveer_practice import BASE, MARKING  # noqa: E402
from apply_fixes import read, write  # noqa: E402
from hide_questions import count  # noqa: E402

SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'content', 'agniveer')
PYQ, SAMPLE, FIX = (os.path.join(SRC, f) for f in ('pyq_memory.json', 'sample_papers.json', 'pyq_memory_fix.json'))
MP = os.path.join(BASE, 'manifest.json.gz')
SUBJ = {'CA': 'current_affairs', 'MAT': 'maths', 'REA': 'reasoning', 'BIO': 'bio', 'PHY': 'physics', 'GEO': 'geography', 'CHE': 'chemistry', 'HIS': 'history', 'SGK': 'misc', 'STC': 'misc',
        'POL': 'polity', 'ART': 'art_culture', 'ENV': 'environment'}
MONTH = ('January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December')
SAMPLE_HI = 'सेना का जारी किया नमूना पेपर, असली परीक्षा का पेपर नहीं। समसामयिकी उसी समय (2022–25) की है।'
SAMPLE_EN = 'A sample paper released by the Army, not a real exam paper. Its current affairs are from that time (2022–25).'
PYQ_HI = 'परीक्षा देकर निकले छात्रों की याद पर आधारित। सेना प्रश्न-पत्र नहीं छापती, इसलिए यह आधिकारिक पेपर नहीं है।'
PYQ_EN = 'Based on what candidates remembered after the exam. The Army does not publish its papers, so this is not an official paper.'


def pool():
    man = read(MP)
    return man, {(s['id'], n): read(os.path.join(BASE, 'q', s['id'], f'{n}.json.gz')) for s in man['subjects'] for n in range(s['parts'])}


def clear(man, parts):
    gone = 0
    for (s, n), rows in parts.items():
        out = [q for q in rows if q['id'].startswith('agniveer-pyq-')]
        for q in out:
            count(man, s, q, -1)
        if out:
            parts[s, n] = [q for q in rows if q not in out]
            gone += len(out)
    return gone


def save(man, parts):
    for (s, n), rows in parts.items():
        write(os.path.join(BASE, 'q', s, f'{n}.json.gz'), rows)
    write(MP, man)


def meta(i, kind, hi, en, n, note_hi, note_en, source, year=None, date=None):
    return {'id': i, 'kind': kind, 'hi': hi, 'en': en, 'year': year, 'date': date, 'n': n, 'total_q': 50, 'dropped': 50 - n,
            'duration_min': -(-60 * n // 50), 'orig_duration_min': 60, 'marking': MARKING, 'complete': n == 50, 'source': source,
            'note_hi': note_hi, 'note_en': note_en}


def clean(text, words):
    for a, b in words.items():
        text = (text or '').replace(a, b)
    return re.sub(r'[ \t]+', ' ', text or '').strip()


def options(row):
    """हिंदी विकल्प; सब संख्या हों तो English वाले ही"""
    return row['ho'] or ([] if any(re.search(r'[A-Za-z]{2}', o) for o in row['eo']) else row['eo'])


def pyq_papers(topics, byid):
    fix = json.load(open(FIX, encoding='utf-8'))
    papers = collections.OrderedDict()
    for r in sorted(json.load(open(PYQ, encoding='utf-8')), key=lambda r: (r['date'], r['shift'], r['no'])):
        if r['date'] < '2024':  # 2023 की तीन पालियों का हिंदी पाठ PDF में बिखरा है (मात्राएँ आगे-पीछे), चौथी केवल English
            continue
        r = {**r, **fix['rows'].get(r['id'], {})}
        for k in ('hq', 'eq'):
            r[k] = clean(r[k], fix['replace'])
        for k in ('ho', 'eo'):
            r[k] = [clean(o, fix['replace']) for o in r[k] or []]
        o = options(r)
        if r['ast'] != 'ok' or r['fig'] or not r['hq'] or len(o) != 4 or not r['a']:
            continue
        t = 'mb-' + r['code'].lower()
        s, c = topics.get(t, (None, None))
        if s is None:
            t, s = None, SUBJ[r['s']]
        y, m, d = r['date'].split('-')
        q = {'id': 'agniveer-pyq-' + r['id'][3:].lower(), 's': s, 'c': c, 't': t, 'q': r['hq'], 'o': o, 'a': r['a'] - 1, 'or': 'pyq', 'y': int(y),
             'pl': f'अग्निवीर GD {d}-{m}-{y} पाली {r["shift"][1:]} (याद पर)', 'df': {'E': 1, 'M': 2, 'H': 3}[r['d']]}
        if r['eq'] and len(r['eo']) == 4:
            q.update(qe=r['eq'], oe=r['eo'])
        same = byid.get('agniveer-mx-' + (r['model_match_id'] or '').lower()) if r['in_model_papers'] == 'same' else None
        if same and same['o'][same['a']] == q['o'][q['a']]:
            q.update({k: same[k] for k in ('x', 'xe') if same.get(k)})
        papers.setdefault((r['date'], r['shift']), []).append({k: v for k, v in q.items() if v is not None})
    return {k: v for k, v in papers.items() if len(v) >= 40}


def main():
    man, parts = pool()
    gone = clear(man, parts)
    if '--clear' in sys.argv:
        if gone:
            save(man, parts)
        return print('अग्निवीर याद वाले प्रश्न हटे:', gone)
    byid = {q['id']: q for rows in parts.values() for q in rows}
    topics = {t['id']: (s['id'], c['id']) for s in man['subjects'] for c in s['chapters'] for t in c['topics']}
    for f in glob.glob(os.path.join(BASE, 'mocks', 'agniveer-mock-*.json.gz')):
        if '-practice-' not in f:
            os.remove(f)
    index, files = [m for m in read(os.path.join(BASE, 'mocks', 'index.json.gz')) if m['kind'] == 'practice_mock'], []
    ready = [(p, [byid[i] for i in ids if i in byid]) for p, ids in json.load(open(SAMPLE, encoding='utf-8')).items()]
    n = collections.Counter()
    for p, qs in sorted(ready, key=lambda x: (len(x[1]) < 50, x[0])):
        full = len(qs) == 50
        n[full] += 1
        hi, en = (f'सेना नमूना पेपर {n[full]}: GD', f'Army Sample Paper {n[full]}: GD') if full else (f'सेना अभ्यास सेट {n[full]}: GD (नमूना पेपर से)', f'Army Practice Set {n[full]}: GD (from a sample paper)')
        files.append((meta(f'agniveer-mock-sample-{p[-2:]}', 'sample_paper', hi, en, len(qs), SAMPLE_HI, SAMPLE_EN, 'भारतीय सेना का GD नमूना पेपर'), qs))
    added = collections.Counter()
    for (date, shift), qs in sorted(pyq_papers(topics, byid).items(), reverse=True):
        y, m, d = date.split('-')
        k = shift[1:]
        files.append((meta(f'agniveer-mock-pyq-{date}-s{k}', 'pyq_paper', f'अग्निवीर GD {d}-{m}-{y}, पाली {k} (याद पर)', f'Agniveer GD {int(d)} {MONTH[int(m) - 1]} {y}, Shift {k} (memory-based)',
                           len(qs), PYQ_HI, PYQ_EN, 'परीक्षार्थियों की याद पर आधारित; उत्तर ALFA ने हल करके मिलाए', int(y), date), qs))
        for q in qs:
            parts[q['s'], 0].append(q)
            count(man, q['s'], q, 1)
            if q.get('t'):
                t = next(t for s in man['subjects'] for c in s['chapters'] for t in c['topics'] if t['id'] == q['t'])
                t['parts'] = sorted({*t['parts'], 0})
            added[q['s']] += 1
    for m, qs in files:
        write(os.path.join(BASE, 'mocks', m['id'] + '.json.gz'), {**m, 'questions': qs})
        index.append(m)
    man['counts']['mocks'] = len(index)
    write(os.path.join(BASE, 'mocks', 'index.json.gz'), index)
    save(man, parts)
    print('नमूना पेपर:', n[True], 'अभ्यास सेट:', n[False], '| याद वाली पालियाँ:', sum(m['kind'] == 'pyq_paper' for m, _ in files), 'प्रश्न:', dict(added))


if __name__ == '__main__':
    main()
