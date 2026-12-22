import numpy as np
from sdf import D
def per(keys,x):
    """periodic Catmull-Rom through (phase,value) keys"""
    t=np.array([k[0] for k in keys]);n=len(t); V=np.array([k[1] for k in keys],float); x=x%1; i=np.searchsorted(t,x,'right')-1
    g=lambda j:(t[j%n]+j//n,V[j%n]); (t0,a),(t1,b),(t2,c),(t3,d)=g(i-1),g(i),g(i+1),g(i+2); u=(x-t1)/(t2-t1); m1=(c-a)/(t2-t0)*(t2-t1); m2=(d-b)/(t3-t1)*(t2-t1)
    return (2*u**3-3*u*u+1)*b+(u**3-2*u*u+u)*m1+(-2*u**3+3*u*u)*c+(u**3-u*u)*m2
HIP=[(0,36),(.15,6),(.32,-27),(.45,-16),(.60,27),(.76,66),(.89,56)]
KNE=[(0,20),(.15,36),(.32,14),(.45,72),(.60,112),(.76,92),(.89,42)]
ANK=[(0,-4),(.15,-16),(.32,34),(.45,28),(.60,10),(.76,-2),(.89,-6)]
def run(f):
    """one stride, f in [0,1)"""
    from human import Body
    c=lambda a:np.cos(2*np.pi*a); w=c(f-.78); p=dict(ppitch=9*D,cpitch=5*D,hpitch=-9*D,pyaw=-9*w*D,cyaw=24*w*D,hyaw=-13*w*D,proll=3*np.sin(4*np.pi*f)*D*0+4*c(f-.15)*D,croll=-5*c(f-.15)*D)
    for n,o in (('L',0),('R',.5)):
        g=f+o; a=c(g-.78); p['hip'+n]=(per(HIP,g)*D,.02,0); p['kn'+n]=per(KNE,g)*D; p['an'+n]=per(ANK,g)*D; p['sh'+n]=((-14-50*a)*D,(16+4*a)*D,-14*D); p['el'+n]=(98-20*a)*D
    p['pos']=(0,0,.9); q=f%.5/.5
    z=lambda x:-Body({**p,**_legs(x),'pos':(0,0,0)}).lowest()
    def _st(s): return z(s)
    if q<=.64: h=z(f)
    else:
        a,b=(np.floor(f/.5)*.5+.32),(np.floor(f/.5)*.5+.5); u=(f-a)/(b-a); h=z(a)*(1-u)+z(b-1e-4)*u+.07*4*u*(1-u); h=max(h,z(f)+.01)
    p['pos']=(0,0,h); p['wob']=4*np.pi*f; return p
def _legs(f): return {k+n:v for n,o in (('L',0),('R',.5)) for k,v in (('hip',(per(HIP,f+o)*D,.02,0)),('kn',per(KNE,f+o)*D),('an',per(ANK,f+o)*D))}
