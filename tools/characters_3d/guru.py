import numpy as np,functools
from sdf import *
import human as H, hero
from human import Body,bounds
GREY=hexc('a9a7a6');CREAM=hexc('0f6e74');MAR=hexc('f0dfb8');GOLD=hexc('e0a526')
SCALE=1.18
@functools.lru_cache(None)
def hair():
    rng=np.random.default_rng(3); L=[]
    for x,z,n,w,o,u,r in ((.058,.114,8,.076,-.030,.066,.021),(.02,.138,8,.082,-.048,.052,.024),(-.03,.143,8,.086,-.062,.034,.026),(-.08,.118,7,.084,-.066,.006,.027),(-.112,.070,7,.078,-.050,-.034,.027),(-.105,.010,6,.074,-.040,-.050,.024)):
        for y in np.linspace(-w,w,n): a=np.array([x-1.6*y*y,y,z-3.4*y*y]); t=np.array([o,.4*y+.02+rng.uniform(-.006,.006),u-6*y*y*(u>0)]); L.append((a,a+t*.5+np.array([0,0,.010]),a+t,r))
    def f(P):
        S=P.copy();S[:,1]=np.abs(S[:,1]); d=ell(P,(-.018,0,.052),(.1275,.1105,.113)); line=P[:,0]-(.052-ss(.05,.1,S[:,1])*.040+(P[:,2]-.09)*.5); d=smax(d,line,.012); d=smax(d,-(P[:,2]+.055+ss(.02,-.08,P[:,0])*.05),.01)
        sk=U(.05,ell(P,(-.012,0,.048),(.122,.104,.112)),ell(P,(.030,0,-.040),(.080,.079,.092)))-.005; d=smax(d,-ell(S,(-.004,.112,-.012),(.026,.03,.036)),.008); d=smin(d,smax(sk,np.maximum(np.abs(P[:,0]-.022)-.012,np.abs(P[:,2]-.0)-.065),.006),.008)
        for a,b,c,r in L: d=smin(d,chain(P,[a,b,c],[r,r*.8,.005]),.010)
        return d+.0012*np.sin(P[:,1]*260+P[:,2]*90)
    return mesh(f,(-.23,-.17,-.15),(.16,.18,.25),.003,lambda P,g:mix(mix(np.repeat(GREY[None],len(P),0),hexc('3c3836'),.75*ss(-.35,.75,np.sin(P[:,1]*120+P[:,0]*50+P[:,2]*30))),hexc('dcdad6'),.8*ss(.02,-.05,P[:,2])*ss(-.09,-.03,P[:,0])))
@functools.lru_cache(None)
def beard(m):
    op,sm=m
    def f(P):
        S=P.copy();S[:,1]=np.abs(S[:,1]); x,y,z=P[:,0],S[:,1],P[:,2]; h=H.head_d(P,(op,sm)); th=.0042+.0050*ss(-.085,-.12,z)*ss(.02,.07,x)
        top=z-(-.066-.030*ss(.055,.030,y)+.075*ss(.064,.088,y)); d=smax(h-th,np.maximum(top,-(x+.004)),.010); d=smin(d,ell(P,(.088,0,-.134-op*.014),(.020,.024,.020)),.02)
        zl=-.090-op*.020; d=smax(d,-ell(P,(.12,0,(-.076+zl)/2-.001+sm*.002),(.04,.036+sm*.006,.017+op*.011)),.006)
        mu=chain(S,[(.121,.004,-.0600+0*sm),(.113,.020,-.0635),(.100,.040,-.0675),(.090,.054,-.054)],[.0088,.0100,.0070,.0020],k=.004); d=smin(d,mu,.005); a=np.arctan2(P[:,1],P[:,0]); return d+.0013*np.sin(a*70+z*80)
    return mesh(f,(-.03,-.12,-.20),(.15,.12,.03),.0027,lambda P,g:mix(np.repeat(hexc('b9b6b2')[None],len(P),0),hexc('4a4643'),.7*ss(-.2,.8,np.sin(np.arctan2(P[:,1],P[:,0])*46+P[:,2]*60))*(1-ss(-.072,-.066,P[:,2])*(np.abs(P[:,1])<.058)*(P[:,0]>.085))))
