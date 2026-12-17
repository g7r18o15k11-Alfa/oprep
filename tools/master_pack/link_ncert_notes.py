#!/usr/bin/env python3
"""NCERT मास्टर नोट्स को ऐप-पैक के लिए जोड़ना (दोबारा चलाने लायक, idempotent)।

उपयोग:  python3 tools/master_pack/link_ncert_notes.py [स्रोत-फ़ोल्डर]
स्रोत = <स्रोत>/<विषय>/<कोड>.note.md  (डिफ़ॉल्ट /mnt/project-files/ncert_notes/oprep_text)
लिखता है: content/master_notes/ncert/<कोड>.md — शीर्षक पर क्रम-संख्या "अध्याय.टॉपिक" (जैसे 1.2),
जो tree.json.gz के क्रम (विषय › अध्याय › टॉपिक) से निकलती है; नया नोट आने पर दोबारा चलाएँ, संख्या अपने-आप।
फिर build.py चलाएँ (वह इन्हें notes/ncert/ में पैक करता है)।
"""
import glob, gzip, json, os, re, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
SRC = sys.argv[1] if len(sys.argv) > 1 else '/mnt/project-files/ncert_notes/oprep_text'
SRC_EN = sys.argv[2] if len(sys.argv) > 2 else SRC + '_en'  # <विषय>/<कोड>.note.en.md (न हो तो उस नोट का अंग्रेज़ी खाना ख़ाली)
OUT = f'{ROOT}/content/master_notes/ncert'
OUT_EN = f'{ROOT}/content/master_notes/ncert_en'
tree = json.load(gzip.open(f'{ROOT}/app/assets/master/tree.json.gz'))

num = {}
for s in tree['subjects']:
    for ci, c in enumerate(s['chapters'], 1):
        for ti, t in enumerate(c['topics'], 1):
            num[t['code']] = f'{ci}.{ti}'

os.makedirs(OUT, exist_ok=True)
os.makedirs(OUT_EN, exist_ok=True)
done, unknown = [], []
for p in sorted(glob.glob(f'{SRC}/*/*.note.md')):
    code = os.path.basename(p).split('.')[0]
    if code not in num:
        unknown.append(code)
        continue
    md = open(p, encoding='utf-8').read().replace('\r', '')
    m = re.match(r'#\s+(.+)', md)
    if not m:
        unknown.append(code + ' (शीर्षक नहीं)')
        continue
    title = re.sub(r'^\d+\.\d+\s+', '', m[1])
    md = f'# {num[code]} {title}' + md[m.end():]
    open(f'{OUT}/{code}.md', 'w', encoding='utf-8').write(md)
    done.append(code)
en = 0
for p in sorted(glob.glob(f'{SRC_EN}/*/*.note.en.md')):
    code = os.path.basename(p).split('.')[0]
    if code not in num:
        continue
    md = open(p, encoding='utf-8').read().replace('\r', '')
    m = re.match(r'#\s+(.+)', md)
    if not m:
        continue
    open(f'{OUT_EN}/{code}.md', 'w', encoding='utf-8').write(f'# {num[code]} ' + re.sub(r'^\d+\.\d+\s+', '', m[1]) + md[m.end():])
    en += 1
print(f'अंग्रेज़ी जुड़े: {en}')
print(f'जुड़े: {len(done)} · पेड़ में नहीं/शीर्षक-रहित: {unknown}')
