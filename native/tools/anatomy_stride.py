import sys, json
from pathlib import Path
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools/sculpt_lib'))
import numpy as np
src=root/'checks/anatomy'
L=json.loads((src/'locks_stride5.json').read_text(encoding='utf8'))
P=np.array([r[7] for r in L])
key=np.array([r[1] for r in L]); prev=np.arange(len(L))-1
loc=np.array([r[0] for r in L]); t=np.array([r[2] for r in L])
locked=np.array([r[14] for r in L],bool)
flight=np.array([r[15] for r in L])
body=np.array([r[4] for r in L])
H=P[:,:,1]-body[:,None,1]
dist=np.linalg.norm((P-P[prev])[:,:,[0,2]],axis=-1)*250.
output={}
for clip in ['straight','turn','route','switch']:
 section=np.isin(key,['walk','crawl'])&(key==key[prev])&(loc==clip)
 a=(H<.073)&(H[prev]<.073)&section[:,None]
 b=locked&locked[prev]&section[:,None]
 both=a&b
 def quant(k):return [int(k.sum()),*np.percentile(dist[k],[95,99,100]).round(5).tolist()]
 rep=dict(low=quant(a),locked=quant(b),both=quant(both),low_peaks=int((a&(dist>5.)).sum()),strict_peaks=int((b&(dist>5.)).sum()))
 output[clip]=rep
 print(clip,rep)
 for sel in [a,b]:
  q=np.where(sel,dist,-np.inf)
  i,j=np.unravel_index(q.argmax(),q.shape)
  print(i,j,dist[i,j].round(4),key[i],round(t[i],3),'locked',locked[i-1:i+1,j].tolist(),'support',flight[i-1:i+1,j].round(4).tolist(),'pos',P[i,j].round(2))
kinematics=root/'checks'/'motion_perch_stride5'
M=json.loads(kinematics.with_suffix('.json').read_text(encoding='utf8'))
from pose_palette import read_poses, reference_skin
F=read_poses(kinematics.with_suffix('.bin'),M)
A=np.load(root/'sources/cat.npz')
v,_,b,w=reference_skin(F,original=A)
v1=np.column_stack([v,np.ones(len(v),'f')])
ix=np.flatnonzero([r[0]=='knead' for r in M])
h=np.array([r[2] for r in M])[ix]
angle=np.array([r[3] for r in M])[ix]
c=np.cos(angle);s=np.sin(angle)
for group,limbs in [('forefeet',[9,10,17,18]),('hindfeet',[13,14,21,22])]:
 select=np.flatnonzero(np.isin(b[:,0],limbs))[::5]
 minima=[]
 for start in range(0,len(ix),24):
  pos=slice(start,start+24)
  p=np.einsum('na,tncab,nc->tnb',v1[select],F[ix[pos]][:,b[select]],w[select])
  x=(p[:,:,0]*c[pos,None]+p[:,:,2]*s[pos,None]+h[pos,None,0]-1.92)/1.15
  z=(-p[:,:,0]*s[pos,None]+p[:,:,2]*c[pos,None]+h[pos,None,2]+1.97)/1.15
  y=p[:,:,1]+h[pos,None,1]
  q=z/.889; angle_c=np.arctan2(np.sign(q)*abs(q)**(1./.76),np.sign(x)*abs(x)**(1./.76))
  r=(abs(x)**(2/.76)+abs(q)**(2/.76))**(.76/2)
  bed=.115+.036*(r/.7)**3-.008*np.cos(r*16.)
  k=np.clip(bed/.19,0.,1.)
  bed+=(.004*np.sin(angle_c*24.+1.)+.005*np.cos(angle_c*15.+r*8.)+.008*np.sin(angle_c*7.+r*2.))*k*k*(3.-2.*k)*r
  bed+=.007*np.cos(x*18.+1.4)*np.sin(z*13.-2.)-.007*np.cos(z*7.)
  rim=np.interp(r,[.0,.64,.67,.72,.78,.83,.88,.905],[.035,.035,.178,.223,.263,.267,.24,0])
  minima.extend(((y-np.maximum(bed,rim)).min(1)*250.).tolist())
 y=np.asarray(minima)
 output[group]=dict(peak=float(y.min()),median=float(np.median(y)),n=int(np.sum(y< -1.5)),n_steady=int(np.sum(y[60:-60]< -1.5)),t=float(M[ix[y.argmin()]][1]))
 print(group,output[group])
(src/'locks_report.json').write_text(json.dumps(output,indent=2),encoding='utf8')
