"""Estimate paw self-collisions in the moving cat's local coordinate frame."""
import json,sys
from pathlib import Path
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools/sculpt_lib'))
import numpy as np
base=root/'checks/gait05'/sys.argv[1]
rows=json.loads(base.with_suffix('.json').read_text())
label,act,age,speed,loc,yaw,feet,locked,flex,cycle,flight=[np.asarray(x) for x in zip(*rows)]
turn=np.diff(np.unwrap(yaw),prepend=yaw[0])*60
rel=feet-loc[:,None,:]
x=rel[:,:,0]*np.cos(yaw)[:,None]-rel[:,:,2]*np.sin(yaw)[:,None]
z=rel[:,:,0]*np.sin(yaw)[:,None]+rel[:,:,2]*np.cos(yaw)[:,None]
y=rel[:,:,1]
pose=np.stack([x,y,z],axis=-1)
for i,j in [(0,1),(2,3),(0,2),(1,3)]:
    r=pose[:,j]-pose[:,i]
    r[:,1]-=0. if i==0 and j==1 or i==2 and j==3 else .003
    wlk=np.isin(act,['walk','crawl'])
    d=np.linalg.norm(r/[.165,.112,.205],axis=-1)
    for stage in ['turn','route','rest','all']:
        g=(label=='turn') if stage=='turn' else ((~np.isin(label,['turn','straight']))&wlk if stage=='route' else (~wlk if stage=='rest' else np.ones(len(wlk),bool)))
        bad=(d<1.)&g
        inv=((x[:,j]<x[:,i]) if j-i==1 else (z[:,j]>z[:,i]))&g
        sel=bad&(abs(turn)>1.)
        print(i,j,stage,'overlap',sum(bad),'deep',sum((d<.68)&g),'turn',sum(sel),'inv',sum(inv),'worst',round(float(np.min(d[g])),3),'frame',np.argmin(np.where(g,d,10.)))
        if '--detail' in sys.argv and sum(bad):
            for q in np.nonzero(bad)[0][np.argsort(d[bad])[:4]]:
                print(q,label[q],act[q],round(age[q],2),'velocity',np.round([speed[q],turn[q]],2),'local',pose[q,[i,j]].round(3).tolist(),'locked',locked[q,[i,j]],'flight',flight[q,[i,j]])
if '--at' in sys.argv:
    i=int(sys.argv[-1])
    for q in range(i-9,i+10):
        print(q,act[q],round(age[q],2),'velocity',np.round([speed[q],turn[q]],2),'x',x[q].round(3),'y',y[q].round(3),'z',z[q].round(3),'locked',locked[q].astype('i'),'flight',flight[q].round(2))
