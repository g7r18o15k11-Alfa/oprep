import numpy as np
from sdf import D
import poses
def seq(keys,t):
    """Catmull-Rom through [(time,dict)], missing entries carry over"""
    full=[];cur={}
    for a,k in keys: cur={**cur,**k}; full.append((a,cur))
    base=full[-1][1]; allk=set().union(*[x[1].keys() for x in full]); first=full[0][1]; assert allk==set(first),allk^set(first)
    T=[a for a,_ in full]; i=int(np.clip(np.searchsorted(T,t,'right')-1,0,len(T)-2)); g=lambda j:full[min(max(j,0),len(T)-1)]
    (t0,A),(t1,B),(t2,C),(t3,E)=g(i-1),g(i),g(i+1),g(i+2); u=np.clip((t-t1)/(t2-t1),0,1); o={}
    for k in first:
        a,b,c,d=[np.asarray(x[k],float) for x in (A,B,C,E)]; m1=(c-a)/(t2-t0)*(t2-t1) if t0<t1 else 0*b; m2=(d-b)/(t3-t1)*(t2-t1) if t3>t2 else 0*b
        m1=np.where((b-a)*(c-b)<=0,0,m1); m2=np.where((c-b)*(d-c)<=0,0,m2)
        r=(2*u**3-3*u*u+1)*b+(u**3-2*u*u+u)*m1+(-2*u**3+3*u*u)*c+(u**3-u*u)*m2; o[k]=tuple(r) if r.ndim else float(r)
    return o
def deg(**k):
    f=lambda x:tuple(float(y)*D for y in x) if isinstance(x,tuple) else x*D
    return {a:(b if a in('pos','jaw','wind','lift','hurt','clawL','clawR','breath','tail','lid','gz','wob','face','sword') else f(b)) for a,b in k.items()}
def ground(p,cls,bulk=None):
    if p.get('gz',1)>.0:
        q={**p,'pos':(p['pos'][0],p['pos'][1],0.)}; B=cls(q,bulk) if bulk else cls(q); z=-B.lowest()+p.get('lift',0.); z=z*p.get('gz',1)+p['pos'][2]*(1-p.get('gz',1)); p['pos']=(p['pos'][0],p['pos'][1],z)
    return p
