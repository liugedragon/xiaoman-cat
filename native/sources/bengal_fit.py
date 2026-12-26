"""Retarget Mint's original CC0 mesh and skin weights without remeshing its UVs.
Run with the Python environment in native/tools/sculpt_lib."""
from pathlib import Path
import sys,struct
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools/sculpt_lib'))
from bengal_source import geom, textures, target
import numpy as np
from scipy.interpolate import CubicSpline, PchipInterpolator
from scipy.spatial import cKDTree
from scipy import sparse

rng=np.random.default_rng(77397)
def normalize(a):
    return a/np.maximum(1e-8,np.linalg.norm(a,axis=-1,keepdims=True))
def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3.-2*t)
def mix(a,b,f):
    return a+(b-a)*f
def curve(x,xp,yp):
    return PchipInterpolator(xp,yp)(np.clip(x,min(xp),max(xp)))
def weld(p,f):
    _,first,reverse=np.unique(np.round(p,5),axis=0,return_index=True,return_inverse=True)
    tri=reverse[f]
    i=tri.ravel()
    j=tri[:,[1,2,0]].ravel()
    mat=sparse.csr_matrix((np.ones(len(i),'f'),(i,j)),shape=(len(first),len(first)))
    mat+=mat.T
    mat=sparse.diags(1./np.maximum(1.,np.asarray(mat.sum(1)).ravel()))@mat
    return first,reverse,mat,tri
def subdivide(src,uv,tri):
    edges=tri[:,[[0,1],[1,2],[2,0]]].reshape(-1,2)
    unique,idx=np.unique(np.sort(edges,axis=1),axis=0,return_inverse=True)
    a,b,c=tri.T
    ab,bc,ca=(idx+len(src)).reshape(-1,3).T
    tri=np.vstack([np.stack(t,1) for t in [(a,ab,ca),(b,bc,ab),(c,ca,bc),(ab,bc,ca)]])
    return (np.concatenate([src,src[unique].mean(1)]),
            np.concatenate([uv,uv[unique].mean(1)]),tri)

def uncoil(p):
    # Measured centres along the bent source tail in sagittal coordinates.
    ctrl=np.array([[.177,-.45],[.105,-.539],[.045,-.563],[-.022,-.589],
                   [-.118,-.616],[-.18,-.638],[-.244,-.672],[-.293,-.71],
                   [-.311,-.75],[-.319,-.797],[-.309,-.846],[-.281,-.90],[-.258,-.957]])
    arc=np.r_[0,np.cumsum(np.linalg.norm(np.diff(ctrl,axis=0),axis=1))]
    samples=np.linspace(0,arc[-1],1200)
    spline=CubicSpline(arc,ctrl,axis=0)
    center=spline(samples);tangent=normalize(spline(samples,1))
    norm=tangent[:,[-1,0]]*[-1,1]
    dist,idx=cKDTree(center).query(p[:,1:])
    length=samples[idx]-arc[1]
    radial=(norm[idx]*(p[:,1:]-center[idx])).sum(1)
    x,y,z=p.T
    inside=smooth(.105,.058,np.sqrt(dist**2+x*x))*smooth(-.038,.068,length)
    inside*=smooth(-.395,-.515,z)
    return length,radial,inside

def anatomical_map(p):
    x,y,z=p.T;sgn=np.sign(x)
    tx=x*1.17
    ty=curve(y,[-.715,-.651,-.562,-.439,-.21,.036,.20,.35,.71],[.006,.075,.182,.316,.603,.926,1.125,1.277,1.70])
    tz=curve(z,[-.95,-.6,-.52,-.36,-.16,.08,.425,.633,.9,.96],[-1.27,-.794,-.706,-.51,-.275,.017,.478,.729,1.056,1.12])
    # Lower-limb fitting is smooth so proximal muscles stay intact.
    fore=smooth(.05,.3,z)*smooth(.006,-.36,y)
    hind=smooth(.0,-.18,z)*smooth(.025,-.30,y)
    pz=curve(y,[-.72,-.644,-.535,-.427,-.241,-.092,.11],[.502,.499,.48,.478,.466,.454,.405])
    qz=curve(y,[-.72,-.644,-.535,-.427,-.241,-.092,.11],[.527,.521,.49,.446,.387,.396,.48])
    tz=mix(tz,qz+(z-pz)*1.13,fore)
    pz=curve(y,[-.72,-.65,-.558,-.438,-.343,-.23,-.08,.11],[-.431,-.445,-.461,-.46,-.38,-.33,-.315,-.34])
    qz=curve(y,[-.72,-.65,-.558,-.438,-.343,-.23,-.08,.11],[-.498,-.511,-.565,-.629,-.462,-.333,-.388,-.506])
    tz=mix(tz,qz+(z-pz)*1.085,hind)
    tx=mix(tx,sgn*.153+(x-sgn*.139)*1.015,fore)
    tx=mix(tx,sgn*.163+(x-sgn*.145)*1.024,hind)
    neck=smooth(.29,.65,z)*smooth(.055,.397,y)
    snout=smooth(.65,.84,z)*smooth(.16,.24,y)
    head=np.maximum(neck,snout)
    tx=mix(tx,1.224*x,head)
    face_y=curve(y,[-.05,.214,.251,.335,.392,.476,.585,.716],[.766,.952,.988,1.069,1.132,1.246,1.381,1.568])
    ty=mix(ty,face_y,head)
    tz=mix(tz,curve(z,[.256,.517,.683,.755,.869,.942,.96],[.27,.602,.776,.852,1.006,1.10,1.119]),head)
    length,radial,tail=uncoil(p)
    tx=mix(tx,x*1.228,tail)
    ty=mix(ty,.985+1.218*radial,tail)
    tz=mix(tz,-.714-length*1.985,tail)
    target=np.stack([tx,ty,tz],axis=1)
    return target,tail,length

