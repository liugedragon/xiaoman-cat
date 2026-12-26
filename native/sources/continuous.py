"""Rebuild the domestic shorthair. Coordinates are in Godot space, +Z towards nose."""
import sys,struct,json
from pathlib import Path
project=Path(__file__).resolve().parents[1]
root=project/'checks/study_build' if '--study' in sys.argv else project
sys.path.insert(0,str(project/'tools/sculpt_lib'))
import numpy as np
from skimage.measure import marching_cubes
from scipy import sparse
rng=np.random.default_rng(716)
def v(*p):return np.array(p,dtype='f')
def unit(a):return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-8)
def smooth(a,b,x):
    u=np.clip((x-a)/(b-a),0,1)
    return u*u*(3-2*u)
def blend(a,b,r):
    return np.minimum(a,b)-np.maximum(r-np.abs(a-b),0)**2/(4*r)
def ell(p,x,y,z,a,b,c):
    return (np.sqrt(((p[0]-x)/a)**2+((p[1]-y)/b)**2+((p[2]-z)/c)**2)-1)*min(a,b,c)
def seg(p,a,b,ra,rb):
    d=v(*b)-v(*a)
    h=np.clip(sum((p[i]-a[i])*d[i] for i in range(3))/(d@d),0,1)
    return np.sqrt(sum((p[i]-a[i]-d[i]*h)**2 for i in range(3)))-ra+(ra-rb)*h
def field(lo,hi,step,func):
    p=np.ogrid[tuple(slice(a,b,step) for a,b in zip(lo,hi))]
    p=[x.astype('f') for x in p]
    d=func(p)
    xyz,faces,norm,_=marching_cubes(d,0,allow_degenerate=False)
    return xyz*step+v(*lo),faces.astype('i'),-norm
def orient(p,f,n):
    a,b,c=p[f].transpose(1,0,2)
    return f if (np.cross(b-a,c-a)*n[f[:,0]]).sum()<0 else f[:,[2,1,0]]
neck=[0,1.073,.602];skull=v(0,1.244,.817)
bones=[['Pelvis',[0,.931,-.512],[0,.938,-.203]],['Spine',[0,.938,-.203],[0,.951,.21]],['Chest',[0,.951,.21],[0,.961,.487]],['Neck',neck,skull.tolist()],['Skull',skull.tolist(),[0,1.238,1.057]]]
for s in [-1,1]:
    bones.append(['Ear'+('R' if s<0 else 'L'),[s*.175,1.334,.793],[s*.249,1.58,.751]])
chains=[]
for s in [-1,1]:
    for front in [True,False]:
        pts=[[s*.147,.913,.485],[s*.162,.593,.347],[s*.15,.18,.495],[s*.15,.069,.523],[s*.15,.067,.652]] if front else [[s*.136,.913,-.51],[s*.18,.589,-.278],[s*.169,.31,-.638],[s*.162,.072,-.495],[s*.162,.061,-.355]]
        chains.append(pts)
        name=('Fore' if front else 'Hind')+('R' if s<0 else 'L')
        for k in range(4):bones.append([name+str(k),pts[k],pts[k+1]])
tail=[[0,.985,-.714-.101*i] for i in range(14)]
for k in range(13):bones.append(['Tail'+str(k),tail[k],tail[k+1]])
NB=len(bones)
def body_dist(p):
    x,y,z=p
    a=ell(p,0,.919,-.474,.298,.336,.362)
    b=ell(p,0,.878,-.052,.268,.318,.582)
    c=ell(p,0,.893,.359,.265,.362,.396)
    d=blend(blend(a,b,.096),c,.099)
    d=blend(d,seg(p,[0,.955,.476],[0,1.203,.746],.242,.191),.094)
    d=blend(d,ell(p,0,.883,.536,.215,.298,.216),.064)
    return d