# expressions: mouth(open,smile), look, lid, squint, brow(raise,angry)
FACE={'cool':((0.,.35),(0.,0.),0.,.25,(0.,.55)),'blink':((0.,.35),(0.,0.),1.,.25,(-.2,.5)),'effort':((.35,.3),(0.,0.),0.,.25,(0.,.5)),'shout':((1.,.0),(0.,0.),0.,.35,(.1,1.1)),'pain':((.8,-.6),(0.,0.),.9,.8,(-.2,1.0)),'joy':((.75,1.),(0.,.05),0.,.25,(.9,-.1)),'calm':((0.,.5),(0.,0.),0.,.1,(.2,.2)),'focus':((.0,.15),(.05,.0),0.,.35,(0.,.7))}
# ---------------------------------------------------------------- runner
def runner(a,f):
    c=np.cos;s=np.sin;w=2*np.pi*f
    if a=='run': return poses.run(poses.even(f)),'effort'
    if a=='idle':
        p=dict(ppitch=5*D,cpitch=5*D,hpitch=-8*D,hyaw=0,cyaw=7*c(w)*D,pyaw=-3*c(w)*D,wob=2*w)
        for n,k in (('L',1),('R',-1)):
            u=max(0,k*c(w)); p['hip'+n]=((6+34*u)*D,.05,.06*1); p['kn'+n]=(12+62*u)*D; p['an'+n]=(-10+30*u)*D; p['sh'+n]=((-8-k*22*c(w))*D,20*D,-14*D); p['el'+n]=98*D
        p['pos']=(0,0,.9); p['lift']=.02*abs(s(w)); return p,('blink' if .45<f<.52 else 'focus')
    R=deg(pos=(0,0,.90),ppitch=9,cpitch=5,hpitch=-9,pyaw=0,cyaw=0,hyaw=0,hipL=(30,1,0),knL=20,anL=0,hipR=(-20,1,0),knR=60,anR=25,shL=(-40,18,-14),elL=85,shR=(35,18,-14),elR=100,wob=0,lift=0.,gz=1)
    if a=='jump':
        k=[(0,R),(.18,deg(ppitch=16,hipL=(62,3,0),knL=95,anL=5,hipR=(-34,1,0),knR=14,anR=38,shL=(-65,20,-14),shR=(70,16,-10),elR=80,cyaw=14,gz=0,pos=(0,0,.96),wob=2)),
           (.48,deg(ppitch=24,cpitch=10,hpitch=-24,hipL=(96,3,0),knL=28,anL=-12,hipR=(-18,38,-20),knR=96,anR=18,shL=(-48,38,-14),elL=70,shR=(98,12,-5),elR=42,cyaw=20,pos=(0,0,1.0),wob=5)),
           (.80,deg(ppitch=13,cpitch=5,hpitch=-10,hipL=(34,2,0),knL=14,anL=14,hipR=(34,14,-6),knR=104,shL=(-20,24,-14),shR=(38,18,-10),elR=80,cyaw=6,pos=(0,0,.95),wob=7)),
           (1,deg(ppitch=9,hipL=(6,1,0),knL=34,anL=-16,hipR=(40,1,0),knR=104,anR=8,shL=(20,18,-14),shR=(-45,18,-14),elL=100,cyaw=-14,pos=(0,0,.86),wob=9))]
        return seq(k,f),('joy' if .3<f<.85 else 'effort')
    if a=='stumble':
        k=[(0,R),(.18,deg(ppitch=30,cpitch=14,hpitch=-24,hipL=(48,4,0),knL=66,anL=0,hipR=(-30,4,0),knR=30,anR=32,shL=(75,42,0),elL=35,shR=(58,55,0),elR=30,wob=2)),
           (.42,deg(ppitch=46,cpitch=20,hpitch=-42,hipL=(88,6,0),knL=96,anL=-10,hipR=(-22,8,0),knR=38,anR=36,shL=(105,50,0),elL=22,shR=(-50,60,0),elR=25,cyaw=-14,wob=5)),
           (.68,deg(ppitch=30,cpitch=12,hpitch=-24,hipL=(4,4,0),knL=36,anL=-10,hipR=(72,4,0),knR=88,anR=0,shL=(-35,45,0),elL=50,shR=(65,40,0),elR=50,cyaw=10,wob=7)),(1,{**R,**deg(wob=10)})]
        return seq(k,f),('pain' if .1<f<.75 else 'effort')
    if a=='win':
        h=abs(s(w)); u=.5-.5*c(2*w); p=deg(pos=(0,0,.9),ppitch=-3,cpitch=-6,hpitch=-6,pyaw=0,cyaw=8*c(w),hyaw=-6,hipL=(16+22*u,8,8),knL=24+40*u,anL=-6+30*u,hipR=(2-8*u,8,-8),knR=22+55*u,anR=-14+42*u,shL=(158+10*u,26,0),elL=38-22*u,shR=(162+8*u,24,0),elR=44-26*u); p['wob']=2*w; p['lift']=.16*u; return p,'joy'
