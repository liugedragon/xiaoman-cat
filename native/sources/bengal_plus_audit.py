"""Clearance audit for the isolated Bengal mesh and the current XiaoMan actions."""
from bengal_fit import *
import json
from collections import defaultdict
model=np.load(target/'hybrid_plus.npz')
p,n,uv,b,w,f=model.values()
P=np.column_stack([p,np.ones(len(p),'f')])
motions=np.fromfile(target/'motion_frames.bin',np.float32).reshape(-1,36,4,3)
frames=json.loads((target/'motion_frames.json').read_text(encoding='utf8'))
sheet_path=target/'note_bind.json' if (target/'note_bind.json').exists() else root/'game/actors/note_bind.json'
paper=json.loads(sheet_path.read_text(encoding='utf8'))
def pose(i,ids):return np.einsum('na,ncab,nc->nb',P[ids],i[b[ids]],w[ids])
def distance(ref,points,n):
    _,k=cKDTree(ref).query(points)
    return ((points-ref[k])*n[k]).sum(1)
def sticker(i,key):
    points,normals,bones,weights=(np.asarray(a) for a in zip(*paper[key]))
    return np.einsum('na,ncab,nc->nb',np.column_stack([points,np.ones(len(points))]),i[bones],weights)
arms={k:np.flatnonzero((b[:,0]>=j)&(b[:,0]<j+3)) for k,j in [(-1,8),(1,16)]}
skull=(b[:,0]==4)&(p[:,2]>.757)
s0=p[skull];normal=n[skull]
tree=cKDTree(s0)
back=(abs(p[:,0])<.25)&(p[:,1]>1.146)&(abs(p[:,2])<.42)
dists=defaultdict(list)
for i,row in zip(motions,frames):
    mode,state,age,side,cycle,mouth,span,tilt,visible,flying,dish,knuckle=row
    if state=="crawl" and mode=="back" or mode=="face" and not flying and age<.02:
        surface=skull if mode=='face' else back
        verts=pose(i,surface)
        N=normalize(np.einsum('na,ncab,nc->nb',n[surface],i[b[surface],:3],w[surface]))
        dis=distance(verts,sticker(i,mode),N)
        dists[mode+'Note'].extend(dis)
    if mode=='face' and state!='alert' or mode=='body' and state=='groom':
        arm=pose(i,arms[side]);loc=(arm-i[4,3])@i[4,:3].T
        near=loc[(loc[:,1]>.848)&(loc[:,2]>.774)]
        d,k=tree.query(near)
        sd=(((near-s0[k])*normal[k]).sum(1))[d<.044]
        if len(sd):dists['forepaw_'+state].append(sd.min())
        if state=='lick' and visible:
            c=np.cos(tilt);s=np.sin(tilt)
            z=(loc-[0,1.244,.817]-mouth)@np.array([[1.,0,0],[0,c,-s],[0,s,c]])
            radial=np.linalg.norm(z,axis=1)*(1.-1./np.maximum(np.linalg.norm(z/(np.array(span)*.5),axis=1),1e-9))
            dists['tongue'].append(radial.min())
    if mode=='water' and state=='scoop':
        arm=pose(i,arms[side])
        rel=arm-dish
        r=np.linalg.norm(rel[:,[0,2]],axis=1)
        dists['water'].append(rel[r<.292,1].min(initial=1.)-.135)
        dists['bowl_rim'].append(rel[(r>.298)&(r<.328),1].min(initial=1.)-.161)
    if mode=='body' and age>1.8:
        v=pose(i,np.arange(len(p)))
        dists['low_'+state].append(v[:,1].min())
all_results={}
for k,v in dists.items():
    summary=(np.percentile(v,[0,50,100])*250.).round(3)
    print(k,summary)
    all_results[k]=summary.tolist()
print('surface',len(p),len(f),'weights',np.max(abs(1-w.sum(1))),'source controls',np.unique(b[w>.001]))
(target/'quality_plus.json').write_text(json.dumps(all_results,indent=2))