def extremity(p,pts,front):
    s=np.sign(pts[0][0])
    a,b,c,d,e=pts
    x,y,z=p
    if front:
        g=ell(p,s*.159,.900,.437,.139,.294,.178)
        g=blend(g,seg(p,a,b,.122,.084),.042)
        g=blend(g,seg(p,b,c,.079,.054),.022)
    else:
        g=ell(p,s*.151,.778,-.457,.176,.324,.240)
        g=blend(g,seg(p,a,b,.163,.138),.052)
        g=blend(g,seg(p,b,c,.112,.066),.036)
    g=blend(g,seg(p,c,d,.057,.053),.018)
    g=blend(g,ell(p,d[0],.067,d[2]+.034,.077,.065,.104),.025)
    for j in range(4):
        off=(j-1.5)
        g=blend(g,ell(p,d[0]+.0385*off,.048,d[2]+.108-off*off*.009,.0255,.046,.058),.009)
    return np.maximum(g,.006-y)
def anatomy(p):
    g=body_dist(p)
    for j,pts in enumerate(chains):
        g=blend(g,extremity(p,pts,j%2==0),.053 if j%2 else .047)
    return g
def face(p):
    x,y,z=p
    a=ell(p,0,.006,-.023,.267,.223,.247)
    for s in [-1,1]:
        a=blend(a,ell(p,s*.148,-.062,.021,.135,.145,.155),.043)
        a=blend(a,ell(p,s*.121,.055,.116,.115,.059,.082),.025)
    a=blend(a,ell(p,0,-.128,.107,.165,.119,.118),.048)
    a=blend(a,seg(p,[0,.015,.163],[0,-.118,.239],.058,.048),.043)
    for s in [-1,1]:
        a=blend(a,ell(p,s*.055,-.141,.196,.08,.07,.079),.024)
    a=blend(a,ell(p,0,-.202,.177,.090,.053,.067),.021)
    a=blend(a,ell(p,0,-.118,.269,.042,.029,.026),.008)
    for s in [-1,1]:
        a=-blend(-a,ell(p,.027*s,-.122,.288,.011,.006,.01),.0024)
        a=blend(a,ell(p,.086*s,-.045,.182,.055,.029,.032),.009)
    for s in [-1,1]:
        a=-blend(-a,ell(p,s*.110,.004,.239,.083,.066,.056),.007)
    return a
def joined(p):
    q=[p[i]-skull[i] for i in range(3)]
    # One zero set for nose, cheeks, nape, brisket, barrel, all four legs and feet.
    return blend(anatomy(p),face(q),.084)

def adaptive_mesh():
    # Rectilinear multi-resolution samples. The planes are shared so no T-junctions
    # or separate seams are introduced at the transition into the facial detail.
    axes=[np.arange(-.43,.43,.0065,dtype='f'),
          np.r_[np.arange(-.031,.931,.011),np.arange(.932,1.529,.005)].astype('f'),
          np.r_[np.arange(-.98,.606,.011),np.arange(.61,1.152,.0045)].astype('f')]
    d=np.empty(tuple(map(len,axes)),'f')
    for i in range(0,len(axes[2]),19):
        sl=np.ix_(axes[0],axes[1],axes[2][i:i+19])
        d[:,:,i:i+19]=joined(sl) if axes[2][i]>.18 else anatomy(sl)
    raw,f,_,_=marching_cubes(d,0,allow_degenerate=False)
    pos=np.stack([np.interp(raw[:,i],np.arange(len(a)),a) for i,a in enumerate(axes)],1).astype('f')
    # Re-evaluate gradients in metric space instead of assuming cubic voxels.
    grad=[]
    for axis in np.eye(3,dtype='f')*.001:
        grad.append(joined((pos+axis).T)-joined((pos-axis).T))
    normals=unit(np.stack(grad,1))
    tri=f.astype('i')
    links=sparse.csr_matrix((np.ones(len(f)*3,'f'),(tri.ravel(),tri[:,[1,2,0]].ravel())),shape=(len(pos),len(pos)))
    islands=sparse.csgraph.connected_components(links,directed=False,return_labels=False)
    print('Anatomical shell components:',islands,'vertices',len(pos),flush=True)
    if islands!=1:raise ValueError('Unexpected separate anatomical islands')
    return pos,tri,normals

