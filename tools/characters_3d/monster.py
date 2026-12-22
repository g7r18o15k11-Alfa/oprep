import numpy as np,functools
from sdf import *
from human import Body,bounds
SKINS={'dar':('7a35d6','3a1390','d9a6ff','ff8a1e')}
BONE=hexc('efe0bd')
class Beast(Body):
    UL,FL,TH,SH=.40,.40,.27,.25; SW,HW=.37,.20
    def __init__(s,p):
        super().__init__(p); g=lambda k,d=0.:p.get(k,d)
        s.pel=T(*g('pos',(0,0,.62)))@Rt(Rz(g('pyaw'))@Ry(g('ppitch'))@Rx(g('proll'))); s.ab=s.pel@T(.02,0,.16)@Rt(Rz(g('cyaw')*.5)@Ry(g('cpitch')*.5)@Rx(g('croll')*.5)); s.ch=s.ab@T(.02,0,.22)@Rt(Rz(g('cyaw')*.5)@Ry(g('cpitch')*.5)@Rx(g('croll')*.5))
        s.hd=s.ch@T(.27,0,.30)@Rt(Rz(g('hyaw'))@Ry(g('hpitch'))@Rx(g('hroll'))); s.jaw=s.hd@T(.02,0,-.08)@Rt(Ry(g('jaw',.15)))
        for n,k in (('L',1),('R',-1)):
            f,a,t=g('hip'+n,(.35,.15,.3)); h=s.pel@T(0,k*s.HW,-.06)@Rt(Ry(-f)@Rx(k*a)@Rz(k*t)); kn=h@T(0,0,-s.TH)@Rt(Ry(g('kn'+n,.7))); an=kn@T(0,0,-s.SH)@Rt(Ry(g('an'+n,-.35))); s.leg[n]=(h,kn,an)
            f,a,t=g('sh'+n,(.3,.35,0)); sh=s.ch@T(.02,k*s.SW,.20)@Rt(Ry(-f)@Rx(k*a)@Rz(k*t)); el=sh@T(0,0,-s.UL)@Rt(Ry(-g('el'+n,.6))); wr=el@T(0,0,-s.FL)@Rt(Ry(-g('wr'+n,.0))); s.arm[n]=(sh,el,wr)
        w=g('tail'); s.tl=[s.pel.p(q) for q in ((-.10,0,0),(-.34,.05*np.sin(w),-.16),(-.60,.16*np.sin(w-.7),-.26),(-.84,.24*np.sin(w-1.4),-.18),(-1.0,.26*np.sin(w-2.0),.02))]
    def lowest(s): return min(s.leg[n][2].p(q)[2] for n in 'LR' for q in ((-.10,0,-.10),(.20,0,-.10)))
    def tips(s,n):
        """finger chains of a hand"""
        k=1 if n=='L' else -1; w=s.arm[n][2]; c=s.p.get('claw'+n,.5); o=[]
        for i,y in enumerate((-.075,0,.075)):
            a=c*.7; p0=np.array((y*1.0,-k*.0,-.10)); p1=p0+np.array((y*.5,-k*np.sin(a)*.10,-np.cos(a)*.10)); a+=c*.9; p2=p1+np.array((y*.15,-k*np.sin(a)*.085,-np.cos(a)*.085)); a+=c*.6; p3=p2+np.array((0,-k*np.sin(a)*.13,-np.cos(a)*.13)); o.append([w.p(q) for q in (p0,p1,p2,p3)])
        q=[(.07,-k*.02,-.02),(.13,-k*.07,-.09),(.12,-k*.12,-.15),(.07,-k*.17,-.23)]; o.append([w.p(x) for x in q]); return o
    def toes(s,n): a=s.leg[n][2]; return [[a.p((.06,y,-.055)),a.p((.17,y*1.5,-.062)),a.p((.27,y*1.8,-.088))] for y in (-.085,0,.085)]
    def horns(s): return [[s.hd.p(q) for q in ((-.02,k*.15,.12),(-.08,k*.28,.20),(-.03,k*.37,.36),(.10,k*.35,.52))] for k in (1,-1)]
    def spikes(s): 
        return [(s.ch.p((-.10,0,.42)),s.ch.p((-.20,0,.66)),.07),(s.ch.p((-.24,0,.26)),s.ch.p((-.46,0,.44)),.075),(s.ab.p((-.22,0,.12)),s.ab.p((-.44,0,.18)),.065),(s.hd.p((-.06,0,.15)),s.hd.p((-.14,0,.33)),.05)]+[(s.arm[n][0].p((-.03,k*.10,.07)),s.arm[n][0].p((-.10,k*.27,.20)),.055) for n,k in (('L',1),('R',-1))]+[(s.arm[n][1].p((-.09,k*.02,-.05)),s.arm[n][1].p((-.25,k*.05,.04)),.045) for n,k in (('L',1),('R',-1))]
