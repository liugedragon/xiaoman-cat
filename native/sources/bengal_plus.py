"""Fit the CC0 Bengal exterior to Xiaoman's game bone palette, eye sockets and whisker pads.
Output stays outside the game tree. The original GLB and its UVs are never overwritten.
"""
from bengal_fit import *
from PIL import Image

def refine():
    src,n,tex,tri=geom()
    src,tex,tri=subdivide(src,tex,tri)
    first,rev,adj,index=weld(src,tri)
    original=src[first]
    p,t,l=anatomical_map(original)
    lib=np.load(root/'sources/cat.npz')
    donor,bones=[lib["arr_"+str(k)] for k in [0,5]]
    x,y,z=p.T
    # Match eye sockets and muzzle depth to the existing corneas and wet nose.
    # Keep the Bengal skull, nape and entire body on the original manifold.
    ix=donor[(bones[:,0]==4)&(donor[:,2]>.885)]
    pts=p.copy()
    d,j=cKDTree(ix[:,:2]).query(pts[:,:2],k=6)
    h=np.max(ix[j,2],axis=1)
    fit=smooth(.89,.951,z)*smooth(.23,.168,abs(x))*smooth(.965,1.051,y)*smooth(1.386,1.286,y)
    # The underside of the original jaw is not front-facing: never project
    # it through the upper muzzle while moving the nose.
    orientation=normals(p,index)
    if np.mean(p[:,0]*orientation[:,0])<0:orientation*=-1
    fit*=smooth(.08,.46,orientation[:,2])
    z[:]=mix(z,h,fit)
    # Strengthen the pastern and hock silhouettes under strongly bent knees.
    inner=smooth(.061,.184,y)*smooth(.675,.286,y)
    hx=.166*np.sign(x)
    for front in [True,False]:
        if front:
            center=curve(y,[.0,.18,.352,.61,.86],[.533,.493,.449,.37,.495])
            alpha=inner*smooth(.06,.24,z)
            power=.034
        else:
            center=curve(y,[0,.16,.316,.45,.62,.88],[-.487,-.563,-.618,-.452,-.31,-.51])
            alpha=inner*smooth(-.05,-.24,z)
            power=.20
        z+=(z-center)*power*alpha
        x+=(x-hx)*power*alpha
    # Round the transition from right and left gluteal masses into the tail.
    for k in range(14):
        a=.18*(k<4)+.482*((t>.017)&(t<.999))+.06*fit
        p+=a[:,None]*(adj.dot(p)-p)
    # Match the upper forearm profiles more closely in the eye-clearance band.
    alpha=smooth(.106,.228,y)*smooth(.568,.466,y)*smooth(.169,.295,z)
    pool=donor[(donor[:,2]>.16)&(donor[:,1]<.613)]
    d,j=cKDTree(pool).query(p,k=8)
    p[:]=mix(p,pool[j].mean(1),alpha[:,None]*.57)
    for _ in range(3):
        p+=.22*(adj.dot(p)-p)*(alpha+smooth(.89,.987,p[:,2]))[:,None]
    p[:,1]=np.maximum(.003,p[:,1]-.001*smooth(.102,.03,p[:,1]))
    # Project the raised part of the forehead gently toward the old conformal note.
    x,y,z=p.T
    q=donor[(abs(donor[:,0])<.17)&(donor[:,1]>1.265)&(donor[:,2]>.87)&(donor[:,2]<1.077)]
    d,j=cKDTree(q[:,:2]).query(p[:,:2],k=5)
    h=q[j,2].mean(1)
    fit=smooth(.162,.081,abs(x))*smooth(1.266,1.326,y)*smooth(1.475,1.423,y)*smooth(.868,.932,z)
    z[:]=mix(z,h,fit)
    n=normals(p,index)
    if np.mean(p[:,0]*n[:,0])<0:n=-n;tri=tri[:,[0,2,1]]
    b,w=transfer(p,original,t,l,adj)
    # Use geodesically constrained donor weights at tail root. No joint
    # samples from hips are allowed to creep into the free distal segments.
    weights=np.zeros((len(p),36),'f')
    weights[np.arange(len(p))[:,None],b]=w
    blend=smooth(.015,.081,l)*t
    lock=blend*(1-smooth(.122,.198,l))
    f=(np.clip((-.714-z)/.101-.5,0,12))
    i=np.floor(f).astype(int)
    j=np.minimum(12,i+1)
    chain=np.zeros_like(weights)
    chain[np.arange(len(f)),23+i]=1-(f-i)
    chain[np.arange(len(f)),23+j]+=f-i
    weights=mix(weights,chain,lock[:,None]*.53)
    for _ in range(4):weights+=.36*(adj.dot(weights)-weights)
    b=np.argsort(-weights,1)[:,:4]
    w=np.take_along_axis(weights,b,1)
    w/=w.sum(1)[:,None]
    surface=[p[rev],n[rev],tex,b[rev],w[rev],tri[:,[0,2,1]]]
    alpha=smooth(.457,.899,z+.54*(y-1.075))*smooth(.875,1.077,y)
    alpha=np.maximum(alpha,smooth(.74,.871,z)*smooth(.90,1.035,y))
    # Preserve the Bengal facial mask up to, but not including, eye contours.
    influence=1.-smooth(.555,.92,z+.31*(y-1.09))
    influence*=smooth(1.237,.921,y)+.16*smooth(1.32,1.47,y)
    influence*=1.-.84*smooth(.068,.29,l)*t
    influence*=smooth(.008,.058,y)
    rho=np.clip(influence,0,1)
    return surface,rho[rev],alpha[rev]

