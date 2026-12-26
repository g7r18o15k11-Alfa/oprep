#!/usr/bin/env python3
"""PRAHAR के बंद अंकों (assets/feeds/old) के पुराने पड़े तथ्य ठीक करता है; bundle_issues.py के बाद चलाएँ। दोबारा चलाने पर 0 बदलाव।

IIP का आधार वर्ष 1 जून 2026 से और कोर उद्योगों का 20 जुलाई 2026 से 2022-23 है (नौ उद्योग, भार 32.88%):
eaindustry.nic.in/eight_core_infra/Press_Release_ICI_20260720.pdf
"""
import gzip, json, re
from pathlib import Path

OLD = Path(__file__).resolve().parents[2] / 'app' / 'assets' / 'feeds' / 'old'
FIX = {  # अंक: [(पुराना, नया, नया English)]
    '2026-12-06': [
        ('IIP आधार वर्ष — 2011-12, मासिक रूप से NSO (MoSPI) द्वारा जारी', 'IIP आधार वर्ष — 2022-23 (पहले 2011-12), मासिक रूप से NSO (MoSPI) द्वारा जारी', 'IIP base year — 2022-23 (earlier 2011-12), released monthly by NSO (MoSPI)'),
        ('आठ कोर उद्योगों (ICI) का भार — IIP में 40.27%', 'नौ कोर उद्योगों (ICI) का भार — IIP में 32.88% (पहले आठ, 40.27%)', 'Weight of nine core industries (ICI) — 32.88% in IIP (earlier eight, 40.27%)'),
        ('IIP का आधार वर्ष 2011-12 है, जिसे मासिक रूप से NSO जारी करता है।', 'IIP का आधार वर्ष 1 जून 2026 से 2022-23 है (पहले 2011-12); इसे हर महीने NSO जारी करता है।', 'The base year of the IIP is 2022-23 from 1 June 2026 (earlier 2011-12); NSO releases it every month.'),
    ],
    '2026-11-22': [
        ('पारंपरिक आठ प्रमुख उद्योग — कोयला, कच्चा तेल, प्राकृतिक गैस, रिफाइनरी उत्पाद, उर्वरक, इस्पात, सीमेंट, बिजली', 'कोर उद्योग अब नौ — कोयला, कच्चा तेल, प्राकृतिक गैस, रिफाइनरी उत्पाद, उर्वरक, इस्पात, सीमेंट, बिजली और लौह अयस्क (नया)', 'Core industries, now nine — coal, crude oil, natural gas, refinery products, fertilisers, steel, cement, electricity and iron ore (new)'),
    ],
}
IIP_Q = 'IIP (औद्योगिक उत्पादन सूचकांक) का आधार वर्ष क्या है?'


def key(s):  # app/lib/content/feeds.dart का feedHash
    h = 0x811c9dc5
    for i in range(0, len(b := re.sub(r'\s+', ' ', s).strip().encode('utf-16-le')), 2):
        h = ((h ^ (b[i] | b[i + 1] << 8)) * 16777619) & 0xFFFFFFFF
    d = ''
    while h:
        h, r = divmod(h, 36)
        d = '0123456789abcdefghijklmnopqrstuvwxyz'[r] + d
    return d or '0'


for issue, rows in FIX.items():
    p = OLD / f'{issue}.json.gz'
    if not p.exists():
        continue
    j = json.loads(gzip.decompress(p.read_bytes()))
    m, n = {a: b for a, b, _ in rows}, 0

    def walk(v):
        global n
        if isinstance(v, str):
            n += v in m
            return m.get(v, v)
        return [walk(x) for x in v] if isinstance(v, list) else {k: walk(x) for k, x in v.items()} if isinstance(v, dict) else v

    j['cards'], j['practice'] = walk(j['cards']), walk(j['practice'])
    for q in j['practice']['mcq']:
        if q[0] == IIP_Q and '2022-23' not in q[1]:
            q[1], q[2] = ['2011-12', '2022-23', '2017-18', '2004-05'], 1
    for a, b, en in rows:
        if j['dict'].pop(key(a), None) is not None or n:
            j['dict'][key(b)] = en
    if n:
        p.write_bytes(gzip.compress(json.dumps(j, ensure_ascii=False, separators=(',', ':')).encode(), 9, mtime=0))
    print(issue, 'बदली पंक्तियाँ', n)
