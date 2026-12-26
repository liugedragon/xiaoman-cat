"""Per-action skinned-ground audit of the jump tests. Run motion_perch_check.gd first."""
from pathlib import Path
import sys,json
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools/sculpt_lib'))
import numpy as np
src=root/'checks'/('motion_perch_'+sys.argv[1])
data=np.load(root/'sources/cat.npz')
from pose_palette import read_poses, reference_skin
rows=json.loads(src.with_suffix('.json').read_text(encoding='utf8'))
F=read_poses(src.with_suffix('.bin'),rows)
v,_,b,w=reference_skin(F,original=data)
p=np.column_stack([v,np.ones(len(v),'f')])
state,t,origin,yaw=[np.array([r[k] for r in rows]) for k in range(4)]
def skin(ids,indices):
    return np.einsum('na,tncab,nc->tnb',p[ids],F[indices][:,b[ids]],w[ids])
def world(q,indices):
    c=np.cos(yaw[indices])[:,None]
    s=np.sin(yaw[indices])[:,None]
    z=q[:,:,2]
    x=q[:,:,0]
    return np.stack([x*c+z*s,q[:,:,1],z*c-x*s],-1)+origin[indices,None]
def height(q,key):
    if key=='knead':
        dx=(q[:,:,0]-1.92)/1.15;dz=(q[:,:,2]+1.97)/1.15
        r=(np.abs(dx)**2.63+abs(dz/.889)**2.63)**(1/2.63)
        return np.interp(r,[.0,.55,.65,.72,.78,.83,.88,.905],[.115,.127,.158,.223,.263,.267,.24,0])
    on_pad=(abs(q[:,:,0]+2.93)<.94)&(abs(q[:,:,2]+3.14)<.928)
    return np.where(on_pad,1.10,0.)
groups={
    'hind':np.flatnonzero(np.isin(b[:,0],[13,14,21,22]))[::7],
    'fore':np.flatnonzero(np.isin(b[:,0],[9,10,17,18]))[::7],
    'chest':np.flatnonzero(np.isin(b[:,0],[1,2,36,37]))[::19],
    'tail':np.flatnonzero((b[:,0]>=23)&(b[:,0]<36))[::9],
    'pelvis':np.flatnonzero(b[:,0]==0)[::17],
}
report={}
for key in ['jump_up','jump_down','bird_watch','perch_turn','knead']:
    ix=np.flatnonzero(state==key)
    if not len(ix):continue
    times=t[ix]
    print(key)
    report[key]={}
    for group,points in groups.items():
        q=world(skin(points,ix),ix)
        yzero=height(q,key)
        bottom=(q[:,:,1]-yzero).min(axis=1)
        case=np.argmin(bottom)
        metric=[round(250*float(bottom.min()),2),round(float(times[case]),4),int((bottom<-.006).sum())]
        report[key][group]=metric
        msg=f'  {group}: min {metric[0]:.2f} mm at {metric[1]:.3f} s, {metric[2]} risks'
        if group in ('hind','fore'):
            v=np.linalg.norm(np.diff(q,axis=0),axis=2).max(axis=1)*96*.25
            vindex=int(v.argmax())
            msg+=f', peak {v.max():.2f} m/s at {times[vindex]:.3f}'
            metric.extend([round(float(v.max()),3),round(float(times[vindex]),4)])
            if key.startswith('jump'):
                touchdown=ix[(times>.54)&(bottom<=.012)]
                release=ix[bottom>.03]
                if len(touchdown) and len(release):
                    msg+=f', last contact {t[release[0]]:.3f} s / landed {t[touchdown[0]]:.3f} s'
                    metric.extend([round(float(t[release[0]]),4),round(float(t[touchdown[0]]),4)])
        print(msg)
src.with_suffix('.review.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf8')
