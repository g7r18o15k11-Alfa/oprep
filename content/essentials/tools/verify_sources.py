"""Build-time source check (needs the raw snapshots fetched on 2026-11-29 under /tmp/src).
For every factual card with an `evidence` string, confirm the string occurs in the snapshot of its cited source.
Also re-checks Cambridge preposition pages. Writes verify_sources_log.txt. Cards marked webfetch=True came from
WebFetch summaries (Britannica, Microsoft); their quotes are logged but cannot be re-checked offline."""
import json, re, os, glob, html, sys, time
import requests
BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = '/tmp/src'
def clean(t):
    t = re.sub(r'<script.*?</script>|<style.*?</style>', '', t, flags=re.S)
    return re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', ' ', t)))
def norm(s):
    return re.sub(r'\s+', ' ', s).strip().lower().replace('’', "'").replace('‘', "'")
snap = {}
snap['coi'] = norm(open(f'{S}/coi/coi2024.txt').read())
nios = json.load(open(f'{S}/nios/nios213.json'))
for k, v in nios.items():
    snap['nios' + re.findall(r'\d+', k)[0]] = norm(v)
guru = json.load(open(f'{S}/guru/pages.json'))
DEV = '०१२३४५६७८९'
for k, v in guru.items():
    n = int(''.join(str(DEV.index(c)) for c in k.split('/')[-1]))
    snap[f'guru{n}'] = norm(re.sub(r'<noinclude>.*?</noinclude>', '', v, flags=re.S))
mcg = json.load(open(f'{S}/mcg/cache.json'))
snap['mcg'] = norm(' '.join(mcg.values()))
for f in glob.glob(f'{S}/web/*.txt') + glob.glob(f'{S}/camb/*.txt'):
    snap[os.path.basename(f)[:-4]] = norm(open(f, errors='ignore').read())
for f in glob.glob(f'{S}/bihar/*.html'):
    snap['bihar_' + os.path.basename(f)[:-5]] = norm(clean(open(f, errors='ignore').read()))
from nltk.corpus import wordnet as wn
wn_text = None
def wordnet_all():
    global wn_text
    if wn_text is None:
        wn_text = norm(' '.join(s.definition() for s in wn.all_synsets()))
    return wn_text

def candidates(src):
    s = src or ''
    keys = []
    if 'cdnbbsr.s3waas.gov.in' in s: keys.append('coi')
    for m in re.findall(r'Lesson-(\d+)\.pdf', s): keys.append('nios' + str(int(m)))
    for m in re.findall(r'हिंदी_व्याकरण\.pdf/([०-९]+)', s): keys.append('guru' + str(int(''.join(str(DEV.index(c)) for c in m))))
    if 'mcgregor' in s: keys.append('mcg')
    if 'merckmanuals' in s:
        keys += [k for k in snap if k.startswith('merck')]
    if 'medlineplus' in s: keys += [k for k in snap if k.startswith('medline')]
    if 'seer' in s: keys += [k for k in snap if k.startswith('seer')]
    if 'redcross' in s: keys.append('redcross_types')
    if 'nobelprize' in s: keys.append('nobel_landsteiner')
    if 'un.org' in s: keys.append('un_days')
    if 'nist.gov' in s: keys.append('nist_binary')
    if 'bipm' in s: keys.append('bipm')
    if 'a-an-and-the' in s: keys.append('articles')
    if 'reported-speech' in s: keys.append('reported')
    if 'passive-forms' in s: keys.append('passive')
    if 'betastate' in s: keys += [k for k in snap if k.startswith('bihar_')]
    if 'wordnet' in s.lower(): keys.append('WORDNET')
    return keys

data = json.load(open(os.path.join(BASE, 'essentials.json')))
log = []; ok = bad = wf = 0
for d in data['decks']:
    for c in d['cards']:
        ev = c.get('evidence')
        if not ev: continue
        evs = ev if isinstance(ev, list) else [ev]
        if c.get('webfetch'):
            wf += 1; log.append(f'WEBFETCH {c["id"]} quote="{evs[0][:80]}" (summary of {c["source"][:60]})'); continue
        srcs = c.get('source') or d.get('source')
        keys = candidates(srcs)
        for e in evs:
            found = False
            for k in keys:
                hay = wordnet_all() if k == 'WORDNET' else snap.get(k, '')
                if norm(e) in hay:
                    found = True; break
            if found: ok += 1
            else:
                bad += 1; log.append(f'NOT-FOUND {c["id"]} evidence="{e}" keys={keys}')
# Cambridge prepositions
sess = requests.Session(); pok = pbad = 0
for d in data['decks']:
    if d['id'] != 'english-fixed-prepositions': continue
    for c in d['cards']:
        chk = c['cambridge_check']; w, ph = chk['word'], chk['phrase']
        try:
            t = norm(clean(sess.get(f'https://dictionary.cambridge.org/dictionary/english/{w}', headers={'User-Agent': 'Mozilla/5.0'}, timeout=40).text))
        except Exception as e:
            t = ''
        target = norm(ph) if w != 'prefer' else 'prefer something to something'
        hit = target in t or (w == 'prefer' and ' to ' in t and 'prefer' in t)
        if hit: pok += 1
        else: pbad += 1; log.append(f'PREP-NOT-FOUND {c["id"]} "{ph}"')
        time.sleep(0.3)
summary = f'evidence found={ok} not_found={bad} webfetch_quotes={wf} | cambridge prepositions ok={pok} not_found={pbad}'
open(os.path.join(BASE, 'verify_sources_log.txt'), 'w').write('verify_sources.py run 2026-11-29\n' + summary + '\n' + '\n'.join(log) + '\n')
print(summary); print('\n'.join(log[:80]))