def transfer(p,original,tail,length,adj):
    # Nearest samples from the actor's smooth skin, then geodesic diffusion.
    actor=np.load(root/'sources/cat.npz')
    xyz,b,w=[actor['arr_'+str(i)] for i in (0,5,6)]
    ids=np.flatnonzero(b[:,0]<23)
    d,n=cKDTree(xyz[ids]).query(p,k=18)
    influences=np.zeros((len(xyz),36),'f')
    influences[np.arange(len(xyz))[:,None],b]=w
    fall=1./(d*d+.000225)
    fall/=fall.sum(1)[:,None]
    weights=(influences[ids[n]]*fall[:,:,None]).sum(1)
    x,y,z=p.T
    # Keep the skull rigid across the original UV islands, preserving eye registration.
    rigid=smooth(.761,.892,z)*smooth(.883,1.052,y)
    weights*=1-rigid[:,None];weights[:,4]+=rigid
    # Use paired ear controls, avoiding hard rotation of the adjacent crown.
    for s,ind in [(-1,5),(1,6)]:
        amount=smooth(1.319,1.487,y)*smooth(.061,.151,s*x)
        weights[:,ind]=0
        weights[:,4]+=1.-weights.sum(1)
        weights*=1.-amount[:,None]
        weights[:,ind]+=amount
    # Force tail-only links through most of the arc. Feather at insertion.
    a=np.clip((-.714-z)/.101-.5,0,12)
    li=np.floor(a).astype(int)
    ri=np.minimum(li+1,12)
    tailw=np.zeros_like(weights)
    tailw[np.arange(len(z)),23+li]=1-(a-li)
    tailw[np.arange(len(z)),23+ri]+=a-li
    tw=smooth(.005,.105,length)*tail
    weights=mix(weights,tailw,tw[:,None])
    for _ in range(8):
        alpha=mix(.39,.19,tw)[:,None]
        weights=mix(weights,adj.dot(weights),alpha)
    weights=mix(weights,tailw,(tw*.76)[:,None])
    idx=np.argsort(-weights,axis=1)[:,:4]
    strength=np.take_along_axis(weights,idx,1)
    strength/=np.maximum(1e-9,strength.sum(1,keepdims=True))
    return idx.astype('i'),strength.astype('f')

def normals(p,f):
    a,b,c=p[f].transpose(1,0,2)
    z=np.cross(b-a,c-a)
    n=np.zeros_like(p)
    for i in range(3):np.add.at(n,f[:,i],z)
    return normalize(n)

def fit():
    src,n,uv,tri=geom()
    src,uv,tri=subdivide(src,uv,tri)
    first,rev,adj,canonical=weld(src,tri)
    p,t,l=anatomical_map(src[first])
    # Relax the narrow tail junction; avoid tiny tangent discontinuities at duplicated UVs.
    for s in range(4):
        p=mix(p,adj.dot(p),(.16+.28*(t>0)*(t<.99))[:,None])
    p[:,1]=np.maximum(.006,p[:,1])
    n=normals(p,canonical)
    if np.mean((p[:,0]*n[:,0]))<0:
        n=-n;tri=tri[:,[0,2,1]]
    b,w=transfer(p,src[first],t,l,adj)
    print('Bengal',len(p),'welded',len(src),'rendered',len(tri),'faces',p.min(0),p.max(0))
    print('Weights',np.bincount(b[:,0]),'error',np.max(np.abs(1-w.sum(1))))
    data=[p[rev],n[rev],uv,b[rev],w[rev],tri[:,[0,2,1]]]
    np.savez(target/'bengal.npz',*data)
    return data

def encode(arrays,dst):
    with open(dst,'wb') as out:
        for i,a in enumerate(arrays):
            raw=a.astype('<i4' if i in (3,5) else '<f4').tobytes()
            out.write(struct.pack('<I',len(raw)));out.write(raw)
if __name__=='__main__':
    textures()
    arrays=fit()
    encode(arrays,target/'bengal.bin')
