"""Register Mint's public domain Bengal onto our animated topology.

Build a dense surface sampler on the donor triangles, in metric bind space.
Correspondences are directional, smoothed over the connected receiving mesh.
Only the fur-bearing geometry morphs. Retain the collision-sensitive feet,
eyeballs, nose, mouth, tail chain and paper contact footprint.
"""
from pathlib import Path
import struct,sys,json,io
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools/sculpt_lib'))
import numpy as np
from scipy import sparse
from scipy.spatial import cKDTree
from PIL import Image
def smooth(a,b,t):
    x=np.clip((t-a)/(b-a),0,1)
    return x*x*(3-2*x)
def norm(q):
    return q/np.maximum(np.linalg.norm(q,axis=-1,keepdims=True),1e-6)
def read_mesh():
    with (root/'sources/public_models/bengal-cat.glb').open('rb') as fh:
        magic,ver,size,j,t=struct.unpack('<4s4I',fh.read(20))
        assert magic==b'glTF' and t==1313821514 and ver==2
        gltf=json.loads(fh.read(j));fh.read(8);buffer=fh.read()
    def chunk(i):
        d=gltf['bufferViews'][i];a=d['byteOffset']
        return buffer[a:a+d['byteLength']]
    def acc(i,k):
        v=gltf['accessors'][i]
        return np.frombuffer(chunk(v['bufferView']),dtype='<i4' if i==3 else '<f4').reshape(-1,k)
    # Sample the embedded albedo directly. The GLB and its texture are never rewritten.
    raster=np.asarray(Image.open(io.BytesIO(chunk(gltf['images'][0]['bufferView']))))
    return acc(0,3),acc(1,3),acc(2,2),acc(3,3),raster
def align(p):
    x,y,z=p.T
    # Shoulder, elbow, hock and heel landmarks; preserve the traced shoulder slope.
    front=smooth(-.13,.2,z)
    height=np.interp(y,[-.715,-.63,-.43,-.20,0.,.32,.425,.58,.714],[0.,.096,.321,.593,.844,1.239,1.26,1.454,1.592])
    # The donor's neck is more erect. Ease the vertical step out at the brow.
    height=(height*(1-smooth(.42,.68,z))+(1.234+(y-.419)*1.17)*smooth(.42,.68,z)*smooth(-.3,.1,y)
            +height*smooth(.42,.68,z)*(1-smooth(-.3,.1,y)))
    forward=z*1.22-.047
    limbs=smooth(-.13,-.64,y)
    forward+=limbs*np.where(z>0,-.033,.03)
    forward+=smooth(.62,.93,z)*.004
    forward-=smooth(.32,.54,z)*smooth(.54,.10,z)*smooth(.0,-.25,y)*.06
    return np.stack([x*1.23,height,forward],1).astype('f')
def donor():
    src,normal,tex,f,raster=read_mesh()
    points=align(src)
    samples=[];colors=[];directions=[]
    for i in range(7):
        for j in range(7-i):
            a=np.array([i,j,6-i-j],dtype='f')/6
            px=(points[f]*a[None,:,None]).sum(1)
            coords=(tex[f]*a[None,:,None]).sum(1)
            sample=raster[(coords[:,1]*(raster.shape[0]-1)).astype(int),(coords[:,0]*(raster.shape[1]-1)).astype(int),:3]
            samples.append(px);colors.append(sample)
            directions.append(norm((normal[f]*a[None,:,None]).sum(1)))
    sampled=np.concatenate(samples)
    return sampled,np.concatenate(colors).astype('f')/255.,np.concatenate(directions)
def read_arrays(fh):
    out=[]
    for j,ch in enumerate([3,3,2,2,4,4,4,1]):
        size=struct.unpack('<I',fh.read(4))[0]
        out.append(np.frombuffer(fh.read(size),dtype='i' if j in (5,7) else 'f').reshape(-1,ch).copy())
    return out
def smooth_operator(n,F):
    vertices=F.ravel();neighbors=F[:,[1,2,0]].ravel()
    m=sparse.csr_matrix((np.ones(len(vertices),'f'),(vertices,neighbors)),shape=(n,n))
    m+=m.T
    return sparse.diags(1./np.maximum(m.sum(1).A.ravel(),1.))@m
def smooth_field(m,q,iters):
    for i in range(iters):q=.35*q+.65*(m@q)
    return q
def save(fh,arr):
    for a in arr:
        x=np.ascontiguousarray(a).tobytes()
        fh.write(struct.pack('<I',len(x)));fh.write(x)

