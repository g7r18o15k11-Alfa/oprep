"""Small signed-distance sculpting kit: numpy in, triangle mesh out."""
import numpy as np
from skimage import measure
F=np.float32
def v(*a): return np.array(a,F)
def ln(q): return np.sqrt(np.einsum('ij,ij->i',q,q))
def smin(a,b,k):
    h=np.maximum(k-np.abs(a-b),0)/k; return np.minimum(a,b)-h*h*k*.25
def smax(a,b,k): return -smin(-a,-b,k)
def U(k,*ds):
    r=ds[0]
    for d in ds[1:]: r=smin(r,d,k)
    return r
def sph(P,c,r): return ln(P-v(*c))-r
def ell(P,c,r,R=None):
    q=P-v(*c)
    if R is not None: q=q@np.asarray(R,F)
    r=v(*r); a=ln(q/r); b=ln(q/(r*r)); return a*(a-1)/np.maximum(b,1e-6)
def cap(P,a,b,ra,rb=None):
    a=np.asarray(a,F);b=np.asarray(b,F); rb=ra if rb is None else rb
    ba=b-a; t=np.clip((P-a)@ba/max(float(ba@ba),1e-9),0,1); return ln(P-a-t[:,None]*ba)-(ra+(rb-ra)*t)
def chain(P,pts,rs,k=0):
    d=None
    for i in range(len(pts)-1):
        e=cap(P,pts[i],pts[i+1],rs[i],rs[i+1]); d=e if d is None else (np.minimum(d,e) if k==0 else smin(d,e,k))
    return d
def box(P,c,h,r=0,R=None):
    q=P-v(*c)
    if R is not None: q=q@np.asarray(R,F)
    q=np.abs(q)-(v(*h)-r); return ln(np.maximum(q,0))+np.minimum(q.max(1),0)-r
def torus(P,c,R0,r,ax=2,sc=(1,1,1)):
    q=(P-v(*c))/v(*sc); o=[i for i in range(3) if i!=ax]
    return np.sqrt((np.hypot(q[:,o[0]],q[:,o[1]])-R0)**2+q[:,ax]**2)-r
def Rx(a): c,s=np.cos(a),np.sin(a); return np.array([[1,0,0],[0,c,-s],[0,s,c]],F)
def Ry(a): c,s=np.cos(a),np.sin(a); return np.array([[c,0,s],[0,1,0],[-s,0,c]],F)
def Rz(a): c,s=np.cos(a),np.sin(a); return np.array([[c,-s,0],[s,c,0],[0,0,1]],F)
D=np.pi/180
class X:
    """rigid frame: world = R@local + t"""
    def __init__(s,R=None,t=(0,0,0)): s.R=np.eye(3,dtype=F) if R is None else np.asarray(R,F); s.t=np.asarray(t,F)
    def __matmul__(s,o): return X(s.R@o.R,s.R@o.t+s.t)
    def p(s,q): return s.R@np.asarray(q,F)+s.t
    def pts(s,V): return V@s.R.T+s.t
    def inv(s,P): return (P-s.t)@s.R
def T(x,y,z): return X(None,(x,y,z))
def Rt(R): return X(R)
def mesh(f,lo,hi,h,color=None,uv=None):
    """march f over the box, evaluating full resolution only near the surface"""
    lo=np.asarray(lo,F);hi=np.asarray(hi,F); n=np.ceil((hi-lo)/h).astype(int)+1
    B=4; nc=np.ceil((n-1)/B).astype(int)+1
    ax=[lo[i]+np.arange(nc[i])*h*B for i in range(3)]
    G=np.stack(np.meshgrid(*ax,indexing='ij'),-1).reshape(-1,3).astype(F)
    c=f(G).reshape(nc)
    from scipy.ndimage import zoom,minimum_filter
    n=(nc-1)*B+1
    vol=zoom(c,n/nc,order=1,grid_mode=False).astype(F)
    idx=np.flatnonzero(np.abs(vol.ravel())<h*B*2.2)
    ii=np.stack(np.unravel_index(idx,n),-1)
    fl=vol.ravel(); 
    for s in range(0,len(idx),400000): fl[idx[s:s+400000]]=f(lo+ii[s:s+400000].astype(F)*h)
    vol=fl.reshape(n)
    if vol.min()>=0 or vol.max()<=0: raise ValueError('empty/clipped shape')
    V,Fc,_,_=measure.marching_cubes(vol,0.0,spacing=(h,)*3); V=V.astype(F)+lo
    # one projection step sharpens the surface
    d=f(V); e=h*.5
    g=np.stack([f(V+v(e,0,0))-f(V-v(e,0,0)),f(V+v(0,e,0))-f(V-v(0,e,0)),f(V+v(0,0,e))-f(V-v(0,0,e))],-1); g/=np.maximum(ln(g),1e-6)[:,None]
    V=V-g*np.clip(d,-h,h)[:,None]*.8
    m={'v':V,'f':Fc[:,::-1].astype(np.int32)}
    if color is not None: m['c']=np.clip(color(V,g),0,4).astype(F)
    if uv is not None: m['uv']=uv(V,g).astype(F)
    return m
def xf(m,A):
    o=dict(m); o['v']=A.pts(m['v']); return o
def mix(a,b,t):
    t=np.clip(np.broadcast_to(t,(len(a),)),0,1)[:,None]; return a*(1-t)+b*t
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def hexc(s): 
    c=np.array([int(s[i:i+2],16) for i in (0,2,4)])/255; return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4).astype(F)
def noise(P,f=1.0,seed=0):
    r=np.random.default_rng(seed); o=0
    for i in range(5):
        k=r.normal(size=3); k=(k/np.linalg.norm(k)*f*(1+.35*i)).astype(F); o=o+np.sin(P@k+r.uniform(0,6.28))*np.cos(P@np.roll(k,1)*.8+r.uniform(0,6.28))
    return o/3
