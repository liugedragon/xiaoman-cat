"""Re-root clumps on the Blender-evaluated skin. UVs stay in rest space."""
from pathlib import Path
import sys,struct
base=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(base/'tools/sculpt_lib'))
import numpy as np
from scipy.spatial import cKDTree
work=base/'checks/v06'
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
# Preserve independent ear roots even where the ear meets the forehead.
indices=np.zeros((len(old),5),'i')
weights=np.zeros_like(indices,'f')
for layer in [0.,.5,.75]:
    mask=zone==layer
    pool=np.flatnonzero(surface[4][:,0]==layer)
    d,ind=cKDTree(p[pool]).query(old[mask],k=5,workers=4)
    w=1./(.000004+d*d)
    indices[mask]=pool[ind]
    weights[mask]=w/w.sum(1)[:,None]
def interpolate(a):return np.einsum('ijk,ij->ik',a[indices],weights)
rng=np.random.default_rng(552)
# Short facial fibres occluded by the base skin and fibres on the walking
# surface are culled once. Avoid spending GPU skinning on invisible triangles.
keep=((old[:,1]>.016)|(zone!=0)) & (rng.random(len(old))<np.where(zone>.1,.976,np.where((old[:,2]>.987)&(old[:,1]>.97),.52,.80)))
sel=np.flatnonzero(np.repeat(keep,3))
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
    strand=np.stack([r-width,r+width,r+tip],1)
    strand[:,:,1]=np.maximum(strand[:,:,1],.011)
    groom=[a[sel] for a in fibres[:-1]]+[np.arange(len(sel),dtype='i')]
    groom[0]=strand[keep].reshape(-1,3)
    groom[1]=np.repeat(hair_normal[keep],3,0)
    with open(work/(label+'.bin'),'wb') as f:
        write(f,[P,N]+surface[2:]);write(f,groom)
    print(label,'skin',len(P),'fibres',int(keep.sum()),'lowest',groom[0][:,1].min())
