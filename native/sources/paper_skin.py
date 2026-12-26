"""Sample the dressed body and use the same skinning on the back sticker."""
from pathlib import Path
import sys,json
project=Path(__file__).resolve().parents[1]
root=project/'checks/study_build' if '--study' in sys.argv else project
sys.path.insert(0,str(project/'tools/sculpt_lib'))
import numpy as np
from scipy.interpolate import LinearNDInterpolator
data=np.load(root/'sources/cat.npz')
vs,n,uv,q,c,b,w,f=[data['arr_'+str(i)] for i in range(8)]
out={}
for head in [True,False]:
    coords=[0,1] if head else [0,2]
    center=[0.,1.244+.128] if head else [0.,-.153]
    sheet=[.136,.099] if head else [.199,.17]
    ax=2 if head else 1
    test=(c[:,0]<.1) & ((c[:,3]>.81) if head else (c[:,3]<.26)) & (n[:,ax]>.22) & (vs[:,ax]>(.853 if head else 1.08))
    test&=(np.abs(vs[:,coords]-center)<(np.array(sheet)*.75)).all(1)
    weights=np.zeros((test.sum(),36))
    for i,bi in enumerate(b[test].T):
        weights[np.arange(len(bi)),bi]+=w[test,i]
    query=LinearNDInterpolator(vs[test][:,coords],np.hstack((vs[test],n[test],weights)))
    arr=[]
    for j in range(11):
        for i in range(13):
            x,y=(i/12-.5)*sheet[0],(.5-j/10)*sheet[1]
            if not head:y=-y
            a=.14 if head else -.19
            uv=np.array((x*np.cos(a)-y*np.sin(a),x*np.sin(a)+y*np.cos(a)))+center
            hit=query(uv)[0]
            assert np.isfinite(hit).all()
            nor=hit[3:6]/np.linalg.norm(hit[3:6])
            pos=hit[:3]+nor*((.007 if head else .021)+.009*(j/10)**7)
            ids=hit[6:].argsort()[::-1][:4];mass=hit[6:][ids]
            arr.append([pos.round(7).tolist(),nor.round(6).tolist(),ids.tolist(),(mass/mass.sum()).round(7).tolist()])
    out['face' if head else 'back']=arr
(root/'game/actors/note_bind.json').write_text(json.dumps(out,separators=(',',':')))
print('2 x',len(arr),'bind points')
