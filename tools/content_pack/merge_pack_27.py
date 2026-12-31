#!/usr/bin/env python3
"""QA से पास सामग्री (27 दिसं 2026) एक जगह: हिंदी + English + पंक्ति-सुधार, add_exam.py के पढ़ने लायक।

missing_topics_26dec/{bpsc_aedo,bihar_civil_court} और English_27dec → missing_topics_26dec/ऐप_के_लिए_27dec/<परीक्षा>/{notes,ol,mcq}.json
bpsc_ldc: केवल ol.json (ऐप_तारा_सुधार.json: वर्ष, नई पंक्तियाँ, हटाई पंक्ति) और content/fixes/placed_zz_2026-12-27.json (LDC और बाकी परीक्षाओं की नोट-पंक्तियाँ)।
मूल QA-पास फ़ोल्डर नहीं बदलते। जिस English नोट में ⟦id⟧ बचा हो वह खाली रहता है।   python3 -I tools/content_pack/merge_pack_27.py
"""
import collections, csv, json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import ROOT  # noqa: E402

D = '/mnt/project-files/exam_packs/missing_topics_26dec'
OUT = f'{D}/ऐप_के_लिए_27dec'
# QA की शर्त: "जोग सबसे ऊँचा जलप्रपात" भी ग़लत कथन है (कुंचिकल ऊँचा है), यानी दो सही उत्तर
DROP = {'bcc-x-q-aud21-107'}


def load(p):
    return json.load(open(f'{D}/{p}', encoding='utf-8'))


def tsv(p):
    return list(csv.reader(open(f'{D}/{p}', encoding='utf-8'), delimiter='\t', quoting=csv.QUOTE_NONE))[1:]


def save(ex, name, j):
    os.makedirs(f'{OUT}/{ex}', exist_ok=True)
    with open(f'{OUT}/{ex}/{name}.json', 'w', encoding='utf-8') as f:
        json.dump(j, f, ensure_ascii=False, indent=0)


def new_exam(ex):
    notes, ol, mcq, en = load(f'{ex}/notes.json'), load(f'{ex}/ol.json'), load(f'{ex}/mcq.json'), load(f'English_27dec/{ex}_en.json')
    c = collections.Counter()
    for e, t, a, b in tsv('English_27dec/हिंदी_पंक्ति_सुधार.tsv'):
        if e == ex:
            v = notes[t]['md'].split('\n')
            assert v.count(a) == 1, (ex, t, a[:60])
            notes[t]['md'] = notes[t]['md'].replace(a, b)
            c['हिंदी पंक्ति'] += 1
    for t, md in en['notes_md_en'].items():
        notes[t]['md_en'] = md
    if ex == 'bpsc_aedo':  # एक ही तथ्य दो वर्तनी में: "भीमबाँध" वाला रहे (English में एक ही पंक्ति है)
        n = notes['mb-bhr-geo-04']
        n['md'] = n['md'].replace('- भीमबंध वन्यजीव अभयारण्य बिहार के मुंगेर जिले में स्थित है।\n', '')
        ol = [r for r in ol if r['x'] != 'भीमबंध वन्यजीव अभयारण्य बिहार के मुंगेर जिले में स्थित है।']
    for t, n in notes.items():
        if '⟦' in (n.get('md_en') or ''):
            n['md_en'] = None
            c['English नोट बाकी'] += 1
        else:
            assert n['md'].count('\n') == n['md_en'].count('\n'), (ex, t)
    for r in ol:
        r['xe'] = r.get('xe') or en['ol'].get(r['id'])
        c['वन-लाइनर English बाकी'] += not r['xe']
    mcq = [r for r in mcq if r['id'] not in DROP]
    for r in mcq:
        e = en['mcq'].get(r['id'], {})
        if e.get('qe') and not r.get('qe'):
            assert len(e['oe']) == len(r['o']), r['id']
            r['qe'], r['oe'] = e['qe'], e['oe']
        r['xe'] = r.get('xe') or e.get('xe')
        c['प्रश्न English बाकी'] += not r.get('qe')
        c['व्याख्या English बाकी'] += not r.get('xe')
    for name, j in (('notes', notes), ('ol', ol), ('mcq', mcq)):
        assert '⟦' not in json.dumps(j, ensure_ascii=False), (ex, name)
        save(ex, name, j)
    print(ex, len(notes), len(ol), len(mcq), dict(c))


def ldc():
    fix, ol, rows = load('bpsc_ldc_aso/ऐप_तारा_सुधार.json'), load('bpsc_ldc_aso/ol.json'), []
    by = {r['id']: r for r in ol}
    for r in fix['ol_y']:
        assert by[r['id']]['y'] == r['old_y'], r['id']
        by[r['id']]['y'] = r['new_y']
    assert not {r['id'] for r in fix['ol_new']} & set(by) and set(fix['ol_drop']) <= set(by)
    ol = [r for r in ol if r['id'] not in fix['ol_drop']] + fix['ol_new']
    save('bpsc_ldc', 'ol', ol)
    for r in fix['note_lines']:
        assert r['op'] in ('replace', 'insert_after'), r['op']
        rows.append(['bpsc_ldc', r['topic'], r['field'], r['old'], r['new'] if r['op'] == 'replace' else r['old'] + '\n' + r['new']])
    rows += [['bpsc_ldc', t, 'md_en', a, b] for t, a, b in tsv('English_27dec/bpsc_ldc_नोट_en_पंक्तियाँ.tsv')]
    rows += [[r[k] for k in ('exam', 'topic', 'field', 'old_line', 'new_line')] for r in csv.DictReader(open(f'{D}/bihar_civil_court/दूसरी_परीक्षाओं_की_पंक्तियाँ.tsv', encoding='utf-8'), delimiter='\t', quoting=csv.QUOTE_NONE)]
    with open(f'{ROOT}/content/fixes/placed_zz_2026-12-27.json', 'w', encoding='utf-8') as f:
        json.dump({'notes': rows}, f, ensure_ascii=False, indent=1)
    print('bpsc_ldc वन-लाइनर', len(ol), 'नोट-पंक्तियाँ', len(rows))


if __name__ == '__main__':
    for x in ('bpsc_aedo', 'bihar_civil_court'):
        new_exam(x)
    ldc()
