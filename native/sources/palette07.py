"""Reweight bending joints, then split the upper thorax into two sliding scapulae."""
from pathlib import Path
import sys,json
base=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(base/'tools/sculpt_lib'))
import numpy as np
from weights07 import remap

def ramp(lo,hi,x):
    t=np.clip((x-lo)/(hi-lo),0,1)
    return t*t*(3.-2.*t)

def blades(p,b,w,zone):
    x,y,z=p.T
    # The medial edge is under the trapezius, with zero influence on the
    # dorsal midline or sticker landmarks. The blade follows the sloping rib.
    axis=.415-.576*(y-.875)
    influence=ramp(.775,1.022,y)*ramp(1.30,1.182,y)
    influence*=ramp(.045,.186,abs(x))*np.exp(-((z-axis)/.201)**2)
    influence*=ramp(.635,.474,z)*ramp(-.025,.165,z)
    influence*=zone==0
    sel=np.flatnonzero(influence>.002)
    ids=b[sel].copy(); vals=w[sel].copy()
    # In a fully supported neutral stance each helper inherits the thorax.
    # Transfer a share from Chest only. Exclude vertices heavily weighted
    # to the humerus, which may rotate far away during a lick.
    a=np.where(ids==2,vals,0).sum(1)*influence[sel]*.91
    ok=a>.001
    sel=sel[ok];a=a[ok];ids=ids[ok];vals=vals[ok]
    vals-=np.where(ids==2,a[:,None],0.)
    expanded=np.column_stack([vals,a])
    joints=np.column_stack([ids,np.where(x[sel]<0,36,37)])
    order=np.argsort(-expanded,axis=1)[:,:4]
    after=np.take_along_axis(expanded,order,axis=1)
    b[sel]=np.take_along_axis(joints,order,axis=1)
    w[sel]=after/np.maximum(after.sum(1,keepdims=True),1.e-9)
    print('Scapulae',len(sel),'peak weight',a.max())
    return b,w

if __name__=='__main__':
    src=np.load(base/'sources/cat.npz')
    p,z,b,w,f=[src['arr_'+str(i)] for i in [0,4,5,6,7]]
    B,W=remap(p,b,w,f.reshape(-1,3),z[:,0])
    B,W=blades(p,B,W,z[:,0])
    assert np.isfinite(W).all() and max(abs(W.sum(1)-1.))<.00001 and W.min()>=0
    assert B.max()==37 and B.min()==0
    np.savez(base/'checks/v07/palette.npz',b=B.astype('i'),w=W.astype('f'))
    bones=json.loads((base/'game/actors/bind.json').read_text(encoding='utf-8'))
    assert len(bones)==36
    for side in [-1,1]:
        bones.append(['Scapula'+('R' if side<0 else 'L'),[side*.168,.891,.42],[side*.167,1.195,.244]])
    (base/'game/actors/bind07.json').write_text(json.dumps(bones),encoding='utf-8')
