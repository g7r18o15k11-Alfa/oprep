#!/usr/bin/env python3
"""PRAHAR के पिछले अंक ऐप के अंदर (बिना इंटरनेट भी): assets/feeds/old/<id>.json.gz = {cards, practice, dict} + ca-index.json में सब अंक।

स्रोत: वेबसाइट feed की प्रतियाँ (<id>.cards.json, .practice.json, .cards.en.json, .practice.en.json, index.json)।
चलाएँ: python3 -I tools/feeds/bundle_issues.py <issues-folder>
"""
import gzip, json, sys
from pathlib import Path

src = Path(sys.argv[1])
feeds = Path(__file__).resolve().parents[2] / 'app' / 'assets' / 'feeds'
index = json.loads((src / 'index.json').read_text('utf-8'))
latest = json.loads((feeds / 'ca-cards.json').read_text('utf-8'))['id']
(feeds / 'old').mkdir(exist_ok=True)
for i in index['issues']:
    if i['id'] == latest:
        continue
    r = lambda k: json.loads((src / f"{i['id']}.{k}.json").read_text('utf-8'))
    d = {'cards': r('cards'), 'practice': r('practice'), 'dict': {**r('cards.en')['t'], **r('practice.en')['t']}}
    assert d['cards']['id'] == i['id'], i['id']
    raw = json.dumps(d, ensure_ascii=False, separators=(',', ':')).encode()
    out = feeds / 'old' / f"{i['id']}.json.gz"
    out.write_bytes(gzip.compress(raw, 9, mtime=0))
    print(i['id'], len(d['cards']['cards']), len(d['practice']['ol']), len(d['practice']['mcq']), out.stat().st_size)
(feeds / 'ca-index.json').write_text(json.dumps(index, ensure_ascii=False), 'utf-8')
