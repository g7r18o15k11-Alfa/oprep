#!/usr/bin/env python3
"""out_packs/ को Firebase Hosting site "oprep-packs" (प्रोजेक्ट oprep-c9bea) पर REST API से चढ़ाना — firebase CLI के बिना।
चाबी: env FIREBASE_HOSTING_SA_JSON (service account, role केवल "Firebase Hosting Admin")। चाबी कभी repo/लॉग में नहीं।
ढाँचा: /master/catalog.json (5 मिनट cache) + /master/<v>/<path> (immutable)। हर deploy पूरी site बदलता है,
इसलिए out_packs/ में वह सब होना चाहिए जो site पर रहना है। ज़रूरी host: oauth2, firebasehosting, upload-firebasehosting (.googleapis.com)।
18 दिसं 2026 (mb12.2): मूल mb12.1 पैक (बैकअप, पेपर सहित, बिट-हूबहू) + build.py से बना नया tree.json.gz + 209 notes/ncert।
"""
import os,json,gzip,hashlib,time,urllib.request,urllib.parse,sys
import jwt
sa=json.loads(os.environ['FIREBASE_HOSTING_SA_JSON']); now=int(time.time())
_a=jwt.encode({'iss':sa['client_email'],'scope':'https://www.googleapis.com/auth/firebase.hosting','aud':sa['token_uri'],'iat':now,'exp':now+3600},sa['private_key'],algorithm='RS256')
T=json.load(urllib.request.urlopen(sa['token_uri'],urllib.parse.urlencode({'grant_type':'urn:ietf:params:oauth:grant-type:jwt-bearer','assertion':_a}).encode()))['access_token']
SITE='oprep-packs'; API='https://firebasehosting.googleapis.com/v1beta1'
SRC=sys.argv[1] if len(sys.argv)>1 else os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','out_packs')
cat=json.load(open(f'{SRC}/catalog.json')); V=cat['v']
def req(method,url,body=None,ctype='application/json',raw=None):
    data=raw if raw is not None else (json.dumps(body).encode() if body is not None else None)
    r=urllib.request.Request(url,data=data,method=method,headers={'Authorization':'Bearer '+T,'Content-Type':ctype})
    try:
        b=urllib.request.urlopen(r,timeout=120).read()
        return json.loads(b) if b.strip() else {}
    except urllib.error.HTTPError as e: print(e.code,e.read()[:500]); raise
files={f'/master/{V}/{p}':f'{SRC}/{p}' for p in cat['files']}
files['/master/catalog.json']=f'{SRC}/catalog.json'
gz={}; hashes={}
for path,fp in files.items():
    g=gzip.compress(open(fp,'rb').read(),mtime=0); h=hashlib.sha256(g).hexdigest(); gz[h]=g; hashes[path]=h
cfg={'headers':[
 {'glob':'/master/catalog.json','headers':{'Cache-Control':'public, max-age=300'}},
 {'glob':'/master/*/**','headers':{'Cache-Control':'public, max-age=31536000, immutable','Content-Type':'application/octet-stream'}}]}
v=req('POST',f'{API}/sites/{SITE}/versions',{'config':cfg}); vn=v['name']; print('version',vn)
pf=req('POST',f'{API}/{vn}:populateFiles',{'files':hashes})
need=pf.get('uploadRequiredHashes',[]); up=pf['uploadUrl']; print('upload needed',len(need),'of',len(hashes))
from concurrent.futures import ThreadPoolExecutor
def put(h):
    for a in range(4):
        try: req('POST',f'{up}/{h}',raw=gz[h],ctype='application/octet-stream'); return
        except Exception as e:
            if a==3: raise
list(ThreadPoolExecutor(8).map(put,need))
print('uploaded')
f=req('PATCH',f'{API}/{vn}?update_mask=status',{'status':'FINALIZED'}); print('status',f['status'],'fileCount',f.get('fileCount'))
r=req('POST',f'{API}/sites/{SITE}/releases?versionName={vn}',{'message':f'OPrep मास्टर-पैक {V}: 209 NCERT नोट्स (हिंदी+English)'}); print('release',r['name'],r['version']['status'])
