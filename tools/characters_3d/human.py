"""Parametric game-hero body: head, hands, shoes (rigid, cached) + limbs/cloth (rebuilt per pose)."""
import numpy as np,functools
from sdf import *
SK=hexc('b8733f'); SKR=hexc('a34d2c'); SKD=hexc('7d4324'); LIP=hexc('9a4a3a'); HAIR=hexc('17100d')
# ---------------------------------------------------------------- head (origin = skull centre, +x = face)
EY=.042; EZ=.004; EX=.079; ER=.034
def head_d(P,m,age=0):
    """m: mouth openness 0..1, plus smile -1..1"""
    op,sm=m
    Q=P*v(1,1,1); S=P.copy(); S[:,1]=np.abs(S[:,1])
    d=ell(P,(-.012,0,.048),(.122,.104,.112))
    d=smin(d,ell(P,(.030,0,-.040),(.080,.079,.092)),.05)
    d=smin(d,cap(S,(-.018,.074,-.045),(.052,.036,-.112-op*.012),.022,.024),.045)      # jaw line
    d=smin(d,ell(P,(.082,0,-.122-op*.014),(.024,.030,.021)),.035)                       # chin
    d=smin(d,ell(S,(.066,.056,-.034+sm*.004),(.030,.026,.024)),.035)                   # cheek
    d=smin(d,cap(S,(.103,.012,.036),(.078,.070,.040),.013,.012),.028)                  # brow ridge
    d=smax(d,-ell(S,(.121,.043,EZ),(.024,.030,.017)),.024)                              # socket
    n=cap(P,(.108,0,.024),(.127,0,-.030),.0080,.0105); n=U(.012,n,ell(P,(.129,0,-.034),(.0135,.0125,.0105)),ell(S,(.117,.0130,-.038),(.0115,.0085,.0085)))
    d=smin(d,n,.018)
    d=smax(d,-ell(S,(.122,.0070,-.0475),(.007,.0040,.0045)),.004)
    # lips
    y=S[:,1]; w=.031+sm*.006; bend=sm*.010*(y/w)**2
    L=P.copy(); L[:,2]-=bend; Lx=S.copy(); Lx[:,2]-=bend; zu=-.076+op*.004; zl=-.090-op*.020
    up=cap(Lx,(.1135,.005,zu),(.092,w,zu-.005),.0054,.0030); lo=cap(Lx,(.1125,0,zl),(.092,w*.9,zl+.006+op*.010),.0068,.0030)
    d=smin(d,U(.004,up,lo),.009)
    slit=ell(L,(.118,0,(zu+zl)/2),(.034,w*.95,.0016+op*.0125)); d=smax(d,-slit,.004)
    # ears
    er=smax(ell(S,(-.008,.108,-.008),(.026,.012,.037)),-ell(S,(-.004,.120,-.006),(.015,.010,.024)),.008); d=smin(d,er,.010)
    d=smin(d,cap(P,(-.022,0,-.07),(-.035,0,-.20),.062,.066),.04)
    if age: d=d+age*(.0022*np.exp(-((S[:,1]-.052-(-.045-S[:,2])*.25)/.004)**2)*ss(-.095,-.06,S[:,2])*ss(.05,.08,P[:,0])*(S[:,2]<-.03)+.0013*np.maximum(0,np.sin(P[:,2]*420))*ss(.055,.07,P[:,2])*ss(.05,.09,P[:,0]))
    return d
def head_c(P,g,m,age=0,stub=.35):
    op,sm=m; y=np.abs(P[:,1]); z=P[:,2]; x=P[:,0]
    c=np.repeat(SK[None],len(P),0)
    c=mix(c,SKR,.45*np.exp(-(((y-.062)/.026)**2+((z+.030)/.026)**2))*ss(.03,.06,x))
    c=mix(c,SKR,.45*np.exp(-((y/.018)**2+((z+.037)/.016)**2))*ss(.11,.125,x)); c=mix(c,SKR,.5*ss(.10,.112,y))
    c=mix(c,SKD,.55*np.exp(-(((y-.043)/.030)**2+((z-EZ)/.016)**2))*ss(.05,.08,x))
    bend=sm*.010*(y/(.031+sm*.006))**2; w=.031+sm*.006; q=z-bend; zu=-.076+op*.004; zl=-.090-op*.020
    lip=ss(.0075,.0058,np.abs(q-zu))+ss(.0088,.0070,np.abs(q-zl)); lip=np.clip(lip,0,1)*ss(w+.004,w-.004,y)*ss(.080,.094,x); c=mix(c,LIP,.8*lip)
    ins=ss(.0,-.004,ell(P*v(1,1,1)-np.stack([0*z,0*z,bend],1).astype(F),(.118,0,(zu+zl)/2),(.03,w*.93,.0012+op*.0115)))*ss(.112,.100,x)*(x>.06); c=mix(c,hexc('2a0806'),ins)
    if stub: 
        s=ss(-.055,-.085,z)*ss(-.03,.03,x)*(1-lip); s=np.maximum(s,ss(.010,.004,np.abs(z+.0635))*ss(.036,.028,y)*ss(.09,.1,x)); c=mix(c,hexc('33211a'),stub*s*ss(-.20,-.13,z))
    return c