@functools.lru_cache(None)
def glasses():
    def f(P):
        S=P.copy();S[:,1]=np.abs(S[:,1]); q=S-v(.121,.043,.000); q=q@Rz(.20); r=np.hypot(q[:,1],q[:,2]+.001); d=np.sqrt((r-.0345)**2+q[:,0]**2)-.0026
        d=np.minimum(d,cap(S,(.124,.0,.008),(.123,.0105,.006),.0030)); return np.minimum(d,chain(S,[(.113,.079,.010),(.100,.100,.012),(-.005,.116,.012),(-.030,.116,-.010)],[.0030,.0030,.0028,.0026]))
    return mesh(f,(-.05,-.13,-.05),(.14,.13,.05),.0021,lambda P,g:np.repeat(hexc('d79a22')[None],len(P),0))
@functools.lru_cache(None)
def _head(m): return mesh(lambda P:H.head_d(P,m,1),(-.16,-.14,-.215),(.17,.14,.18),.003,lambda P,g:H.head_c(P,g,m,stub=0))
@functools.lru_cache(None)
def _brow(b): return H.brows(*b,col=hexc('5b5653'),thick=1.35)
def headpack(mouth,look,lid,squint,brow):
    q=lambda x,n:round(round(x*n)/n,3); m=(q(mouth[0],8),q(mouth[1],5)); o=[(_head(m),'skin')]+H.eyes(look=look,lid=lid,squint=squint)+[(_brow((q(brow[0],6),q(brow[1],6))),'ghair'),(hair(),'ghair'),(beard(m),'ghair'),(glasses(),'rim')]
    if m[0]>.2:o.append((H.teeth(),'teeth'))
    return o
HANDS={'open':((.12,.08,.10,.16),.05,.35),'relax':((.38,.45,.5,.55),.4,.1),'point':((.0,1.,1.,1.),.85,0.),'fist':((.95,1.,1.,1.),.8,0.),'thumb':((.95,1.,1.,1.),-1.1,0.),'chin':((.05,.95,1.,1.),-.3,0.)}
@functools.lru_cache(None)
def hand(k,s): c,t,sp=HANDS[k]; return H.hand(c,t,s,sp,1.12)
def mats():
    import render as R; M=hero.mats(); M.update(ghair=R.mat('ghair',.55,spec=.4,sheen=.3,bump=(90,.35,(1,1,.10))),rim=R.mat('rim',.2,metal=.9,coat=.5),kurta=R.mat('kurta',.75,sheen=.35,bump=(260,.10,(1,1,1))),jacket=R.mat('jacket',.65,sheen=.4,bump=(320,.18,(1,1,1))),gold=R.mat('gold',.22,metal=.9,coat=.4)); return M