def jointWeights(p,pts):
    d=[];t=[]
    for i in range(len(pts)-1):
        a,b=v(*pts[i]),v(*pts[i+1]);w=b-a
        f=np.clip(((p-a)*w).sum(axis=1)/(w@w),0,1)
        d.append(np.linalg.norm(p-a-f[:,None]*w,axis=1));t.append(f+i)
    k=np.argmin(d,axis=0);pos=np.asarray(t)[k,np.arange(len(k))]
    return np.stack([smooth(j-.38,j+.34,pos)*smooth(j+1.34,j+.62,pos) if j else smooth(1.34,.62,pos) for j in range(len(d))],axis=1)
def skin_body(p,f):
    x,y,z=p.T
    w=np.zeros((len(p),NB),dtype='f')
    parts=np.array([body_dist(p.T)]+[extremity(p.T,a,k%2==0) for k,a in enumerate(chains)])
    m=np.exp(-(parts-parts.min(0))/.026)
    m[1:]*=1-smooth(.82,1.05,y)
    m[0]*=smooth(.42,.61,y)
    m/=m.sum(0)+1e-9
    nk=smooth(.404,.791,z+.58*(y-1.025))
    a=smooth(-.38,-.01,z);b=smooth(.04,.362,z)
    w[:,0]=m[0]*(1-a)
    w[:,1]=m[0]*(a-b)
    w[:,2]=m[0]*b*(1-nk)
    w[:,3]=m[0]*nk
    for j,c in enumerate(chains):
        w[:,7+4*j:11+4*j]=jointWeights(p,c)*m[j+1,:,None]
    # Give the cheeks some travel but keep eyelids and nasal cartilage rigid.
    # Distribute rotation over the throat, including the broad nape at the back.
    delta=parts[0]-face((p-skull).T)
    spatial=z+.35*(y-1.19)-.10*abs(x)
    mask=smooth(.48,.81,spatial)*.64+smooth(-.118,.08,delta)*.36
    mask=np.maximum(mask,smooth(.759,.866,z)*smooth(.86,1.02,y))
    mask=np.minimum(mask,smooth(.866,1.115,y)+smooth(.748,.90,z))
    mask=np.clip(mask,0.,1.)
    w*=1-mask[:,None]
    w[:,4]=mask
    # Average across neighboring vertices to preserve volume around articulated joints.
    r=f.ravel();s=f[:,[1,2,0]].ravel()
    adj=sparse.csr_matrix((np.ones(len(r),'f'),(r,s)),shape=(len(p),len(p)))
    adj+=adj.T;total=np.maximum(adj.sum(1).A,1)
    for _ in range(12):w=(w+adj.dot(w)/total)*.5
    rigid=smooth(.788,.878,z)*smooth(.89,1.01,y)
    w*=1-rigid[:,None];w[:,4]+=rigid
    return w
def bind(w):
    b=np.argsort(-w,axis=1)[:,:4];t=np.take_along_axis(w,b,1)
    return b.astype('i'),(t/np.maximum(t.sum(1,keepdims=True),1e-8)).astype('f')
def solid(p,id):
    w=np.zeros((len(p),NB),'f');w[:,id]=1
    return bind(w)
