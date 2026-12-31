#!/usr/bin/env python3
"""ALFA ACADEMY: स्टडी नोट का text → मोबाइल PDF (Student-Mobile रूप)। Claude टोकन शून्य।

  python3 -I notes_pdf.py --content <app/assets/content> --ncert <content/master_notes> \\
          --extra <missing_topics_25dec> --dia dia --out out [--only sipahi,ncert] [--ids a,b]

केवल बदले या नए नोट दोबारा बनते हैं (out/state.json में hash)। अंत में out/report.json:
हर परीक्षा के कुल टॉपिक, बनी PDF और बिना नोट वाले टॉपिक।"""
import argparse, gzip, hashlib, html, json, os, re, shutil, subprocess, sys
from pathlib import Path
HERE = Path(__file__).resolve().parent
VERSION = '1'
EXAMS = {'sipahi': ('बिहार पुलिस सिपाही', 'Bihar Police Constable'), 'daroga': ('बिहार दरोगा', 'Bihar SI (Daroga)'),
         'ntpc': ('RRB NTPC', 'RRB NTPC'), 'sscgd': ('SSC GD', 'SSC GD'), 'agniveer': ('अग्निवीर', 'Agniveer'),
         'ncert': ('NCERT मास्टर नोट्स', 'NCERT Master Notes')}

# ---------- text → HTML ----------
def inline(t):
    t = html.escape(t, quote=False)
    t = re.sub(r'(?<![A-Za-z_])([A-Za-z])_([A-Za-z0-9\u0900-\u097F]{1,4})(?![A-Za-z0-9_])', r'\1<sub>\2</sub>', t)
    t = re.sub(r'\*\*(.+?)\*\*', r'<b class="k">\1</b>', t)
    t = t.replace('**', '')          # बिना जोड़ी वाला ** कभी न छपे
    return re.sub(r'(?<!\*)\*(?![\s*])([^*]+?)\*(?!\*)', r'<i>\1</i>', t)

KIND = [('conf', r'भ्रम|confus|सावधान|ग़लती|mistake'), ('trick', r'ट्रिक|trick|शॉर्टकट|shortcut|mnemonic'),
        ('exam', r'परीक्षा की नज़र|exam point'), ('eg', r'उदाहरण|example'), ('rev', r'दोहराएँ|revision|revise')]
ICON = {'conf': '⚠', 'trick': '💡', 'exam': '🎯', 'eg': '✍', 'rev': '🔁', 'rem': '📌', 'note': '📌'}
def kind(s):
    for k, r in KIND:
        if re.search(r, s, re.I): return k
    return 'rem'
LABEL = re.compile(r'^(\*\*)?((?:भ्रम से बचें|याद रखने की ट्रिक|याद रखें|ध्यान रखें|ट्रिक|शॉर्टकट|Avoid confusion|Memory trick|Remember|Keep in mind|Shortcut)(?:\s*\([^)]*\))?)(\*\*)?\s*[::]\s*(\*\*)?\s*(.+)$', re.S)
REVISE = re.compile(r'^(?:\*\*)?((?:तुरंत दोहराएँ|एक नज़र में दोहराएँ|Quick Revision)[^*]{0,40}?)(?:\*\*)?\s*[::]?$', re.I)
EXAMHEAD = re.compile(r'^\*\*(परीक्षा की नज़र से|From the exam point of view)\*\*[::]?$')
EXAMPARA = re.compile(r'^\*\*(आयोग|अगला संभावित|Asked by|Likely next)')

def box(k, title, body, split=False):
    return f'<div class="box {k}{" split" if split else ""}"><div class="bt">{ICON.get(k, "📌")} {inline(title)}</div>{body}</div>'

def bullets(items):
    out = []
    for ind, mk, tx in items:
        m = f'<span class="num">{html.escape(mk)}</span>' if mk else '<span class="dot">•</span>'
        out.append(f'<div class="li i{ind}">{m}<div>{inline(tx)}</div></div>')
    return ''.join(out)

