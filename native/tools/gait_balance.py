"""Verify planted intervals, accelerating ankles, and support heights by action."""
from gait_profile import *
g=feet.copy()
g[:,:,0]+=.052*np.sin(yaw)[:,None]
g[:,:,1]-=[.067,.067,.07,.07]
g[:,:,2]+=.052*np.cos(yaw)[:,None]
diff=g[:,:,1]-height(g)
hover=(diff.min(1)>.018)
past2=np.roll(ix,2)
velocity=np.linalg.norm(feet-feet[prev],axis=2)*250
acc=np.linalg.norm(feet-2.*feet[prev]+feet[past2],axis=2)*250
valid=move&(label[prev]==label)&(label[past2]==label)&(act==act[prev])&(act==act[past2])&(age>.044)
print('Paw velocity and acceleration [p95 p99 max], missed support/frames, max support gap')
for k in (*np.unique(label),'route'):
    mask=(label==k) if k!='route' else actual
    mask=mask&valid
    if not mask.any():continue
    print(k,np.percentile(velocity[mask],[95,99,100]).round(2),np.percentile(acc[mask],[95,99,100]).round(2),'hover',sum(hover&mask),sum(mask),round(diff.min(1)[mask].max()*250,2))
if '--detail' in sys.argv:
    wh=np.flatnonzero(actual&valid)
    for key,q in [('accel',acc.max(1)),('hover',diff.min(1)*250.)]:
        for i in wh[np.argsort(-q[wh])[:8]]:
            print(key,i,round(float(q[i]),2),label[i],act[i],round(age[i],2),loc[i].round(2),np.round(250.*diff[i],2),locked[i].astype(int))
