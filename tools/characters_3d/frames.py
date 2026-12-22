"""frames.py char out W H at_z dist lens az samples  anim:i/n ..."""
import sys,time,os,numpy as np,random
import render as R,hero,monster as Mo,anims
from human import Body
ch,out,W,H,az_,zz,vh,sm=sys.argv[1],sys.argv[2],int(sys.argv[3]),int(sys.argv[4]),float(sys.argv[5]),float(sys.argv[6]),float(sys.argv[7]),int(sys.argv[8]); os.makedirs(out,exist_ok=True)
dist=11; R.reset(W,H,sm,1); lens=36*dist/(vh*max(W,H)/H); R.rig(at=(float(os.environ.get('CX',0)),0,zz),dist=dist,h=1.0,lens=lens,az=az_)
M=Mo.mmats() if ch=='monster' else hero.wmats() if ch=='warrior' else hero.mats()
for j in sys.argv[9:]:
    a,r=j.split(':'); i,n=map(int,r.split('/')); fn=f'{out}/{a}_{i:02d}.png'
    if os.path.exists(fn): continue
    loop=a in('run','idle','win'); f=i/n if loop else i/(n-1); t=time.time(); R.clear()
    if ch=='monster': p=anims.ground(anims.monster(a,f),Mo.Beast); parts=Mo.monster(p)
    else:
        p,e=getattr(anims,ch)(a,f)
        if a!='run' and p.get('gz',1)>0: p=anims.ground(p,Body,1.13 if ch=='warrior' else 1.)
        parts=getattr(hero,ch)(p,hero.headpack(*anims.FACE[e]))
    for m,k in parts: R.add(m,M[k])
    R.shoot(os.path.abspath(fn)); print(a,i,round(time.time()-t,1),flush=True)
