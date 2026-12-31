"""मास्टर बैंक की APK वाली सूची में नई परीक्षा (BPSC LDC, NTPC CBT-2, RPF, ALP): पैक दोबारा बनाए बिना registry, exams/<id> और catalog के sha।

चलाना: python3 tools/master_pack/add_exam_profile.py   (दोबारा चलाने पर वही फ़ाइलें)
अगला पूरा पैक registry.py से बनेगा, तब यह अपने-आप उसमें होगा।
"""
import glob, gzip, hashlib, io, json, os, sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from registry import EXAMS  # noqa: E402

A = os.path.join(HERE, '..', '..', 'app', 'assets', 'master')
NEW = ('bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court', 'vidhan_parishad', 'patna_high_court', 'bihar_fireman_homeguard', 'bssc_office_attendant', 'bssc_field_assistant', 'bssc_ldc_welfare', 'ntpc_cbt2', 'rpf', 'alp', 'upsc_prelims')
AFTER = {'bpsc_ldc': 'bpsc', 'bpsc_aedo': 'bpsc_ldc', 'bihar_civil_court': 'bpsc_aedo', 'vidhan_parishad': 'bihar_civil_court', 'patna_high_court': 'vidhan_parishad', 'bihar_fireman_homeguard': 'patna_high_court',
         'bssc_office_attendant': 'bihar_fireman_homeguard', 'bssc_field_assistant': 'bssc_office_attendant', 'bssc_ldc_welfare': 'bssc_field_assistant', 'upsc_prelims': 'upsc_cse', 'ntpc_cbt2': 'ntpc', 'rpf': 'ntpc_cbt2', 'alp': 'rpf'}


def read(p):
    with gzip.open(f'{A}/{p}') as f:
        return json.load(f)


def write(p, j):
    buf = io.BytesIO()
    with gzip.GzipFile(filename='', fileobj=buf, mode='wb', compresslevel=9, mtime=0) as g:
        g.write(json.dumps(j, ensure_ascii=False, separators=(',', ':')).encode())
    with open(f'{A}/{p}', 'wb') as f:
        f.write(buf.getvalue())
    return {'bytes': len(buf.getvalue()), 'sha256': hashlib.sha256(buf.getvalue()).hexdigest()}


reg = read('registry.json.gz')
reg['exams'] = [e for e in reg['exams'] if e['id'] not in NEW]
unit = {}  # उप-टॉपिक → [प्रश्न, तथ्य]: वही गिनती जो बाक़ी परीक्षाओं की प्रोफ़ाइल में
for p in sorted(glob.glob(f'{A}/exams/*.json.gz')):
    if os.path.basename(p).split('.')[0] not in NEW:
        for c, v in read('exams/' + os.path.basename(p))['u'].items():
            unit[c] = [max(unit.get(c, (0, 0))[0], v[0]), max(unit.get(c, (0, 0))[1], v[2])]
sha = {}
for x in NEW:
    e = next(e for e in EXAMS if e['id'] == x)
    u = {c: [q, 0, f, 0, 0, 0] for c, (q, f) in sorted(unit.items()) if c.split('-')[0] in e['subjects']}
    tot = {s: [sum(v[i] for c, v in u.items() if c.startswith(s + '-')) for i in range(4)] for s in e['subjects']}
    sha[f'exams/{x}.json.gz'] = write(f'exams/{x}.json.gz', {'id': x, 'v': reg['v'], 'langs': ['hi', 'en'], 'basis': 'syllabus', 'subjects': e['subjects'], 'sum': tot, 'u': u,
                                                              'lang': {}, 'pyq_total': 0, 'recent_from': 2022, 'papers': 0})
    at = next(i for i, y in enumerate(reg['exams']) if y['id'] == AFTER[x]) + 1
    reg['exams'].insert(at, {'id': x, 'hi': e['hi'], 'en': e['en'], 'group': e['group'], 'langs': ['hi', 'en'], 'subjects': e['subjects'],
                                            'counts': {'q': sum(v[0] for v in tot.values()), 'own': 0, 'f': sum(v[2] for v in tot.values()), 'sub': len(u), 'pyq_freq': 0, 'papers': 0}, 'note_hi': e['note_hi']})
sha['registry.json.gz'] = write('registry.json.gz', reg)
for name in ('catalog.json', 'starter.json'):
    with open(f'{A}/{name}', encoding='utf-8') as f:
        raw = f.read()
    j = json.loads(raw)
    if name == 'catalog.json':
        j['files'].update(sha)
    else:
        j['files'] += [p for p in sorted(sha) if p not in j['files']]
    with open(f'{A}/{name}', 'w', encoding='utf-8') as f:
        json.dump(j, f, ensure_ascii=False, **({'indent': 1} if raw.startswith('{\n') else {'separators': (',', ':')}))
print({e['id']: e['counts'] for e in reg['exams'] if e['id'] in (*NEW, 'bpsc', 'ntpc', 'agniveer')})
