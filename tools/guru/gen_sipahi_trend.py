#!/usr/bin/env python3
"""गुरुजी चरण 1: सिपाही का ट्रेंड ऐप के लायक रूप में (केवल स्क्रिप्ट; कोई अनुमान/AI नहीं)।

स्रोत (analysis/परीक्षा-ट्रेंड_v2/SIP/):
  SIP_subject_mix.json  — 47 पाली, 4,591 प्रश्न, विषय-वार हिस्सेदारी (सारे वर्ष मिलाकर)
  SIP_sub_trend.csv     — 962 उप-टॉपिक: कुल प्रश्न, 2021+ बनाम पहले, स्कोर, प्रति-पेपर अपेक्षा, ट्रेंड, tier A/B/C
लक्ष्य: app/assets/guru/sipahi_trend.json (गुरुजी "100 में इतने" जैसे आँकड़े यहीं से पढ़ेगा)।

चलाना:  python3 -I tools/guru/gen_sipahi_trend.py [SIP_फ़ोल्डर]
नियम: मिलान न बैठे तो असफल (चुपचाप नहीं)।
"""
import csv, json, os, sys

SRC = sys.argv[1] if len(sys.argv) > 1 else '/mnt/project-files/analysis/परीक्षा-ट्रेंड_v2/SIP'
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

def f(x, d=0.0):
    try:
        return float(x)
    except (TypeError, ValueError):
        return d

out = {
    'exam': 'sipahi',
    'papers': mix['papers'],
    'questions': mix['questions'],
    'basis': 'सिपाही के 47 पाली-पेपर (2010–2026), 4,591 प्रश्न; सारे वर्ष मिलाकर। नवीनतम-वर्षों का अलग बँटवारा इन फ़ाइलों में नहीं है।',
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
print('लिखा', os.path.normpath(OUT), os.path.getsize(OUT), 'bytes;', len(out['subjects']), 'विषय,', len(out['subtopics']), 'उप-टॉपिक')
