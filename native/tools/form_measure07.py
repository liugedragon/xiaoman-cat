"""Compare like-for-like profiles, sampled from the rendered skeleton."""
import sys,pathlib,json
root=pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools/sculpt_lib'))
import numpy as np
work=root/'checks/v07'
def metrics(p):
    x,y,z=p.T
    def foot(s):
        return float(np.mean(np.percentile(z[(y<.056)&(z*s>.02)&(z>-.92)],[2,98])))
    back,front=foot(-1),foot(1)
    L=front-back
    def band(n,w=.035):
        return abs(z-back-L*n)<w
    height=y[band(.83)].max()
    belly=y[band(.51)].min()
    muzzle=z[(y>.72)].max()
    def width(k,lower=.55):
        return np.ptp(np.percentile(x[band(k)&(y>lower*height)],[.3,99.7]))
    return {key:round(float(v),4) for key,v in {
        "foot_spacing":L/height,"nose_reach":(muzzle-front)/height,"hip":y[band(.075)].max()/height,
        "belly":belly/height,"haunch_width":width(.064)/height,"chest_width":width(.889)/height,
        "flank_width":width(.367)/height,"rib_width":width(.648)/height,
        "neck_width":width(1.127,.754)/height,"rise":(y[(z>muzzle-.35)&(abs(x)<.071)].max()-height)/height,
        "ankle":np.median(z[(y>.13)&(y<.20)&(z>0.)]),"shoulder_z":front
    }.items()}
stats={}
for label in ['integumentary','bicolor']:
    stats[label]=metrics(np.fromfile(root/('checks/anatomy/'+label+'.bin'),'<f4').reshape(-1,3))
for ref in sys.argv[1:]:
    tag,folder=ref.split('=')
    names=json.loads((work/(tag+'.json')).read_text())
    palette=np.fromfile(work/(tag+'.bin'),'<f4').reshape(len(names),-1,4,3)
    for pose,form in [(0,'cat'),(8,'tom')]:
        with open(root/('checks/'+folder+'/'+form+'.bin'),'rb') as f:
            def read(dtype='<f4'):
                raw=f.read(int.from_bytes(f.read(4),'little'))
                return np.frombuffer(raw,dtype)
            p=read().reshape(-1,3)
            n,uv,uv2=read(),read(),read()
            zone=read().reshape(-1,4)[:,0]
            joints=read('<i4').reshape(-1,4)
            weights=read().reshape(-1,4)
        h=np.column_stack([p,np.ones(len(p),'f')])
        q=np.einsum('nk,nkrj,nr->nj',weights,palette[pose][joints],h)
        stats[tag+'_'+form]=metrics(q[zone==0])
print(json.dumps(stats))
(work/'proportions.json').write_text(json.dumps(stats,indent=2))
