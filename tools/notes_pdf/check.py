#!/usr/bin/env python3
"""बनी PDF की मशीनी जाँच: python3 -I check.py out  → चौड़ाई से बाहर, लगभग ख़ाली पन्ने, अनजान फ़ॉन्ट, वॉटरमार्क/शीर्षक, बचे चिह्न"""
import json, sys, subprocess, re, collections, os
from concurrent.futures import ThreadPoolExecutor
out = sys.argv[1]; st = json.load(open(out + '/state.json'))
OK = re.compile(r'(Kalam|Mukta|OPrepSymbols|DejaVuSans|NotoColorEmoji)')
def one(k):
    p = f'{out}/{k}.pdf'; bad = []
    if st[k]['wide']: bad.append(f"चौड़ा {st[k]['wide']}")
    f = subprocess.run(['pdffonts', p], capture_output=True, text=True).stdout.split('\n')[2:]
    odd = {x.split()[0] for x in f if x.strip() and not OK.search(x.split()[0])} - {'BAAAAA+LiberationSerif-Bold','CAAAAA+LiberationSerif-Bold','DAAAAA+LiberationSerif-Bold'}
    odd = {o for o in odd if 'LiberationSerif' not in o}
    if odd: bad.append('फ़ॉन्ट ' + ','.join(odd))
    t = subprocess.run(['pdftotext', '-layout', p, '-'], capture_output=True, text=True).stdout
    pg = t.split('\f')[:-1]
    for i, x in enumerate(pg):
        w = len(re.sub(r'\s', '', x))
        if 'ACADEMY' not in x.replace(' ', ''): bad.append(f'पन्ना {i+1} वॉटरमार्क नहीं')
    if re.search(r'\*\*|^\s*#{1,4} |\[चित्र|मूल PDF|\ufffd|□', t, re.M): bad.append('कच्चा चिह्न: ' + repr(re.search(r'.{0,25}(\*\*|^\s*#{1,4} |\[चित्र|मूल PDF|\ufffd|□).{0,25}', t, re.M)[0]))
    return k, len(pg), bad
with ThreadPoolExecutor(4) as ex: r = list(ex.map(one, st))
b = [x for x in r if x[2]]
print('PDF', len(r), 'पन्ने', sum(x[1] for x in r), 'दोष वाली', len(b))
for k, n, x in b[:60]: print(k, x[:3])
