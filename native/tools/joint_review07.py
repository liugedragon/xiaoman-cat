"""Reapply a recorded gait to a reference skin or evaluate the exported rig."""
from pathlib import Path
import sys
import json
root=Path(__file__).resolve().parents[1]
sys.path[:0]=[str(root/'tools/sculpt_lib'),str(root/'sources')]
import numpy as np
from scipy import sparse
dest=root/'checks/v07/joints'
src=np.load(root/'sources/cat.npz')
p,b,w,tri,zone=[src['arr_'+str(i)] for i in [0,5,6,7,4]]
zone=zone[:,0]
tri=tri.reshape(-1,3)
X,Y,Z=p[tri].mean(axis=1).T
X=abs(X)
groups={'fore':(Y<.37)&(Z>.19),'hock':(Y<.37)&(Z<-.13),'elbow':(Y>=.37)&(Y<.735)&(Z>.16)&(X>.054),'knee':(Y>=.37)&(Y<.745)&(Z<-.17)&(X>.054),'hip':(Y>=.745)&(Y<1.)&(Z<-.22)&(X>.12)&(Z>-.78),'shoulder':(Y>=.735)&(Y<.983)&(Z>.20)&(Z<.644)&(X>.12)}
from pose_palette import read_poses, reference_skin
capture=sys.argv[sys.argv.index('--capture')+1] if '--capture' in sys.argv else 'final06'
base=root/'checks/gait05'/capture
frames=json.loads(base.with_suffix('.json').read_text())
poses=read_poses(base.with_suffix('.bin'),frames)
state=np.array([r[1] for r in frames])
tiny={'sit':[27],'straight':[125,210],'turn':[375,487],'knead':[1725],'box':[2804,6441],'jump':[1158,1172]}
full={'sit':np.arange(15,30,4),'straight':np.arange(105,237,5),'turn':np.arange(368,520,7),'knead':np.where(state=='knead')[0][::20],'box':np.where(state=='box')[0][::22],'jump':np.where(np.isin(state,['jump_up','jump_down']))[0][::7]}
def mesh(tag):
    if poses.shape[1]==38:
        return reference_skin(poses,tag)[0]
    return np.load(root/('checks/v06/'+tag+'_form.npz'))['points']
def evaluate(P,B,W,inds,mask,step=1,details=False):
    f=tri[mask][::step]
    a,c,d=P[f].transpose(1,0,2)
    u,v=c-a,d-a
    area=np.linalg.norm(np.cross(u,v),axis=1)
    keep=area>5e-6
    f=f[keep];u=u[keep];v=v[keep];area=area[keep]
    ii,rev=np.unique(f.ravel(),return_inverse=True);sub=rev.reshape(-1,3)
    pos=np.column_stack([P[ii],np.ones(len(ii),'f')])
    output={}
    for key,seq in inds.items():
        errors=[]
        for t in seq:
            blend=np.einsum('ncab,nc->nab',poses[t,B[ii]],W[ii])
            sk=np.einsum('na,nab->nb',pos,blend)
            a1,a2,a3=sk[sub].transpose(1,0,2)
            g=(blend[sub[:,0],:3]+blend[sub[:,1],:3]+blend[sub[:,2],:3])/3
            e=np.einsum('na,nab->nb',u,g);d=np.einsum('na,nab->nb',v,g)
            now=np.cross(a2-a1,a3-a1)
            expected=np.cross(e,d)
            neg=(now*expected).sum(1)<0
            adverse=100.*area[neg].sum()/area.sum()
            if details:
                ratio=np.linalg.norm(now,axis=1)/area
                errors.append((adverse,t,np.percentile(ratio,1),np.percentile(ratio,99)))
            else:errors.append(adverse)
        if details:output[key]=np.round(max(errors),4).tolist()
        else:output[key]=round(max(errors),3)
    return output

def score(weights,part=None,run=tiny,step=3,model='tom',detail=False):
    P=mesh(model)
    data={}
    for key,mask in groups.items():
        if part is not None and key not in part:continue
        data[key]=evaluate(P,*weights,run,mask,step,detail)
    return data

def show(name,data):
    for k,vals in data.items():
        print(name,k,*vals.values(),flush=True)

def verify(B,W):
    assert B.shape==b.shape and W.shape==w.shape
    assert np.all(np.isfinite(W)) and W.min()>=0 and np.max(np.abs(W.sum(1)-1.))<1.e-6
    assert B.min()>=0 and B.max()<poses.shape[1]
    mask=(zone!=0)|(p[:,1]<.095)|(p[:,1]>=1.)|np.isin(b[:,0],[3,4,5,6])
    assert np.array_equal(B[mask],b[mask]) and np.array_equal(W[mask],w[mask])
    print('Edited',np.any((B!=b)|(W!=w),axis=1).sum(),'of',len(b),'unchanged protected vertices',mask.sum())
if __name__=='__main__':
    mode=sys.argv[1] if len(sys.argv)>1 else 'candidate'
    tag='cat' if '--cat' in sys.argv else 'tom'
    if mode=='runtime':
        if poses.shape[1]==38:
            _,_,B,W=reference_skin(poses,tag)
        else:B,W=b,w
        mode+='_'+base.name
    elif mode=='base':B,W=b,w
    else:
        from weights07 import remap
        B,W=remap(p,b,w,tri,zone)
        verify(B,W)
    print('Frames',len(frames),'bones',poses.shape[1])
    data=score((B,W),run=full,step=1,model=tag,detail=True)
    show(mode,data)
    (dest/(mode+'_'+tag+'.json')).write_text(json.dumps(data,indent=2),encoding='utf8')