# ---------------------------------------------------------------- warrior
WS=deg(pos=(0,0,.86),ppitch=4,cpitch=6,hpitch=-9,pyaw=-22,cyaw=-8,hyaw=26,hipL=(36,8,6),knL=40,anL=0,hipR=(-14,11,-12),knR=24,anR=-14,shL=(26,20,16),elL=84,shR=(12,30,-12),elR=62,sw=30,swy=0,wind=.30,wob=0,lift=0.)
def warrior(a,f):
    s=np.sin;w=2*np.pi*f; p=dict(WS)
    if a=='idle':
        b=s(w); p.update(cpitch=(6-2.0*b)*D,shL=((26+3*b)*D,20*D,16*D),shR=((12+3*b)*D,(30+1.5*b)*D,-12*D),knL=(40+3*b)*D,hipL=((36+1.5*b)*D,8*D,6*D),knR=(24+3*b)*D,hipR=((-14+1.5*b)*D,11*D,-12*D),anR=(-14+1.5*b-3*b)*D,sw=(30+4*s(w-.8))*D,wind=.30+.05*s(w-1),wob=2*w); return p,('blink' if .60<f<.70 else 'cool')
    if a=='attack':
        k=[(0,WS),(.26,deg(pos=(-.10,0,.8),ppitch=-5,cpitch=-4,cyaw=-38,hyaw=52,hipL=(46,9,8),knL=34,anL=-10,hipR=(4,14,-14),knR=48,anR=-24,shR=(152,26,0),elR=62,sw=25,shL=(62,22,10),elL=50,wind=.10,wob=2,hpitch=-6)),
           (.42,deg(pos=(.16,0,.8),ppitch=12,cpitch=10,cyaw=10,hyaw=14,hipL=(62,8,4),knL=62,anL=-8,hipR=(-30,10,-12),knR=16,anR=10,shR=(112,12,0),elR=22,sw=48,shL=(-10,34,10),elL=60,wind=.60,wob=4,hpitch=-18)),
           (.54,deg(pos=(.26,0,.75),ppitch=18,cpitch=16,cyaw=38,hyaw=-14,hipL=(74,8,2),knL=74,anL=-14,hipR=(-36,9,-12),knR=12,anR=20,shR=(48,-14,0),elR=8,sw=58,shL=(-46,38,8),elL=54,wind=.95,wob=6,hpitch=-26)),
           (.72,deg(pos=(.24,0,.76),ppitch=17,cpitch=15,cyaw=40,shR=(34,-16,0),elR=12,sw=54,wind=.72,wob=8)),(1,{**WS,**deg(wob=4*np.pi)})]
        return seq(k,f),('shout' if .3<f<.8 else 'focus')
    if a=='hurt':
        k=[(0,WS),(.25,deg(pos=(-.20,0,.8),ppitch=-20,cpitch=-16,hpitch=22,hyaw=10,hipL=(52,12,8),knL=30,anL=-4,hipR=(18,16,-14),knR=58,anR=-26,shL=(70,58,0),elL=48,shR=(38,66,0),elR=40,sw=20,wind=-.10,wob=2)),(.5,deg(pos=(-.22,0,.8),ppitch=-14,cpitch=-8,hpitch=10,shL=(54,46,0),shR=(26,54,0),wind=.22,wob=5)),(1,{**WS,**deg(wob=4*np.pi)})]
        return seq(k,f),('pain' if .08<f<.75 else 'focus')
    if a=='win':
        b=s(w); p.update(deg(ppitch=-3,cpitch=-7+1.5*b,hpitch=-8,pyaw=-12,cyaw=-4,hyaw=14,hipL=(14,12,10),knL=16,anL=-1,hipR=(-6,13,-12),knR=8,anR=1,shR=(146+3*b,14,0),elR=16-4*b,sw=70,shL=(-18,48,40),elL=92,wind=.42+.05*b)); p['wob']=2*w; return p,'joy'
