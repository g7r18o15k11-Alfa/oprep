#!/usr/bin/env python3
"""सिपाही के 201 ALFA स्टडी नोट्स को मास्टर-बैंक के टॉपिक पन्नों से जोड़ना (दोबारा चलाने लायक)।

उपयोग:  python3 tools/master_pack/link_sipahi_notes.py <आउट-फ़ोल्डर> [--base-v mb12.2 --v mb12.3]
पढ़ता है: app/assets/master/tree.json.gz, app/assets/master/catalog.json,
          app/assets/content/sipahi/notes/*.json.gz (PDF से निकला text, जस का तस),
          content/sipahi/_topic_links/master_note_map.json (छूटे टॉपिकों की जोड़ियाँ)
लिखता है: <आउट>/tree.json.gz, <आउट>/notes/alfa/alfa-sipahi-<id>.json.gz (हर नोट), <आउट>/catalog.json (नया v + नई sha)।
बदलाव: (1) हर alfa कड़ी का शीर्षक "अध्याय.टॉपिक नाम" (जैसे "1.1 पाषाण काल…" = Drive के PDF की क्रम-संख्या),
        (2) map.json की अतिरिक्त कड़ियाँ, (3) हर नोट की 'codes' सूची नई कड़ियों से मेल खाती।
नोट का md और (हो तो) md_en ऐप के पैक से जस के तस।
"""
import gzip, hashlib, json, os, re, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
out = sys.argv[1]
V = sys.argv[sys.argv.index('--v') + 1] if '--v' in sys.argv else 'mb12.3'
ND = f'{ROOT}/app/assets/content/sipahi/notes'
tree = json.load(gzip.open(f'{ROOT}/app/assets/master/tree.json.gz'))
cat = json.load(open(f'{ROOT}/app/assets/master/catalog.json'))
extra = json.load(open(f'{ROOT}/content/sipahi/_topic_links/master_note_map.json'))
extra = {k: v for k, v in extra.items() if not k.startswith('_')}

notes = {}
for fn in sorted(os.listdir(ND)):
    j = json.loads(gzip.open(f'{ND}/{fn}').read())
    m = re.match(r'(.+)-(\d+)-(\d+)$', j['topic'])
    if not m:  # mb-eng-…: अंग्रेज़ी विषय के नोट मास्टर बैंक में नहीं हैं
        continue
    notes[j['topic']] = dict(j, num=f'{m[2]}.{m[3]}')

def nid(t): return f'alfa-sipahi-{t}'
def title(t): return f"{notes[t]['num']} {notes[t]['title']}"

topics = {}
for s in tree['subjects']:
    for c in s['chapters']:
        for tp in c['topics']:
            topics[tp['code']] = tp
linked = {}  # नोट -> codes
for code, tp in topics.items():
    nt = tp.setdefault('nt', [])
    for n in nt:
        if n['k'] == 'alfa':
            t = n['id'][len('alfa-sipahi-'):]
            n['title'] = title(t)
            linked.setdefault(t, []).append(code)
for code, ts in extra.items():
    assert code in topics, f'पेड़ में नहीं: {code}'
    for t in ts:
        assert t in notes, f'नोट नहीं: {t}'
        if any(n['id'] == nid(t) for n in topics[code]['nt']):
            continue
        topics[code]['nt'].append({'k': 'alfa', 'id': nid(t), 'title': title(t), 'l': 'hi'})
        linked.setdefault(t, []).append(code)

def gz(obj):
    return gzip.compress(json.dumps(obj, ensure_ascii=False, separators=(',', ':')).encode(), mtime=0)

files = {}
files['tree.json.gz'] = gz(tree)
for t, n in notes.items():
    if t not in linked:
        continue
    files[f'notes/alfa/{nid(t)}.json.gz'] = gz({'id': nid(t), 'kind': 'alfa', 'codes': sorted(linked[t]), 'title': title(t),
                                                 'lang': 'hi', 'source': n.get('source'), 'from': f'sipahi/notes/{t}', 'md': n['md'],
                                                 **({'md_en': n['md_en']} if n.get('md_en') else {})})
for p, b in files.items():
    os.makedirs(os.path.dirname(f'{out}/{p}') or out, exist_ok=True)
    open(f'{out}/{p}', 'wb').write(b)
    cat['files'][p] = {'bytes': len(b), 'sha256': hashlib.sha256(b).hexdigest()}
cat['v'] = V
pk = cat['packs']['notes']  # "पूरा विषय/नोट्स फ़ोन में" पैक की फ़ाइल-सूची: नई नोट-फ़ाइलें और बदली sha/bytes
for p in files:
    if p.startswith('notes/') and p not in pk['files']:
        pk['files'].append(p)
pk['bytes'] = sum(cat['files'][p]['bytes'] for p in pk['files'])
open(f'{out}/catalog.json', 'w', encoding='utf-8').write(json.dumps(cat, ensure_ascii=False, separators=(',', ':')))
n_top = sum(1 for tp in topics.values() if any(n['k'] == 'alfa' for n in tp['nt']))
print(f'v={V} · जुड़े नोट {len(linked)}/{len(notes)} · alfa वाले टॉपिक {n_top}/{len(topics)} · नई/बदली फ़ाइलें {len(files)}')
print('बिना कड़ी के नोट:', [t for t in notes if t not in linked])
