#!/usr/bin/env python3
"""अनुवाद की खेप (प्रश्न, तथ्य, वन-लाइनर, नोट्स) ऐप के पैक में लगाता है। हिंदी पाठ से मिलान (केवल अक्षर-अंक देखकर, ताकि
हाइफ़न, रिक्त स्थान या विराम की सफ़ाई से English न छूटे)। हिंदी सचमुच बदल चुकी हो तो English नहीं लगती।

स्रोत: /mnt/project-files/exam_oneliners/ol_en/ (OL_EN_DIR से बदलें), ढाँचा वहीं के README.md में। क्रम:
  1. round3_fix_hi_en.json (हिंदी + English), option_order_fix_extra.json, app_en_replace.jsonl, daroga_round3_fix.json, answers_sipahi_new_xe.jsonl
  2. ख़ाली खाने: app_todo_25dec/ और ntpc_gd_25dec/ (दौर 4), mcq_<exam>.jsonl, facts_en.jsonl, en.jsonl, notes_lines_en.jsonl
हर खाने की जाँच: विकल्प उतने ही हों, English में देवनागरी न बची हो (हिंदी-विषय छोड़कर), विकल्पों के अंक मिलें।
जो न मिले वह /tmp/apply_english_skip.json में, जिस हिंदी की English नहीं है वह /tmp/apply_english_todo.jsonl में।
पेपरों (mocks) की प्रति में भी वही जाता है। दोबारा चलाने पर 0 बदलाव। इसके बाद apply_fixes.py दोबारा चलाएँ।
python3 -I tools/content_pack/apply_english.py [--check]
"""
import collections, difflib, glob, gzip, io, json, os, re, sys, unicodedata

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import apply_fixes  # noqa: E402
import qlayout  # noqa: E402
from clean_text import clean, powers  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
PACK = os.path.join(ROOT, 'app', 'assets', 'content')
SRC = os.environ.get('OL_EN_DIR', '/mnt/project-files/exam_oneliners/ol_en')
DIGITS = str.maketrans('०१२३४५६७८९⁰¹²³⁴⁵⁶⁷⁸⁹₀₁₂₃₄₅₆₇₈₉', '012345678901234567890123456789')
TAIL = {'मद्य': 'Excise', 'वन': 'Forest', 'अग्नि': 'Fire', 'होमगार्ड': 'Home Guard', 'पर्यावरण': 'Environment', 'और': 'and'}
KEEP_HINDI = {f'sipahi-q-{n}' for n in ('001022', '001032', '001137', '001313', '001788', '001912')}
DEV = re.compile('[\u0904-\u0963\u0971-\u097f]')


def read(p):
    with gzip.open(p, 'rt', encoding='utf-8') as f:
        return json.load(f)


def write(p, d):
    buf = io.BytesIO()
    with gzip.GzipFile(filename='', fileobj=buf, mode='wb', compresslevel=9, mtime=0) as g:
        g.write(json.dumps(d, ensure_ascii=False, separators=(',', ':')).encode('utf-8'))
    with open(p, 'wb') as f:
        f.write(buf.getvalue())


def rows(name):
    p = os.path.join(SRC, name)
    if not os.path.exists(p):
        return []
    with open(p, encoding='utf-8') as f:
        return [json.loads(x) for x in f if x.strip()]


def norm(s):
    return ' '.join(str(s or '').split())


def nums(s):
    return sorted(re.findall(r'\d+', str(s).translate(DIGITS)))


def empty(v):
    return not v or (isinstance(v, list) and not any(norm(a) for a in v))


def layout(q):
    """नया भरा पाठ सुमेलन का हो तो सूची-I/सूची-II का लेआउट भी (build.py के add_match_layout जैसा)"""
    n = 0
    for tk, ok, out in (('q', 'o', 'ml'), ('qe', 'oe', 'mle')) if q.get('qt') == 'match' else ():
        if q.get(tk) and not q.get(out):
            status, res = qlayout.parse_match(q[tk], q.get(ok) or q.get('o') or q.get('oe'))
            if status == 'ok':
                q[out], n = res, n + 1
    return n