def eyes(look=(0,0),lid=.0,squint=0.,iris='3a1d0c'):
    """list of (mesh,material). lid 0=open 1=closed; look = yaw,pitch in rad"""
    out=[]; I=hexc(iris)
    for s in (1,-1):
        c=(EX,s*EY,EZ); d0=v(np.cos(look[0]+s*.06)*np.cos(look[1]),np.sin(look[0]+s*.06),np.sin(look[1])); d0/=np.linalg.norm(d0)
        def col(P,g):
            n=(P-v(*c)); n/=ln(n)[:,None]; a=np.arccos(np.clip(n@d0,-1,1)); r=np.repeat(hexc('f3efe9')[None],len(P),0)
            r=mix(r,I*.45,ss(.60,.56,a)); r=mix(r,I*1.9,ss(.52,.48,a)*ss(.2,.5,a)); r=mix(r,np.zeros(3,F)+.004,ss(.30,.26,a))
            up=v(0,0,1); h=d0+v(.05,-.20,.26); h/=np.linalg.norm(h); r=mix(r,np.ones(3,F)*3.,ss(.15,.11,np.arccos(np.clip(n@h,-1,1)))); return r
        out.append((mesh(lambda P:sph(P,c,ER),np.array(c)-ER-.006,np.array(c)+ER+.006,.0016,col),'eye'))
        # lids: shell cut by two tilted planes
        ou=.012+lid*-.030-squint*.006; lo=-.0135+squint*.007+lid*.004
        def lids(P):
            q=P-v(*c); yy=q[:,1]*s; sh=ln(q)-(ER+.0018-.0014*ss(.0,-.012,q[:,2]))
            top=-(q[:,2]-(ou-yy*yy*9+yy*.03)); bot=q[:,2]-(lo+yy*yy*6+yy*.05)
            return smax(sh,np.minimum(top,bot),.0022)
        def lc(P,g):
            q=P-v(*c); yy=q[:,1]*s; e=np.abs(q[:,2]-(ou-yy*yy*9+yy*.03)); r=np.repeat(SK[None],len(P),0); r=mix(r,SKD,.45*(q[:,2]>0)); return mix(r,hexc('080504'),ss(.0042,.0026,e)*(q[:,2]>lo+.002)*ss(.012,.02,q[:,0]))
        out.append((mesh(lids,np.array(c)-ER-.01,np.array(c)+ER+.01,.0016,lc),'skin'))
    return out
def brows(raise_=0.,ang=0.,col=HAIR,thick=1.):
    """ang>0 = stern (inner ends down)"""
    def f(P):
        S=P.copy(); S[:,1]=np.abs(S[:,1]); z=.0375+raise_*.010
        a=[(.1165,.0165,z-ang*.012),(.111,.036,z+.0065-ang*.002),(.098,.055,z+.0065+ang*.004),(.080,.070,z-.002+ang*.003)]
        return chain(S,a,[.0058*thick,.0066*thick,.0056*thick,.002],k=.004)
    return mesh(f,(.05,-.09,.0),(.15,.09,.08),.0018,lambda P,g:np.repeat(col[None],len(P),0))
def teeth():
    return mesh(lambda P:smax(ell(P,(.070,0,-.080),(.040,.032,.016)),P[:,2]+.0775,.002),(.02,-.04,-.10),(.12,.04,-.06),.002,lambda P,g:np.repeat(hexc('efe9dd')[None],len(P),0))