def pigmentation(uv):
    # Read the source albedo at the UV sample. No raster files are edited.
    a=np.asarray(Image.open(target/'diffuse.jpg'))
    j=np.rint((a.shape[0]-1)*uv[:,1]).astype(int)
    i=np.rint((a.shape[1]-1)*uv[:,0]).astype(int)
    rgb=a[j,i,:3].astype('f')/255
    return rgb

def fields(positions,src_uv,alpha,mask,tint):
    x,y,z=positions.T
    uv=np.stack([.5+x*1.55,.554-(y-1.244)*1.548],1)
    uv2=positions[:,[0,2]]
    color=np.zeros((len(x),4),'f')
    color[:,1]=(y+.4)*.5
    color[:,2]=tint
    color[:,3]=alpha
    # Original dark tip and ochre-black rings; use the tail shader's existing UV convention.
    ring=smooth(.90,1.08,-z)
    bands=.36+.61*smooth(-.40,.42,np.cos(36*z+.23*np.sin(y*41.)))
    bands*=1.-.46*smooth(1.94,2.02,-z)
    tones=pigmentation(src_uv)
    tones=mix(tones,np.array([.94,.73,.52])[None]*bands[:,None],ring[:,None])
    pigment=np.column_stack([tones,np.maximum(mask,ring)])
    return uv,uv2,color,pigment

def opaque(surface,rho,alpha):
    p,n,src_uv,b,w,tri=surface
    uv,uv2,color,custom=fields(p,src_uv,alpha,rho,.53)
    return p,n,uv,uv2,color,b,w,tri,custom

def guard(surface,rho,alpha,count):
    p,n,src_uv,b,w,f=surface
    a,c,d=p[f].transpose(1,0,2)
    sizes=np.linalg.norm(np.cross(c-a,d-a),axis=1).astype(float)
    idx=f[rng.choice(len(f),count,p=sizes/sizes.sum())]
    bc=rng.exponential(size=(len(idx),3))
    bc/=bc.sum(1)[:,None]
    def interp(v):return np.einsum('ijk,ij->ik',v[idx],bc)
    P=interp(p);N=normalize(interp(n))
    A=interp(alpha[:,None])[:,0]
    D=interp(rho[:,None])[:,0]
    x,y,z=P.T
    flow=np.zeros_like(P)
    flow[:,2]=-.84
    flow[:,1]=-.34-.34*smooth(.11,.53,z)
    flow[:,1]-=smooth(.64,.31,y)*1.3
    flow[:,2]+=smooth(.66,.33,y)*.86
    flow[:,0]=.127*np.sin(26*y+7*x)
    upper=np.stack([x*3.65,(y-1.244)*3.7-.34,-.92+x*.15],axis=1)
    flow=mix(flow,upper,A[:,None])
    flow+=rng.normal(0,.177,flow.shape)
    flow=normalize(flow-N*(flow*N).sum(1)[:,None])
    width=(.00046+rng.random((count,1))*.00089)
    lengths=(.64+rng.random(count)*.836)*np.where(rng.random(count)<.75,.72,1.21)*.032
    lengths*=1.-.94*A*smooth(.872,.96,z)
    lengths*=.385+.615*smooth(.10,.63,y)
    lengths*=1.-.4*smooth(1.267,1.463,y)
    side=np.cross(flow,N)*width
    root=P-N*.0012
    tip=P+(N*.41+flow*.913)*lengths[:,None]
    pos=np.stack([root-side,root+side,tip],1).reshape(-1,3)
    allw=np.zeros((len(x),36),'f')
    i=np.arange(len(x))
    for r in range(3):
        for k in range(4):allw[i,b[idx[:,r],k]]+=w[idx[:,r],k]*bc[:,r]
    bind=np.argsort(-allw,1)[:,:4]
    weights=np.take_along_axis(allw,bind,1)
    weights/=weights.sum(1)[:,None]
    repeat=lambda x:np.repeat(x,3,axis=0)
    uv,uv2,color,custom=fields(P,interp(src_uv),A,D,rng.uniform(.20,.721,len(x)))
    color=repeat(color);color[2::3,2]+=.188
    return (pos,repeat(N),repeat(uv),repeat(uv2),color,repeat(bind),repeat(weights),
            np.arange(count*3).reshape(-1,3),repeat(custom))

def emit(groups,out):
    with open(out,'wb') as stream:
        for mats in groups:
            for i,a in enumerate(mats):
                raw=a.astype('<i4' if i in [5,7] else '<f4').tobytes()
                stream.write(struct.pack('<I',len(raw)));stream.write(raw)
if __name__=='__main__':
    textures()
    surface,rho,alpha=refine()
    np.savez(target/'hybrid_plus.npz',*surface)
    full=opaque(surface,rho,alpha)
    hair=guard(surface,rho,alpha,178000)
    print('skin',len(full[0]),len(full[7]),'strands',len(hair[7]))
    emit([full,hair],target/'hybrid_plus.bin')
