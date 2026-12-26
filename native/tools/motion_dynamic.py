"""Evaluate fixed-rate poses exported by motion_dynamic.gd. Distances use mm."""
import sys, json
from pathlib import Path
root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / 'tools/sculpt_lib'))
import numpy as np
from scipy.spatial import cKDTree
name = sys.argv[1]
checks = root / 'checks'
base = checks / ('motion_dyn_' + name)
rows = json.loads(base.with_suffix('.json').read_text(encoding='utf8'))
from pose_palette import read_poses, reference_skin
F = read_poses(base.with_suffix('.bin'), rows)
assert len(F) == len(rows)
A = np.load(root/'sources/cat.npz')
v,n,b,w = reference_skin(F, original=A)
p = np.column_stack([v,np.ones(len(v),'f')])
def vec(i): return np.array([x[i] for x in rows])
def batch(group,mask):
    ix = np.flatnonzero(mask)
    buf=np.empty((len(ix),len(group),3),'f')
    for j in range(0,len(ix),64):
        buf[j:j+64] = np.einsum('na,tncab,nc->tnb',p[group],F[ix[j:j+64]][:,b[group]],w[group])
    return buf
def skin_min(group):
    ix=np.flatnonzero(group)
    return batch(ix[::max(7,len(ix)//140)],np.ones(len(rows),bool))[:,:,1].min(1)
regions,act,t,speed,world,yaw,side,paws = [vec(i) for i in range(8)]
tongue,span,tilt,lick,clock,lift = [vec(i) for i in range(8,14)]
Iy=np.arange(len(t)); prev=np.roll(Iy,1)
delta = np.linalg.norm((paws-paws[prev])[:,:,[0,2]],axis=2)*250.
floor = paws[:,:,1] - world[:,None,1]
pad = (floor<.073)&(floor[prev]<.073)
turning=np.abs(np.unwrap(yaw)-np.unwrap(yaw)[prev])>.002
out={}
for region in ['straight','turn','route','switch']:
    loco=np.isin(act,['walk','crawl'])&(act==act[prev])&(regions==region)
    k=pad&loco[:,None]
    if not k.any():continue
    slip=delta[k]
    out['slip_'+region]=np.percentile(slip,[50,90,95,99,100]).round(3).tolist()+[round(float(np.mean(slip)),3),int(len(slip))]
print('Planted horizontal travel median,p90,p95,p99,peak,mean,n (mm/frame @60Hz)',out,flush=True)
bone=b[:,0]
ix={i:np.flatnonzero((bone==bid)|(bone==bid-1))[::10] for i,bid in enumerate([10,18,14,22])}
mins=np.empty((len(rows),4),'f'); mark=np.ones(len(rows),bool)
for j in range(4):mins[:,j]=batch(ix[j],mark)[:,:,1].min(1)
# Deepest body point by anatomical region, insensitive to fur cards.
for region,select in [('fore',mins[:,:2].min(1)),('hind',mins[:,2:].min(1)),('pelvis',skin_min(bone==0)),('chest',skin_min((bone==1)|(bone==2)|(bone>=36))),('muzzle',skin_min(bone==4)),('tail',skin_min((bone>=23)&(bone<36)))]:
    select=select+world[:,1]
    worst=select.argmin()
    out['floor_'+region] = [round(float(select[worst]*250),3),int(np.sum(select<-.006)),int(worst),str(act[worst]),round(float(t[worst]),3)]
    print(region,'worst point, n<-1.5mm,frame,action,time',out['floor_'+region],flush=True)
for key in ['walk','crawl','sit','sleep','stalk','eat','groom','lick','remove','wet','dig','scoop','head','play','jump_up','jump_down','knead']:
    mask=(act==key)
    if not mask.any():continue
    hover=(mins[mask].min(1)>.018)
    out['lift_'+key]=[int(hover.sum()),int(mask.sum())]
print('Hover >4.5 mm',[v for v in out.items() if v[0].startswith('lift_')],flush=True)
head=np.flatnonzero(bone==4)
ht=cKDTree(v[head])
signed=np.full(len(act),np.inf)
for sign,bid in [(-1,8),(1,16)]:
    select=np.flatnonzero((bone>=bid)&(bone<=bid+2))[::12]
    key=(lift>.025)|(floor[:,0]>.24)|(floor[:,1]>.24)|np.isin(act,['sleep','stretch','eat','drink','knead'])
    ids=np.flatnonzero(key)
    X=batch(select,key)
    L=np.einsum('nta,nba->ntb',X-F[ids,4,None,3],F[ids,4,:3])
    near=np.linalg.norm(L-[0,1.244,.817],axis=2)<.338
    a,c=np.nonzero(near)
    x=L[a,c]
    _,k=ht.query(x)
    sig=((x-v[head[k]])*n[head[k]]).sum(1)
    np.minimum.at(signed,ids[a],sig)
for k in np.unique(act[signed<-.005]):
    m=(act==k)
    i=np.argmin(np.where(m,signed,np.inf))
    out['skull_'+str(k)]=[round(float(signed[i]*250.),3),int(np.sum(m&(signed<-.005))),int(i),str(regions[i]),float(t[i])]
print('Forelimb signed distance from head < -1.25mm',[(k,v) for k,v in out.items() if k.startswith('skull_')], flush=True)
# Measure the lowest visible skin of the snout and tongue over the inside of a bowl.
for key in ['eat','drink']:
    select=(act==key)&(t>.45)&(regions=='route')
    if not select.any(): continue
    hskin=batch(head[(v[head,1]<1.165)&(v[head,2]>.99)][::4],select)
    depth=hskin[:,:,1].min(1)+world[select,1]
    rng=np.percentile(depth*250,[0,50,100])
    print(key,'height (mm) minimum,median,max','snout',rng)
    out['mouth_'+key]=rng.round(3).tolist()
    if key=='drink':
        mask=select&lick
        y=F[mask,4,:3,1];th=tilt[mask]
        radii=np.column_stack([y[:,0],y[:,1]*np.cos(th)+y[:,2]*np.sin(th), -y[:,1]*np.sin(th)+y[:,2]*np.cos(th)])*span[mask]*.5
        low=(y*(tongue[mask]+[0,1.244,.817])).sum(1)+F[mask,4,3,1]+world[mask,1]-np.linalg.norm(radii,axis=1)
        pr=np.percentile((low-.135)*250,[0,50,100])
        print(key,'tongue distance from water surface',pr,flush=True)
        out['lap']=pr.round(3).tolist()
# Abrupt velocity changes, including the first step after an interrupted action.
dp=np.linalg.norm((paws-paws[prev]),axis=2).max(1)*250.
for key in ['route','switch','interrupt','rest','turn','straight']:
    q=(regions==key)&(regions==regions[prev])
    if not q.any():continue
    seq=Iy[q]
    top=seq[np.argsort(-dp[q])[:5]]
    out['jump_'+key]=[[int(i),str(act[prev[i]]),str(act[i]),round(float(dp[i]),3)] for i in top]
    print('Max foot jump',key,out['jump_'+key],flush=True)
(checks/('motion_dyn_'+name+'_review.json')).write_text(json.dumps(out,ensure_ascii=False,indent=2),encoding='utf8')
