#!/usr/bin/env python3
"""मास्टर-पैक की पूरी जाँच। चलाएँ: python3 -I tools/master_pack/validate.py  (कोई ग़लती = exit 1)

जाँचें: (1) catalog ↔ फ़ाइलें (sha256, आकार, कोई फ़ालतू/गायब फ़ाइल नहीं); (2) हर प्रश्न: विकल्प ≥4, उत्तर-index विकल्पों में,
उत्तर-पाठ बैंक से मेल, कोड पेड़ में; (3) तथ्य: कोड पेड़ में, ID-उपसर्ग = कोड, जुड़े प्रश्न मौजूद और दोनों ओर कड़ी;
(4) बैंक के सारे 89,994 ऐप-योग्य प्रश्न ठीक एक बार; (5) परीक्षा-प्रोफ़ाइल की हर गिनती दोबारा गिनकर बराबर, कोई ख़ाली
उप-टॉपिक "उपलब्ध" नहीं; (6) पेड़ की गिनतियाँ; (7) पेपर के प्रश्न विषय-पैक से हूबहू; (8) नोट्स-कड़ियाँ;
(9) अनुमत खाने ही (आंतरिक "कुंजी-टिप्पणी" जैसा कुछ नहीं); (10) भाषा-कवरेज तालिका → out_packs/VALIDATION.md
"""
import gzip
import hashlib
import json
import os
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import registry as R  # noqa: E402

OUT = os.environ.get('OUT_DIR', '/home/claude/oprep/out_packs')
MB = os.environ.get('MB_DIR', '/home/claude/mb')
ERR = []
Q_KEYS = {'id', 's', 'c', 't', 'u', 'u2', 'l', 'p', 'q', 'qe', 'o', 'oe', 'a', 'x', 'xe', 'or', 'ty', 'd', 'df', 'ks', 'ts', 'y', 'oc',
          'f', 'fi', 'dg', 'img', 'ml', 'mle', 'qt', 'tr'}
F_KEYS = {'id', 'u', 'x', 'ty', 'd', 'n', 'ex', 'yr', 'ts', 'wc', 'src', 'qs', 'tr'}


def err(msg):
    if len(ERR) < 200:
        print('✗', msg)
    ERR.append(msg)


def load(path):
    return json.loads(gzip.open(os.path.join(OUT, path)).read())


