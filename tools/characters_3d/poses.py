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
RUN_AZ=44   # camera angle the runner is rendered from
def stride(az=RUN_AZ,N=320):
    """phase table that makes the planted foot cross the screen at one steady speed, and the stride length in metres"""
    from human import Body,AH
    r=np.array([np.cos(az*D),np.sin(az*D),0]); B=[Body(run(i/N)) for i in range(N)]; X=np.linspace(-.085,.185,28); Q=np.stack([X,0*X,-AH+.016*np.clip((X-.12)/.065,0,1)],1); v=np.full(N,np.nan)
    for i in range(N):
        if (i/N)%.5>.32: continue                       # both feet in the air
        a=B[i].leg['L' if i/N<.5 else 'R'][2]; k=a.pts(Q)[:,2].argmin(); v[i]=(a.pts(Q[k:k+1])-B[(i+1)%N].leg['L' if i/N<.5 else 'R'][2].pts(Q[k:k+1]))[0]@r
    bad=np.isnan(v); i=np.arange(3*N); w=np.tile(v,3); ok=~np.isnan(w); v=np.interp(i,i[ok],w[ok])[N:2*N]; c=np.r_[0,np.cumsum(v)]; return c/c[-1],float(c[-1])
def even(u):
    c,_=stride(); return float(np.interp(u,c,np.linspace(0,1,len(c))))
