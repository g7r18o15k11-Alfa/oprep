#!/usr/bin/env python3
"""QA से पास पंक्ति-सुधार, तय जगह पर: content/fixes/placed_*.json

notes: [परीक्षा, टॉपिक, खाना (md/md_en), पूरी पुरानी पंक्ति, पूरी नई पंक्ति]
cells: [id, खाना, पूरा पुराना पाठ, पूरा नया पाठ]  वन-लाइनर या प्रश्न
parts: [id का अंतिम भाग, खाना, पुराना टुकड़ा, नया टुकड़ा, 'नोट' (हो तो नोट में भी)]  वही प्रश्न जिस परीक्षा या मॉक में हो
texts: [पूरी पुरानी व्याख्या, नई]  x और xe में, सिपाही छोड़ हर परीक्षा में (दूसरी परीक्षा का हवाला)
drop_years: {"परीक्षा|टॉपिक": [वर्ष, …]}  नोट से ऐसे पूछे-वर्ष हटें जिस वर्ष का उस परीक्षा का पेपर हमारे पास नहीं
asked: {"परीक्षा|टॉपिक": [[हिंदी तथ्य, English या null], …]}  नोट के अंत में "पिछले प्रश्नों से निकले तथ्य" (जिस नोट में आधे से ज़्यादा पूछे गए उत्तर नहीं थे)
append: {"परीक्षा|टॉपिक": [हिंदी खंड, English खंड]}  नोट के अंत में पूरे खंड; asked वाला खंड इनसे बदल जाता है
full: {"परीक्षा|टॉपिक": [md, md_en]}  पूरा नोट (पुराना बहुत पतला था)
नोट के सिरे की "अब तक: N प्रश्न" पंक्ति से गिनती हटती है, वर्ष रहते हैं: गिनती केवल विश्लेषण पन्ना दिखाए (वहाँ छँटे पेपर हैं, इसलिए दो संख्याएँ टकराती थीं)।
उत्तर की कुंजी कभी नहीं छूता। दोबारा चलाने पर 0 बदलाव; न मिली पंक्ति छपती है।
python3 -I tools/content_pack/fix_lines.py                        सुधार लगाओ
python3 -I tools/content_pack/fix_lines.py --take <नाम> <TSV> …    TSV से content/fixes/placed_<नाम>.json
"""
import collections, csv, glob, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, ROOT, read, write  # noqa: E402


HEAD = [('md', re.compile(r'^> \*\*(.+?) (?:में अब तक|के हमारे जाँचे पेपरों में): \d+ प्रश्न\*\* \(', re.M), r'> **\1 में पूछे जाने के वर्ष:** ('),
        ('md_en', re.compile(r'^> \*\*(?:Asked in (.+?) so far|In the (.+?) papers we checked): \d+ questions?\*\* \(', re.M), lambda m: f'> **Years asked in {m[1] or m[2]}:** ('),
        # "वर्ष:** (2018, 2019)" की जगह "वर्ष:** 2018, 2019"
        ('md', re.compile(r'^(> \*\*.+? में पूछे जाने के वर्ष:\*\*) \(([^()\n]+)\)।?', re.M), r'\1 \2।'),
        ('md_en', re.compile(r'^(> \*\*Years asked in .+?:\*\*) \(([^()\n]+)\)\.?', re.M), r'\1 \2.')]
ASKED = {'md': 'पिछले प्रश्नों से निकले तथ्य', 'md_en': 'Facts from past questions'}


