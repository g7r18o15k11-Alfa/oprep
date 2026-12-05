#!/usr/bin/env python3
"""REPORT.md की तालिकाएँ (out_packs से): परीक्षा-वार, विषय-वार, भाषा-कमी, पेपर। चलाएँ: python3 -I tools/master_pack/report_tables.py"""
import gzip
import json
import os

OUT = '/home/claude/oprep/out_packs'


def load(p):
    return json.loads(gzip.open(os.path.join(OUT, p)).read())


def f(n):
    return f'{n:,}'


def main():
    reg = load('registry.json.gz')
    tree = load('tree.json.gz')
    cat = json.load(open(f'{OUT}/catalog.json'))
    sname = {s['code']: s['hi'] for s in tree['subjects']}
    L = []
    L += ['### परीक्षा-वार सामग्री', '',
          '| परीक्षा (ID) | विषय | उप-टॉपिक | प्रश्न (भाषा-फ़िल्टर के बाद) | इसी परीक्षा के PYQ | वन-लाइनर | 🔥 PYQ-पंक्तियाँ (आवृत्ति-आधार) | पूरे पेपर |',
          '|---|---|---|---|---|---|---|---|']
    for e in reg['exams']:
        c = e['counts']
        L.append(f"| {e['hi']} (`{e['id']}`) | {len(e['subjects'])} | {f(c['sub'])} | {f(c['q'])} | {f(c['own'])} | {f(c['f'])} | {f(c['pyq_freq'])} | {c['papers']} |")
    L += ['', '### भाषा — क्या है, क्या कमी है (परीक्षा-वार)', '',
          '| परीक्षा | प्रश्न | हिंदी पाठ है | पूरा English (प्रश्न+विकल्प) | हिंदी प्रश्न + English वाक्य | सिर्फ़ हिंदी (English नहीं) | सिर्फ़ English (हिंदी नहीं) | हिंदी की कमी % | English की कमी % |',
          '|---|---|---|---|---|---|---|---|---|']
    for e in reg['exams']:
        p = load(f"exams/{e['id']}.json.gz")
        lg = p['lang']
        q = lg.get('q', 0) or 1
        L.append(f"| {e['hi']} | {f(lg.get('q', 0))} | {f(lg.get('hi', 0))} | {f(lg.get('en_full', 0))} | {f(lg.get('both', 0))} | "
                 f"{f(lg.get('hi_only', 0))} | {f(lg.get('en_only', 0))} | {100 * lg.get('en_only', 0) / q:.0f}% | "
                 f"{100 * lg.get('hi_only', 0) / q:.0f}% |")
    L += ['', 'वन-लाइनर (तथ्य) सब हिंदी में हैं — English अनुवाद 0 (सबमें कमी)। सिपाही में "सिर्फ़ English" वाले प्रश्न दिखते ही नहीं (सिर्फ़ हिंदी)।', '']
    # विषय-वार
    L += ['### विषय-वार (पूरा बैंक)', '', '| विषय | अध्याय | टॉपिक | उप-टॉपिक | जिनमें सामग्री | प्रश्न | वन-लाइनर | पैक (MB, gzip) |', '|---|---|---|---|---|---|---|---|']
    for s in tree['subjects']:
        subs = [u for c in s['chapters'] for t in c['topics'] for u in t['subs']]
        q = sum(u['q'] for u in subs)
        fa = sum(u['f'] for u in subs)
        live = sum(1 for u in subs if u['q'] or u['f'])
        nt = sum(len(c['topics']) for c in s['chapters'])
        mb = cat['packs'].get(f"subject:{s['code']}", {}).get('bytes', 0) / 1e6
        L.append(f"| {s['hi']} (`{s['code']}`) | {len(s['chapters'])} | {nt} | {len(subs)} | {live} | {f(q)} | {f(fa)} | {mb:.2f} |")
    empty = [(u['code'], u['hi']) for s in tree['subjects'] for c in s['chapters'] for t in c['topics'] for u in t['subs'] if not u['q'] and not u['f']]
    L += ['', f'पेड़ के {len(empty)} उप-टॉपिक बिल्कुल ख़ाली (न प्रश्न, न तथ्य) — ऐप में किसी परीक्षा में नहीं दिखते: '
          + ', '.join(f'`{c}` {h}' for c, h in empty[:40]) + (' …' if len(empty) > 40 else ''), '']
    # पेपर
    L += ['### पूरे पेपर (पाली-वार)', '', '| परीक्षा | पेपर | प्रश्न | मूल क्रम पक्का | समय/अंक-नियम पक्का |', '|---|---|---|---|---|']
    for e in reg['exams']:
        p = f"papers/{e['id']}/index.json.gz"
        if p not in cat['files']:
            continue
        idx = load(p)
        L.append(f"| {e['hi']} | {len(idx)} | {f(sum(m['n'] for m in idx))} | {sum(1 for m in idx if m['ordered'])} | {sum(1 for m in idx if m['duration_min'])} |")
    L += ['']
    print('\n'.join(L))


if __name__ == '__main__':
    main()