def hair_young():
    rng=np.random.default_rng(4); L=[]
    def row(x,zs,n,w,out,up,side,r):
        for y in np.linspace(-w,w,n):
            j=rng.uniform(-1,1,3); z=zs-3.2*y*y; a=np.array([x-1.6*y*y,y,z]); t=np.array([out+.012*j[0],side+.35*y+.010*j[1],up*(1-18*y*y)+.012*j[2]])
            L.append((a,a+t*.55+np.array([0,0,.012]),a+t,r*(1-.12*abs(j[0]))))
    row(.070,.118,7,.072,.050,.050,.022,.0235); row(.040,.142,7,.075,.036,.058,.022,.025); row(.005,.150,7,.078,.012,.056,.020,.026); row(-.035,.146,7,.08,-.020,.046,.016,.026); row(-.075,.125,6,.075,-.044,.034,.012,.026); row(-.105,.085,5,.065,-.040,.010,.006,.024)
    def base(P):
        S=P.copy(); S[:,1]=np.abs(S[:,1]); d=ell(P,(-.018,0,.052),(.1265,.1095,.113))
        line=P[:,0]-(.062-ss(.05,.1,S[:,1])*.044+(P[:,2]-.09)*.6); d=smax(d,line,.012)
        d=smax(d,-(P[:,2]+.050+ss(.02,-.08,P[:,0])*.045),.01); sk=U(.05,ell(P,(-.012,0,.048),(.122,.104,.112)),ell(P,(.030,0,-.040),(.080,.079,.092)))-.0035
        sb=smax(sk,np.maximum(np.abs(P[:,0]-.024)-.010,np.abs(P[:,2]-.02)-.042),.006); d=smax(d,-ell(S,(-.004,.112,-.012),(.026,.03,.036)),.008); return smin(d,sb,.008)
    def f(P):
        d=base(P)
        for a,b,c,r in L: d=smin(d,chain(P,[a,b,c],[r,r*.66,.003]),.0075)
        return d
    def col(P,g):
        c=np.repeat(HAIR[None],len(P),0); c=mix(c,hexc('5a3a22'),.55*ss(.15,.21,P[:,2]+.2*P[:,0])); return mix(c,SK*.5,.45*ss(.045,-.04,P[:,2]))
    return mesh(f,(-.20,-.15,-.13),(.18,.17,.25),.003,col)
def band(col=hexc('d8f03a')):
    def f(P): 
        q=P.copy(); q[:,2]-=P[:,0]*.10; d=ell(q,(-.016,0,.056),(.1335,.1165,.121)); return smax(d,np.abs(q[:,2]-.071)-.0125,.004)
    return mesh(f,(-.18,-.15,.02),(.15,.15,.14),.0028,lambda P,g:np.repeat(col[None],len(P),0))
# ---------------------------------------------------------------- hand: +z up the wrist, fingers toward -z, palm toward +x... thumb side = +t
def hand_d(P,curl=(1,1,1,1),thumb=.8,s=1,spread=0.,sc=1.):
    """right/left via s (thumb points to +x for hanging arm, palm faces the thigh: inner = -s*y)"""
    P=P/sc; Q=P.copy(); Q[:,1]*=s                       # now inner (palm) = -y
    d=box(Q,(.002,0,-.050),(.039,.0155,.044),.014)
    d=smin(d,cap(Q,(0,0,.02),(0,0,-.02),.026,.027),.025)
    for i in range(4):
        x=.030-.0205*i; L=[.044,.050,.046,.036][i]; c=curl[i]; r=.0118-.0008*i; p=np.array([x,.0,-.088]); a=0; pts=[p]
        for j,(l,k) in enumerate(((L,1.45),(L*.68,1.75),(L*.5,1.0))):
            a+=c*k; p=p+np.array([spread*(1.5-i)*.35*l,-np.sin(a)*l,-np.cos(a)*l]); pts.append(p)
        f=chain(Q,pts,[r*1.06,r,r*.94,r*.84],k=.004); d=smin(d,f,.008)
    a=thumb; p0=np.array([.026,-.006,-.022]); p1=p0+np.array([.030,-.016,-.022]); p2=p1+np.array([.016-.026*a,-.014*a-.004,-.030]); p3=p2+np.array([.006-.026*a,-.010*a,-.024+.006*a])
    d=smin(d,chain(Q,[p0,p1,p2,p3],[.0165,.0145,.0122,.0102],k=.006),.010)
    return d*sc
