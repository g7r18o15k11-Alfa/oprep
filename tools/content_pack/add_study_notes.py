#!/usr/bin/env python3
"""QA से पास स्टडी नोट्स (exam_packs/study_notes) को ऐप के टॉपिकों में text नोट बनाकर रखता है। जहाँ NCERT नोट है वहाँ भी (छात्र को दोनों बटन मिलते हैं)।

content/fixes/study_notes_map.json  {exam: {पैक-टॉपिक: [[json-पथ, टॉपिक-कोड], …]}}   (कई कोड = एक नोट के भाग)
चलाना: python3 -I tools/content_pack/add_study_notes.py <study_notes/2026-12-24> [<2026-12-25_सुधार> [<study_notes_en>]]   (दोबारा चलाने पर 0 बदलाव)
दूसरा फ़ोल्डर: सुधरे नोट (json/), जो पहले वाले की जगह लेते हैं। तीसरा: वही नोट अंग्रेज़ी में, उसी ढाँचे में।
ऐप में केवल पढ़ने का पाठ जाता है: अनुमान, भार, परत और कोड नहीं। पहले से बने नोट को नहीं छूता।
"""
import collections, gzip, io, json, os, re, sys

sys.dont_write_bytecode = True
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clean_text import clean  # noqa: E402

CONTENT = os.path.join(ROOT, 'app', 'assets', 'content')
SRC = 'ALFA स्टडी नोट्स 2026-12-24'
SRC_READY = 'ALFA स्टडी नोट्स 2026-12-25'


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


def ready(exam, nodes, trend):
    """content/exam_notes/<exam>.json.gz = {टॉपिक: {md, [md_en]}}: हिंदी QA से पास, बने-बनाए नोट (26 दिसं 2026 से)।
    पहली पंक्ति की गिनती "एग्ज़ाम ट्रेंड एंड एनालिसिस" पन्ने से मिले: गिनती वहीं दिखती है, इसलिए यहाँ से हटती है।"""
    p, c = os.path.join(ROOT, 'content', 'exam_notes', f'{exam}.json.gz'), collections.Counter()
    for tid, n in (read(p) if os.path.exists(p) else {}).items():
        out = os.path.join(CONTENT, exam, 'notes', f'{tid}.json.gz')
        if os.path.exists(out) and read(out).get('source') != SRC_READY:
            raise SystemExit(f'{exam}/{tid}: नोट पहले से है')
        md = re.sub(r'^> \*\*[^*\n]+ में अब तक: \d+ प्रश्न\*\* \([^)]*\)। (वर्ष वाली)', r'> \1', n['md'], flags=re.M)
        if sum(trend[tid]['n']):
            md = re.sub(r'^> \*\*[^*\n]+सीधे नहीं पूछा गया।\*\*[^\n]*\n\n?', '', md, flags=re.M)
        new = {'topic': tid, 'title': nodes[tid]['hi'], 'kind': 'alfa', 'source': SRC_READY, 'md': md}
        if n.get('md_en'):
            en = n['md_en']
            if sum(trend[tid]['n']):
                en = re.sub(r'^> \*\*Not asked directly[^*\n]*\*\*[^\n]*\n\n?', '', en, flags=re.M)
            new.update(md_en=en, title_en=nodes[tid]['en'])
        c['तैयार नोट'] += 1
        c['बदले'] += write(out, new)
        nodes[tid]['notes'] = True
    return c


def main(src, fixed='', english=''):
    plan = json.load(open(os.path.join(ROOT, 'content', 'fixes', 'study_notes_map.json'), encoding='utf-8'))
    cache = {}

    def topic(path, code, en=False):
        if (path, en) not in cache:
            name = os.path.basename(path)
            where = [os.path.join(english, path.split('/')[0], name)] if en else [os.path.join(fixed, 'json', name), os.path.join(src, path)]
            p = next((p for p in where if os.path.isfile(p)), None)
            if en and not p:  # हिंदी-विषय के नोट हिंदी में ही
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
            if os.path.exists(p) and read(p).get('source') != SRC:
                raise SystemExit(f'{exam}/{tid}: नोट पहले से है')
            new = {'topic': tid, 'title': t['hi'], 'kind': 'alfa', 'source': SRC, 'md': build(t['hi'], parts)}
            if english and all(topic(*x, True) for x in parts):
                c['English'] += 1
                new.update(md_en=build(t['en'], parts, True), title_en=t['en'])
            c['नोट'] += 1
            c['बदले'] += write(p, new)
            t['notes'] = True
        for tid, t in nodes.items():  # नक़्शे से हटाया गया नोट (दूसरे टॉपिक का पाठ) पैक से भी हटे
            p = os.path.join(CONTENT, exam, 'notes', f'{tid}.json.gz')
            if tid not in tops and os.path.exists(p) and read(p).get('source') == SRC:
                os.remove(p)
                t['notes'] = False
                c['हटे'] += 1
        c += ready(exam, nodes, read(os.path.join(ROOT, 'app', 'assets', 'guru', 'topics', f'{exam}.json.gz'))['topics'])
        man['counts']['notes'] = sum(1 for t in nodes.values() if t.get('notes'))
        c['manifest'] = write(mp, man)
        print(exam, dict(c), man['counts'])


if __name__ == '__main__':
    main(*sys.argv[1:4])
