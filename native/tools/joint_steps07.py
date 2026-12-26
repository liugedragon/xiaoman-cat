"""Check sole contacts for the packed meshes and their matching pose stream.

Run with the same arguments as gait_profile.py, plus an optional --skin N.
A single raised paw is a stride, so flag an air gap only if all four are high.
"""
from gait_profile import *
from itertools import groupby

name='skin'+(sys.argv[sys.argv.index('--skin')+1] if '--skin' in sys.argv else '8')
out=root/'checks/v07/joints'
out.mkdir(exist_ok=True,parents=True)
points,owner,weights,visible=read(name)
measure=[]
for j,bid in enumerate(bids):
    low=np.flatnonzero((owner[:,0]==bid)&(points[:,1]<.074)&visible)
    coords=points[low]
    # Keep lowest support per ~4 mm tile plus the outer hull.
    cells=np.floor(coords[:,[0,2]]/.016).astype(int)
    order=np.argsort(coords[:,1])
    _,ii=np.unique((cells[:,0]*10000+cells[:,1])[order],return_index=True)
    hull=ConvexHull(coords).vertices
    sample=low[np.unique(np.r_[order[ii],hull[::3]])]
    foot=skin(points,owner,weights,sample)
    gap=np.min(foot[:,:,1]-height(foot),axis=1)
    # Calibration clips preceding the apartment route use a flat plane.
    cal=np.isin(label,['straight','turn'])
    gap[cal]=foot[cal,:,1].min(axis=1)
    measure.append(gap*250.)
arr=np.stack(measure,axis=1)
best=np.min(arr,axis=1)
high=(best>4.5)&actual
runs=[list(g) for value,g in groupby(np.arange(len(best)),key=lambda i:bool(high[i])) if value]
straight=(label=='straight')&(act=='walk')
sd=np.linalg.norm((feet[1:]-feet[:-1])[:,:,[0,2]],axis=-1)*250
hold=locked[1:]&locked[:-1]&(actual[1:]&actual[:-1])[:,None]
def percentile(values):
    return np.percentile(values,[0,50,95,99,100]).round(3).tolist()
results={
    'bones':int(F.shape[1]),
    'total':len(best),
    'walk_frames':int(sum(actual)),
    'settled_mm':arr[np.flatnonzero((label=='straight')&(act=='sit'))[-1]].round(3).tolist(),
    'flat_support_mm':percentile(arr[locked&straight[:,None]]),
    'horizontal_step_mm':percentile(sd[hold]),
    'air_gap_4.5mm':int(high.sum()),
    'max_run_frames':max([len(g) for g in runs] or [0]),
    'max_gap_mm':round(float(max(best[actual])),3),
    'min_mm':round(float(min(best[actual])),3),
    'gaps_by_job':{k:int((high&(label==k)).sum()) for k in sorted(set(label)) if (high&(label==k)).any()},
    'runs':[[int(g[0]),len(g),str(label[g[0]]),round(float(max(best[g])),3)] for g in runs]
}
print(path.name,name,{k:v for k,v in results.items() if k!='runs'})
(out/(path.name+'_'+name+'_steps.json')).write_text(json.dumps(results,indent=2),encoding='utf8')
