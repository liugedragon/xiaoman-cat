"""Inspect closest real sole points against the bed's nominal lathe profile."""
from gait_profile import *
key='skin'+(sys.argv[sys.argv.index('--skin')+1] if '--skin' in sys.argv else '8')
v,b,w,valid=read(key)
rows=[]
for j,bid in enumerate(bids):
    take=np.where(np.isin(b[:,0],[bid-1,bid])&(v[:,1]<.12)&valid)[0]
    pos=feet[:,j,:]; dist=np.abs(pos-[1.92,0,-1.97])
    near=(dist[:,0]<1.36)&(dist[:,2]<1.28)
    use=near&(actual|(act=='knead'))
    ids=np.flatnonzero(use)
    x=(pos[:,0]+.048*np.sin(yaw)-1.92)/1.15
    z=(pos[:,2]+.048*np.cos(yaw)+1.97)/(1.15*.889)
    r=(abs(x)**2.63+abs(z)**2.63)**(1./2.63)
    gx=np.sign(x)*(abs(x)/r)**1.63
    gz=np.sign(z)*(abs(z)/r)**1.63/.889
    c=np.cos(yaw);s=np.sin(yaw)
    grad_z=(gx*s+gz*c)/1.15
    grad_x=(gx*c-gz*s)/1.15
    span=np.hypot(.088*grad_x,.115*grad_z)
    world=skin(v,b,w,take,F[ids])
    gap=(world[:,:,1]-height(world)).min(1)
    for i,h in zip(ids,gap):
        rows.append([i,j,r[i],span[i],grad_z[i],grad_x[i],h,pos[i,1]-(.0671 if j<2 else .0701)-h,locked[i,j]])
arr=np.array(rows)
output=root/'checks/v07/joints'/(path.name+'_'+key+'_bed.npy')
np.save(output,arr)
for l in np.arange(.33,1.11,.04):
    m=(arr[:,2]>=l)&(arr[:,2]<l+.04)&(arr[:,8]>0.)
    if m.any():print('r %.2f'%l,'n',sum(m),'gap mm',np.round(np.percentile(arr[m,6]*250,[0,50,100]),2),'target',np.round(np.percentile(arr[m,7],[0,50,100]),3))
print('min',arr[arr[:,6].argmin()].round(4))
print('over 4.5',np.sum((arr[:,6]>.018)&(arr[:,8]>0)))
