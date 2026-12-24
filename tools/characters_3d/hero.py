import numpy as np,functools,os
from sdf import *
import human as H, render as R
from human import Body,bounds
BLUE=hexc('1b4fe0');GOLD=hexc('ffc21a');NAVY=hexc('0a1a4a');WHITE=hexc('f2f3f5')
@functools.lru_cache(None)
def headpack(mouth,look,lid,squint,brow,band=True):
    o=[(mesh(lambda P:H.head_d(P,mouth),(-.16,-.14,-.215),(.17,.14,.18),.0032,lambda P,g:H.head_c(P,g,mouth)),'skin')]
    o+=H.eyes(look=look,lid=lid,squint=squint); o.append((H.brows(*brow),'hair')); o.append((_hair(),'hair'))
    if band: o.append((_band(),'band'))
    if mouth[0]>.2: o.append((H.teeth(),'teeth'))
    return o
@functools.lru_cache(None)
def _hair(): return H.hair_young()
@functools.lru_cache(None)
def _band(): return H.band(GOLD)
@functools.lru_cache(None)
def hands(curl,thumb,s,spread,sc=1.12): return H.hand(curl,thumb,s,spread,sc)
@functools.lru_cache(None)
def shoes(): return H.shoe(hexc('f04a1d'),GOLD)
def jersey_tex(p='out/jersey.png'):
    from PIL import Image,ImageDraw,ImageFont
    if os.path.exists(p): return os.path.abspath(p)
    im=Image.new('RGBA',(1024,1024),(255,194,26,0)); d=ImageDraw.Draw(im); f=ImageFont.truetype(os.path.dirname(os.path.abspath(__file__))+'/../../app/assets/fonts/Mukta-ExtraBold.ttf',330)
    d.text((512,470),'ALFA',font=f,anchor='mm',fill=(255,255,255,255),stroke_width=16,stroke_fill=(8,20,64,255)); f=ImageFont.truetype(os.path.dirname(os.path.abspath(__file__))+'/../../app/assets/fonts/Mukta-ExtraBold.ttf',120); d.text((512,668),'ACADEMY',font=f,anchor='mm',fill=(255,194,26,255),stroke_width=6,stroke_fill=(8,20,64,255)); im.save(p); return os.path.abspath(p)
def mats():
    M=R.mat
    return {'skin':M('skin',.46,sss=.2,spec=.45),'eye':M('eye',.08,coat=1),'hair':M('hair',.38,spec=.6,bump=(90,.25,(1,1,.10))),'band':M('band',.6,sheen=.4),'teeth':M('teeth',.2),
     'jersey':M('jersey',.55,sheen=.25,img=jersey_tex()),'cloth':M('cloth',.6,sheen=.25),'cloth2':M('cloth2',.5),'rubber':M('rubber',.6)}
def head_place(B,hp,scale=1.18):
    out=[]; A=B.hd
    for m,k in hp:
        q=dict(m); q['loc']=m['v']; q['v']=A.pts(m['v']*scale); out.append((q,k))
    return out
