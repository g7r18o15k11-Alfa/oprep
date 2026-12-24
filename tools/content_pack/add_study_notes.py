#!/usr/bin/env python3
"""QA से पास स्टडी नोट्स (exam_packs/study_notes) को ऐप के उन टॉपिकों में text नोट बनाकर रखता है जिनमें कोई नोट नहीं।

content/fixes/study_notes_map.json  {exam: {पैक-टॉपिक: [[json-पथ, टॉपिक-कोड], …]}}   (कई कोड = एक नोट के भाग)
चलाना: python3 -I tools/content_pack/add_study_notes.py <study_notes/2026-12-24> [<2026-12-25_सुधार> [<study_notes_en>]]   (दोबारा चलाने पर 0 बदलाव)
दूसरा फ़ोल्डर: सुधरे नोट (json/, json_en/), जो पहले वाले की जगह लेते हैं। तीसरा: वही नोट अंग्रेज़ी में, उसी ढाँचे में।
ऐप में केवल पढ़ने का पाठ जाता है: अनुमान, भार, परत और कोड नहीं। पहले से बने नोट को नहीं छूता।
"""
import collections, gzip, io, json, os, re, sys

sys.dont_write_bytecode = True
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clean_text import clean  # noqa: E402

CONTENT = os.path.join(ROOT, 'app', 'assets', 'content')
SRC = 'ALFA स्टडी नोट्स 2026-12-24'


NO_EN = ('ALFA_SSC-GD_',)  # हिंदी नोट नए विश्लेषण से दोबारा बने, अनुवाद बाकी: मेल न खाती English नहीं दिखानी


def read(p):
    with gzip.open(p, 'rt', encoding='utf-8') as f:
        return json.load(f)


def write(p, d):
    buf = io.BytesIO()
    with gzip.GzipFile(filename='', fileobj=buf, mode='wb', compresslevel=9, mtime=0) as g:
        g.write(json.dumps(d, ensure_ascii=False, separators=(',', ':')).encode('utf-8'))
    if os.path.exists(p) and open(p, 'rb').read() == buf.getvalue():
        return 0
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, 'wb') as f:
        f.write(buf.getvalue())
    return 1


def one(s):
    return re.sub(r'\s*\n\s*', ' ', clean(s)).strip()


def years(it):
    ys = sorted(set(it.get('yrs') or []))
    return f" ({', '.join(map(str, ys))})" if ys else ''


def md_of(topic, level='##', first=1):
    """एक टॉपिक → (markdown, अगला खंड-क्रम)"""
    out, n = [], first
    if topic.get('intro'):
        out += [one(topic['intro']), '']
    for s in topic['sections']:
        m = re.match(r'\d+(?:\.\d+)*[.)]?\s+(.*)$', s['h'])
        out += [f"{level} {n}. {one(m.group(1) if m else s['h'])}", '']
        n += 1
        for b in s['blocks']:
            if b['t'] == 'bullets':
                out += ['- ' + one(it['text']) + ('' if any(str(y) in it['text'] for y in it.get('yrs') or []) else years(it)) for it in b['items']]
            elif b['t'] == 'table':
                rows = [[one(c).replace('|', '/') for c in r['cells']] for r in b['rows']]
                w = max(len(b['cols']), *(len(r) for r in rows))
                pad = lambda r: '| ' + ' | '.join(r + [''] * (w - len(r))) + ' |'  # noqa: E731
                out += [pad([one(c).replace('|', '/') for c in b['cols']]), '|' + '---|' * w, *map(pad, rows)]
            elif b['t'] == 'box':
                out += [f"> **{one(b['title'])}**", *('> - ' + one(i) for i in b['items'])]
            elif b['t'] == 'note':
                if not re.search('पूरी सूची में कुल|in the full list', b['text']):  # छपी पुस्तिका की टिप्पणी
                    out += [one(b['text'])]
            else:
                raise SystemExit(f"अनजान खंड {b['t']}")
            out.append('')
    return '\n'.join(out).strip() + '\n', n


def main(src, fixed='', english=''):
    plan = json.load(open(os.path.join(ROOT, 'content', 'fixes', 'study_notes_map.json'), encoding='utf-8'))
    cache = {}

    def topic(path, code, en=False):
        if (path, en) not in cache:
            name = os.path.basename(path)
            where = [os.path.join(fixed, 'json_en' if en else 'json', name),
                     os.path.join(english, path.split('/')[0], name) if en else os.path.join(src, path)]
            p = None if en and name.startswith(NO_EN) else next((p for p in where if os.path.isfile(p)), None)
            if en and not p:  # हिंदी-विषय, या अनुवाद बाकी
                return None
            d = json.load(open(p, encoding='utf-8'))
            cache[path, en] = {t['key']: t for b in d['blocks'] for t in b.get('topics') or []}
        return cache[path, en][code]

    def build(title, parts, en=False):
        md = [f'# {title}\n']
        for path, code in parts:
            tp = topic(path, code, en)
            if len(parts) > 1:
                name = one(tp['title'])
                md.append(f"## {name if len(name) <= 45 else name.split(':')[0]}\n")
            md.append(md_of(tp, '###' if len(parts) > 1 else '##')[0])
        return '\n'.join(md)

    for exam, tops in plan.items():
        mp, c = os.path.join(CONTENT, exam, 'manifest.json.gz'), collections.Counter()
        man = read(mp)
        nodes = {t['id']: t for s in man['subjects'] for ch in s['chapters'] for t in ch['topics']}
        for tid, parts in tops.items():
            t = nodes[tid]
            p = os.path.join(CONTENT, exam, 'notes', f'{tid}.json.gz')
            if (os.path.exists(p) and read(p).get('source') != SRC) or t.get('nk'):
                raise SystemExit(f'{exam}/{tid}: नोट पहले से है')
            new = {'topic': tid, 'title': t['hi'], 'kind': 'alfa', 'source': SRC, 'md': build(t['hi'], parts)}
            if english and all(topic(*x, True) for x in parts):
                c['English'] += 1
                new.update(md_en=build(t['en'], parts, True), title_en=t['en'])
            c['नोट'] += 1
            c['बदले'] += write(p, new)
            t['notes'] = True
        man['counts']['notes'] = sum(1 for t in nodes.values() if t.get('notes'))
        c['manifest'] = write(mp, man)
        print(exam, dict(c), man['counts'])


if __name__ == '__main__':
    main(*sys.argv[1:4])
