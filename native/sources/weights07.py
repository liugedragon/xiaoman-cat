"""Surface-space skin weighting for the domestic shorthair rig. Uses bind coordinates."""
import numpy as np
from scipy import sparse


def _smooth(lo,hi,x):
    t=np.clip((x-lo)/(hi-lo),0.,1.)
    return t*t*(3.-2.*t)


def _field(p,b,w,tri,zone):
    _,y,z=p.T
    # Keep anchors outside the limb envelopes byte-identical, even tiny weights.
    band=_smooth(.098,.169,y)*(1.-_smooth(.846,.987,y))
    band*=1.-_smooth(.55,.76,z)
    band*=1.-_smooth(.35,.51,z)*_smooth(.65,.828,y)
    band*=_smooth(-.83,-.65,z)
    band*=_smooth(.036,.166,np.abs(z))
    active=(zone==0)&(band>.0)&~np.isin(b[:,0],[3,4,5,6])
    ids=np.flatnonzero(active)
    # The original surface is shared at the groin and upper arm. Diffuse
    # on edges of that surface to avoid bleeding across opposing paws.
    i=tri.ravel()
    j=tri[:,[1,2,0]].ravel()
    keep=active[i]|active[j]
    i=i[keep];j=j[keep]
    length=np.linalg.norm(p[i]-p[j],axis=1)
    coeff=1./np.maximum(.003,length)
    lap=sparse.csr_matrix((coeff,(i,j)),shape=(len(p),len(p)))
    lap=lap+lap.T
    lap=lap[ids,:]
    lap=sparse.diags(1./np.maximum(lap.sum(axis=1).A1,1.e-12)) @ lap
    dense=np.zeros((len(p),23),dtype='f')
    for joint,weight in zip(b.T,w.T):
        sel=joint<23
        dense[np.flatnonzero(sel),joint[sel]]=weight[sel]
    return ids,band[ids,None],lap,dense


def _pack(b,w,ids,table):
    idx=np.argsort(-table,axis=1)[:,:4]
    vals=np.take_along_axis(table,idx,axis=1)
    vals/=np.maximum(vals.sum(axis=1,keepdims=True),1.e-9)
    B,W=b.copy(),w.copy()
    B[ids]=idx
    W[ids]=vals
    return B,W


def remap(p,b,w,tri,zone):
    """Keep the original 36-joint palette and output four influences per point.

    Diffuse along connected surface edges. The wrist needs a short radius to
    preserve precision at the mouth. The folded ankle needs a longer one.
    Preserve the feet, collar, ears and all sticker anchoring surfaces.
    """
    ids,band,lap,table=_field(p,b,w,tri,zone)
    base=table[ids]
    x,y,z=p[ids].T
    # The strand transfer reuses these weights, so all three radii must
    # meet smoothly on the same triangulation.
    for iteration in range(1,621):
        table[ids]+=.73*(lap.dot(table)-table[ids])
        if iteration==96:
            wrist=table[ids]
        if iteration==480:
            upper=table[ids]
    fore=_smooth(.192,.406,y)[:,None]
    hind=_smooth(.310,.490,y)[:,None]
    target=np.where((z>0.)[:,None],wrist*(1.-fore)+upper*fore,
                    table[ids]*(1.-hind)+upper*hind)
    result=base+band*(target-base)
    # Keep the upper flank on the pelvis while the thigh folds forward.
    rump=.57*_smooth(.672,.917,y)*_smooth(-.18,-.306,z)*(1.-_smooth(.907,.986,y))
    ankle=.108*_smooth(.167,.275,y)*_smooth(.512,.297,y)*_smooth(-.41,-.585,z)
    for femur in (11,19):
        delta=rump*result[:,femur]
        result[:,femur]-=delta
        result[:,0]+=delta
        delta=ankle*result[:,femur+1]
        result[:,femur+1]-=delta
        result[:,femur+2]+=delta
    # A narrow band of fibres on the midline can follow both legs. Farther
    # out, return contralateral influences to the pelvis or sternum so a
    # raised leg cannot twist the planted one through the groin.
    for chain in (7,11,15,19):
        across=x if chain<15 else -x
        strength=.94*_smooth(.010,.104,across)*band[:,0]
        opposing=result[:,chain:chain+4]
        delta=opposing*strength[:,None]
        result[:,2 if chain in (7,15) else 0]+=delta.sum(axis=1)
        opposing-=delta
    return _pack(b,w,ids,result)