def runner(p,hp,h=.0065):
    B=Body(p,1.0); o=head_place(B,hp); wob=p.get('wob',0.)
    k=lambda n:hands((.95,1.,1.,1.),.75,n,0.)
    for n,s in (('L',1),('R',-1)):
        o.append((H.bare_arm(B,n),'skin')); o.append((H.bare_leg(B,n),'skin'))
        o.append((xf(hands((.95,1.,1.,1.),.75,s,0.),B.arm[n][2]),'skin'))
        for m,q in shoes(): o.append((xf(m,B.leg[n][2]),q))
        kn=B.leg[n][1]                                                             # sock
        o.append((mesh(lambda P:smax(B.leg_d(P,n,.006),np.abs(kn.inv(P)[:,2]+.335)-.055,.006),*bounds([kn.p((0,0,-.25)),kn.p((0,0,-.40))],.08),.006,lambda P,g:mix(np.repeat(WHITE[None],len(P),0),GOLD,(np.abs(kn.inv(P)[:,2]+.297)<.007).astype(F))),'cloth'))
    o.append((mesh(lambda P:B.neck_d(P),*bounds([B.nk.p((0,0,-.03)),B.nk.p((0,0,.10))],.09),.006,H.skin_col),'skin'))
    # jersey
    def jd(P):
        c=B.ch.inv(P); pl=B.pel.inv(P); d=B.torso_d(P)-.012-.016*ss(.10,-.06,pl[:,2])
        for n in 'LR':
            q=B.arm[n][0].inv(P); z=-q[:,2]; d=smin(d,smax(B.arm_d(P,n,.014+.05*np.clip(z-.02,0,.2)),z-.165,.006),.03)
        fold=.0045*np.sin(pl[:,2]*70+c[:,1]*34+wob)*ss(.10,-.05,c[:,2])+.003*noise(c,30,2)*ss(.2,.0,c[:,2])
        d=smax(d+fold,-(pl[:,2]+.085+.004*np.sin(np.arctan2(pl[:,1],pl[:,0])*3+wob)),.006)
        nk=B.nk.inv(P); return smax(d,-ell(nk,(.030,0,.030),(.082,.080,.066)),.006)
    def jc(P,g):
        c=B.ch.inv(P); r=np.repeat(BLUE[None],len(P),0); y=np.abs(c[:,1]); side=np.abs(c[:,0]+.012)-.026
        r=mix(r,GOLD,ss(.004,-.002,side)*(c[:,2]<.09)*(y>.08)); r=mix(r,WHITE,ss(.004,0,np.abs(side-.010)-.003)*(c[:,2]<.085)*(y>.08))
        for n in 'LR': z=-B.arm[n][0].inv(P)[:,2]; own=(ln(P-B.arm[n][0].p((0,0,-.14)))<.13); r=mix(r,GOLD,ss(.134,.142,z)*own); r=mix(r,WHITE,ss(.004,.002,np.abs(z-.132))*own)
        r=mix(r,GOLD,ss(.018,.012,np.abs(ell(B.nk.inv(P),(.030,0,.030),(.082,.080,.066))))*(c[:,2]>.15)); return r
    def ju(P,g): c=B.ch.inv(P); u=np.stack([.5+c[:,1]/.30,.5+(c[:,2]-.085)/.30,0*c[:,0]],1); u[c[:,0]<.01]=-5; return u
    ap=[B.arm[n][0].p((0,0,-.17)) for n in 'LR']; o.append((mesh(jd,*bounds([B.ch.p((0,0,.27)),B.pel.p((0,.06,-.09)),B.pel.p((0,-.06,-.09)),B.arm['L'][0].t,B.arm['R'][0].t]+ap,.13),h*.72,jc,ju),'jersey'))
    # shorts
    def sd(P):
        pl=B.pel.inv(P); d=cap(pl,(0,.03,-.03),(0,-.03,-.03),.118); dd=None
        for n in 'LR':
            q=B.leg[n][0].inv(P); z=-q[:,2]; e=smax(B.leg_d(P,n,.022+.10*np.clip(z-.05,0,.3)),z-.27,.006); e=smax(e,-smax(B.leg_d(P,n,.010+.10*np.clip(z-.05,0,.3)),-(z-.22),.004),.004); d=smin(d,e,.03)
        return smax(d+.004*noise(pl,26,4),pl[:,2]-.02,.01)
    def sc(P,g):
        r=np.repeat(NAVY[None]*1.6,len(P),0)
        for n,s in (('L',1),('R',-1)): q=B.leg[n][0].inv(P); own=(B.pel.inv(P)[:,1]*s>0); r=mix(r,GOLD,ss(.020,.016,np.abs(q[:,0]))*(q[:,1]*s>.04)*own); r=mix(r,GOLD,ss(-.248,-.252,q[:,2])*own)
        return r
    o.append((mesh(sd,*bounds([B.pel.t]+[B.leg[n][0].p((0,0,-.27)) for n in 'LR'],.17),h,sc),'cloth')); return o