def canon(s):
    """मिलान की कुंजी: केवल अक्षर, मात्राएँ और अंक; नुक़्ता, हाइफ़न, रिक्त स्थान, विराम नहीं"""
    return ''.join(ch for ch in unicodedata.normalize('NFD', str(s or '')).translate(DIGITS)
                   if ch != '\u093c' and unicodedata.category(ch)[0] in 'LMN')


NEG = re.compile('नहीं|असत्य|ग़?लत|अलग|भिन्न|सिवाय|छोड़कर|सत्य|सही')


def same(a, b):
    """OCR की सफ़ाई के बाद भी वही बात: लगभग वही अक्षर, वही अंक, वही नकार"""
    if canon(a) == canon(b):
        return True
    f = '[/√^²³⁰-⁹₀-₉=+×÷]'  # सूत्र सुधरा हो तो पुरानी English में वही टूटा सूत्र होगा
    if abs(len(str(a)) - len(str(b))) > .25 * max(len(str(a)), len(str(b)), 1):
        return False
    return (nums(a) == nums(b) and re.findall(f, str(a)) == re.findall(f, str(b)) and sorted(NEG.findall(str(a))) == sorted(NEG.findall(str(b)))
            and difflib.SequenceMatcher(None, canon(a), canon(b), autojunk=False).ratio() >= .88)


def split_star(x):
    i = x.find('★')
    return (x.strip(), '') if i < 0 else (x[:i].strip(), x[i:].strip())


def star_en(t):
    return re.sub('[\u0900-\u097F]+', lambda m: TAIL[m.group(0)], t)


def good(v, hindi_ok=False):
    """पूरी English: ख़ाली नहीं, कटी (…) नहीं, देवनागरी नहीं"""
    v = norm(v)
    return bool(v) and not v.rstrip(' .)').endswith('…') and (hindi_ok or not DEV.search(v))