# व्याख्या के अंत में दूसरी परीक्षा का पूछा-वर्ष ("कथन 2 सही है: … (वन 2020, अग्नि 2022)"): इस परीक्षा में बेमतलब, इसलिए हटे।
# घटना का अपना वर्ष ("मंगलयान (2013)", "92वें संशोधन (2003)") रहता है: अकेला वर्ष केवल "कथन …" और छोटी "क: ख" पंक्ति से हटता है।
_Y, _T = r'20[0-2]\d', r'(?:वन|मद्य|अग्नि|होमगार्ड|मुख्य|प्रारंभिक|उत्पाद|चालक)'
_END = r'(?=[।;.]?["\s]*(?:\n|$))'
YEARS = [(re.compile(rf'[ \t]*\((?:{_T} )?{_Y}(?:, (?:{_T} )?{_Y})+\){_END}|[ \t]*\({_T} {_Y}\){_END}'), ''),
         (re.compile(rf'(?m)^("?(?:कथन|Statement) .*?)[ \t]*\({_Y}\)(?=[।.;]?"?[ \t]*$)'), r'\1'),
         (re.compile(rf'(?m)^(.*\(\d{{1,4}}\))[ \t]*\({_Y}\)(?=[।.;]?"?[ \t]*$)'), r'\1'),
         (re.compile(rf'(?m)^(?!"?(?:क्रम|सही|Sequence|Correct|आदित्य|Aditya|मंगल|Mangal|महाबोधि|Mahabodhi|झारखंड|Jharkhand|राजकीय|राज्य|State|विक्रमशिला|Vikramshila|घोड़ा|Ghora|इसरो|ISRO|ऑपरेशन|Operation))([^:\n]{{1,48}}: [^:\n]{{1,90}}?)[ \t]*\({_Y}\)(?=[।.;]?"?[ \t]*$)'), r'\1')]


def cut_asked(md, title):
    return re.split(rf'\n+## \d+\. {title}\n(?![\s\S]*\n## )', md)[0].rstrip()  # केवल आख़िरी खंड: दो नोटों में इसी नाम का खंड शुरू में भी है


def add_asked(md, title, lines):
    md = cut_asked(md, title)
    n = max([int(x) for x in re.findall(r'^## (\d+)\.', md, re.M)] or [0]) + 1
    return f'{md}\n\n## {n}. {title}\n\n' + '\n'.join('- ' + x for x in lines) + '\n'


def take(name, files):
    out = {'notes': [], 'cells': [], 'parts': []}
    for f in files:
        with open(f, encoding='utf-8') as h:
            rows = [r for r in csv.reader(h, delimiter='\t', quoting=csv.QUOTE_NONE) if any(r)][1:]
        for r in rows:
            r = [x.rstrip('\r') for x in r]
            if r[0].startswith('*'):
                out['parts'].append([r[0][1:], *r[1:3], r[3] if len(r) > 3 else ''])
            elif r[1].startswith(r[0] + '-') and r[2] not in ('md', 'md_en'):
                out['cells'].append(r[1:5])
            else:
                assert r[2] in ('md', 'md_en') and len(r) == 5, r
                out['notes'].append(r)
    with open(f'{ROOT}/content/fixes/placed_{name}.json', 'w', encoding='utf-8') as h:
        json.dump(out, h, ensure_ascii=False, indent=1)
    print(name, {k: len(v) for k, v in out.items()})


