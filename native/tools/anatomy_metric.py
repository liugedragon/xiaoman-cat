"""Summarise the baked gallery meshes via operational surface landmarks.
Ratios describe the supplied meshes/present poses only, not biological constants.
Coordinates: +Y up, +Z towards the snout, ground Y=0; same ear-tip height.
"""
import sys,pathlib,json
root=pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools/sculpt_lib'))
import numpy as np
out=root/'checks/anatomy'
def load(name):return np.fromfile(out/(name+'.bin'),'<f4').reshape(-1,3)
def foot_center(cloud):
    """Average of robust foot-pad front/rear limits, equal weighting left and right."""
    x,y,z=cloud.T
    ankles=[]
    for s in (-1,1):
        for front in (-1,1):
            pts=z[(x*s>0)&(front*z>0)&(y<.060)&(z>-.92)]
            ankles.append(float(np.quantile(pts,[.015,.985]).mean()))
    return np.array(ankles).reshape(2,2).mean(0)
def width(a):return float(np.quantile(a,.995)-np.quantile(a,.005))
def measure(name):
    p=load(name)
    x,y,z=p.T
    hind,fore=foot_center(p)
    station=(fore+hind)*.5
    # Restrict muzzle max to the area under the ear tips.
    nose_z=z[(y>.90)&(y<1.41)].max()
    nose_y=y[(z>nose_z-.0075)&(y>.90)&(y<1.41)].mean()
    # Estimate shoulder from a band immediately behind the front pad position.
    shoulder_z=fore-.16
    back_z=hind+.135
    shoulder_region=(abs(z-shoulder_z)<.070)
    withers=y[shoulder_region].max()
    hip_high=y[abs(z-back_z)<.072].max()
    body=(abs(z-station)<.107)&(y>.41)
    cheek=(z>nose_z-.314)&(z<nose_z-.085)&(abs(y-nose_y)<.132)
    mid_neck_z=fore+.164
    mid_neck=(abs(z-mid_neck_z)<.047)&(y>.747*withers)&(y<.99*withers)
    head_top=y[(abs(z-(nose_z-.220))<.095)&(abs(x)<.088)].max()
    # These angles are dorsal profile slopes; not vertebral angles.
    upper_angle=np.degrees(np.arctan2(head_top-withers,nose_z-.22-shoulder_z))
    belly=float(y[body].min())
    legmeans=[]
    for h in (.151,.426):
        legmeans.append(float(np.median(z[(abs(y-h)<.057)&(z>.2)])))
    foreleg_angle=np.degrees(np.arctan2(legmeans[0]-legmeans[1],.275))
    metrics=dict(withers=withers,hip_high=hip_high,stance_length=fore-hind,stance_height_ratio=(fore-hind)/withers,
        nose_y=nose_y,nose_forward_overhang=nose_z-fore,nose_height_ratio=nose_y/withers,head_top=head_top,
        head_rise_deg=upper_angle,cheek_width=width(x[cheek]),body_width=width(x[body]),head_body_ratio=width(x[cheek])/width(x[body]),
        chest_width=width(x[shoulder_region & (y>.55*withers)]),neck_width=width(x[mid_neck]),
        cheek_withers_ratio=width(x[cheek])/withers,
        belly_clearance=belly,foreleg_forward_deg=foreleg_angle,
        rise_sensitivity=[])
    for offset in [-.044,.044]:
        sc=shoulder_z+offset
        ht=y[(abs(z-sc)<.07)].max()
        metrics['rise_sensitivity'].append(float(np.degrees(np.arctan2(head_top-ht,nose_z-.22-sc))))
    print(name)
    for k,t in metrics.items():print(k,str(t) if type(t)==list else round(t,4))
    return {k:round(float(t),5) if not isinstance(t,list) else t for k,t in metrics.items()}
stats={n:measure(n) for n in ['integumentary','bicolor','xiaoman']}
p=load('bicolor')
distances=[]
for i in range(6):
    m=load('bicolor_step'+str(i))
    d=np.linalg.norm(m-p,axis=1)
    low=p[:,1]<.12
    high=p[:,1]>1.25
    distances.append([float(i*1.42+.44), float(d[low].max()),float(d[high].max())])
print('bicolor displacements',distances)
stats['bicolor_displacements']=distances
(out/'landmarks.json').write_text(json.dumps(stats,indent=2),encoding='utf-8')