class Pack:
    def __init__(self):
        r3 = json.load(open(os.path.join(SRC, 'round3_fix_hi_en.json'), encoding='utf-8'))
        self.hi = {canon(r['old']): r for r in r3['oneliners_facts'] if canon(r['old']) != canon(r['new'])}
        self.lines, self.exact = collections.defaultdict(dict), {}
        for r in rows('notes_lines_en.jsonl') + rows('sipahi_new_notes_25dec/notes_lines_en.jsonl'):
            self.lines[r['topic']][canon(r['hi'])] = r['en']
            self.exact[r['topic'], norm(r['hi'])] = r['en']
        self.any_line = {k: v for t in self.lines.values() for k, v in t.items()}
        self.note_fix = {}
        for r in r3['note_lines']:
            self.note_fix[r['topic'], canon(r['old'])] = r['new']
            self.lines[r['topic']][canon(r['new'])] = self.exact[r['topic'], norm(r['new'])] = r['new_en']
        fresh = {canon(r['new']): r['new_en'] for r in r3['oneliners_facts']}
        self.facts = {canon(r['hi']): r['en'].strip() for r in rows('facts_en.jsonl') if good(r.get('en'))}
        self.ol = {canon(r['hi']): r['en'].strip() for r in rows('en.jsonl') if good(r.get('en'))}
        for name in ('app_todo_25dec/lines_en.jsonl', 'ntpc_gd_25dec/oneliners_facts.jsonl'):  # दौर 4
            for r in rows(name):
                if good(r.get('en')):
                    for box in (self.facts, self.ol, self.any_line):
                        box.setdefault(canon(r['hi']), powers(r['en'].strip()))
        fixes = os.path.join(ROOT, 'content', 'fixes')
        for r in json.load(open(os.path.join(fixes, 'lines_en_2026-12-25.json'), encoding='utf-8')):
            self.facts[canon(r['hi'])] = self.ol[canon(r['hi'])] = self.any_line[canon(r['hi'])] = r['en']
        self.opts = {r['id'] for r in json.load(open(os.path.join(fixes, 'options_2026-12-25.json'), encoding='utf-8'))}  # apply_fixes लगाता है
        for a, b in ((self.facts, self.ol), (self.ol, self.facts)):
            for k, v in list(b.items()):
                a.setdefault(k, v)
        self.facts.update(fresh)
        self.ol.update(fresh)
        self.fresh = fresh
        self.mcq = {r['id']: r for e in ('sipahi', 'daroga') for r in rows(f'mcq_{e}.jsonl')}
        # दौर 4 की खेप में हिंदी नहीं है: मिलान केवल ID से, इसलिए इनकी जाँच (विकल्प-संख्या, अंक, देवनागरी) ही पहरा है
        self.late, self.redo = collections.defaultdict(dict), collections.defaultdict(set)
        for n in ('ntpc_gd_25dec/mcq.jsonl', 'app_todo_25dec/questions_en.jsonl', 'app_todo_25dec/questions_en_2.jsonl'):
            for r in rows(n):
                self.late[r['id']].update(r['en'])
                if n.startswith('app_todo'):  # इनकी हिंदी सुधरी है, इसलिए पहले से लगी English भी बदले
                    self.redo[r['id']] |= set(r['en'])
        # इनकी English 107वें संशोधन वाली हिंदी की है; वह हिंदी लगी हो तभी लगे
        self.need = json.load(open(os.path.join(ROOT, 'content', 'fixes', 'english_needs_107.json'), encoding='utf-8'))
        self.order = {i: r for r in json.load(open(os.path.join(SRC, 'option_order_fix_extra.json'), encoding='utf-8')) for i in r['ids']}
        self.swap = collections.defaultdict(list)
        for r in rows('app_en_replace.jsonl'):
            self.swap[r['id']].append(r)
        self.fe = {f(r['old']): powers(r['new']) for v in self.swap.values() for r in v if r['field'] == 'fe' for f in (str, powers)}
        self.d3 = {r['id']: r for r in json.load(open(os.path.join(SRC, 'daroga_round3_fix.json'), encoding='utf-8'))['fix']}
        self.new_xe = {r['id']: r for r in rows('answers_sipahi_new_xe.jsonl')}
        self.c, self.skip, self.todo, self.near = collections.Counter(), {}, collections.defaultdict(set), []

    def fix_f(self, q, exam):
        """तथ्यों की हिंदी (दौर 3) और English; सब पंक्तियों की English हो तभी, ताकि एक सूची में दो भाषाएँ न मिलें"""
        f = q.get('f')
        if not f or not isinstance(f, list):
            return 0
        n, old = 0, q.get('fe') if isinstance(q.get('fe'), list) and len(q['fe']) == len(f) else [''] * len(f)
        for i, a in enumerate(f):
            r = self.hi.get(canon(a))
            if r:
                f[i], n = r['new'], n + 1
                self.c['हिंदी तथ्य (दौर 3)'] += 1
        new = [self.fresh.get(canon(a)) for a in f]
        new = [v or (powers(old[i]) if good(old[i]) else self.facts.get(canon(a))) for i, (a, v) in enumerate(zip(f, new))]
        for a, e in zip(f, new):
            if not e:
                self.todo[norm(a)].add(exam)
        new = [self.fe.get(v, v) for v in new]
        if all(new) and new != q.get('fe'):
            q['fe'], n = new, n + 1
            self.c['तथ्य'] += len(new)
        elif not all(new) and q.get('fe'):
            q.pop('fe')
            n += 1
            self.c['अधूरी तथ्य-सूची हटी'] += 1
        return n

    def question(self, q, exam):
        c, skip, i, n = self.c, self.skip, q['id'], 0
        lang = (q.get('s') or '') in ('hindi', 'general_hindi')

        def bad(k, why):
            skip[i, k] = why

        r = self.order.get(i)
        if r and q.get('oe') != r['oe_fixed']:
            if [canon(a) for a in q.get('o') or []] == [canon(a) for a in r['o']] and sorted(map(canon, q.get('oe') or [])) == sorted(map(canon, r['oe_fixed'])):
                q['oe'], n = list(r['oe_fixed']), n + 1
                c['विकल्प-क्रम'] += 1
            else:
                bad('oe-क्रम', 'विकल्प अलग')
        for r in self.swap.get(i, ()):
            k = r['field']
            if k == 'fe':  # सूची की एक पंक्ति: fix_f में
                continue
            new, cur = clean(r['new'], k), q.get(k)
            js = [canon(json.dumps(v, ensure_ascii=False)) for v in (cur, new, r['old'])]
            if cur == new or cur != clean(r['old'], k) and js[0] == js[1]:
                continue
            if js[0] == js[2] or i.endswith('-mq-100473'):  # 100473: हमारी सफ़ाई से π वाला अंश पहले ही बदला है
                q[k], n = new, n + 1
                c['English सुधार'] += 1
            elif q.get(k):
                bad(k, 'पुरानी English अलग')
        r = self.d3.get(i)
        for k in ('xe', 'qe', 'oe') if r else ():
            if r.get(k) and q.get(k) != r[k]:
                q[k], n = r[k], n + 1
                c['दरोगा दौर 3'] += 1
        r = self.new_xe.get(i)
        if r and canon(re.sub(r'(\d+)(व\S+) \1(?:st|nd|rd|th)', r'\1\2', r['hi_x'])) == canon(q.get('x')) and q.get('xe') != r['xe']:
            q['xe'], n = r['xe'], n + 1
            c['नए उत्तर की English'] += 1
        r = self.mcq.get(i) or {}
        hi, en = dict(r.get('hi') or {}), dict(r.get('en') or {})
        for k, v in (self.late.get(i) or {}).items():
            hi[k], en[k] = self.need.get(i, {}).get(k) or q.get(k), v
        for k in en:
            if en[k]:
                en[k] = clean(en[k], {'q': 'qe', 'o': 'oe', 'x': 'xe'}.get(k, k))
        if i in KEEP_HINDI and q.get('oe') != q.get('o'):  # प्रश्न ही हिंदी अनुवाद चुनने का है
            q['oe'], n = list(q['o']), n + 1
            c['विकल्प हिंदी में ही'] += 1
        for k, ke, name in (('q', 'qe', 'प्रश्न'), ('x', 'xe', 'व्याख्या')):
            new = k in self.redo.get(i, ())
            if not en.get(k) or not (new or empty(q.get(ke))) or empty(q.get(k)):
                continue
            src = apply_fixes.notes(i, hi.get(k)) if k == 'x' else hi.get(k)
            if not same(src, q.get(k)):
                bad(k, 'हिंदी अलग')
            elif not good(en[k], lang):
                bad(k, 'देवनागरी बची')
            elif q.get(ke) != (e := apply_fixes.notes_en(i, en[k].strip()) if k == 'x' else en[k].strip()):
                q[ke], n = e, n + 1
                if canon(src) != canon(q.get(k)):
                    self.near.append((i, k, src, q[k], q[ke]))
                c[name] += 1
        if en.get('o') and i not in self.opts and i not in KEEP_HINDI and (empty(q.get('oe')) or 'o' in self.redo.get(i, ())):
            o, v = q.get('o') or [], [a.split('\n')[-1].strip() if a.count('\n') == 1 else a.strip() for a in en['o']]
            h = [a.split('\n')[0] if a.count('\n') == 1 and not DEV.search(a.split('\n')[1]) else a for a in hi.get('o') or []]
            if len(v) != len(o) or len(h) != len(o) or not all(same(a, b) for a, b in zip(h, o)):
                bad('o', 'विकल्प अलग')
            elif any(empty(a) for a in v) or [nums(a) for a in v] != [nums(a) for a in o]:
                bad('o', 'विकल्प के अंक अलग')
            elif DEV.search(' '.join(v)) and not lang:
                bad('o', 'देवनागरी बची')
            elif q.get('oe') != v:
                q['oe'], n = v, n + 1
                c['विकल्प'] += 1
        n += self.fix_f(q, exam)
        return n + (layout(q) if n else 0)

    def oneliner(self, o, exam):
        n, (h, star) = 0, split_star(o['x'])
        r = self.hi.get(canon(h))
        if r:
            o['x'], h, n = (r['new'] + ' ' + star).strip(), r['new'], n + 1
            self.c['हिंदी वन-लाइनर (दौर 3)'] += 1
        for r in self.swap.get(o['id'], ()):
            if o.get(r['field']) == r['old']:
                o[r['field']], n = r['new'], n + 1
                self.c['English सुधार'] += 1
        k = canon(h)
        e = self.fresh.get(k) or (None if o.get('xe') or o.get('s') == 'hindi' else self.ol.get(k))
        if e:
            e = (e + ' ' + star_en(star)).strip()
            if o.get('xe') != e:
                o['xe'], n = e, n + 1
                self.c['वन-लाइनर'] += 1
        elif not o.get('xe') and o.get('s') != 'hindi':
            self.todo[norm(h)].add(exam)
        return n + self.fix_f(o, exam)

    def note(self, topic, d):
        n, L = 0, d['md'].split('\n')
        for i, a in enumerate(L):
            r = self.note_fix.get((topic, canon(a))) if a.strip() else None
            if r and canon(r) != canon(a):
                L[i], n = r, n + 1
                self.c['हिंदी नोट-पंक्ति (दौर 3)'] += 1
        if n:
            d['md'] = '\n'.join(L)
        T = self.lines.get(topic)
        if not T or d.get('md_en'):  # English लगी हो तो वही मूल है (PDF से मिलाकर सुधरी, 25 दिसं); बदलाव notes_*.json के old_en/new_en से
            return n
        out, miss = [], []
        for a in L:
            if a.strip() == '> [चित्र: मूल PDF देखें]':  # ऐप यह पंक्ति दिखाता नहीं
                continue
            k = canon(a)
            e = a if not k or not DEV.search(a) else self.exact.get((topic, norm(a))) or T.get(k) or self.any_line.get(k)
            if e and a[:2] != e[:2] and '- ' in (a[:2], e[:2]) and '|' not in (a[0], e[0]):  # वही वाक्य बिंदु और पैरा, दोनों रूप में है
                e = '- ' + e if a[:2] == '- ' else e[2:]
            out.append(e if e is not None else a)
            if e is None or DEV.search(e) and not norm(e):
                miss.append(a)
        if miss:
            for a in miss:
                self.todo[norm(a)].add('नोट ' + topic)
            self.skip[topic, 'note'] = f'{len(miss)} पंक्ति की English नहीं'
            return n
        md = '\n'.join(out)
        if d.get('md_en') != md:
            d['md_en'], n = md, n + 1
            self.c['नोट्स'] += 1
            m = re.match(r'#\s+(.+)', md)
            if m and not d.get('title_en') and not DEV.search(m.group(1)):
                d['title_en'] = re.sub(r'^[\d.]+\s+', '', m.group(1)).strip()
        return n