def plain(s): return re.sub(r'\*', '', s)
def table(rows):
    n = max(map(len, rows)); rows = [r + [''] * (n - len(r)) for r in rows]
    head, body = rows[0], rows[1:]
    if not body: return f'<p>{" · ".join(inline(c) for c in head if c)}</p>'
    avg = [sum(len(plain(r[c])) for r in body) / len(body) for c in range(n)]
    wordy = n >= 4 and (sum(avg) > (62 if n == 4 else 46))
    cards = '<div class="cards">' + ''.join(
        '<div class="card">' + (f'<div class="ct">{inline(r[0])}</div>' if r[0] else '') +
        ''.join(f'<div class="cr"><span>{inline(plain(head[c]))}</span><div>{inline(r[c])}</div></div>' for c in range(1, n) if r[c]) + '</div>'
        for r in body) + '</div>'
    if wordy: return cards
    tb = (f'<table class="c{min(n, 7)}{" short" if len(body) <= 7 else ""}"><thead><tr>' + ''.join(f'<th>{inline(plain(c))}</th>' for c in head) + '</tr></thead><tbody>' +
          ''.join('<tr>' + ''.join(f'<td>{inline(c)}</td>' for c in r) + '</tr>' for r in body) + '</tbody></table>')
    # तालिका पन्ने से चौड़ी निकली तो render.js इसी जगह कार्ड दिखाता है
    return f'<div class="tw">{tb}<template>{cards}</template></div>'