def hand(curl=(1,1,1,1),thumb=.8,s=1,spread=0.,sc=1.,glove=None):
    def col(P,g):
        c=np.repeat((SK if glove is None else glove)[None],len(P),0)
        return mix(c,SKR,.25*ss(-.07,-.10,P[:,2])) if glove is None else c
    return mesh(lambda P:hand_d(P,curl,thumb,s,spread,sc),np.array((-.10,-.13,-.26))*sc,np.array((.16,.13,.07))*sc,.0030*sc,col)
# ---------------------------------------------------------------- shoe (origin = ankle, +x = toe). ankle height .078
AH=.078
def shoe(c1=hexc('11307a'),c2=hexc('d8f03a'),sole=hexc('f4f4f0')):
    def foot2(P,g=0):
        x=P[:,0]; w=.046+.010*ss(-.02,.10,x)-.004*ss(.12,.19,x); cx=.012*ss(0,.12,x)*0
        q=np.stack([x-np.clip(x,-.038,.142),P[:,1]-cx],1); return ln(q)-w-g
    def up(P):
        x,z=P[:,0],P[:,2]+AH; top=.098-.052*ss(.0,.15,x); d=smax(foot2(P,-.002),z-top,.030); d=smax(d,.02-z,.004)
        return smin(d,cap(P,(-.012,0,-.02),(-.014,0,.022),.047,.045),.03)
    def upc(P,g):
        x,z=P[:,0],P[:,2]+AH; c=np.repeat(c1[None],len(P),0); y=np.abs(P[:,1])
        sw=np.abs((x-.02)-(z-.055)*1.4); c=mix(c,c2,ss(.012,.009,sw)*ss(.028,.034,y)*(z<.085)); c=mix(c,c2,ss(-.066,-.072,x)*(z>.03)); c=mix(c,sole,ss(.022,.018,y)*ss(.03,.05,x)*ss(.12,.10,x)*(np.sin(x*380)>0)*(g[:,2]>.3)); c=mix(c,hexc('0a1430'),ss(.012,.016,z-.085)); return c
    def so(P):
        z=P[:,2]+AH; toe=.016*ss(.11,.20,P[:,0])+.008*ss(-.05,-.09,P[:,0]); z=z-toe
        return smax(smax(foot2(P,.004),z-.030,.006),-z,.006)
    def soc(P,g): z=P[:,2]+AH; c=np.repeat(sole[None],len(P),0); return mix(c,c2,ss(.011,.008,z-.016*ss(.11,.20,P[:,0])))
    return [(mesh(up,(-.12,-.08,-.09),(.22,.08,.06),.0035,upc),'cloth2'),(mesh(so,(-.12,-.08,-.09),(.22,.08,-.01),.0035,soc),'rubber')]