def main():
    check, P = '--check' in sys.argv, Pack()

    def save(p, d, hit):
        if hit and not check:
            write(p, d)

    for exam in sorted(os.listdir(PACK)):
        base = os.path.join(PACK, exam)
        for p in sorted(glob.glob(f'{base}/q/**/*.json.gz', recursive=True)) + sorted(glob.glob(f'{base}/mocks/**/*.json.gz', recursive=True)):
            d, hit = read(p), 0
            stack = [d]
            while stack:
                x = stack.pop()
                if isinstance(x, list):
                    stack.extend(x)
                elif isinstance(x, dict):
                    if 'id' in x and 'a' in x and ('q' in x or 'qe' in x):
                        hit += P.question(x, exam)
                    else:
                        stack.extend(x.values())
            save(p, d, hit)
        for p in sorted(glob.glob(f'{base}/ol/*.json.gz')):
            d = read(p)
            save(p, d, sum(P.oneliner(o, exam) for o in d))
        for p in sorted(glob.glob(f'{base}/notes/*.json.gz')):
            d = read(p)
            save(p, d, P.note(d.get('topic') or os.path.basename(p)[:-8], d) if exam == 'sipahi' else 0)
    print('बदलाव:', dict(P.c) or 0, '| छोड़े:', dict(collections.Counter(v if 'पंक्ति' not in v else 'नोट अधूरा' for v in P.skip.values())) or 0, '| English बाकी:', len(P.todo))
    with open('/tmp/apply_english_skip.json', 'w', encoding='utf-8') as f:
        json.dump([[a, b, w] for (a, b), w in P.skip.items()], f, ensure_ascii=False, indent=0)
    with open('/tmp/apply_english_near.json', 'w', encoding='utf-8') as f:
        json.dump(P.near, f, ensure_ascii=False, indent=0)
    with open('/tmp/apply_english_todo.jsonl', 'w', encoding='utf-8') as f:
        f.writelines(json.dumps({'hi': h, 'exams': sorted(e)}, ensure_ascii=False) + '\n' for h, e in P.todo.items())


if __name__ == '__main__':
    main()