def ears(s,index):
    p=[];uv=[];faces=[];rows=42;cols=48
    for j in range(rows+1):
        t=j/rows
        for i in range(cols):
            theta=i*2*np.pi/cols;cx=np.sin(theta);cz=np.cos(theta)
            width=.119*(1-t)**.563*(1+.148*np.sin(t*3.14))+.0001
            x=.170+.066*t+cx*width
            y=.073+.264*t+cx*.017*(1-t)
            z=-.028-.049*t+(-.041*cx+.055*cz)*(1-t)**.66
            if cz>0:z+=.036*(cx*cx-.64)*np.sin(np.pi*t)**.5+.016*cz*(1-t)**.65
            p.append([x*s,y,z])
            uv.append([.5+s*(.288+.093*t+cx*.125*(1-t)**.5),.259-.223*t+.019*cx])
            k=j*cols+i;q=j*cols+(i+1)%cols
            if j<rows:faces.extend([[k,q,k+cols],[q,q+cols,k+cols]])
    p=np.array(p,'f');f=np.array(faces,'i')
    n=np.zeros_like(p);a,b,c=p[f].transpose(1,0,2);norm=unit(np.cross(b-a,c-a))*s
    for j in range(3):np.add.at(n,f[:,j],norm)
    return p+skull,f,unit(n),np.array(uv,'f'),*solid(p,index)
def surface(p,f,n,uv,b,w,zone):
    cnt=len(p)
    rf=orient(p,f,n)
    # Vertex attributes are kept independent of the bind pose for texturing.
    if zone in [1,2]:q=p-skull
    else:q=p
    u2=q[:,[0,2]]
    val=np.zeros((cnt,4),'f');val[:,0]=zone/4;val[:,1]=(q[:,1]+.4)*.5;val[:,2]=.5;val[:,3]=1
    if zone==0:
        # R = material region, G = rest height, B = fibre tint, A = neck transition.
        x,y,z=p.T
        area=smooth(.46,.90,z+.54*(y-1.075))*smooth(.873,1.087,y)
        val[:,3]=np.maximum(area,smooth(.74,.871,z)*smooth(.90,1.035,y))
    return [p,n,uv,u2,val,b,w,rf.ravel()]
