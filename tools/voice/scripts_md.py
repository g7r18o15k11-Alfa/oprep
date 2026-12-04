#!/usr/bin/env python3
"""tools/voice/scripts.json -> tools/voice/SCRIPTS.md (Hindi + English side by side). python3 -I tools/voice/scripts_md.py"""
import json, os

HERE = os.path.dirname(os.path.abspath(__file__))
d = json.load(open(os.path.join(HERE, 'scripts.json'), encoding='utf8'))
v = d['voice']
out = ['# OPrep — आवाज़ से मार्गदर्शन: स्क्रिप्ट (Voice guide scripts)', '',
       f"आवाज़ / Voice: **{v['name']}** · voice_id `{v['voice_id']}` · model {v['model']} · speed {v['speed']} · "
       f"हिंदी {v['language']['hi']} · English {v['language']['en']} (AI Awaaz). v3 = सादा पाठ, कोई tag नहीं।", '',
       'नियम: हर क्लिप 10–20 s; "आप"; छोटे वाक्य; बटन/लेबल वही नाम जो ऐप में दिखते हैं; हिंदी में उर्दू शब्द नहीं '
       '(ऐप के लेबल जैसे "दोस्तों के साथ खेलें", "बाद में देखें", "सवाल-जवाब" हूबहू); ब्रांड/संक्षेप देवनागरी उच्चारण में '
       '(ओ-प्रेप, अल्फ़ा एकेडमी, एम-सी-क्यू, जी-पी-एस, ओ-पी, कॉइन लूट); अंक शब्दों में; रैंक/गारंटी/"सबसे अच्छा ऐप" नहीं; '
       'सिक्के कभी पैसे नहीं। मार्गदर्शक आवाज़ स्त्री है — अपने लिए "बताऊँगी"।', '',
       'फ़ाइल: `app/assets/voice/<hi|en>/<id>.mp3` · कब बजती है: `screen` · flavor: all = दोनों ऐप, oprep = मुख्य ऐप, constable = सिपाही-ऐप।', '']
for c in d['clips']:
    out += [f"## `{c['id']}` — {c['screen']} ({c['flavor']})", '', '| हिंदी | English |', '|---|---|',
            f"| {c['hi']} | {c['en']} |", '']
open(os.path.join(HERE, 'SCRIPTS.md'), 'w', encoding='utf8').write('\n'.join(out))
print('SCRIPTS.md:', len(d['clips']), 'clips')