def main():
    cat = json.load(open(f'{OUT}/catalog.json', encoding='utf-8'))
    # (1) catalog
    on_disk = set()
    for dp, _, fs in os.walk(OUT):
        for fn in fs:
            if fn.endswith('.json.gz'):
                on_disk.add(os.path.relpath(os.path.join(dp, fn), OUT))
    listed = set(cat['files'])
    for p in sorted(on_disk - listed):
        err(f'catalog में नहीं: {p}')
    for p in sorted(listed - on_disk):
        err(f'फ़ाइल गायब: {p}')
    for p in sorted(listed & on_disk):
        b = open(os.path.join(OUT, p), 'rb').read()
        if hashlib.sha256(b).hexdigest() != cat['files'][p]['sha256'] or len(b) != cat['files'][p]['bytes']:
            err(f'hash/आकार बेमेल: {p}')
    packed = Counter(f for v in cat['packs'].values() for f in v['files'])
    if set(packed) != listed or any(n != 1 for n in packed.values()):
        err('packs में हर फ़ाइल ठीक एक बार नहीं')

    tree = load('tree.json.gz')
    codes, topic_file = {}, {}
    notes_ref = []
    for sj in tree['subjects']:
        for ch in sj['chapters']:
            for tp in ch['topics']:
                topic_file[tp['code']] = tp['file']
                notes_ref += tp.get('nt', [])
                for sb in tp['subs']:
                    codes[sb['code']] = sb
                    notes_ref += sb.get('nt', [])
    code_set = set(codes)

    # (2)(3) विषय-पैक
    import pandas as pd
    q = pd.read_pickle(f'{MB}/q12.pkl')
    a = q[q['ऐप-योग्य'] == 'हाँ'].set_index('Q_ID')
    Q, F = {}, {}
    for t, path in topic_file.items():
        if not path:
            continue
        j = load(path)
        if j['topic'] != t:
            err(f'{path}: topic बेमेल')
        for r in j['q']:
            if r['id'] in Q:
                err(f'प्रश्न दो बार: {r["id"]}')
            Q[r['id']] = r
            if set(r) - Q_KEYS:
                err(f'{r["id"]}: अनजान खाने {set(r) - Q_KEYS}')
            if r['t'] != t or not r['u'].startswith(t + '-'):
                err(f'{r["id"]}: टॉपिक-फ़ाइल ग़लत')
            for k in ('u', 'u2'):
                if k in r and r[k] not in code_set:
                    err(f'{r["id"]}: कोड {r[k]} पेड़ में नहीं')
            opts = r.get('o') or r.get('oe') or []
            if len([o for o in opts if o and o.strip()]) < 4:
                err(f'{r["id"]}: 4 से कम विकल्प')
            if not isinstance(r['a'], int) or not 0 <= r['a'] < len(opts):
                err(f'{r["id"]}: उत्तर विकल्पों में नहीं')
                continue
            b = a.loc[r['id']] if r['id'] in a.index else None
            if b is None:
                err(f'{r["id"]}: बैंक में ऐप-योग्य नहीं')
                continue
            if 'abcde'.index(b['उत्तर']) != r['a']:
                err(f'{r["id"]}: उत्तर-अक्षर बैंक से अलग')
            at = b['उत्तर-पाठ']
            if isinstance(at, str) and at.strip() and at.strip() != opts[r['a']].strip():
                err(f'{r["id"]}: उत्तर-पाठ बैंक से अलग')
            if not (r.get('q') or r.get('qe')):
                err(f'{r["id"]}: प्रश्न-पाठ नहीं')
            for o in r.get('oc', []):
                if o[0] is not None and o[0] not in {e['id'] for e in R.EXAMS}:
                    err(f'{r["id"]}: अनजान परीक्षा {o[0]}')
                if o[2] is not None and not 1950 <= o[2] <= 2026:
                    err(f'{r["id"]}: असंभव वर्ष {o[2]}')
        for f in j['f']:
            if f['id'] in F:
                err(f'तथ्य दो बार: {f["id"]}')
            F[f['id']] = f
            if set(f) - F_KEYS:
                err(f'{f["id"]}: अनजान खाने')
            if f['u'] not in code_set or f['id'].rsplit('-', 1)[0] != f['u'] or not f['u'].startswith(t + '-'):
                err(f'{f["id"]}: तथ्य-कोड ग़लत')
            if not f['x'].strip():
                err(f'{f["id"]}: ख़ाली तथ्य')
    if set(Q) != set(a.index):
        err(f'बैंक के ऐप-योग्य ({len(a)}) और पैक ({len(Q)}) अलग')
    links = 0
    for f in F.values():
        for qid in f.get('qs', []):
            links += 1
            if qid not in Q:
                err(f'{f["id"]} → {qid}: प्रश्न पैक में नहीं')
            elif f['id'] not in Q[qid].get('fi', []):
                err(f'{f["id"]} → {qid}: उल्टी कड़ी नहीं')
    for r in Q.values():
        for fid in r.get('fi', []):
            if fid not in F or r['id'] not in F[fid].get('qs', []):
                err(f'{r["id"]} → {fid}: तथ्य-कड़ी टूटी')

    # (6) पेड़ की गिनती
    qc = Counter(r['u'] for r in Q.values())
    fc = Counter(f['u'] for f in F.values())
    for c, sb in codes.items():
        if sb['q'] != qc.get(c, 0) or sb['f'] != fc.get(c, 0):
            err(f'पेड़-गिनती बेमेल {c}')

    # (8) नोट्स
    for n in notes_ref:
        p = f'notes/{n["k"]}/{n["id"]}.json.gz'
        if p not in listed:
            err(f'नोट गायब: {p}')

    # (5) परीक्षा-प्रोफ़ाइल
    reg = load('registry.json.gz')
    reg_ids = [e['id'] for e in reg['exams']]
    if reg_ids != [e['id'] for e in R.EXAMS]:
        err('registry क्रम/सूची बेमेल')
    by_code = defaultdict(list)
    for r in Q.values():
        by_code[r['u']].append(r)
    rows = []
    for E in reg['exams']:
        eid = E['id']
        P = load(f'exams/{eid}.json.gz')
        langs = P['langs']
        excl = tuple(E.get('exclude', []))
        cov = Counter()
        for c, v in P['u'].items():
            if c not in code_set:
                err(f'{eid}: {c} पेड़ में नहीं')
                continue
            if c.split('-')[0] not in P['subjects']:
                err(f'{eid}: {c} विषय-सूची से बाहर')
            if excl and c.startswith(excl):
                err(f'{eid}: {c} सिलेबस से बाहर रखा था')
            qs = [r for r in by_code.get(c, []) if r['l'] in langs]
            own = sum(1 for r in qs if any(o[0] == eid for o in r.get('oc', [])))
            nf = fc.get(c, 0) if 'hi' in langs else 0
            if v[0] != len(qs) or v[1] != own or v[2] != nf:
                err(f'{eid}/{c}: गिनती बेमेल {v[:3]} ≠ {[len(qs), own, nf]}')
            if v[0] == 0 and v[2] == 0:
                err(f'{eid}/{c}: ख़ाली उप-टॉपिक उपलब्ध दिखाया')
            if not topic_file.get(c.rsplit('-', 1)[0]):
                err(f'{eid}/{c}: टॉपिक-फ़ाइल नहीं')
            for r in qs:
                hi = r['l'] == 'hi'
                en = r['l'] == 'en' or 'qe' in r
                cov['q'] += 1
                cov['hi'] += hi
                cov['en_full'] += r['l'] == 'en'
                cov['both'] += hi and en
                cov['hi_only'] += hi and not en
                cov['en_only'] += en and not hi
                cov['x'] += bool(r.get('x') or r.get('xe'))
        # विषय-सारांश
        for sc, sv in P['sum'].items():
            s_codes = [c for c in P['u'] if c.startswith(sc + '-')]
            if sv[0] != sum(P['u'][c][0] for c in s_codes) or sv[2] != sum(P['u'][c][2] for c in s_codes):
                err(f'{eid}/{sc}: विषय-सार बेमेल')
        if E['counts']['q'] != cov['q'] or E['counts']['sub'] != len(P['u']):
            err(f'{eid}: registry गिनती बेमेल')
        if 'hi' not in langs and cov['hi']:
            err(f'{eid}: भाषा-फ़िल्टर टूटा')
        if langs == ['hi'] and cov['hi'] != cov['q']:
            err(f'{eid}: सिर्फ़-हिंदी में दूसरी भाषा')
        nf = sum(v[2] for v in P['u'].values())
        own = sum(v[1] for v in P['u'].values())
        rows.append((eid, E['hi'], len(P['subjects']), len(P['u']), cov['q'], own, nf, cov['hi'], cov['en_full'], cov['both'],
                     cov['hi_only'], cov['en_only'], cov['x'], E['counts']['papers']))

    # (7) पेपर
    paper_q = 0
    for p in sorted(x for x in listed if x.startswith('papers/') and not x.endswith('index.json.gz')):
        j = load(p)
        if j['n'] != len(j['questions']):
            err(f'{p}: n बेमेल')
        ids = [r['id'] for r in j['questions']]
        if len(ids) != len(set(ids)):
            err(f'{p}: दोहराव')
        for r in j['questions']:
            paper_q += 1
            if Q.get(r['id']) != r:
                err(f'{p}: {r["id"]} विषय-पैक से अलग')
    for p in sorted(x for x in listed if x.startswith('papers/') and x.endswith('index.json.gz')):
        idx = load(p)
        eid = p.split('/')[1]
        for m in idx:
            if f'papers/{eid}/{m["id"]}.json.gz' not in listed:
                err(f'{p}: {m["id"]} फ़ाइल नहीं')

    # रिपोर्ट
    L = ['# मास्टर-पैक जाँच (validate.py)', '', f'पैक {cat["v"]} · बैंक v{cat["bank"]} · {cat["built"]} · फ़ाइलें {len(listed)} · '
         f'कुल {sum(v["bytes"] for v in cat["files"].values()) / 1e6:.1f} MB (gzip)', '',
         f'- प्रश्न {len(Q):,} (बैंक के ऐप-योग्य {len(a):,}) · तथ्य {len(F):,} · तथ्य↔प्रश्न कड़ियाँ {links:,} · पेपर-प्रश्न {paper_q:,}',
         f'- **ग़लतियाँ: {len(ERR)}**', '',
         '## परीक्षा-वार सामग्री और भाषा', '',
         '| ID | परीक्षा | विषय | उप-टॉपिक | प्रश्न | अपनी परीक्षा के | तथ्य | हिंदी पाठ | सिर्फ़ English (पूरा) | दोनों (प्रश्न-वाक्य) | सिर्फ़ हिंदी | सिर्फ़ English | व्याख्या | पेपर |',
         '|---|---|---|---|---|---|---|---|---|---|---|---|---|---|']
    for r in rows:
        L.append('| ' + ' | '.join(f'{x:,}' if isinstance(x, int) else str(x) for x in r) + ' |')
    L += ['', '"दोनों (प्रश्न-वाक्य)" = हिंदी प्रश्न जिसके साथ बैंक में English प्रश्न-वाक्य भी है (विकल्प मूल भाषा में)। '
          'English विकल्प/हिंदी अनुवाद = `tr` खाना (ALFA अनुवाद) — अभी ख़ाली।', '']
    if ERR:
        L += ['## ग़लतियाँ', ''] + [f'- {e}' for e in ERR[:500]]
    open(f'{OUT}/VALIDATION.md', 'w', encoding='utf-8').write('\n'.join(L) + '\n')
    print(f'प्रश्न {len(Q)} · तथ्य {len(F)} · कड़ियाँ {links} · पेपर-प्रश्न {paper_q} · ग़लतियाँ {len(ERR)}')
    return 1 if ERR else 0


if __name__ == '__main__':
    sys.exit(main())
