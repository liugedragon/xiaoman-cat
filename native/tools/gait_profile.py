"""Analyze the actual packed skin, hair and pose palettes dumped by gait_capture.gd.
Values in millimetres. Fur, shader-displaced pads and anatomically weighted bones
are measured separately. Supports fixed deterministic before/after paths only.
"""
from pathlib import Path
import sys,json,itertools
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools/sculpt_lib'))
import numpy as np
from scipy.spatial import cKDTree
from scipy.spatial import ConvexHull
folder=root/'checks/gait05'
path=folder/sys.argv[1]
assets=folder/(sys.argv[2] if len(sys.argv)>2 else 'before')
frames=json.loads(path.with_suffix('.json').read_text(encoding='utf-8'))
from pose_palette import read_poses
F=read_poses(path.with_suffix('.bin'),frames)
label,act,age,speed,loc,yaw,feet,locked,flex,cycle,flight=[np.asarray(x) for x in zip(*frames)]
L=len(F)
ix=np.arange(L)
prev=np.roll(ix,1)
move=(act=='walk')|(act=='crawl')
actual=move&~np.isin(label,['straight','turn'])
bids=[10,18,14,22]
smooth=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def read(k):
    with open(str(assets)+'_'+k+'.mesh','rb') as m:
        n=int(np.fromfile(m,'<i4',1)[0])
        p,nrm,b,w,uv,c=[np.fromfile(m,'<i4' if i==2 else '<f4',n*j).reshape(n,j) for i,j in enumerate([3,3,4,4,2,4])]
        face_uv=np.fromfile(m,'<f4',n*2)
        if face_uv.size==n*2 and k.startswith('fur'):
            h=1.244+(.554-face_uv[1::2])/1.548
            p[:,1]+=(.018 if k in ('fur6','fur7') else .011)*(1.-smooth(.003,.023,h))*((c[:,0]<.01)&(c[:,1]<.245))
        assert m.tell()==m.seek(0,2)
    x,z=uv.T
    y=c[:,1]*2.-.4
    X=abs(x)-np.where(z>0,.15,.162)
    Z=z-np.where(z>0,.523,-.495)
    def bean(X,Z,x0,z0,width,length):
        return 1.-smooth(.78,1.08,np.hypot((X-x0)/width,(Z-z0)/length))
    pad=bean(X,Z,0,.032,.038,.026)
    for s in [-1.,1.]:pad+=bean(X,Z,.024*s,.016,.021,.022)
    for i in [-1.5,-.5,.5,1.5]:
        dx=X-i*.038
        dz=Z-.110+i*i*.010
        pad+=bean(dx+i*.137*dz,dz,0.,0.,.0153,.024)
    pad=np.minimum(pad,1.)*(1.-smooth(.017,.032,y))*((c[:,0]<.01)&(c[:,1]<.275))
    p+=nrm*(pad*.0034)[:,None]
    valid=(pad<.18) if k.startswith('fur') else np.ones(n,bool)
    return p,b,w,valid
def skin(v,b,w,ids,m=F):
    p=np.column_stack([v[ids],np.ones(len(ids),'f')])
    r=np.empty((len(m),len(ids),3),'f')
    for i in range(0,len(m),96):
        sel=m[i:i+96]
        r[i:i+96]=np.einsum('na,tncab,nc->tnb',p,sel[:,b[ids]],w[ids])
    return r
def nearest_floor(v):
    x,y,z=np.moveaxis(v,-1,0)
    inside=(abs(x)<=2.29)&(abs(z)<=1.575)
    ground=np.where(inside,.0,-.0145)
    # Low bedding, carton lip, rear wood and windowsill heights.
    cart=(abs(x+1.03)<.87)&(abs(z+2.62)<.81)
    ground[cart]=.018
    sill=(abs(x+2.93)<.95)&(abs(z+3.14)<.94)
    ground[sill]=1.1
    return ground
def bed(v):
    x,y,z=np.moveaxis(v,-1,0)
    dx=(x-1.92)/1.15
    dz=(z+1.97)/(1.15*.889)
    r=(abs(dx)**(2./.76)+abs(dz)**(2./.76))**(.76/2)
    fabric=.115+.036*(r/.7)**3-.008*np.cos(r*16.)
    # Profile interpolation without cloth variation and seam piping.
    return np.where(r<.652,fabric,np.interp(r,[.652,.671,.722,.784,.83,.88,.898,.903,.908],[.155,.178,.223,.263,.267,.241,.207,.142,0.]))
def height(v):
    g=nearest_floor(v)
    h=bed(v)
    return np.maximum(g,np.where(h>0,h,-.0145))
def report(k,q,mask=None,threshold=-.005):
    if mask is None:mask=np.ones(q.shape,bool)
    sel=q[mask]
    if not len(sel):return
    a=ix[mask] if mask.ndim==1 else np.nonzero(mask)[0]
    i=a[np.argmin(sel)]
    scores=[round(float(z),3) for z in np.percentile(sel*250.,[0,5,50,95,100])]
    result[k]=[int(len(sel)),int((sel<threshold).sum()),*scores,int(i),str(label[i]),str(act[i]),round(float(age[i]),3)]
    print(k,result[k],flush=True)
