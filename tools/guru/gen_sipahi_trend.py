#!/usr/bin/env python3
"""गुरुजी चरण 1: सिपाही का ट्रेंड ऐप के लायक रूप में (केवल स्क्रिप्ट; कोई अनुमान/AI नहीं)।

स्रोत:
  analysis/परीक्षा-ट्रेंड_v2/SIP/SIP_subject_mix.json  — 47 पाली, 4,591 प्रश्न, विषय-वार हिस्सेदारी (सारे वर्ष मिलाकर)
  analysis/परीक्षा-ट्रेंड_v2/SIP/SIP_sub_trend.csv     — 962 उप-टॉपिक: कुल, 2021+ बनाम पहले, स्कोर, प्रति-पेपर अपेक्षा, ट्रेंड, tier
  प्रश्न-बैंक_v1.3/ऐप-डेटा/*.jsonl.gz                 — ताज़ा (2024–26, 15 पाली) बनाम पहले (2010–23, 32 पाली) का बँटवारा
    (निदेशक का नियम "ताज़ा बनाम पहले"; हर प्रश्न की हर CSBC-सिपाही उपस्थिति एक गिनती)
लक्ष्य: app/assets/guru/sipahi_trend.json (गुरुजी "100 में इतने" जैसे आँकड़े यहीं से पढ़ेगा)।

चलाना:  python3 -I tools/guru/gen_sipahi_trend.py [SIP_फ़ोल्डर]
नियम: मिलान न बैठे तो असफल (चुपचाप नहीं)।
"""
import csv, glob, gzip, json, os, sys
from collections import Counter

SRC = sys.argv[1] if len(sys.argv) > 1 else '/mnt/project-files/analysis/परीक्षा-ट्रेंड_v2/SIP'
QBANK = sys.argv[2] if len(sys.argv) > 2 else '/mnt/project-files/प्रश्न-बैंक_v1.3/ऐप-डेटा'
RECENT_FROM = 2024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'app', 'assets', 'guru', 'sipahi_trend.json')

mix = json.load(open(os.path.join(SRC, 'SIP_subject_mix.json'), encoding='utf-8'))
rows = list(csv.DictReader(open(os.path.join(SRC, 'SIP_sub_trend.csv'), encoding='utf-8-sig')))

# ---- जाँच: आँकड़े आपस में मिलें
assert mix['papers'] == 47 and mix['questions'] == 4591, 'पेपर/प्रश्न संख्या बदली — ब्रीफ़ से मिलाओ'
sq = sum(s['q'] for s in mix['subjects'])
assert sq == mix['questions'], f'विषयों का जोड़ {sq} != {mix["questions"]}'
names = {s['subject'] for s in mix['subjects']}
csv_subjects = {r['subject'] for r in rows}
assert csv_subjects <= names, f'CSV के विषय mix में नहीं: {csv_subjects - names}'
assert all(r['tier'] in ('A', 'B', 'C') for r in rows)
assert len({r['subtopic_id'] for r in rows}) == len(rows), 'subtopic_id दोहराए गए'

# ---- ताज़ा बनाम पहले (प्रश्न-बैंक v1.3 से)
rec, old, rec_p, old_p = Counter(), Counter(), set(), set()
for fn in sorted(glob.glob(os.path.join(QBANK, '*.jsonl.gz'))):
    for line in gzip.open(fn, 'rt', encoding='utf-8'):
        j = json.loads(line)
        for e in j.get('exams') or []:
            if e.get('संस्था') == 'CSBC' and e.get('परीक्षा') == 'बिहार पुलिस सिपाही':
                y = int(e['वर्ष'])
                paper = (e.get('वर्ष'), e.get('तिथि'), e.get('पाली'), e.get('पद/स्तर'))
                if y >= RECENT_FROM:
                    rec[j['विषय']] += 1; rec_p.add(paper)
                else:
                    old[j['विषय']] += 1; old_p.add(paper)
R, O = sum(rec.values()), sum(old.values())
assert R + O == mix['questions'], f'प्रश्न-बैंक की गिनती {R + O} != {mix["questions"]}'
assert len(rec_p) + len(old_p) == mix['papers'], f'पालियाँ {len(rec_p) + len(old_p)} != {mix["papers"]}'
assert (set(rec) | set(old)) <= names, f'प्रश्न-बैंक के विषय mix में नहीं: {(set(rec) | set(old)) - names}'

def f(x, d=0.0):
    try:
        return float(x)
    except (TypeError, ValueError):
        return d

out = {
    'exam': 'sipahi',
    'papers': mix['papers'],
    'questions': mix['questions'],
    'basis': f'बिहार पुलिस सिपाही की {mix["papers"]} पाली (2010–2026), {mix["questions"]:,} प्रश्न',
    # ताज़ा (मुख्य): [विषय, प्रश्न, प्रति 100] — बड़े से छोटे; पहले: विषय → प्रति 100
    'recent': {'from': RECENT_FROM, 'to': 2026, 'papers': len(rec_p), 'questions': R,
               'subjects': [[s, n, round(n * 100 / R, 1)] for s, n in rec.most_common()]},
    'before': {'papers': len(old_p), 'questions': O, 'per100': {s: round(n * 100 / O, 1) for s, n in old.most_common()}},
    # [विषय, प्रश्न, हिस्सेदारी %, प्रति पेपर]
    'subjects': [[s['subject'], s['q'], s['share_pct'], s['per_paper']] for s in mix['subjects']],
    # [विषय, अध्याय, टॉपिक, subtopic_id, उप-टॉपिक, कुल, 2021+, 2021 से पहले, स्कोर, प्रति-पेपर अपेक्षा, ट्रेंड, tier]
    'subtopics': [
        [r['subject'], r['chapter'], r['topic'], r['subtopic_id'], r['subtopic'], int(f(r['total'])), int(f(r['n_recent_2021+'])),
         int(f(r['n_before_2021'])), f(r['score']), f(r['exp_q_per_paper']), r['trend_inSubj'], r['tier']]
        for r in rows
    ],
}
os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, 'w', encoding='utf-8') as fh:
    json.dump(out, fh, ensure_ascii=False, separators=(',', ':'))
print('लिखा', os.path.normpath(OUT), os.path.getsize(OUT), 'bytes;', len(out['subjects']), 'विषय,', len(out['subtopics']), 'उप-टॉपिक;',
      f'ताज़ा {len(rec_p)} पाली/{R} प्रश्न, पहले {len(old_p)} पाली/{O} प्रश्न')