# ---------------------------------------------------------------- skeleton
class Body:
    UL,FL,TH,SH=.265,.245,.425,.415; SW,HW=.185,.092
    def __init__(s,p,bulk=1.):
        g=lambda k,d=0.: p.get(k,d); s.p=p; s.b=bulk
        s.pel=T(*g('pos',(0,0,.925)))@Rt(Rz(g('pyaw'))@Ry(g('ppitch'))@Rx(g('proll')))
        s.ab=s.pel@T(0,0,.10)@Rt(Rz(g('cyaw')*.5)@Ry(g('cpitch')*.5)@Rx(g('croll')*.5))
        s.ch=s.ab@T(0,0,.13)@Rt(Rz(g('cyaw')*.5)@Ry(g('cpitch')*.5)@Rx(g('croll')*.5))
        s.nk=s.ch@T(-.012,0,.275)@Rt(Rz(g('hyaw')*.4)@Ry(g('hpitch')*.4+.10)@Rx(g('hroll')*.4)); s.hd=s.nk@T(.030,0,.185)@Rt(Rz(g('hyaw')*.6)@Ry(g('hpitch')*.6-.10)@Rx(g('hroll')*.6))
        s.leg={};s.arm={}
        for n,k in (('L',1),('R',-1)):
            f,a,t=g('hip'+n,(0,0.04,0)); h=s.pel@T(0,k*s.HW,-.035)@Rt(Ry(-f)@Rx(k*a)@Rz(k*t)); kn=h@T(0,0,-s.TH)@Rt(Ry(g('kn'+n,.05))); an=kn@T(0,0,-s.SH)@Rt(Ry(g('an'+n,0.)))
            s.leg[n]=(h,kn,an)
            f,a,t=g('sh'+n,(0,.12,0)); sh=s.ch@T(0,k*s.SW,.190+g('shrug'+n))@Rt(Ry(-f)@Rx(k*a)@Rz(k*t)); el=sh@T(0,0,-s.UL)@Rt(Ry(-g('el'+n,.15))); wr=el@T(0,0,-s.FL)@Rt(Rz(-k*g('tw'+n,0.))@Ry(-g('wr'+n,0.))@Rx(k*g('wa'+n,0.)))
            s.arm[n]=(sh,el,wr)
    def lowest(s):
        z=9
        for n in 'LR':
            an=s.leg[n][2]; 
            for q in ((-.085,0,-AH),(.12,0,-AH),(.185,0,-AH+.016)): z=min(z,an.p(q)[2])
        return z
    # bare limbs in world space
    def leg_d(s,P,n,g=0.):
        h,k,a=s.leg[n]; b=s.b; p=h.inv(P); q=k.inv(P)
        d=cap(p,(0,0,-.01),(0,0,-s.TH),.083*b,.056*b); d=smin(d,ell(p,(.024,0,-.17),(.064*b,.066*b,.18)),.04); d=smin(d,ell(p,(-.030,0,-.21),(.050*b,.056*b,.17)),.04)
        e=cap(q,(0,0,0),(-.004,0,-s.SH),.053*b,.035*b); e=smin(e,ell(q,(-.030,0,-.125),(.044*b,.047*b,.115)),.035); e=smin(e,ell(q,(.036,0,-.005),(.026,.034,.036)),.03)
        return smin(d,e,.03)-g
    def arm_d(s,P,n,g=0.):
        sh,el,w=s.arm[n]; b=s.b; p=sh.inv(P); q=el.inv(P)
        d=cap(p,(0,0,0),(0,0,-s.UL),.054*b,.040*b); d=smin(d,ell(p,(.016,0,-.135),(.042*b,.041*b,.085)),.03); d=smin(d,ell(p,(-.018,0,-.13),(.040*b,.040*b,.10)),.03)
        e=cap(q,(0,0,0),(0,0,-s.FL),.041*b,.0265); e=smin(e,ell(q,(.006,0,-.065),(.043*b,.044*b,.085)),.03)
        return smin(d,e,.025)-g
    def torso_d(s,P):
        b=s.b; c=s.ch.inv(P); a=s.ab.inv(P); p=s.pel.inv(P)
        d=ell(c,(-.008,0,.095),(.112*b,.168*b,.165)); S=c.copy(); S[:,1]=np.abs(S[:,1])
        d=smin(d,ell(S,(.055,.070,.105),(.052*b,.078*b,.062)),.035)                      # pecs
        d=smin(d,ell(S,(-.050,.085,.11),(.055*b,.080,.12)),.04)
        d=smin(d,cap(S,(-.018,.03,.255),(-.012,.150,.205),.045*b,.050*b),.05)               # traps
        d=smin(d,ell(a,(0,0,.035),(.094,.128,.15)),.07); d=smin(d,ell(p,(-.006,0,-.005),(.108,.150,.115)),.07); d=smin(d,ell(np.abs(p)*v(0,1,0)+p*v(1,0,1),(-.055,.062,-.045),(.070,.078,.080)),.05)
        for n in 'LR': d=smin(d,sph(s.arm[n][0].inv(P),(0,0,-.012),.066*b),.05)
        return d
    def neck_d(s,P): q=s.nk.inv(P); return cap(q,(-.01,0,-.06),(.012,0,.13),.060*s.b,.053)
def bounds(pts,pad): p=np.array(pts); return p.min(0)-pad,p.max(0)+pad
def skin_col(P,g): return np.repeat(SK[None],len(P),0)
def bare_leg(B,n,h=.006): k=B.leg[n]; lo,hi=bounds([k[0].t,k[1].t,k[2].t],.11); return mesh(lambda P:B.leg_d(P,n),lo,hi,h,skin_col)
def bare_arm(B,n,h=.0055): k=B.arm[n]; lo,hi=bounds([k[0].t,k[1].t,k[2].t],.09); return mesh(lambda P:B.arm_d(P,n),lo,hi,h,skin_col)
