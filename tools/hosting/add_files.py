#!/usr/bin/env python3
"""Hosting site "oprep-packs" पर कुछ फ़ाइलें *जोड़ना* — बाकी site (master/, media/, notes) जस की तस।
deploy_rest.py पूरी site बदलता है; यह चालू release का version clone करके उसमें केवल दी गई फ़ाइलें जोड़ता है।
चलाएँ: python3 tools/hosting/add_files.py [--dry] /j/index.html=firebase/hosting/j/index.html ...
चाबी: env FIREBASE_HOSTING_SA_JSON (केवल Hosting Admin)। host: oauth2, firebasehosting, upload-firebasehosting।
"""
import os, sys, json, gzip, hashlib, time, urllib.request, urllib.parse, urllib.error
import jwt

SITE = 'oprep-packs'
API = 'https://firebasehosting.googleapis.com/v1beta1'
args = [a for a in sys.argv[1:] if a != '--dry']
dry = '--dry' in sys.argv
pairs = [a.split('=', 1) for a in args]
assert pairs and all(p[0].startswith('/') and os.path.isfile(p[1]) for p in pairs), 'जोड़ी: /served/path=local/file'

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


rel = req('GET', f'{API}/sites/{SITE}/releases?pageSize=1')['releases'][0]
src = rel['version']
print('live:', src['name'], src.get('fileCount'), 'files')
if dry:
    sys.exit(0)
op = req('POST', f'{API}/sites/{SITE}/versions:clone', {'sourceVersion': src['name'], 'finalize': False})
while not op.get('done'):
    time.sleep(2)
    op = req('GET', f"{API}/{op['name']}")
if 'error' in op:
    sys.exit(f"clone असफल: {op['error']}")
vn = op['response']['name']
print('clone:', vn)
gz, hashes = {}, {}
for path, fp in pairs:
    g = gzip.compress(open(fp, 'rb').read(), mtime=0)
    h = hashlib.sha256(g).hexdigest()
    gz[h] = g
    hashes[path] = h
pf = req('POST', f'{API}/{vn}:populateFiles', {'files': hashes})
for h in pf.get('uploadRequiredHashes', []):
    req('POST', f"{pf['uploadUrl']}/{h}", raw=gz[h], ctype='application/octet-stream')
f = req('PATCH', f'{API}/{vn}?update_mask=status', {'status': 'FINALIZED'})


def count(v):
    # finalize के जवाब में fileCount नहीं आता — फ़ाइल-सूची गिनकर जाँच
    n, tok = 0, ''
    while True:
        r = req('GET', f'{API}/{v}/files?pageSize=1000' + (f'&pageToken={tok}' if tok else ''))
        n += len(r.get('files', []))
        tok = r.get('nextPageToken', '')
        if not tok:
            return n


old_n, new_n = count(src['name']), count(vn)
print('final:', f['status'], new_n, 'files (पहले', old_n, ')')
assert new_n >= old_n, 'फ़ाइलें घटीं — release नहीं किया'
r = req('POST', f'{API}/sites/{SITE}/releases?versionName={vn}', {'message': 'जोड़ा: ' + ', '.join(hashes)})
print('release:', r['name'])