# ------------------------------------------------------------------------------------------------ warrior
STEEL=hexc('2b3f8f');DARK=hexc('14182b');RED=hexc('b3122b');GLOW=hexc('ffe14a')
def emblem_tex(p='out/emblem.png'):
    from PIL import Image,ImageDraw
    if os.path.exists(p): return os.path.abspath(p)
    im=Image.new('RGBA',(1024,1024),(255,214,60,0)); d=ImageDraw.Draw(im); g=(255,205,50,255)
    d.polygon([(512,130),(860,850),(745,850),(512,360),(279,850),(164,850)],fill=g); d.polygon([(250,760),(660,560),(640,520),(800,490),(720,630),(695,595),(270,810)],fill=(255,255,255,255)); im.save(p); return os.path.abspath(p)
def sheet(f,nu=26,nw=30,th=.006):
    """thin cloth from a parametric surface f(u in -1..1, w in 0..1)->xyz"""
    u,w=np.meshgrid(np.linspace(-1,1,nu),np.linspace(0,1,nw),indexing='ij'); P=f(u,w).astype(F); du=np.gradient(P,axis=0);dw=np.gradient(P,axis=1); n=np.cross(du,dw); n/=np.linalg.norm(n,axis=-1,keepdims=True)+1e-9
    A=(P+n*th/2).reshape(-1,3);C=(P-n*th/2).reshape(-1,3); id=np.arange(nu*nw).reshape(nu,nw); q=np.stack([id[:-1,:-1],id[1:,:-1],id[1:,1:],id[:-1,1:]],-1).reshape(-1,4); t=np.concatenate([q[:,[0,1,2]],q[:,[0,2,3]]]); N=nu*nw
    fs=[t,t[:,::-1]+N]
    ring=np.concatenate([id[:,0],id[-1,1:],id[::-1,-1][1:],id[0,::-1][1:]]); a,b=ring[:-1],ring[1:]; fs+= [np.stack([a,a+N,b],1),np.stack([b,a+N,b+N],1)]
    return {'v':np.concatenate([A,C]),'f':np.concatenate(fs).astype(np.int32),'loc':np.concatenate([A,C]),'uw':np.concatenate([np.stack([u,w],-1).reshape(-1,2)]*2)}
def paint(m,c): m['c']=c.astype(F); return m
@functools.lru_cache(None)
def sword():
    o=[]; L=1.16
    def bl(P): w=.050*(1-.22*P[:,0]/L)*np.clip((L-P[:,0])/.13,0,1)**.7+.0005; t=.012*(1-np.abs(P[:,2])/np.maximum(w,.002)*.8); return np.maximum(np.maximum(np.abs(P[:,2])-w,(np.abs(P[:,1])-t)*.8),.10-P[:,0])
    o.append((mesh(bl,(.07,-.03,-.07),(L+.02,.03,.07),.0045,lambda P,g:mix(np.repeat(hexc('fff3a8')[None],len(P),0),hexc('ffb400'),ss(.014,.040,np.abs(P[:,2])))),'glow'))
    gu=lambda P:U(.012,cap(P,(.085,0,-.095),(.075,0,0),.013,.022),cap(P,(.085,0,.095),(.075,0,0),.013,.022),sph(P,(-.105,0,0),.026),ell(P,(.10,0,0),(.05,.018,.030)))
    o.append((mesh(gu,(-.15,-.05,-.13),(.17,.05,.13),.004,lambda P,g:np.repeat(GOLD[None],len(P),0)),'gold'))
    o.append((mesh(lambda P:cap(P,(-.09,0,0),(.07,0,0),.0165)+.0015*np.sin(P[:,0]*220+P[:,2]*60),(-.13,-.03,-.03),(.11,.03,.03),.004,lambda P,g:np.repeat(DARK[None],len(P),0)),'cloth')); return o