def guru(p,face,hL='relax',hR='relax',h=.0065):
    B=Body(p,1.04); o=hero.head_place(B,headpack(*face),SCALE)
    for n,s,k in (('L',1,hL),('R',-1,hR)):
        sh,el,wr=B.arm[n]; o.append((xf(hand(k,s),wr),'skin')); o.append((mesh(lambda P:B.arm_d(P,n),*bounds([el.p((0,0,-.12)),wr.t],.08),.006,H.skin_col),'skin'))
        def sl(P):
            q=sh.inv(P);e=el.inv(P); d=B.arm_d(P,n,.017+.030*ss(-.05,-.24,e[:,2])*(ln(P-wr.t)<.35)); fa=ss(.02,-.02,cap(e,(0,0,-.02),(0,0,-.30),.0)-cap(q,(0,0,0),(0,0,-B.UL+.02),.0)); d=smax(d,np.where(fa>.5,-e[:,2]-.225,-.1),.006); return d+fa*.004*np.sin(e[:,2]*75+e[:,0]*30)*ss(-.02,-.10,e[:,2])*ss(-.24,-.16,e[:,2])+.0035*np.sin(q[:,2]*60+q[:,1]*25)
        o.append((mesh(sl,*bounds([sh.t,el.t,wr.t],.12),.006,lambda P,g:mix(np.repeat(CREAM[None],len(P),0),GOLD,ss(.006,.002,np.abs(-el.inv(P)[:,2]-.205)-.005)*(ln(P-wr.t)<.1))),'kurta'))
    o.append((mesh(lambda P:B.neck_d(P),*bounds([B.nk.p((0,0,-.03)),B.nk.p((0,0,.10))],.09),.006,H.skin_col),'skin'))
    def ku(P):
        c=B.ch.inv(P);pl=B.pel.inv(P); d=B.torso_d(P)-.014; z=pl[:,2]; r=np.sqrt((pl[:,0]/.80)**2+pl[:,1]**2); a=np.arctan2(pl[:,1],pl[:,0]); sk=(r-(.178+.10*np.clip(-z,0,.6)+.008*np.sin(a*9)*ss(0,-.3,z)))*.85; d=smin(d,smax(sk,z-.02,.03),.08); d=smax(d,-(z+.46),.006)
        nk=B.nk.inv(P); col=smax(cap(nk,(-.004,0,-.06),(.006,0,.030),.074,.071),nk[:,2]-.022+.25*(nk[:,0]),.004); d=smin(d,col,.012); return smax(d,-cap(nk,(0,0,-.02),(.012,0,.2),.064,.062),.004)
    o.append((mesh(ku,*bounds([B.pel.p((0,.16,-.47)),B.pel.p((0,-.16,-.47)),B.ch.p((0,.1,.33)),B.ch.p((0,-.1,.33))],.15),h,lambda P,g:mix(np.repeat(CREAM[None],len(P),0),GOLD,ss(.004,.002,np.abs(np.abs(B.ch.inv(P)[:,1])-.020)-.0015)*(B.ch.inv(P)[:,0]>0)*(B.ch.inv(P)[:,2]>.0)*(B.ch.inv(P)[:,2]<.21))),'kurta'))
    def ja(P): return ku(P)
    # shawl: a folded band lying on the kurta over the left shoulder, front and back
    def sh_(P):
        c=B.ch.inv(P);pl=B.pel.inv(P); y=pl[:,1]*ss(.35,.05,pl[:,2])+c[:,1]*(1-ss(.35,.05,pl[:,2])); q=y-.118-.10*np.clip(pl[:,2]-.1,-.4,.35)*0; d=ku(P); sl=B.arm['L'][0].inv(P); d=smin(d,sph(sl,(0,-.01,.0),.080),.04)
        f=.006*np.sin(q*150+pl[:,2]*3)+.003*np.sin(q*70); d=np.maximum(d-.020-f,-(d-.002)); lo=np.where(pl[:,0]>0,-.30,-.40); return smax(smax(d,np.abs(q)-.066,.008),lo-pl[:,2],.006)
    def shc(P,g):
        c=B.ch.inv(P);pl=B.pel.inv(P); y=pl[:,1]*ss(.35,.05,pl[:,2])+c[:,1]*(1-ss(.35,.05,pl[:,2])); r=np.repeat(MAR[None],len(P),0); e=np.abs(np.abs(y-.118)-.050); r=mix(r,hexc('b5261e'),ss(.009,.007,e)); r=mix(r,GOLD,ss(.0035,.002,e)); lo=np.where(pl[:,0]>0,-.30,-.40); return mix(r,hexc('b5261e'),ss(.05,.045,np.abs(pl[:,2]-lo-.045)+.03))
    o.append((mesh(sh_,*bounds([B.pel.p((.12,.12,-.42)),B.pel.p((-.12,.12,-.42)),B.ch.p((0,.12,.30))],.12),.0052,shc),'jacket'))
    return o,B,ja
def buttons(B,ja):
    from skimage import measure
    o=[]
    for fr,z in ((B.ch,.175),(B.ch,.115),(B.ch,.055)):
        xs=np.linspace(.05,.32,140); P=np.array([fr.p((x,.016,z)) for x in xs],F); d=ja(P); i=np.argmax(d>0); q=P[i]; o.append((mesh(lambda P:ell((P-q)@fr.R,(0,0,0),(.007,.0115,.0115)),q-.016,q+.016,.0022,lambda P,g:np.repeat(GOLD[None],len(P),0)),'gold'))
    return o
