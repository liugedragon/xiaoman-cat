"""Deformation check on the connected neck: area, edge stretch, and orientation."""
from pathlib import Path
import sys,json
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools/sculpt_lib'))
import numpy as np
src=root/'checks'/('motion_dyn_'+sys.argv[1])
data=np.load(root/'sources/cat.npz')
from pose_palette import read_poses, reference_skin
tri=data['arr_7'].reshape(-1,3)
rows=json.loads(src.with_suffix('.json').read_text(encoding='utf8'))
F=read_poses(src.with_suffix('.bin'),rows)
v,n,b,w=reference_skin(F,original=data)
states=np.array([r[1] for r in rows])
time=np.array([r[2] for r in rows])
q=v[tri].mean(1)
ix=(q[:,1]>.863)&(q[:,2]>.398)&(q[:,2]<.862)&(q[:,1]<1.346)
ref=tri[ix]
A,B,C=v[ref].transpose(1,0,2)
cross0=np.cross(C-A,B-A)
area0=np.linalg.norm(cross0,axis=1)
normal0=cross0/np.maximum(area0[:,None],1.e-9)
edge0=np.linalg.norm(B-A,axis=1)
ok=(area0>5e-6)&(edge0>.002)
ref=ref[ok]
area0=area0[ok]
edge0=edge0[ok]
inds,compact=np.unique(ref.ravel(),return_inverse=True)
ids=compact.reshape((-1,3))
vp=np.column_stack([v[inds],np.ones(len(inds),'f')])
results={}
print(len(inds),'vertices',len(ref),'triangles')
for state in sorted(set(states)):
    allframes=np.flatnonzero(states==state)
    if len(allframes)<4:continue
    group=allframes[np.linspace(0,len(allframes)-1,min(18,len(allframes))).astype(int)]
    errors=[]
    for idx in group:
        fw=F[idx,b[inds]]
        pts=np.einsum('na,ncab,nc->nb',vp,fw,w[inds])
        normals=np.einsum('na,ncab,nc->nb',n[inds],fw[:,:,:3],w[inds])
        a,bb,c=pts[ids].transpose(1,0,2)
        cross=np.cross(c-a,bb-a)
        angle=(cross*normals[ids[:,0]]).sum(1)
        ratio=np.linalg.norm(cross,axis=1)/area0
        edge=np.linalg.norm(bb-a,axis=1)/edge0
        inv=np.flatnonzero(angle<=0)
        coarse=area0[inv].sum()/area0.sum()*100
        errors.append([float(coarse),int(idx),int(len(inv)),round(float(np.percentile(edge,99)),3),round(float(np.percentile(ratio,1)),3)])
    worst=max(errors)
    print(f"{state} {worst[0]:.2f}% adverse normals at {worst[1]}, n={worst[2]}. p99 length {worst[3]}, p1 area {worst[4]}")
    results[state]=worst
src.with_suffix('.neck.json').write_text(json.dumps(results))
