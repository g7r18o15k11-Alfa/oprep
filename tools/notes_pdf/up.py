import json,sys,time,os,urllib.request,urllib.error
from concurrent.futures import ThreadPoolExecutor
src=open('/tmp/np/share.py').read(); exec(src[:src.index("st=json.load")])
ROOT=sys.argv[1]; LIM=float(sys.argv[2]) if len(sys.argv)>2 else 1e9; t0=time.time()
st=json.load(open('/tmp/np/out/state.json'))
fo={d['name']:d['id'] for d in ls(ROOT)}
for e in {k.split('/')[0] for k in st}-set(fo): fo[e]=call('POST','files?fields=id',{'name':e,'mimeType':'application/vnd.google-apps.folder','parents':[ROOT]})['id']
have={f"{e}/{f['name'][:-4]}":f for e,i in fo.items() for f in ls(i)}
import hashlib
todo=[k for k in st if k not in have or have[k]['md5Checksum']!=hashlib.md5(open(f'out/{k}.pdf','rb').read()).hexdigest()]
todo.sort(key=lambda k:not k.startswith('sipahi'))
print('चढ़ी',len(have),'बाकी',len(todo),flush=True); lim=[0,0]
def one(k):
    if time.time()-t0>LIM: return 0
    e,n=k.split('/'); b=open(f'out/{k}.pdf','rb').read(); old=have.get(k)
    meta={'name':n+'.pdf','mimeType':'application/pdf',**({} if old else {'parents':[fo[e]]})}
    body=b'--Xq7\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n'+json.dumps(meta).encode()+b'\r\n--Xq7\r\nContent-Type: application/pdf\r\n\r\n'+b+b'\r\n--Xq7--'
    u='https://www.googleapis.com/upload/drive/v3/files'+('/'+old['id'] if old else '')+'?uploadType=multipart&fields=id'
    for i in range(14):
        try:
            urllib.request.urlopen(urllib.request.Request(u,data=body,method='PATCH' if old else 'POST',headers={'Authorization':'Bearer '+T,'Content-Type':'multipart/related; boundary=Xq7'}),timeout=90).read(); lim[0]+=1; return 1
        except urllib.error.HTTPError as x:
            lim[1]+=1
            if lim[1]<4: print(x.code,x.read()[:300],flush=True)
            if x.code in(403,429,500,503): time.sleep(min(2**i,20)+hash(k)%7); continue
            raise
    return 0
with ThreadPoolExecutor(8) as ex: r=sum(ex.map(one,todo))
print('अब चढ़ीं',r,'सीमा से रुके',lim[1],'सेकंड',round(time.time()-t0))
