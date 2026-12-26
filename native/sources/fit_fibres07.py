"""Re-root clumps on the Blender-evaluated skin. UVs stay in rest space."""
from pathlib import Path
import sys,struct
base=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(base/'tools/sculpt_lib'))
import numpy as np
from scipy.spatial import cKDTree
work=base/'checks/v07'
def read(f):
    arrays=[]
    for k,cols in enumerate([3,3,2,2,4,4,4,1]):
        length=struct.unpack('<I',f.read(4))[0]
        a=np.frombuffer(f.read(length),'<i4' if k in (5,7) else '<f4')
        arrays.append(a if k==7 else a.reshape((-1,cols)))
    return arrays
def write(f,data):
    for k,a in enumerate(data):
        raw=a.astype('<i4' if k in (5,7) else '<f4').tobytes()
        f.write(struct.pack('<I',len(raw)));f.write(raw)
def unit(a):return a/np.maximum(np.linalg.norm(a,axis=1,keepdims=True),.000001)
with open(base/'sources/sculpt.bin','rb') as f:surface,fibres=read(f),read(f)
p,n=surface[:2]
roots=fibres[0].reshape(-1,3,3)
tangent=fibres[1][::3]
old=(roots[:,0]+roots[:,1])*.5+tangent*.0013
zone=fibres[4][::3,0]
# Replay original triangle and barycentric samples, including the buried ear rows.
palette=np.load(work/'palette.npz')
b,w=palette['b'],palette['w']
surface[5:7]=b,w
sampler=np.random.default_rng(716)
idx=[];weight=[]
tri=surface[7].reshape(-1,3)
mask=surface[4][:,0]
for j,(layer,count) in enumerate([(0.,256000),(.5,7600),(.5,7600),(.75,23000)]):
    select=mask[tri[:,0]]==layer
    if layer==.5:select&=np.sign(p[tri[:,0],0])==(-1 if j==1 else 1)
    f=tri[select]
    A,D,E=p[f].transpose(1,0,2)
    area=np.linalg.norm(np.cross(D-A,E-A),axis=1).astype('d')
    picked=f[sampler.choice(len(f),size=count,p=area/area.sum())]
    bc=sampler.exponential(size=(count,3));bc/=bc.sum(1)[:,None]
    idx.append(picked)
    weight.append(bc)
    sampler.normal(0,.16,(count,3));sampler.random((count,1));sampler.random(count);sampler.random(count);sampler.uniform(.21,.72,count)
indices=np.concatenate(idx)
weights=np.concatenate(weight).astype('f')
def interpolate(a):return np.einsum('ijk,ij->ik',a[indices],weights)
error=np.linalg.norm(interpolate(p)-old,axis=1)
print('root error',np.percentile(error,[50,98,100]))
assert error.max()<.00002
old=interpolate(p)
rng=np.random.default_rng(552)
# Short facial fibres occluded by the base skin and fibres on the walking
# surface are culled once. Avoid spending GPU skinning on invisible triangles.
keep=((old[:,1]>.016)|(zone!=0)) & (rng.random(len(old))<np.where(zone>.1,.976,np.where((old[:,2]>.987)&(old[:,1]>.97),.52,.80)))
sel=np.flatnonzero(np.repeat(keep,3))
# Interpolate the new palette at the actual root of each fur strand.
i=np.arange(len(indices))
table=np.zeros((len(indices),38),'f')
for k in range(3):
    for q in range(4):table[i,b[indices[:,k],q]]+=weights[:,k]*w[indices[:,k],q]
joint=np.argsort(-table,axis=1)[:,:4]
amount=np.take_along_axis(table,joint,axis=1)
amount/=amount.sum(1,keepdims=True)
joint=np.repeat(joint[keep],3,0)
amount=np.repeat(amount[keep],3,0)
import ear07
for label in ['cat','tom']:
    form=np.load(work/(label+'_form.npz'))
    P,N=form['points'],form['normals']
    moved=interpolate(P-p)
    hair_normal=unit(tangent+interpolate(N-n))
    r=old+moved-hair_normal*.001
    width=(roots[:,1]-roots[:,0])*.54
    tip=roots[:,2]-old
    # Preserve the direction of combing, follow the sculpted local normal.
    tip+=np.linalg.norm(tip,axis=1,keepdims=True)*.45*(hair_normal-tangent)
    # Feather from the shoulder into the elbow. Keep the throat silky and
    # the coat shorter around the paws; vary length on the two swirls of the chest.
    across=np.abs(old[:,0])
    chest=(zone==0)*np.exp(-((old[:,1]-.76)/.273)**2)*np.clip((old[:,2]-.41)/.17,0,1)
    from_jaw=chest*np.sign(old[:,0])*.84*np.exp(-((across-.106)/.096)**2)
    amt=np.linalg.norm(tip,axis=1)
    guide=unit(np.stack([from_jaw,np.full(len(from_jaw),-1.),-.15*np.ones(len(from_jaw))],1))
    guide=unit(guide-(guide*hair_normal).sum(1,keepdims=True)*hair_normal)
    tip+=((guide*.9+hair_normal*.35)*amt[:,None]-tip)*chest[:,None]*.72
    tip*=np.where((old[:,1]<.10)&(zone==0),.7,1.)[:,None]
    tip*=np.where((old[:,2]>.884)&(old[:,1]>.97)&(zone==0),.83,1.)[:,None]
    ear07.groom(tip,width,old,zone,hair_normal)
    strand=np.stack([r-width,r+width,r+tip],1)
    strand[:,:,1]=np.maximum(strand[:,:,1],.011)
    groom=[a[sel] for a in fibres[:-1]]+[np.arange(len(sel),dtype='i')]
    groom[0]=strand[keep].reshape(-1,3)
    groom[1]=np.repeat(hair_normal[keep],3,0)
    groom[5]=joint
    groom[6]=amount
    with open(work/(label+'.bin'),'wb') as f:
        write(f,[P,N]+surface[2:]);write(f,groom)
    print(label,'skin',len(P),'fibres',int(keep.sum()),'lowest',groom[0][:,1].min())
