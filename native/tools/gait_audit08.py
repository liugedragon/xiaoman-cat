"""Measure the v0.8 deterministic route, including the sloped cardboard threshold."""
import sys
from pathlib import Path
from itertools import groupby
folder=Path(__file__).resolve().parents[1]/'checks/v08/gait'
tag=sys.argv[1];flag=sys.argv[2] if len(sys.argv)>2 else "8"
sys.argv[1:]=['../v08/gait/'+tag,'../v08/gait/before60']
from gait_profile import read,skin,F,frames,act,age,actual,feet,locked,ix,label,loc,nearest_floor,bed,bids,np,ConvexHull,json
hz=int(''.join(c for c in tag if c.isdecimal())[-3:]) if tag.endswith("120") else int(tag[-2:])
def support(pts):
    x,y,z=np.moveaxis(pts,-1,0)
    g=nearest_floor(pts)
    fabric=bed(pts)
    p=(x+1.03)/1.15
    q=(z+2.62)/1.245
    doorway=(abs(p)<.52)
    ramp=.031+.008/np.cos(.19)-np.tan(.19)*(q-.704)
    inside=doorway&(abs(q-.704-.008*np.sin(.19))<.075*np.cos(.19))
    board=doorway&(abs(q-.636)<.0105)
    strap=(abs(p+.14)<.085)&(abs(q+.024)<.623)
    top=np.where(inside,ramp,np.where(board,.043,np.where(strap,.022,g)))
    return np.maximum(g,np.maximum(top,np.where(fabric>.0,fabric,-.0145)))
v,b,w,visible=read('skin'+flag)
track=[]
for j,bid in enumerate(bids):
    low=np.where((b[:,0]==bid)&(v[:,1]<.074)&visible)[0]
    coords=v[low]
    cells=np.floor(coords[:,[0,2]]/.016).astype(int)
    order=np.argsort(coords[:,1])
    _,ii=np.unique((cells[:,0]*10000+cells[:,1])[order],return_index=True)
    hull=ConvexHull(coords).vertices
    sample=low[np.unique(np.r_[order[ii],hull[::3]])]
    foot=skin(v,b,w,sample)
    gap=np.min(foot[:,:,1]-support(foot),axis=1)
    cal=np.isin(label,['straight','turn'])
    gap[cal]=foot[cal,:,1].min(axis=1)
    track.append(gap*250.)
gaps=np.stack(track,axis=1)
np.save(folder/(tag+'_'+flag+'_gap.npy'),gaps)
best=gaps.min(1)
prev=np.roll(ix,1)
prior=np.roll(ix,2)
velocity=(feet-feet[prev])*hz/4
vel=np.linalg.norm(velocity,axis=2)
slip=np.linalg.norm(velocity[:,:,[0,2]],axis=2)*1000/hz
acc=np.linalg.norm(velocity-velocity[prev],axis=2)*hz
same=(act==act[prev])&(act==act[prior])&(label==label[prev])&(label==label[prior])
flat=np.isin(label,['straight','turn'])&(act=='walk')
turn=(label=='turn')&(act=='walk')
moving=flat|actual
jump=np.isin(act,['jump_up','jump_down'])
out={}
def metric(mask):
    if not mask.any():return {}
    return dict(n=int(mask.sum()),best_min=round(float(best[mask].min()),3),worst_gap=round(float(best[mask].max()),3),
        high=int(((best>4.5)&mask).sum()),low=int(((best<-.8)&mask).sum()),
        vmax=round(float(vel[mask].max()),3),v99=round(float(np.percentile(vel[mask],99)),3),
        a99=round(float(np.percentile(acc[mask],99)),3),amax=round(float(acc[mask].max()),3))
for name,mask in [('route',actual),('flat',flat),('turn',turn),('carton',actual&(label=='box')),('bed',actual&np.isin(label,['knead','feed','rest'])),('flight',jump),('down',act=='jump_down'),('up',act=='jump_up'),('change',~same&(moving|jump)&(label==label[prev]))]:
    out[name]=metric(mask&(ix>2)&(label==label[prev])&(label==label[prior]))
    if name in ('route','turn','flight'):print(name,out[name])
high=(best>4.5)&actual
out['gaps']=[[int(j),label[j],round(float(best[j]),2)] for j in np.where(high)[0]]
low=(best<-.8)&actual
out['buried']=[[int(j),label[j],round(float(best[j]),2)] for j in np.where(low)[0]]
out['crossings']={}
for i,j in [(0,1),(2,3),(0,2),(1,3)]:
    d=feet[:,i]-feet[:,j]
    yaw=np.array([fr[5] for fr in frames])
    d=np.stack([np.cos(yaw)*d[:,0]-np.sin(yaw)*d[:,2],d[:,1]+(.003 if j-i>1 else 0),np.sin(yaw)*d[:,0]+np.cos(yaw)*d[:,2]],1)
    ratio=np.linalg.norm(d/np.array([.165,.112,.205]),axis=1)
    out['crossings'][str(i)+str(j)]=[round(float(np.min(ratio[moving|jump])),4),int(np.sum((ratio<1.)&(moving|jump)))]
print('gaps',out['gaps'][:25],'buried',out['buried'][:20])
lock=locked & locked[prev] & (moving&moving[prev])[:,None]
out['lock_mm']=np.percentile(slip[lock],[95,99,100]).round(4).tolist()
for name,metric_rows in [('slip',slip),('velocity',vel),('accel',acc)]:
    col=metric_rows.max(1)
    mask=(moving|jump)&(ix>2)&(label==label[prev])
    out['worst_'+name]=[[int(i),str(label[i]),str(act[i]),round(float(age[i]),3),round(float(col[i]),3),int(metric_rows[i].argmax())] for i in np.argsort(-col*mask)[:16]]
print('worst v',out['worst_velocity'][:3],out['lock_mm'],out['crossings'])
(folder/(tag+'_'+flag+'_summary.json')).write_text(json.dumps(out,indent=2,ensure_ascii=False),encoding='utf8')
