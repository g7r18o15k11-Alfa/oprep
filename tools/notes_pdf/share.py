"""Drive पर चढ़ी नोट्स-PDF: sha/md5 मिलान, सूची; --share देने पर हर फ़ाइल 'लिंक वाला देख सके' (फ़ोल्डर नहीं)। python3 -I share.py <folder id> [--share]"""
import configparser,json,sys,time,hashlib,urllib.request,urllib.parse,urllib.error,threading
from concurrent.futures import ThreadPoolExecutor
c=configparser.ConfigParser(); c.read('/tmp/rc.conf'); g=c['gdrive']; tk=json.loads(g['token'])
def tok():
    import subprocess
    subprocess.run(['rclone','--config','/tmp/rc.conf','about','gdrive:'],capture_output=True)   # ताज़ा token वही लिखता है
    c.read('/tmp/rc.conf'); return json.loads(c['gdrive']['token'])['access_token']
T=tok()
def call(m,u,b=None):
    for i in range(14):
        try:
            r=urllib.request.Request('https://www.googleapis.com/drive/v3/'+u,data=json.dumps(b).encode() if b else None,method=m,headers={'Authorization':'Bearer '+T,'Content-Type':'application/json'})
            return json.loads(urllib.request.urlopen(r,timeout=60).read() or b'{}')
        except urllib.error.HTTPError as e:
            if e.code in(403,429,500,503) and i<13: time.sleep(min(2**i,20)); continue
            raise
def ls(fid):
    out=[];pt=''
    while True:
        r=call('GET','files?'+urllib.parse.urlencode({'q':f"'{fid}' in parents and trashed=false",'pageSize':1000,'fields':'nextPageToken,files(id,name,mimeType,size,md5Checksum,permissions(id,type,role))',**({'pageToken':pt} if pt else {})}))
        out+=r['files'];pt=r.get('nextPageToken')
        if not pt: return out
st=json.load(open('/tmp/np/out/state.json')); files={}; bad=[]
folders=[f for f in ls(sys.argv[1]) if f['mimeType'].endswith('folder')]
for d in folders:
    if any(p['type']=='anyone' for p in d.get('permissions',[])): bad.append('फ़ोल्डर सार्वजनिक '+d['name'])
    for f in ls(d['id']):
        k=d['name']+'/'+f['name'][:-4]
        if k in files: bad.append('दोहरी '+k)
        files[k]=f
for k,v in st.items():
    f=files.get(k)
    if not f: bad.append('नहीं '+k); continue
    b=open(f'/tmp/np/out/{k}.pdf','rb').read()
    if hashlib.md5(b).hexdigest()!=f['md5Checksum'] or hashlib.sha256(b).hexdigest()!=v['s']: bad.append('अलग '+k)
bad+=['फ़ालतू '+k for k in files if k not in st]
print('Drive',len(files),'state',len(st),'गड़बड़',len(bad),bad[:5])
if '--share' in sys.argv:
    skip=sys.argv[sys.argv.index('--skip')+1].split(',') if '--skip' in sys.argv else []
    mine=[b for b in bad if b.split(' ',1)[1].split('/')[0] not in skip]; assert not mine,mine[:5]
    need=[f for k,f in files.items() if k in st and k.split('/')[0] not in skip and not any(p['type']=='anyone' for p in f.get('permissions',[]))]; print('खोलनी',len(need))
    with ThreadPoolExecutor(6) as ex: list(ex.map(lambda f: call('POST',f"files/{f['id']}/permissions?fields=id",{'type':'anyone','role':'reader','allowFileDiscovery':False}),need))
if not bad and '--skip' not in sys.argv:
    ix={}
    for k,v in sorted(st.items()):
        t,l=k.rsplit('.',1); ix.setdefault(t,{})[l]={'d':files[k]['id'],'s':v['s'],'n':v['n']}
    # साझा नोट वाले टॉपिक भी उसी PDF पर (ऐप में वही नोट दिखता है)
    sys.path.insert(0,'/tmp/np'); from alias import alias
    al,_=alias('/tmp/wt/app/assets/master/tree.json.gz','/tmp/wt/app/assets/content',ix); own=dict(ix); ix.update({k:own[v] for k,v in al.items()}); print('साझा',len(al))
    json.dump({'v':int(time.time()),'files':ix},open('/tmp/np/index.json','w'),separators=(',',':')); print('index',len(ix))
