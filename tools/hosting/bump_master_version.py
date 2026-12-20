#!/usr/bin/env python3
"""Hosting "oprep-packs" पर मास्टर-पैक का नया संस्करण (जैसे mb12.2 → mb12.3) बिना पूरा पैक दोबारा चढ़ाए।
फ़ाइलें Hosting में content-hash से रखी जाती हैं, इसलिए पुरानी /master/<पुराना v>/X की वही hash नए /master/<नया v>/X पर
लगा देते हैं; केवल बदली फ़ाइलें (आउट-फ़ोल्डर: link_sipahi_notes.py का नतीजा) नई चढ़ती हैं। पुराना v जस का तस रहता है (पुराने APK चलते रहें)।
चलाएँ: python3 tools/hosting/bump_master_version.py [--dry] <आउट-फ़ोल्डर> <पुराना v> <नया v>
चाबी: env FIREBASE_HOSTING_SA_JSON (केवल Hosting Admin); hosts: oauth2, firebasehosting, upload-firebasehosting।
"""
import gzip, hashlib, json, os, sys, time, urllib.error, urllib.parse, urllib.request
import jwt

SITE = 'oprep-packs'
API = 'https://firebasehosting.googleapis.com/v1beta1'
dry = '--dry' in sys.argv
out, OLD, NEW = [a for a in sys.argv[1:] if a != '--dry']

sa = json.loads(os.environ['FIREBASE_HOSTING_SA_JSON'])
now = int(time.time())
a = jwt.encode({'iss': sa['client_email'], 'scope': 'https://www.googleapis.com/auth/firebase.hosting', 'aud': sa['token_uri'], 'iat': now, 'exp': now + 3600}, sa['private_key'], algorithm='RS256')
T = json.load(urllib.request.urlopen(sa['token_uri'], urllib.parse.urlencode({'grant_type': 'urn:ietf:params:oauth:grant-type:jwt-bearer', 'assertion': a}).encode()))['access_token']


def req(method, url, body=None, ctype='application/json', raw=None):
    data = raw if raw is not None else (json.dumps(body).encode() if body is not None else None)
    r = urllib.request.Request(url, data=data, method=method, headers={'Authorization': 'Bearer ' + T, 'Content-Type': ctype})
    try:
        b = urllib.request.urlopen(r, timeout=120).read()
        return json.loads(b) if b.strip() else {}
    except urllib.error.HTTPError as e:
        print(e.code, e.read()[:600])
        raise


def list_files(v):
    res, tok = [], ''
    while True:
        r = req('GET', f'{API}/{v}/files?pageSize=1000' + (f'&pageToken={tok}' if tok else ''))
        res += r.get('files', [])
        tok = r.get('nextPageToken', '')
        if not tok:
            return res


rel = req('GET', f'{API}/sites/{SITE}/releases?pageSize=1')['releases'][0]
src = rel['version']['name']
live = {f['path']: f['hash'] for f in list_files(src)}
old_prefix = f'/master/{OLD}/'
base = {p: h for p, h in live.items() if p.startswith(old_prefix)}
print('live:', src, len(live), 'फ़ाइलें; पुराने v की', len(base))
assert base, 'पुराने v की फ़ाइलें नहीं मिलीं'
assert not any(p.startswith(f'/master/{NEW}/') for p in live), f'{NEW} पहले से मौजूद'

gz, hashes = {}, {}
for root, _, fs in os.walk(out):
    for fn in fs:
        rel_p = os.path.relpath(os.path.join(root, fn), out).replace(os.sep, '/')
        g = gzip.compress(open(os.path.join(root, fn), 'rb').read(), mtime=0)
        h = hashlib.sha256(g).hexdigest()
        gz[h] = g
        hashes['/master/catalog.json' if rel_p == 'catalog.json' else f'/master/{NEW}/{rel_p}'] = h
# नए v में: पुरानी सब फ़ाइलें (वही hash) + बदली हुई
new_map = {p.replace(old_prefix, f'/master/{NEW}/', 1): h for p, h in base.items()}
new_map.update({p: h for p, h in hashes.items() if p != '/master/catalog.json'})
changed = {p for p in hashes if p != '/master/catalog.json'}
print(f'नए v में {len(new_map)} फ़ाइलें, चढ़ने वाली {len(hashes)} (बदली {len(changed)} + catalog)')
if dry:
    sys.exit(0)
op = req('POST', f'{API}/sites/{SITE}/versions:clone', {'sourceVersion': src, 'finalize': False})
while not op.get('done'):
    time.sleep(2)
    op = req('GET', f"{API}/{op['name']}")
if 'error' in op:
    sys.exit(f"clone असफल: {op['error']}")
vn = op['response']['name']
allmap = dict(new_map)
allmap['/master/catalog.json'] = hashes['/master/catalog.json']
pf = req('POST', f'{API}/{vn}:populateFiles', {'files': allmap})
for h in pf.get('uploadRequiredHashes', []):
    req('POST', f"{pf['uploadUrl']}/{h}", raw=gz[h], ctype='application/octet-stream')
f = req('PATCH', f'{API}/{vn}?update_mask=status', {'status': 'FINALIZED'})
n_old, n_new = len(live), len(list_files(vn))
print('final:', f['status'], n_new, '(पहले', n_old, ')')
assert n_new >= n_old + len(base) - 1, 'फ़ाइलें कम — release नहीं किया'
print('release:', req('POST', f'{API}/sites/{SITE}/releases?versionName={vn}', {'message': f'मास्टर पैक {NEW}: सिपाही ALFA स्टडी नोट्स कड़ियाँ'})['name'])