def main():
    donor_p,donor_col,donor_n=donor()
    print('Donor samples',len(donor_p),'mean albedo',donor_col.mean(0),flush=True)
    with (root/'sources/sculpt.bin').open('rb') as f:
        base=read_arrays(f);fur=read_arrays(f)
    P,N,uv,uv2,c,bones,weights,F=base
    F=F.reshape(-1,3)
    target=np.flatnonzero(c[:,0]<.1)
    query=P[target];nor=N[target]
    m=smooth_operator(len(P),F)
    tree=cKDTree(np.column_stack([donor_p,donor_n*.055]))
    dist,idx=tree.query(np.column_stack([query,nor*.055]),k=5,workers=4)
    kernel=(1./(.00003+dist*dist))**1.6;kernel=(kernel/kernel.sum(1,keepdims=True)).astype('f')
    mapped=np.zeros_like(P)
    mapped[target]=(donor_col[idx]*kernel[:,:,None]).sum(1)
    offsets=np.zeros_like(P)
    aligned=(donor_p[idx]*kernel[:,:,None]).sum(1)
    gap=((aligned-query)*nor).sum(1).clip(-.078,.078)
    offsets[target]=gap[:,None]*nor
    offsets=smooth_field(m,offsets,27)
    delta=np.zeros_like(P)
    x,y,z=P.T
    # Blend the reference torso and cheek planes, but pin the active features.
    heel=smooth(.18,.56,y)
    crown=1-smooth(.677,.874,z)
    keep=1.-smooth(.70,.88,y)*smooth(.79,.96,z)
    paper=1.-smooth(1.052,1.156,y)*smooth(.22,.06,abs(x))*smooth(.34,.076,abs(z+.15))
    tail=smooth(-.77,-.46,z)
    mass=heel*tail*paper*crown*keep
    mass*=1.-.51*smooth(.478,.13,abs(z))*smooth(.75,1.,y)
    amount=(.78*mass).clip(0,1)
    delta=(amount[:,None]*offsets).astype('f')
    delta=smooth_field(m,delta,6)
    # Transfer pigment independently of motion. Near the iris and pads the
    # shader falls back to our face detail instead of a second set of eyes.
    pigment=smooth(.105,.263,y)*smooth(-.77,-.64,z)
    pigment*=1-smooth(.64,.829,z)*smooth(.88,1.112,y)
    pigment*=1-smooth(.437,.752,z)*(1.-smooth(.113,.207,abs(x)))*smooth(.623,.921,y)
    pigment*=np.clip(1-smooth(.49,1.,dist_to_map(len(P),target,dist[:,0])),0.,1.)
    pigment*=c[:,0]<.10
    mapped=smooth_field(m,mapped,1)
    texdata=np.column_stack([mapped,pigment]).astype('f')
    d2=np.zeros_like(P)
    for j in range(3):
        t=F[:,j]
        face_n=np.cross((P+delta)[F[:,1]]-(P+delta)[F[:,0]],(P+delta)[F[:,2]]-(P+delta)[F[:,0]])
        np.add.at(d2,t,-face_n)
    new_n=norm(d2)
    dn=(new_n-N)*amount[:,None]
    P0=P.copy()
    base[0]+=delta
    base[1]=norm(base[1]+dn).astype('f')
    # Find surrounding roots, then move complete short fibres in lockstep.
    center=fur[0].reshape(-1,3,3)[:,:2].mean(1)
    tree2=cKDTree(P0)
    d,j=tree2.query(center,k=4,workers=4)
    blend=1./(.0000006+d*d)
    blend=(blend/blend.sum(1,keepdims=True)).astype('f')
    def mix(q):return np.repeat((q[j]*blend[:,:,None]).sum(1),3,axis=0)
    fur[0]+=mix(delta);fur[1]=norm(fur[1]+mix(dn)).astype('f')
    print('Mean deviation (mm)',float(250*np.linalg.norm(delta,axis=1).mean()),'max',float(250*np.linalg.norm(delta,axis=1).max()))
    print('Pick transfer',np.percentile(texdata[:,3],[5,50,90]))
    with (root/'sources/bengal_fit.bin').open('wb') as f:
        save(f,base+[texdata])
        save(f,fur+[mix(texdata)])
    np.savez(root/'sources/bengal_fit.npz',*base,atlas=texdata)
def dist_to_map(n,i,d):
    q=np.zeros(n,dtype='f');q[i]=d/.15
    return q
if __name__=='__main__':main()