result={}
if __name__=='__main__':
    d=np.linalg.norm((feet-feet[prev])[:,:,[0,2]],axis=-1)
    per_frame=(act[prev]==act)&(label[prev]==label)&(label[np.roll(ix,2)]==label)&(act[np.roll(ix,2)]==act)&(age>.044)
    for group in ['straight','turn','route']:
        mask=(label==group) if group!='route' else actual
        valid=mask&per_frame&move
        report(group+'_locked_slip',-d,valid[:,None]&locked&locked[prev],-.012)
        report(group+'_velocity',-d,valid[:,None]&np.ones_like(locked),-.057)
        report(group+'_accel',-np.linalg.norm(feet-2*feet[prev]+feet[np.roll(ix,2)],axis=-1),valid[:,None]&np.ones_like(locked),-.032)
        for i,j in [(0,1),(2,3),(0,2),(1,3)]:report(group+'_pair'+str(i)+str(j),np.linalg.norm(feet[:,i]-feet[:,j],axis=-1)-.165,valid)
    both=np.isin(label,['straight','turn'])
    bad=(actual&~np.any(locked,axis=1))
    print('Zero planted', [(str(k),int(np.sum(bad&(label==k)))) for k in np.unique(label)],int(bad.sum()),'longest',max([len(list(g)) for b,g in itertools.groupby(bad) if b] or [0]))
    print('Toe base placement',flush=True)
    for foot in range(4):
        p=feet[:,foot,:].copy();p[:,0]+=.076*np.sin(yaw);p[:,2]+=.076*np.cos(yaw)
        p[:,1]-=.065 if foot<2 else .068
        report('virtualfloor'+str(foot),p[:,1]-height(p),actual&locked[:,foot])
    if '--quick' in sys.argv:sys.exit(0)
    for k in (['skin0','skin6','skin7','skin8','fur0','fur6','fur7','fur8'] if '--all' in sys.argv else ['skin0','skin7','fur0','fur7']):
        if '--single' in sys.argv and k!=sys.argv[-1]:continue
        v,b,w,valid=read(k)
        if '--rest' in sys.argv:
            for bid in bids:
                take=np.where((b[:,0]==bid)&valid)[0]
                pa=v[take];i=take[pa[:,1].argmin()]
                print(k,bid,len(take),pa.min(0).round(5),pa.max(0).round(5),v[i],b[i],w[i])
            continue
        lows=[];soled=[];hairs=[];hw=[];obstacles=[]
        for j,bid in enumerate(bids):
            take=np.where(np.isin(b[:,0],[bid-1,bid])&(v[:,1]<.175)&valid)[0]
            # Dense view angles round the pad, plus the lowest support point per toe cell.
            coords=v[take,:]
            hull=ConvexHull(coords)
            tiles=np.floor(coords[:,[0,2]]/.019).astype(int)
            tile=tiles[:,0]*1000+tiles[:,1]
            order=np.argsort(coords[:,1]);_,lowest=np.unique(tile[order],return_index=True)
            keep=np.unique(np.r_[hull.vertices[::max(1,len(hull.vertices)//180)],order[lowest]])
            ids=take[keep]
            points=skin(v,b,w,ids)
            low=points[:,:,1].min(1)
            lows.append(low)
            soft=bed(points);gnd=nearest_floor(points)
            hw.append((soft>.01).any(axis=1))
            soled.append(np.min(points[:,:,1]-gnd,1))
            hairs.append(np.min(points[:,:,1]-np.where(soft>0,soft,-.0145),1))
            x,y,z=np.moveaxis(points,-1,0)
            bowl=np.minimum(np.hypot(x+2.10,z-.76),np.hypot(x+2.26,z+.78))-.3288
            litter=(abs(x-3.28)**(2/.29)+abs((z+.22)/1.2)**(2/.29))**(.29/2)-.654
            obstacles.append(np.minimum(np.maximum(bowl,y-.162),np.maximum(litter,y-.248)).min(1))
        low,solid,soft,nearbed,collide=[np.stack(val,axis=-1) for val in (lows,soled,hairs,hw,obstacles)]
        report(k+'_ground',solid,actual[:,None]&~nearbed)
        report(k+'_ground_lock',solid,actual[:,None]&locked&~nearbed)
        report(k+'_bed',soft,actual[:,None]&nearbed)
        report(k+'_bowl_tray',collide,actual[:,None]&np.ones_like(locked))
        report(k+'_flat',low,(move&both)[:,None]&locked)
        hover=actual&(np.minimum(soft,solid).min(1)>.018)
        print('Hover >4.5mm',k,int(hover.sum()),'of',actual.sum(),'walking frames',flush=True)
        result[k+'_hover']=[int(hover.sum()),int(actual.sum())]
        # Distances to the floor for the body regions beyond the paws.
        for r,mask in [('body',(b[:,0]<=6)|(b[:,0]>=36)),('tail',(b[:,0]>=23)&(b[:,0]<36)),('upper',np.isin(b[:,0],[7,8,11,12,15,16,19,20]))]:
            ids=np.where(mask&valid)[0]
            ids=ids[::max(1,len(ids)//180)]
            points=skin(v,b,w,ids)
            report(k+'_'+r,(points[:,:,1]-height(points)).min(1),actual)
        del v,b,w,points
    path.with_suffix('.profile.json').write_text(json.dumps(result,indent=2),encoding='utf8')