def to_html(md, dia=()):
    L = md.replace('\r', '').split('\n'); out = []; i = 0; pic = 0; title = sub = None
    B = re.compile(r'^(\s*)(?:([-*•])|(\d+[.)]))\s+(.*)$')
    def is_block(s): return not s or s[0] in '#|>' or B.match(s) or re.match(r'^(-{3,}|\*{3,})$', s)
    while i < len(L):
        t = L[i].strip()
        if not t: i += 1; continue
        m = re.match(r'^(#{1,4})\s+(.*)$', t)
        if m:
            lv, tx = len(m[1]), m[2]; i += 1
            if lv == 1 and title is None:
                title = tx
                j = i
                while j < len(L) and not L[j].strip(): j += 1
                e = re.match(r'^\*([^*]+)\*$', L[j].strip()) if j < len(L) else None
                if e: sub = e[1]; i = j + 1
                continue
            out.append(f'<h{max(lv, 2)}>{inline(plain(tx))}</h{max(lv, 2)}>'); continue
        if re.match(r'^(-{3,}|\*{3,})$', t): out.append('<hr>'); i += 1; continue
        if t.startswith('|'):
            rows = []
            while i < len(L) and L[i].strip().startswith('|'):
                r = L[i].strip(); i += 1
                if re.match(r'^\|[\s:\-|]+\|?$', r) and '-' in r: continue
                c = r.split('|')[1:]
                if c and not c[-1].strip(): c = c[:-1]
                rows.append([x.strip() for x in c])
            if rows: out.append(table(rows))
            continue
        if t.startswith('>'):
            q = []
            while i < len(L) and L[i].strip().startswith('>'):
                q.append(re.sub(r'^>\s?', '', L[i].strip())); i += 1
            if re.match(r'^\[(चित्र|figure)', q[0].strip(), re.I):
                if pic < len(dia): out.append(f'<figure><img src="{Path(dia[pic]).resolve().as_uri()}"></figure>')
                pic += 1; continue
            first = q[0].strip()
            if 'मास्टर नोट' in first or re.search(r'master note', first, re.I):
                out.append('<div class="box decl">' + inline(' '.join(q)) + '</div>'); continue
            h = re.match(r'^\*\*([^*]+)\*\*\s*[::]?\s*(.*)$', first)
            ttl, rest = (h[1].rstrip('::'), ([h[2]] if h[2] else []) + q[1:]) if h and (len(q) > 1 or h[2]) else (None, q)
            body, items = '', []
            for s in rest + ['']:
                b = B.match(s)
                if b: items.append((min(len(b[1]) // 2, 3), b[3], b[4])); continue
                if items: body += bullets(items); items = []
                if s.strip(): body += f'<p>{inline(s.strip())}</p>'
            long = sum(map(len, rest)) > 700
            out.append(box(kind(ttl), ttl, body, long) if ttl else f'<div class="box note{" split" if long else ""}">{body}</div>'); continue
        if B.match(L[i]):
            items = []
            while i < len(L) and (b := B.match(L[i].rstrip())):
                items.append((min(len(b[1]) // 2, 3), b[3], b[4])); i += 1
            out.append(bullets(items)); continue
        p = [t]; i += 1
        while i < len(L) and not is_block(L[i].strip()): p.append(L[i].strip()); i += 1
        if len(p) == 1 and EXAMHEAD.match(t):
            body = ''; j = i
            while True:
                while j < len(L) and not L[j].strip(): j += 1
                if j < len(L) and EXAMPARA.match(L[j].strip()):
                    body += f'<p>{inline(L[j].strip())}</p>'; j += 1; i = j
                else: break
            out.append(box('exam', EXAMHEAD.match(t)[1], body, True)); continue
        if (r := REVISE.match(t)) and len(p) == 1:
            items = []; j = i
            while j < len(L) and not L[j].strip(): j += 1
            while j < len(L) and (b := B.match(L[j].rstrip())): items.append((0, b[3], b[4])); j += 1
            if items: i = j; out.append(box('rev', r[1], bullets(items), True)); continue
        full = ' '.join(p)
        if r := LABEL.match(full):
            rest = r[5]
            if r[4] or (r[1] and not r[3]): rest = '**' + rest      # मोटा अंश शीर्षक से आगे तक था
            if rest.count('**') % 2: rest = rest.replace('**', '', 1) if rest.startswith('**') else rest
            out.append(box(kind(r[2]), r[2], f'<p>{inline(rest)}</p>')); continue
        s = p[0]
        for x in p[1:]: s += ('\n' if x.startswith('**') else ' ') + x
        out.append('<p>' + inline(s).replace('\n', '<br>') + '</p>')
    return title, sub, '\n'.join(out), pic

def css():
    f = []
    for fam in ('kalam', 'mukta'):
        for w in ((400, 700) if fam == 'kalam' else (400, 700, 800)):
            for sc, ur in (('devanagari', 'U+0900-097F,U+1CD0-1CF9,U+200C-200D,U+20B9,U+25CC,U+A830-A839,U+A8E0-A8FF'), ('latin', 'U+0000-00FF,U+2013-2026,U+20AC')):
                u = (HERE / f'fonts/{fam}-{sc}-{w}-normal.woff2').as_uri()
                f.append(f'@font-face{{font-family:{fam.title()}N;font-weight:{w};src:url({u}) format("woff2");unicode-range:{ur}}}')
    f.append(f'@font-face{{font-family:OSym;src:url({(HERE / "fonts/OPrepSymbols.ttf").as_uri()})}}')
    return '\n'.join(f) + (HERE / 'note.css').read_text()

def page(exam, lang, subject, title, sub, body):
    m = re.match(r'^([0-9]+(?:\.[0-9]+)*)\.?\s+(.*)$', title); num, name = (m[1], m[2]) if m else ('', title)
    ex = EXAMS[exam][lang == 'en']
    end = ('यह टॉपिक पूरा हुआ। अब OPrep ऐप में इसी टॉपिक के वन-लाइनर और MCQ हल करें।' if lang == 'hi'
           else 'Topic complete. Now practise the one-liners and MCQs of this topic in the OPrep app.')
    show_sub = sub and plain(sub).strip().lower() != name.strip().lower()
    return f'''<!doctype html><html lang="{lang}"><meta charset="utf-8"><title>{html.escape(plain(title))} | ALFA ACADEMY</title><style>{css()}</style>
<body><div class="wm"><b>ALFA<br>ACADEMY</b></div>
<div class="crumb">{html.escape(ex)}{" › " + html.escape(subject) if subject else ""}</div>
<div class="ttl">{f'<span class="no">{num}</span>' if num else ''}<h1>{inline(plain(name))}</h1></div>{f'<div class="en">{inline(sub)}</div>' if show_sub else ''}
<main>{body}</main><div class="end"><b>{end}</b><br>ALFA Academy · Insan School Campus, Kishanganj · 9955150786</div></body></html>'''

# ---------- स्रोत ----------
def rd(p):
    b = Path(p).read_bytes(); return json.loads(gzip.decompress(b) if str(p).endswith('.gz') else b)
def jobs(a):
    want = a.only.split(',') if a.only else list(EXAMS); rep = {}
    for ex in want:
        if ex == 'ncert': continue
        c = Path(a.content) / ex; topics = []
        for s in rd(c / 'manifest.json.gz')['subjects']:
            for ch in s['chapters']:
                for t in ch['topics']: topics.append((t['id'], s))
        r = rep[ex] = {'topics': len(topics), 'hi': 0, 'en': 0, 'missing': []}
        # केवल इसी परीक्षा की सूची के पास टॉपिक (एक ही ID कई परीक्षाओं में होती है)
        pf = Path(a.extra or '/x') / ex / 'PASS_सूची.txt'
        ok = set(re.findall(r'[A-Za-z0-9_.\-]+', pf.read_text())) if pf.exists() else set()
        for tid, s in topics:
            f = c / 'notes' / f'{tid}.json.gz'
            if not f.exists():
                f = Path(a.extra or '/x') / ex / 'notes' / f'{tid}.json'
                if not (f.exists() and tid in ok): r['missing'].append(tid); continue
            d = rd(f)
            dd = Path(a.dia) / tid
            dia = sorted(dd.glob('*.jpg'), key=lambda p: int(p.stem)) if ex == 'sipahi' and dd.exists() else []
            en = d.get('md_en')
            if en and dia:   # English में चित्र की पंक्ति नहीं; हिंदी की उसी पंक्ति पर रखो
                h, e, j = d['md'].split('\n'), en.split('\n'), 0; new = []
                if len([x for x in h if not x.startswith('> [चित्र')]) != len(e): sys.exit(f'{tid}: हिंदी/English की पंक्तियाँ बराबर नहीं')
                for x in h:
                    if x.startswith('> [चित्र'): new.append(x)
                    else: new.append(e[j]); j += 1
                en = '\n'.join(new)
            for lang, md in (('hi', d.get('md')), ('en', en)):
                if md and md.strip(): r[lang] += 1; yield ex, tid, lang, s.get('hi') if lang == 'hi' else (s.get('en') or s.get('hi')), md, dia
    if 'ncert' in want:
        subj = json.loads((HERE / 'ncert_subjects.json').read_text())
        r = rep['ncert'] = {'topics': 0, 'hi': 0, 'en': 0, 'missing': []}
        for f in sorted(Path(a.ncert, 'ncert').glob('*.md')):
            r['topics'] += 1
            for lang, g in (('hi', f), ('en', Path(a.ncert, 'ncert_en', f.name))):
                if g.exists(): r[lang] += 1; yield 'ncert', f.stem, lang, subj[f.stem.split('-')[0]][lang == 'en'], g.read_text(), []
    a.report = rep

from concurrent.futures import ThreadPoolExecutor
def lone_end(pdf):
    """आख़िरी पन्ने पर समापन-पंक्ति के सिवा कुछ नहीं?"""
    t = subprocess.run(['pdftotext', '-layout', pdf, '-'], capture_output=True, text=True).stdout.split('\f')[:-1]
    if len(t) < 2: return False
    c = re.sub(r'\s', '', t[-1]); i = max(c.find('यहटॉपिकपूरा'), c.find('यहटॉिपक'), c.find('Topiccomplete'))
    return len(c) < 330 and (i >= 0 or 'MCQ' in c) and len([l for l in t[-1].split('\n') if len(l.strip()) > 12]) <= 6

def main():
    p = argparse.ArgumentParser()
    for k in ('content', 'ncert', 'extra', 'only', 'ids'): p.add_argument('--' + k)
    p.add_argument('--dia', default=str(HERE / 'dia')); p.add_argument('--out', default='out'); p.add_argument('--jobs', default='4')
    a = p.parse_args(); out = Path(a.out); tmp = out / '_html'; shutil.rmtree(tmp, ignore_errors=True); tmp.mkdir(parents=True)
    sf = out / 'state.json'; st = json.loads(sf.read_text()) if sf.exists() else {}
    look = hashlib.sha256((VERSION + css() + (HERE / 'render.js').read_text()).encode()).hexdigest()
    ids = set(a.ids.split(',')) if a.ids else None; todo = []; warn = []; seen = set()
    for ex, tid, lang, subject, md, dia in jobs(a):
        if ids and tid not in ids: continue
        key = f'{ex}/{tid}.{lang}'; seen.add(key)
        title, sub, body, pics = to_html(md, dia)
        if dia and pics != len(dia): warn.append(f'{key}: चित्र {pics} != {len(dia)}')
        h = page(ex, lang, subject, title or tid, sub, body)
        hs = hashlib.sha256((look + h + ''.join(str(x.stat().st_size) for x in dia)).encode()).hexdigest()
        pdf = out / f'{key}.pdf'
        if st.get(key, {}).get('h') == hs and pdf.exists(): continue
        pdf.parent.mkdir(parents=True, exist_ok=True)
        hf = tmp / (key.replace('/', '__') + '.html'); hf.write_text(h)
        todo.append({'key': key, 'html': str(hf.resolve()), 'pdf': str(pdf.resolve()), 'h': hs,
                     'head': f'{EXAMS[ex][lang == "en"]} • {subject or ""}', 'foot': 'पृष्ठ' if lang == 'hi' else 'Page'})
    if not ids and not a.only:            # जो नोट अब सूची में नहीं, उसकी PDF भी नहीं
        for k in set(st) - seen: del st[k]; (out / f'{k}.pdf').unlink(missing_ok=True); print('हटी', k)
        sf.write_text(json.dumps(st, ensure_ascii=False, indent=0, sort_keys=True))
    print('बनाने हैं', len(todo), '| पहले से बने', len(st), '|', *warn[:20])
    if todo:
        fd = Path.home() / '.fonts'; fd.mkdir(exist_ok=True)      # header/footer सिस्टम-फ़ॉन्ट से
        for t in HERE.glob('fonts/*.ttf'): shutil.copy(t, fd)
        subprocess.run(['fc-cache', '-f', str(fd)])
        (tmp / 'todo.json').write_text(json.dumps(todo))
        r = subprocess.run(['node', str(HERE / 'render.js'), str(tmp / 'todo.json'), a.jobs])
        # केवल समापन-पंक्ति के लिए नया पन्ना न बने: ऐसी PDF उस पंक्ति के बिना दोबारा
        with ThreadPoolExecutor(int(a.jobs)) as ex: again = [t for t, y in zip(todo, ex.map(lambda t: lone_end(t['pdf']), todo)) if y]
        if again:
            for t in again:
                hf = Path(t['html']); hf.write_text(re.sub(r'<div class="end">.*?</div>', '', hf.read_text(), flags=re.S))
            (tmp / 'todo.json').write_text(json.dumps(again)); print('समापन-पंक्ति हटाकर दोबारा', len(again))
            if subprocess.run(['node', str(HERE / 'render.js'), str(tmp / 'todo.json'), a.jobs]).returncode: r.returncode = 1
        for t in todo:
            pf = Path(t['pdf'] + '.json')
            if pf.exists():
                st[t['key']] = {'h': t['h'], 'n': os.path.getsize(t['pdf']), 's': hashlib.sha256(Path(t['pdf']).read_bytes()).hexdigest(), **json.loads(pf.read_text())}; pf.unlink()
        sf.write_text(json.dumps(st, ensure_ascii=False, indent=0, sort_keys=True))
        if r.returncode: sys.exit('render में गड़बड़')
    (out / 'report.json').write_text(json.dumps(a.report, ensure_ascii=False, indent=1))
    for k, v in a.report.items(): print(k, 'टॉपिक', v['topics'], 'हिंदी', v['hi'], 'English', v['en'], 'बिना नोट', len(v['missing']))
main()
