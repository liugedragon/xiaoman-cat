"""Operator-level speed and support audit of recorded deterministic runs."""
from pathlib import Path
import sys,json,itertools
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools/sculpt_lib'))
import numpy as np
folder=root/'checks/v08/gait'
def summarize(tag):
    base=folder/tag
    hz=120 if tag.endswith('120') else int(tag[-2:])
    rows=json.loads(base.with_suffix('.json').read_text())
    label,act,age,speed,loc,yaw,feet,locked,flex,cycle,flight=[np.asarray(x) for x in zip(*rows)]
    ix=np.arange(len(rows))
    prev=np.roll(ix,1)
    d=np.linalg.norm(feet-feet[prev],axis=2)*.25*hz
    v=(feet-feet[prev])*.25*hz
    a=np.linalg.norm(v-v[prev],axis=2)*hz
    slip=np.linalg.norm(v[:,:,[0,2]],axis=2)*1.e3/hz
    p=feet-loc[:,None,:]
    p=p[:,:,[0,2]]
    y=feet[:,:,1]
    move=np.isin(act,['walk','crawl','perch_turn'])
    actual=move&~np.isin(label,['straight','turn'])
    valid=(label==label[prev])&(label==label[np.roll(ix,2)])
    jump=np.isin(act,['jump_up','jump_down'])
    switch=(act!=act[prev])&(label==label[prev])
    stops=move[prev]&~move&~jump&valid
    flat=move&(label=='straight')
    step=np.maximum(0.,feet[:,:,1]-loc[:,1,None]-np.array([.065,.065,.068,.068]))
    wobble=np.isin(act,['jump_up','jump_down'])&(age<.22)
    sticks=locked&locked[prev]&(move&move[prev]&valid)[:,None]
    out={}
    for name,mask in [('flat',flat),('turn',(label=='turn')&move),('route',actual),('takeoff',wobble),('land',jump&(age>.75)),('jump',jump),('stop',stops),('switch',switch),('walk',move)]:
        k=mask&valid
        idx=np.where(k)[0]
        worst=idx[np.argsort(-a[k].max(1))[:5]]
        moving=d[k]
        out[name]=dict(n=int(k.sum()),v_peak=round(float(moving.max()),4),a_peak=round(float(a[k].max()),2),v99=round(float(np.percentile(moving,99)),4),
            a99=round(float(np.percentile(a[k],99)),2),suspend=int((~locked[k].any(1)).sum()),
            worst=[[int(i),int(a[i].argmax()),act[i],round(float(age[i]),4),round(float(a[i].max()),2)]for i in worst])
        if '--dump' not in sys.argv:print(tag,name,*(out[name][key] for key in ['v_peak','a_peak','v99','a99','suspend']),out[name]['worst'][:2])
    out['slip']=float(slip[sticks].max())
    out['onset']=[(int(i),str(act[i]),round(float(d[i].max()),3)) for i in np.flatnonzero(switch&valid) if d[i].max()>1.]
    if '--at' in sys.argv:
        i=int(sys.argv[-1])
        for j in range(i-6,i+8):print(j,act[j],round(age[j],3),'lock',locked[j].astype(int),'m/s',np.round(d[j],2),'Y',np.round(y[j],3),'fl',np.round(flight[j],3),'au',np.round(a[j],1))
    (folder/(tag+'_motion.json')).write_text(json.dumps(out,indent=2))
if __name__=='__main__':
    for tag in sys.argv[1].split(','):summarize(tag)