# ---------------------------------------------------------------- monster
MS=deg(pos=(0,0,.6),ppitch=0,cpitch=16,hpitch=-8,hyaw=0,cyaw=0,hroll=0,shL=(26,26,10),elL=44,shR=(2,28,10),elR=50,hipL=(36,12,20),knL=40,anL=-2,hipR=(14,12,20),knR=48,anR=-34,jaw=.30,tail=0.,breath=0.,hurt=0.,lid=0.,clawL=.5,clawR=.6,lift=0.,gz=1)
def monster(a,f):
    s=np.sin;w=2*np.pi*f; p=dict(MS)
    if a=='idle':
        b=s(w); p.update(deg(cpitch=16-3*b,hpitch=-8+3*s(w-.7),shL=(26+5*b,26+3*b,10),shR=(2+5*b,28+3*b,10),knL=40+4*b,hipL=(36+2*b,12,20),anL=-2-2*b,knR=48+4*b,hipR=(14+2*b,12,20),anR=-34-2*b,elL=44+5*s(w-.6),elR=50+5*s(w-.6))); p.update(jaw=.34+.10*s(w-.5),tail=w,breath=b,clawL=.5+.2*s(w),clawR=.6+.2*s(w+1),lid=(.95 if .30<f<.40 else 0.)); return p
    if a=='attack':
        k=[(0,MS),(.28,deg(pos=(-.12,0,.6),ppitch=-12,cpitch=-6,hpitch=-6,cyaw=-34,hyaw=30,shR=(120,66,0),elR=66,clawR=.15,shL=(48,40,0),elL=40,jaw=.85,tail=1.2,breath=1.,hipL=(44,12,20),knL=36)),
           (.46,deg(pos=(.26,0,.55),ppitch=14,cpitch=20,hpitch=-26,cyaw=14,hyaw=-6,shR=(98,18,0),elR=20,clawR=.45,jaw=1.0,tail=2.4,breath=0.,hipL=(64,12,20),knL=62,anL=-6,hipR=(-24,12,20),knR=28,anR=0)),
           (.60,deg(pos=(.34,0,.52),ppitch=20,cpitch=26,cyaw=42,hyaw=-32,shR=(46,-20,0),elR=24,clawR=.9,shL=(-24,44,0),jaw=.8,tail=3.2)),(.74,deg(pos=(.30,0,.52),shR=(38,-18,0),jaw=.6,tail=4.2)),(1,{**MS,**deg(tail=2*np.pi)})]
        return seq(k,f)
    if a=='hurt':
        k=[(0,{**MS,**deg(hurt=.0)}),(.16,deg(pos=(-.14,0,.6),ppitch=-14,cpitch=-8,hpitch=20,hroll=14,shL=(66,62,0),shR=(50,66,0),elL=30,elR=34,clawL=.1,clawR=.1,jaw=.95,lid=.9,hurt=.32,tail=1.5)),(.45,deg(pos=(-.20,0,.6),ppitch=-10,cpitch=-2,hpitch=12,hroll=-6,hurt=.05,jaw=.7,tail=3.)),(1,{**MS,**deg(tail=2*np.pi)})]
        return seq(k,f)
    if a=='defeat':
        k=[(0,{**MS,**deg(hurt=.0)}),(.14,deg(pos=(-.14,0,.6),ppitch=-16,cpitch=-8,hpitch=20,hroll=16,shL=(70,66,0),shR=(54,70,0),elL=28,elR=30,jaw=1.0,lid=.8,hurt=.36,tail=1.2)),(.38,deg(pos=(-.05,0,.56),ppitch=8,cpitch=18,hpitch=6,hroll=-20,cyaw=12,shL=(20,30,0),shR=(10,34,0),jaw=.55,lid=.45,hurt=.1,tail=2.4,hipL=(60,18,24),knL=80,anL=-20,hipR=(40,18,24),knR=80,anR=-40,gz=1)),
           (.62,deg(pos=(.0,0,.36),ppitch=14,cpitch=30,hpitch=16,hroll=10,cyaw=-6,shL=(34,34,0),elL=20,shR=(28,36,0),elR=20,hipL=(78,24,26),knL=128,anL=-10,hipR=(60,24,26),knR=140,anR=20,lid=.75,hurt=0.,tail=3.,gz=0.)),(1,deg(pos=(.02,0,.33),ppitch=16,cpitch=36,hpitch=26,hroll=16,jaw=.30,lid=1.,shL=(74,40,0),elL=30,shR=(66,42,0),elR=34,tail=3.6))]
        return seq(k,f)
