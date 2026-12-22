import sys,time,os; import render as R,guru as G; from sdf import D; from anims import seq,deg
out=sys.argv[1]; N=int(sys.argv[2]); os.makedirs(out,exist_ok=True)
R.reset(480,560,16,1); R.rig(at=(0,0,1.30),dist=9,h=.6,lens=36*9/1.30,az=70); M=G.mats()
B0=dict(pos=(0,0,.925),cpitch=2,hpitch=1,hyaw=0,hroll=0,cyaw=0,shL=(6,10,0),elL=22,shR=(6,10,0),elR=22,twR=0,hipL=(0,3,0),hipR=(0,3,0),wob=0)
X=lambda op=0,sm=.6,lx=0,ly=0,lid=0,br=.3,an=0,**k:{**deg(**k),'op':op,'sm':sm,'lx':lx,'ly':ly,'lid':lid,'br':br,'an':an}
up=dict(shR=(12,16,-10),elR=84,twR=-60); fin=dict(shR=(34,24,0),elR=124,twR=12); th=dict(shR=(44,8,-34),elR=128,twR=30)
K=[(0,X(**B0)),(.7,X(cyaw=-4,hpitch=3)),(1.2,X(hyaw=-22,lx=-.38,ly=-.18,hpitch=5)),(1.9,X(hyaw=-22,lx=-.38,ly=-.18)),(2.4,X(hyaw=24,lx=.38,ly=.12,hpitch=-4)),(3.0,X(hyaw=24,lx=.38,ly=.12)),
   (3.6,X(hyaw=10,lx=.25,ly=.36,hpitch=-8,hroll=7,sm=.0,br=.8,an=.2,**th)),(4.7,X(hyaw=8,lx=-.2,ly=.36,hroll=5,sm=.0,br=.8,an=.2)),
   (5.3,X(op=.62,sm=1.,br=.9,an=-.1,hyaw=0,hroll=-5,hpitch=3,**up)),(5.7,X(op=.62,sm=1.,br=.9,an=-.1,hpitch=-3,elR=92)),(6.0,X(op=.62,sm=1.,br=.9,an=-.1,hpitch=4,elR=84)),(6.6,X(op=.62,sm=1.,br=.9,an=-.1,hpitch=0)),
   (7.2,X(op=0,sm=-.2,br=0,an=1.,hyaw=-6,hroll=0,hpitch=6,**fin)),(7.5,X(sm=-.2,br=0,an=1.,elR=112)),(7.8,X(sm=-.2,br=0,an=1.,elR=126)),(8.1,X(sm=-.2,br=0,an=1.,elR=112)),(8.4,X(op=.25,sm=-.2,br=0,an=1.,elR=126)),(8.9,X(sm=0,br=.1,an=.7)),(9.6,X(**B0)),(10,X(**B0))]
f0=B0; full=[];
for t,k in K: full.append((t,k))
ks=set().union(*[k.keys() for _,k in full]); f=dict(full[0][1]); assert ks==set(f),ks^set(f)
for j in map(int,sys.argv[3:]):
    fn=f'{out}/g_{j:03d}.png'
    if os.path.exists(fn): continue
    t=10*j/N; tt=time.time(); p=seq(full,t); e=[p.pop(k) for k in('op','sm','lx','ly','lid','br','an')]; p['cpitch']+=.012*__import__('math').sin(t*2*3.1416/2.5)
    for b in (.55,2.15,5.1,8.75,9.7):
        d=abs(t-b); e[4]=max(e[4],1. if d<.07 else .5 if d<.13 else 0)
    hR='point' if 6.95<t<9.15 else 'thumb' if 5.0<t<=6.95 else 'chin' if 3.3<t<=5.0 else 'relax'
    R.clear(); o,B,ja=G.guru(p,((e[0],e[1]),(e[2],e[3]),e[4],-.35,(e[5],e[6])),'relax',hR)
    for m,q in o+G.buttons(B,ja): R.add(m,M[q])
    R.shoot(os.path.abspath(fn)); print('g',j,round(time.time()-tt,1),flush=True)
