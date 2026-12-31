#!/usr/bin/env python3
"""pack_data.py का आउटपुट → Firebase Hosting site "oprep-packs" के /papergen/ पर, REST API से (firebase CLI के बिना)।
मौजूदा live site (master/ आदि) को versions:clone से जस-का-तस रखकर उसमें /papergen/* जोड़ता है — बाकी site नहीं बदलता।
चाबी: env FIREBASE_HOSTING_SA_JSON (केवल "Firebase Hosting Admin"); कभी repo/लॉग में नहीं।
उपयोग: deploy_papergen.py <pack-फ़ोल्डर>   (--dry = केवल गिनती दिखाए, कुछ नहीं बदले)"""
import os, json, gzip, hashlib, time, sys, urllib.request, urllib.parse
import jwt
dry = '--dry' in sys.argv
SRC = [a for a in sys.argv[1:] if not a.startswith('--')][0]
sa = json.loads(os.environ['FIREBASE_HOSTING_SA_JSON']); now = int(time.time())
_a = jwt.encode({'iss': sa['client_email'], 'scope': 'https://www.googleapis.com/auth/firebase.hosting', 'aud': sa['token_uri'], 'iat': now, 'exp': now + 3600}, sa['private_key'], algorithm='RS256')
T = json.load(urllib.request.urlopen(sa['token_uri'], urllib.parse.urlencode({'grant_type': 'urn:ietf:params:oauth:grant-type:jwt-bearer', 'assertion': _a}).encode()))['access_token']
SITE = 'oprep-packs'; API = 'https://firebasehosting.googleapis.com/v1beta1'

def req(method, url, body=None, ctype='application/json', raw=None):
    data = raw if raw is not None else (json.dumps(body).encode() if body is not None else None)
    r = urllib.request.Request(url, data=data, method=method, headers={'Authorization': 'Bearer ' + T, 'Content-Type': ctype})
    try:
        b = urllib.request.urlopen(r, timeout=180).read()
        return json.loads(b) if b.strip() else {}
    except urllib.error.HTTPError as e:
        print(e.code, e.read()[:600]); raise

rel = req('GET', f'{API}/sites/{SITE}/releases?pageSize=1')['releases'][0]
src_v = rel['version']['name']; print('live version', src_v, 'files', rel['version'].get('fileCount'))
names = sorted(f for f in os.listdir(SRC) if f.endswith('.gz') or f == 'manifest.json')
gz = {}; hashes = {}
for n in names:
    g = gzip.compress(open(f'{SRC}/{n}', 'rb').read(), mtime=0); h = hashlib.sha256(g).hexdigest(); gz[h] = g; hashes[f'/papergen/{n}'] = h
print(len(hashes), 'फ़ाइलें जुड़ेंगी, gzip-में', round(sum(len(g) for g in gz.values()) / 1e6, 1), 'MB')
if dry: sys.exit(0)
op = req('POST', f'{API}/sites/{SITE}/versions:clone', {'sourceVersion': src_v, 'finalize': False})
while not op.get('done'):
    time.sleep(3); op = req('GET', f'{API}/{op["name"]}')
if 'error' in op: raise SystemExit(op['error'])
vn = op['response']['name']; print('clone', vn)
cfg = req('GET', f'{API}/{vn}').get('config') or {}
cfg.setdefault('headers', []).append({'glob': '/papergen/**', 'headers': {'Cache-Control': 'public, max-age=300', 'Content-Type': 'application/octet-stream'}})
req('PATCH', f'{API}/{vn}?update_mask=config', {'config': cfg})
pf = req('POST', f'{API}/{vn}:populateFiles', {'files': hashes})
need = pf.get('uploadRequiredHashes', []); up = pf['uploadUrl']; print('upload needed', len(need), 'of', len(hashes))
from concurrent.futures import ThreadPoolExecutor
def put(h):
    for a in range(4):
        try: req('POST', f'{up}/{h}', raw=gz[h], ctype='application/octet-stream'); return
        except Exception:
            if a == 3: raise
list(ThreadPoolExecutor(6).map(put, need))
f = req('PATCH', f'{API}/{vn}?update_mask=status', {'status': 'FINALIZED'}); print('status', f['status'], 'fileCount', f.get('fileCount'))
r = req('POST', f'{API}/sites/{SITE}/releases?versionName={vn}', {'message': 'OPrep: प्रश्न-पत्र जनरेटर डेटा-पैक /papergen/ (PR #13)'}); print('release', r['name'], r['version']['status'])