@functools.lru_cache(None)
def pauldron(s):
    def f(P):
        S=P*v(1,s,1); d=None
        for i,(c,r) in enumerate((((-.0,.012,.012),(.105,.092,.088)),((0,.036,-.030),(.100,.080,.080)),((0,.050,-.072),(.090,.068,.074)))):
            e=ell(S,c,r); e=smax(e,-(ell(S,c,r)+.014),.003); e=smax(e,-(S[:,2]-c[2]+.030+.35*(S[:,1]-c[1])*0),.004); e=smax(e,-(S[:,1]+.055),.004); d=e if d is None else np.minimum(d,e)
        return smin(d,smax(cap(S,(-.06,.055,.060),(.06,.055,.060),.012),-(S[:,1]),.01),.008)
    def c(P,g):
        S=P*v(1,s,1); r=np.repeat(STEEL[None],len(P),0)
        for z in (.012,-.030,-.072): r=mix(r,GOLD,ss(.013,.009,np.abs(S[:,2]-z+.026))*(ln((S-v(0,.03,z))/v(1,1,9))>.06))
        return mix(r,GOLD,ss(.020,.016,np.hypot(S[:,1]-.055,S[:,2]-.060)))
    return mesh(f,np.array((-.13,-.13,-.16)),np.array((.13,.13,.13)),.0042,c)
@functools.lru_cache(None)
def boots(): return H.shoe(hexc('1c2550'),GOLD,hexc('0b0e1c'))
def wmats():
    M=R.mat; o=mats(); o.update(armor=M('armor',.26,metal=.75,coat=.5,img=emblem_tex()),plate=M('plate',.26,metal=.75,coat=.5),gold=M('gold',.22,metal=.9,coat=.4),suit=M('suit',.65,sheen=.2),cape=M('cape',.7,sheen=.5),glow=M('glow',.3,emit=1.6)); return o