def main():
    if '--take' in sys.argv:
        i = sys.argv.index('--take')
        return take(sys.argv[i + 1], sys.argv[i + 2:])
    notes, cells, parts, texts, asked, gone, more, full, c, left = collections.defaultdict(list), collections.defaultdict(list), [], {}, {}, {}, {}, {}, collections.Counter(), []
    for f in sorted(glob.glob(f'{ROOT}/content/fixes/placed_*.json')):
        d = json.load(open(f, encoding='utf-8'))
        for ex, t, k, a, b in d.get('notes', ()):
            notes[ex, t].append((k, a, b))
        for i, k, a, b in d.get('cells', ()):
            cells[i].append((k, a, b))
        parts += [(r, collections.Counter()) for r in d.get('parts', ())]
        texts.update(map(tuple, d.get('texts', ())))
        asked.update(d.get('asked', {}))
        gone.update(d.get('drop_years', {}))
        more.update(d.get('append', {}))
        full.update(d.get('full', {}))
    for (ex, t), rows in sorted(notes.items()):
        p = f'{PACK}/{ex}/notes/{t}.json.gz'
        n = read(p)
        was = json.dumps(n)
        for k, a, b in rows:
            v = (n.get(k) or '').split('\n')
            if '\n' in b and f'\n{b}\n' in '\n'.join(['', *v, '']):  # पंक्ति के नीचे नई पंक्ति: पहले से लगी है
                continue
            if a in v and a != b:
                n[k] = '\n'.join(b if x == a else x for x in v)
                c['नोट की पंक्ति'] += 1
            elif b not in v:
                left.append((ex, t, k, a[:90]))
        if json.dumps(n) != was:
            write(p, n)
    for p in sorted(glob.glob(f'{PACK}/*/notes/*.json.gz')):
        n, t = read(p), p.split('/')
        was = json.dumps(n)
        if f"{t[-3]}|{t[-1][:-8]}" in full:
            n['md'], n['md_en'] = full[f"{t[-3]}|{t[-1][:-8]}"]
        for k, a, b in HEAD:
            if n.get(k):
                n[k], m = a.subn(b, n[k])
                c['गिनती हटी'] += m
        for y in gone.get(f"{t[-3]}|{t[-1][:-8]}", ()):
            for k in ('md', 'md_en'):
                n[k] = re.sub(rf' \({y}\)|(?<=\d\d\d\d), {y}(?=[,)।.])|(?<=\(){y}, ', '', n[k])
        for x, k in enumerate(('md', 'md_en')):
            add = more.get(f"{t[-3]}|{t[-1][:-8]}")
            if add and n.get(k):  # पूरे खंड (पूछे तथ्य + और ज़रूरी तथ्य); ऊपर वाला "पूछे तथ्य" इन्हीं में है
                if not n[k].rstrip().endswith(add[x].rstrip()):
                    n[k] = cut_asked(n[k], ASKED[k]) + '\n\n' + add[x].strip() + '\n'
                    c['जोड़े खंड'] += 1
                continue
            rows = [r[x] for r in asked.get(f"{t[-3]}|{t[-1][:-8]}", ()) if r[x]]
            if rows and n.get(k):
                n[k] = add_asked(n[k], ASKED[k], rows)
                c['पूछे तथ्य'] += len(rows)
        if json.dumps(n) != was:
            write(p, n)
        for r, m in parts:  # टूटे शब्द नोट में भी
            if len(r) > 4:
                was = json.dumps(n)
                for k in ('md', 'title'):
                    if r[2] in (n.get(k) or ''):
                        n[k] = n[k].replace(r[2], r[3])
                        m['मिला'] += 1
                if json.dumps(n) != was:
                    write(p, n)
    met = set()
    for p in sorted(glob.glob(f'{PACK}/*/ol/*.json.gz') + glob.glob(f'{PACK}/*/q/*/*.json.gz') + glob.glob(f'{PACK}/*/mocks/*.json.gz')):
        if p.endswith('index.json.gz'):
            continue
        d, hit, own = read(p), 0, f'{PACK}/sipahi/' in p
        for q in d['questions'] if isinstance(d, dict) else d:
            for k, a, b in cells.get(q['id'], ()):
                if q.get(k) in (a, b):
                    met.add((q['id'], k, str(b)))
                    hit += q[k] != b
                    q[k] = b
            for k in ('x', 'xe') if not own else ():
                if any(q.get(k) == r[2] for r in cells.get(q['id'], ()) if r[0] == k):
                    continue  # यह पाठ QA से पास है: घटना का वर्ष इसमें रहे
                v = texts.get(q.get(k), q.get(k)) or ''
                for a, b in YEARS:
                    v = a.sub(b, v)
                if v != (q.get(k) or ''):
                    q[k] = v
                    hit += 1
                    c['व्याख्या'] += 1
            for (end, k, a, b, *_), n in parts:
                if q['id'].endswith(end) and q.get(k):
                    v = q[k] if isinstance(q[k], list) else [q[k]]
                    new = [x if b and b in x and a in b else x.replace(a, b) for x in v]
                    n['मिला'] += new != v or (bool(b) and any(b in x for x in v))
                    if new != v:
                        q[k] = new if isinstance(q[k], list) else new[0]
                        hit += 1
        if hit:
            write(p, d)
            c['वन-लाइनर/प्रश्न'] += hit
    left += [(i, k, a[:90]) for i, rows in cells.items() for k, a, b in rows if (i, k, str(b)) not in met]
    print('पंक्ति-सुधार:', dict(c), '| नहीं मिले:', len(left), '| टुकड़े जो कहीं नहीं दिखे:', [r[:3] for r, n in parts if r[3] and not n['मिला']])
    for x in left[:20]:
        print('  ', *x)


if __name__ == '__main__':
    main()
