#!/usr/bin/env python3
"""अग्निवीर GD: सेना के नमूना पेपर और परीक्षा में पूछे गए (याद पर आधारित) प्रश्न (निदेशक, 27 दिसंबर 2026: "ब्लैंक रहना सही नहीं है")।

--clear  कड़ी के शुरू में: याद वाले प्रश्न हटाओ, ताकि बाकी कदमों (मॉक, भराई, विश्लेषण) का नतीजा इनसे न बदले
(बिना)   कड़ी के सबसे आख़िर में, agniveer_practice.py --mocks के बाद:
  • sample_paper: सेना के अपने 45 GD नमूना पेपर, पेपर-वार। पाठ, उत्तर और व्याख्या ऐप के जाँचे प्रश्नों से; जो 47 प्रश्न वहाँ नहीं
    (12 चित्र वाले भी) वे sample_fill.json से, मूल PDF से मिलाकर और हल करके। ये केवल पेपर में रहते हैं, अभ्यास में नहीं।
    LEFT के 5 प्रश्न पेपर से बाहर हैं और कारण पेपर पर लिखा है।
  • pyq_paper: 2023–26 की पालियाँ, परीक्षार्थियों की याद से (सेना प्रश्न-पत्र नहीं छापती)। चित्र वाले, संदिग्ध और बिना हिंदी वाले बाहर।
    कुंजी स्रोत की, ALFA ने हल करके मिलाई। व्याख्या केवल तब, जब वही प्रश्न नमूना पेपर में व्याख्या सहित हो।
हर बार वही नतीजा।"""
import collections, glob, json, os, re, shutil, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from agniveer_practice import BASE, MARKING  # noqa: E402
from apply_fixes import read, write  # noqa: E402
from hide_questions import count  # noqa: E402

SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'content', 'agniveer')
PYQ, SAMPLE, FIX, FILL = (os.path.join(SRC, f) for f in ('pyq_memory.json', 'sample_papers.json', 'pyq_memory_fix.json', 'sample_fill.json'))
DIA = os.path.join(BASE, '..', 'diagrams')
LEFT = {  # पेपर -> (प्रश्न क्रमांक, कारण हिंदी, English)
    'AGV-GD-MP03': (9, 'किसी विकल्प में सही उत्तर (सिक्किम) नहीं है', 'none of its options is correct (Sikkim)'),
    'AGV-GD-MP12': (21, 'किसी विकल्प में सही उत्तर नहीं है', 'none of its options is correct'),
    'AGV-GD-MP19': (50, 'सेना की फ़ाइल में इसका चित्र ख़ाली है', "its picture is blank in the Army's file"),
    'AGV-GD-MP22': (16, 'इसका एक ही पक्का उत्तर नहीं है', 'it has no single definite answer'),
    'AGV-GD-MP36': (27, 'इसका एक ही पक्का उत्तर नहीं है', 'it has no single definite answer'),
}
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


def fill(topics):
    """छूटे प्रश्न (sample_fill.json); चित्र diagrams/ में एक ही बार"""
    out, ip = {}, os.path.join(DIA, 'index.json.gz')
    rows = json.load(open(FILL, encoding='utf-8'))
    index = [d for d in read(ip) if not d['id'].startswith('agv-')]
    for r in rows:
        s, c = topics.get(r['t'], (None, None))
        q = {'id': r['id'], 's': s or SUBJ.get(r['s'], r['s']), 'c': c, 't': r['t'] if s else None, **{k: r[k] for k in ('q', 'qe', 'o', 'oe', 'a')}, 'or': 'bank', 'df': 1, 'x': r['x'], 'xe': r['xe'], 'img': r.get('img')}
        out[r['id']] = {k: v for k, v in q.items() if v is not None}
        if r.get('img'):
            f = r['img'] + '.webp'
            shutil.copyfile(os.path.join(SRC, 'fig', f), os.path.join(DIA, f))
            hi, en = r.get('cap') or ('प्रश्न का चित्र (छूकर बड़ा करें)', 'Picture for this question (tap to enlarge)')
            index.append({'id': r['img'], 'file': f, 'caption_hi': hi, 'caption_en': en, 'source': 'भारतीय सेना का GD नमूना पेपर', 'use': 'question'})
    write(ip, index)
    return out


def blueprint(papers):
    """"रोज़ का पूरा पेपर" और मिली-जुली क्विज़ का विषय-अनुपात: सेना के 45 नमूना पेपरों का औसत, कुल 50 (सबसे बड़ा शेष पहले)"""
    tally = collections.Counter(q['s'] for qs in papers for q in qs)
    share = {k: 50 * v / sum(tally.values()) for k, v in tally.items()}
    n = {k: int(v) for k, v in share.items()}
    for k in sorted(share, key=lambda k: (n[k] - share[k], k))[:50 - sum(n.values())]:
        n[k] += 1
    write(os.path.join(BASE, 'blueprint.json.gz'), {
        'exam': 'agniveer', 'total_q': 50, 'duration_min': 60, 'marks_per_q': MARKING['correct'], 'negative': MARKING['wrong'], 'weights': {k: round(share[k], 2) for k in sorted(share)}, 'counts': {k: n[k] for k in sorted(n)},
        'basis': 'एक पेपर, 50 प्रश्न; विषयों का अनुपात सेना के 45 GD नमूना पेपरों से', 'source': None, 'part_d': None})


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
    extra, short = fill(topics), 0
    for k, (p, ids) in enumerate(sorted(json.load(open(SAMPLE, encoding='utf-8')).items()), 1):
        qs = [byid.get(i) or extra.get(i) for i in ids]
        qs = [q for q in qs if q]
        no = LEFT.get(p)
        assert len(qs) == (49 if no else 50), (p, len(qs))
        short += bool(no)
        hi, en = SAMPLE_HI, SAMPLE_EN
        if no:
            hi += f' मूल पेपर का प्रश्न {no[0]} नहीं रखा: {no[1]}।'
            en += f' Question {no[0]} of the original paper is left out: {no[2]}.'
        files.append((meta(f'agniveer-mock-sample-{p[-2:]}', 'sample_paper', f'सेना नमूना पेपर {k}: GD', f'Army Sample Paper {k}: GD', len(qs), hi, en, 'भारतीय सेना का GD नमूना पेपर'), qs))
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
    blueprint([qs for m, qs in files if m['kind'] == 'sample_paper'])
    for m, qs in files:
        write(os.path.join(BASE, 'mocks', m['id'] + '.json.gz'), {**m, 'questions': qs})
        index.append(m)
    man['counts']['mocks'] = len(index)
    write(os.path.join(BASE, 'mocks', 'index.json.gz'), index)
    save(man, parts)
    print('नमूना पेपर:', len(files) - sum(m['kind'] == 'pyq_paper' for m, _ in files), '(49 वाले:', short, ') | याद वाली पालियाँ:', sum(m['kind'] == 'pyq_paper' for m, _ in files), 'प्रश्न:', dict(added))


if __name__ == '__main__':
    main()