def warrior(p,hp,h=.0065):
    B=Body(p,1.13); o=head_place(B,hp); wob=p.get('wob',0.); wind=p.get('wind',.35)
    for n,s in (('L',1),('R',-1)):
        sh,el,wr=B.arm[n]; hi,kn,an=B.leg[n]; k=[sh.t,el.t,wr.t]
        def ac(P,g): z=-el.inv(P)[:,2]; zz=-sh.inv(P)[:,2]; r=np.repeat(DARK[None]*1.6,len(P),0); return mix(r,GOLD,ss(.006,.003,np.abs(zz-.19))*(z<0))
        o.append((mesh(lambda P:B.arm_d(P,n,.004),*bounds(k,.10),.0065,ac),'suit'))
        def ga(P):                                                                   # gauntlet
            q=el.inv(P); z=-q[:,2]; d=B.arm_d(P,n,.013+.055*np.clip(.11-z,0,.1)); d=smax(d,np.maximum(.045-z,z-.235),.006); return smin(d,smax(cap(q,(.02,s*.045,-.06),(.0,s*.035,-.22),.020,.012),np.maximum(.03-z,z-.235),.005),.012)
        o.append((mesh(ga,*bounds([el.p((0,0,-.03)),wr.t],.10),.0048,lambda P,g:mix(np.repeat(STEEL[None],len(P),0),GOLD,np.maximum(ss(.066,.060,-el.inv(P)[:,2]),ss(.214,.220,-el.inv(P)[:,2])))),'plate'))
        o.append((xf(H.mesh and _glove(s),wr),'suit')); o.append((xf(pauldron(s),sh@T(0,0,.0)@X(Rx(-s*.25)).__matmul__(X())),'plate'))
        o.append((mesh(lambda P:B.leg_d(P,n,.012),*bounds([hi.t,kn.t,an.t],.13),.0075,lambda P,g:np.repeat(DARK[None]*1.6,len(P),0)),'suit'))
        def gr(P):
            q=kn.inv(P); z=-q[:,2]; d=B.leg_d(P,n,.024+.04*np.clip(.16-z,0,.1)); d=smax(d,np.maximum(.075-z,z-.385),.006); kp=smax(ell(q,(.040,0,.005),(.055,.066,.075)),-(q[:,0]-.012),.006); return smin(d,kp,.006)
        o.append((mesh(gr,*bounds([kn.p((0,0,.03)),an.t],.13),.0055,lambda P,g:mix(mix(np.repeat(STEEL[None],len(P),0),GOLD,np.maximum(ss(.094,.088,-kn.inv(P)[:,2])*(kn.inv(P)[:,2]<-.07),ss(.362,.368,-kn.inv(P)[:,2]))),GOLD,ss(.012,.009,np.abs(kn.inv(P)[:,1]))*(kn.inv(P)[:,0]>.02))),'plate'))
        for m,q in boots(): o.append((xf(m,an),q))
    o.append((mesh(lambda P:B.neck_d(P),*bounds([B.nk.p((0,0,-.03)),B.nk.p((0,0,.10))],.09),.006,H.skin_col),'skin'))
    allp=[B.ch.p((0,0,.27)),B.pel.p((0,0,-.12)),B.arm['L'][0].t,B.arm['R'][0].t]
    # belly suit with plates
    def be(P): a=B.ab.inv(P); d=B.torso_d(P)-.012-.006*np.abs(np.sin(a[:,2]*48)); return smax(d,np.maximum(B.ch.inv(P)[:,2]-.02,-B.pel.inv(P)[:,2]-.12),.008)
    o.append((mesh(be,*bounds([B.ch.t,B.pel.p((0,0,-.10))],.20),h,lambda P,g:mix(np.repeat(STEEL[None]*.55,len(P),0),DARK,ss(.35,.1,np.abs(np.sin(B.ab.inv(P)[:,2]*48))))),'plate'))
    def cp(P):
        c=B.ch.inv(P); d=B.torso_d(P)-.026; low=c[:,2]+.055-.35*np.abs(c[:,1])*(c[:,0]>0); d=smax(d,-low,.008); d=smax(d,-(ell(B.nk.inv(P),(.012,0,.050),(.092,.092,.075))),.008)
        for n in 'LR': d=smax(d,-(sph(B.arm[n][0].inv(P),(0,(1 if n=='L' else -1)*.03,-.02),.082)),.01)
        return d+.007*ss(.007,0,np.abs(c[:,1]))*(c[:,0]>0)*(c[:,2]<.035)
    def cc(P,g):
        c=B.ch.inv(P); low=c[:,2]+.055-.35*np.abs(c[:,1])*(c[:,0]>0); r=np.repeat(STEEL[None],len(P),0); r=mix(r,GOLD,ss(.018,.013,low)); return mix(r,GOLD,ss(.020,.014,np.abs(ell(B.nk.inv(P),(.012,0,.050),(.092,.092,.075))))*(c[:,2]>.1))
    def cu(P,g): c=B.ch.inv(P); u=np.stack([.5+c[:,1]/.21,.5+(c[:,2]-.105)/.21,0*c[:,0]],1); u[c[:,0]<.01]=-5; return u
    o.append((mesh(cp,*bounds(allp[:1]+allp[2:]+[B.ch.p((0,0,-.05))],.15),.0052,cc,cu),'armor'))
    def bt(P): q=B.pel.inv(P); d=smax(B.torso_d(P)-.030,np.abs(q[:,2]-.045)-.026,.006); return np.minimum(d,box(q,(.128,0,.045),(.016,.044,.036),.008))
    o.append((mesh(bt,*bounds([B.pel.p((0,.08,.045)),B.pel.p((0,-.08,.045))],.16),.0055,lambda P,g:mix(np.repeat(hexc('3a1f12')[None],len(P),0),GOLD,(ln((B.pel.inv(P)-v(.128,0,.045))*v(1,1,1))<.062).astype(F))),'gold'))
    # tassets: front/back cloth + side plates, follow the thighs
    lf=B.leg['L'][0];rf=B.leg['R'][0]
    for sx in (1,-1):
        def f(u,w):
            mid=.5*(lf.R[:,2]+rf.R[:,2]); dn=-mid/np.linalg.norm(mid); fr=max(lf.p((.09,0,-.2))[0],rf.p((.09,0,-.2))[0]) if sx>0 else min(lf.p((-.09,0,-.2))[0],rf.p((-.09,0,-.2))[0])
            a=B.pel.p((sx*.142,0,.03)); x=a[0]+(np.maximum(0,sx*(fr-a[0]))+.012)*sx*w**1.2-wind*.10*w*w+.012*np.sin(w*7+u*2+wob)*w; y=a[1]+B.pel.R[1,1]*u*(.062-.012*w); z=a[2]-.33*w+.04*np.abs(u)*w-.03*w*w*(1-np.abs(u)); return np.stack([x,y,z],-1)
        m=sheet(f); c=mix(np.repeat(RED[None],len(m['v']),0),GOLD,np.maximum(ss(.80,.86,np.abs(m['uw'][:,0])),ss(.93,.95,m['uw'][:,1]))); o.append((paint(m,c),'cape'))
    # cape
    a,b=B.ch.p((-.085,.150,.225)),B.ch.p((-.085,-.150,.225)); bk=-B.ch.R[:,0]
    def f(u,w):
        r=a*(1+u[...,None])/2+b*(1-u[...,None])/2; sp=1+.55*w; mid=(a+b)/2; r=mid+(r-mid)*sp[...,None]
        fl=.035*np.sin(u*9+wob*.5)*w+.03*np.sin(w*6-wob+u*1.5)*w
        x=r[...,0]+bk[0]*.05*np.sin(np.minimum(w*3,1)*1.57)-(.10+.62*wind)*w**1.25+fl; y=r[...,1]+.05*wind*np.sin(w*4-wob)*w; z=r[...,2]-(1.02-.42*wind)*w**1.02+.05*wind*np.sin(w*5-wob)*w; return np.stack([x,y,np.maximum(z,.03)],-1)
    m=sheet(f,44,48,.007); c=mix(mix(np.repeat(RED[None],len(m['v']),0),RED*.45,ss(.3,1,m['uw'][:,1])*.6),GOLD,np.maximum(ss(.955,.965,np.abs(m['uw'][:,0])),ss(.955,.965,m['uw'][:,1]))); o.append((paint(m,c),'cape'))
    for sx in (1,-1):                                                                # headband tails
        a0=B.hd.p((--.150*-1.18,sx*.012,.052*1.18)); f=lambda u,w:np.stack([a0[0]-(.10+.12*wind)*w-.0*u,a0[1]+.03*sx*w+.012*np.sin(w*6-wob*1.0+sx),a0[2]+u*.014*(1+.5*w)-.16*(1-wind*.6)*w**1.4+.02*np.sin(w*7-wob+sx)],-1); m=sheet(f,5,20,.005); o.append((paint(m,np.repeat(GOLD[None],len(m['v']),0)),'band'))
    if p.get('sword',1): 
        A=B.arm['R'][2]@T(.0,.026,-.092)@Rt(Rz(p.get('swy',0.))@Ry(p.get('sw',0.)))
        for m,q in sword(): o.append((xf(m,A),q))
    return o
@functools.lru_cache(None)
def _glove(s): return H.hand((.95,1.,1.,1.),.9,s,0.,1.18,DARK*1.8)