def monster(p,kind='dar',h=.0125):
    B=Beast(p); body,dark,light,eye=[hexc(x) for x in SKINS[kind]]; o=[]; hurt=p.get('hurt',0.)
    tp={n:B.tips(n) for n in 'LR'}; to={n:B.toes(n) for n in 'LR'}
    def bd(P):
        c=B.ch.inv(P);a=B.ab.inv(P);pl=B.pel.inv(P); br=p.get('breath',0.)
        d=ell(c,(0,0,.12),(.30+.02*br,.36+.015*br,.30)); d=smin(d,ell(a,(.05,0,.0),(.27,.29,.27)),.12); d=smin(d,ell(pl,(0,0,-.02),(.23,.27,.19)),.12); d=smin(d,ell(c,(-.12,0,.27),(.20,.24,.19)),.10)
        S=c.copy();S[:,1]=np.abs(S[:,1]); d=smin(d,ell(S,(.17,.135,.13),(.14,.155,.125)),.05)
        for n in 'LR':
            sh,el,wr=B.arm[n]; q=sh.inv(P);e=el.inv(P);w=wr.inv(P)
            d=smin(d,ell(q,(0,0,-.02),(.155,.155,.165)),.09); d=smin(d,cap(q,(0,0,-.05),(0,0,-B.UL),.115,.085),.06); d=smin(d,ell(q,(.035,0,-.20),(.10,.095,.14)),.04)
            f=cap(e,(0,0,0),(0,0,-B.FL),.095,.082); f=smin(f,ell(e,(0,0,-.17),(.135,.130,.17)),.05); d=smin(d,f,.05); g=ell(w,(0,0,-.05),(.105,.062,.095))
            for t in tp[n]: g=smin(g,chain(P,t[:3],[.044,.040,.030],.01),.025)
            d=smin(d,g,.04)
            hi,kn,an=B.leg[n]; q=hi.inv(P);e=kn.inv(P);w=an.inv(P); d=smin(d,ell(q,(.02,0,-.11),(.165,.150,.20)),.08); d=smin(d,cap(e,(0,0,0),(0,0,-B.SH),.095,.080),.05); g=ell(w,(.03,0,-.045),(.125,.105,.070))
            for t in to[n]: g=smin(g,cap(P,t[0],t[1],.045,.036),.03)
            d=smin(d,smax(g,-(w[:,2]+.10),.02),.04)
        d=smin(d,chain(P,B.tl,[.12,.095,.068,.045,.030],.03),.08)
        # head
        q=B.hd.inv(P);S=q.copy();S[:,1]=np.abs(S[:,1]); hd=ell(q,(-.03,0,.03),(.20,.185,.165)); hd=smin(hd,ell(q,(.12,0,-.035),(.135,.150,.080)),.06); hd=smin(hd,cap(S,(.185,.03,.070),(.10,.165,.125),.036,.030),.035); hd=smin(hd,ell(S,(.245,.035,.000),(.035,.040,.030)),.03)
        hd=smin(hd,cap(S,(-.05,.15,.02),(-.13,.31,.10),.055,.012),.04); hd=smax(hd,-sph(S,(.262,.034,.006),.013),.008); hd=smax(hd,-ell(S,(.172,.088,.050),(.05,.055,.032)),.02)
        cav=B.jaw.inv(P); hd=smax(hd,-ell(q,(.13,0,-.112),(.145,.125,.045)),.02)
        jw=ell(cav,(.11,0,-.045),(.160,.160,.070)); jw=smin(jw,ell(cav,(.235,0,-.055),(.045,.070,.045)),.03); jw=smax(jw,-ell(cav,(.115,0,.010),(.130,.118,.052)),.015)
        d=smin(d,cap(P,B.ch.p((.10,0,.22)),B.hd.p((-.08,0,-.03)),.19,.16),.08); d=smin(d,hd,.05); d=smin(d,smax(jw,cav[:,0]*-1-.03,.02),.03)
        return d+.0045*noise(P@B.pel.R,26,7)+.003*np.abs(noise(c,55,9))
    def bc(P,g):
        c=B.ch.inv(P);pl=B.pel.inv(P);N=g@B.ch.R; q=B.hd.inv(P);j=B.jaw.inv(P); r=np.repeat(body[None],len(P),0); r=mix(r,dark,.85*ss(.35,-.75,N[:,0]+.25*N[:,2]*-1)); r=mix(r,dark,.35*ss(.3,1.1,noise(c,16,3)))
        bel=ss(1.05,.75,ell(pl,(.20,0,.28),(.22,.21,.36))/.2+1); r=mix(r,light,.75*ss(.03,-.05,ell(B.ab.inv(P),(.24,0,.03),(.18,.20,.30))))*1.
        band=np.abs(np.sin(B.ab.inv(P)[:,2]*38)); r=mix(r,body*.8,.5*ss(.25,.0,band)*(ell(B.ab.inv(P),(.24,0,.03),(.18,.20,.30))<0))
        for n in 'LR':
            r=mix(r,dark,.75*ss(-.15,-.45,B.arm[n][1].inv(P)[:,2])*(ln(P-B.arm[n][2].t)<.40)); r=mix(r,dark,.8*ss(.03,-.05,B.leg[n][2].inv(P)[:,2])*(ln(P-B.leg[n][2].t)<.3))
        ins=np.maximum(ss(.012,-.004,ell(q,(.13,0,-.112),(.145,.125,.045))),ss(.012,-.004,ell(j,(.115,0,.010),(.130,.118,.052)))); r=mix(r,hexc('c21340')*.55,ins)
        S=q.copy();S[:,1]=np.abs(S[:,1]); r=mix(r,dark*.35,.9*ss(.045,.0,ell(S,(.172,.088,.050),(.05,.055,.032)))); 
        return mix(r,np.ones(3,F),.75*hurt)
    allp=[B.ch.p((-.2,0,.4)),B.hd.p((.25,0,.1)),B.jaw.p((.27,0,-.1)),B.pel.t]+[x.t for n in 'LR' for x in B.arm[n]+B.leg[n]]+[t[2] for n in 'LR' for t in tp[n]]+[t[1] for n in 'LR' for t in to[n]]+B.tl
    lo,hi=bounds(allp,.20); o.append((mesh(bd,lo,hi,h,bc),'hide'))
    bone=[]
    def cone(pts,rs,col=BONE,dk=.35,hh=.0065):
        lo,hi=bounds(pts,rs[0]+.02); pts=[np.asarray(x) for x in pts]; a=pts[0]; L=np.linalg.norm(pts[-1]-a)
        bone.append((mesh(lambda P:chain(P,pts,rs,.012)+.0035*np.sin(ln(P-v(*a))*150)*ss(L*.75,0,ln(P-v(*a)))*(L>.3),lo,hi,hh,lambda P,g:mix(np.repeat((col*dk)[None],len(P),0),col,ss(.0,.75,ln(P-v(*a))/L))),'bone'))
    for t in B.horns(): cone(t,[.066,.055,.036,.004],dk=.18)
    for a,b,r in B.spikes(): cone([a,(np.asarray(a)+b)/2+v(0,0,.02),b],[r,r*.62,.003],hexc('ffb867'),.45,.008)
    for n in 'LR':
        for t in tp[n]: cone([t[2],(t[2]+t[3])/2,t[3]],[.027,.019,.002],hexc('fff0cf'),.25)
        for t in to[n]: cone([t[1],(t[1]+t[2])/2,t[2]],[.032,.022,.002],hexc('fff0cf'),.25)
    tt=[]                                                                          # teeth: jaw-local then head-local
    for y in (-.095,-.055,-.018,.018,.055,.095): x=.235-3.2*y*y; tt.append((B.jaw,(x,y,-.012),(x+.004,y,.045 if abs(y)>.05 else .026),.0145))
    for y in (-.075,-.035,.035,.075): x=.235-3.6*y*y; tt.append((B.hd,(x,y,-.085),(x,y,-.150 if abs(y)>.05 else -.125),.015))
    for y in (-.12,.12): tt.append((B.jaw,(.17,y,-.01),(.20,y*1.18,.105),.024))
    for X_,a,b,r in tt: cone([X_.p(a),X_.p(b)],[r,.002],hexc('fff6df'),.7,.004)
    o+=bone
    tg=lambda P:ell(B.jaw.inv(P),(.10,0,-.022),(.105,.060,.022)); lo,hi=bounds([B.jaw.p((0,0,0)),B.jaw.p((.2,0,0))],.08); o.append((mesh(tg,lo,hi,.007,lambda P,g:np.repeat(hexc('ff4a6e')[None],len(P),0)),'wet'))
    for k in (1,-1):                                                                # glowing slanted eyes
        look=p.get('look',(0,0)); lid=p.get('lid',0.)
        def ey(P):
            q=B.hd.inv(P)-v(.158,k*.088,.050); return smax(ell(q,(0,0,0),(.050,.050,.040)),q[:,2]-(.013-lid*.045)-.42*q[:,1]*k,.004)
        def ec(P,g):
            q=B.hd.inv(P)-v(.158,k*.088,.050); n=q/ln(q)[:,None]; d0=v(np.cos(look[0]+k*.25),np.sin(look[0]+k*.25),look[1]); a=np.arccos(np.clip(n@(d0/np.linalg.norm(d0)),-1,1)); r=np.repeat(eye[None],len(P),0); r=mix(r,hexc('fff27a'),ss(.75,.35,a)); 
            m=np.array([np.abs(n@v(-np.sin(look[0]+k*.25),np.cos(look[0]+k*.25),0))]).ravel(); return mix(r,np.zeros(3,F)+.001,ss(.16,.11,np.sqrt((m*2.0)**2+((n[:,2]-look[1])*.55)**2)))
        e=B.hd.p((.158,k*.088,.050)); o.append((mesh(ey,e-.075,e+.075,.0032,ec),'fire'))
    return o
def mmats():
    import render as R; M=R.mat
    return {'hide':M('hide',.42,sss=.18,spec=.5,coat=.15,bump=(24,.35,(1,1,1)),sssr=(.7,.3,1)),'bone':M('bone',.35,coat=.3),'wet':M('wet',.15,coat=.6),'fire':M('fire',.2,coat=1,emit=1.6)}