def hairs(a,amount,length,zone):
    p,n,uv,u2,c,b,w,f=a
    vtx=f.reshape((-1,3));A,B,C=p[vtx].transpose(1,0,2)
    areas=np.linalg.norm(np.cross(B-A,C-A),axis=1).astype('d')
    tri=vtx[rng.choice(len(vtx),size=amount,p=areas/areas.sum())]
    bc=rng.exponential(size=(amount,3));bc/=bc.sum(1)[:,None]
    def interp(q):return (q[tri]*bc[:,:,None]).sum(1).astype('f')
    P=interp(p);N=unit(interp(n));x,y,z=(P-skull if zone in [1,2] else P).T
    F=np.zeros_like(P);F[:,1]=-.38;F[:,2]=-.9
    if zone==0:F[:,1]-=smooth(.74,.3,y)*1.8;F[:,2]+=smooth(.68,.28,y)*.87
    if zone==1:
        F[:,0]=x*4
        F[:,1]=y*4-.08+.24*np.sin(22*x)*np.sin(z*6)
        F[:,2]=-.84
    if zone==0:
        F[:,2]+=smooth(.63,1.02,y)*smooth(.08,.5,z)*.72
        F[:,1]-=smooth(.14,.54,z)*.39
        F[:,0]+=.11*np.sin(z*63+y*41)
        F[:,1]+=.14*np.sin(x*39-z*76)
    if zone==0:
        cx,cy,cz=(P-skull).T
        head_mix=interp(c)[:,3,None]
        # Comb from nose across to cheek, then down and back onto the collar.
        head_flow=np.stack([cx*3.45,cy*3.62-.20,-.92+cx*.14],1)
        head_flow[:,1]-=.32*smooth(.09,-.15,cz)
        F=F*(1-head_mix)+head_mix*head_flow
    if zone==2:F[:,0]=.2*np.sign(x);F[:,1]=1;F[:,2]=.05
    F+=rng.normal(0,.16,F.shape)
    F=unit(F-(F*N).sum(1)[:,None]*N);B=unit(np.cross(F,N))
    side=B*(.00046+rng.random((amount,1))*.00084)
    # Short dense undercoat, small tufts and longer, sparse guard hairs.
    under=rng.random(amount)<.72
    grouping=.93+.14*np.sin(x*69+z*102)*np.sin(y*86-z*17)
    L=length*(.67+rng.random(amount)*.52)*np.where(under,.72,1.24)*grouping
    if zone==1:L*=(1-.96*smooth(.07,.165,z))*(1+.26*smooth(.04,.19,abs(x)))
    if zone==0:L*=.44+.56*smooth(.125,.65,y)
    if zone==0:
        L*=1.-.96*head_mix[:,0]*smooth(.055,.17,cz)
        L*=1.-.23*head_mix[:,0]
        L*=1.+.20*smooth(.16,.26,np.abs(cx))*head_mix[:,0]
    tip=P+(N*.43+F*.91)*L[:,None]
    base=P-.0013*N
    pos=np.stack([base-side,base+side,tip],1).reshape(-1,3)
    norm=np.repeat(N,3,0);f=np.arange(amount*3,dtype='i').reshape(-1,3)
    # Interpolate weights at each actual root so nearby hairs do not jump at
    # the knee/wrist crease under fast movement. Keep the four largest.
    influences=np.zeros((amount,NB),'f')
    index=np.arange(amount)
    for i in range(3):
        for j in range(4):
            influences[index,b[tri[:,i],j]]+=w[tri[:,i],j]*bc[:,i]
    hair_bones,hair_weights=bind(influences)
    rep=lambda q:np.repeat(q,3,0)
    C=rep(interp(c));C[:,2]=np.repeat(rng.uniform(.21,.72,amount),3);C[2::3,2]+=.196
    return [pos,norm,rep(interp(uv)),rep(interp(u2)),C,rep(hair_bones),rep(hair_weights),orient(pos,f,norm).ravel()]
print('Sculpting torso and paws',flush=True)
p,f,n=adaptive_mesh()
b,w=bind(skin_body(p,f))
# Preserve rest x/y/z even on places that will not use the head image.
uv=np.stack([.5+p[:,0]*1.55,.554-(p[:,1]-1.244)*1.548],1)
parts=[surface(p,f,n,uv,b,w,0)]
for i,s in enumerate([-1,1]):parts.append(surface(*ears(s,5+i),2))
p,f,n=field([-.132,.846,-2.153],[.132,1.102,-.597],.009,lambda p:seg(p,tail[0],tail[-1],.076,.047))
w=np.zeros((len(p),NB),'f');w[:,23:]=jointWeights(p,tail)
uv=np.stack([(p[:,2]+2.1)*.65,(p[:,1]-.985)*2+.48],1)
parts.append(surface(p,f,n,uv,*bind(w),3))
fur=[hairs(a,ct,l,z) for a,ct,l,z in zip(parts,[256000,7600,7600,23000],[.037,.021,.021,.028],[0,2,2,3])]
def combine(parts):
    offset=0;idx=[]
    for part in parts:
        idx.append(part[-1]+offset);offset+=len(part[0])
    return [np.concatenate([a[i] for a in parts],axis=0) for i in range(7)]+[np.concatenate(idx)]
base=combine(parts);hair=combine(fur)
np.savez(root/'sources/cat.npz',*base)
(root/'game/actors/bind.json').write_text(json.dumps(bones),encoding='utf-8')
with open(root/'sources/sculpt.bin','wb') as out:
    for arrays in (base,hair):
        print('Vertices',len(arrays[0]),'Triangles',len(arrays[-1])//3)
        for i,x in enumerate(arrays):
            y=x.astype('<i4' if i in (5,7) else '<f4').tobytes()
            out.write(struct.pack('<I',len(y)));out.write(y)
