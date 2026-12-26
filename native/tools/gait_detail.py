"""Inspect worst frames with *all* low vertices on both skins."""
from gait_profile import *
for k in sys.argv[3:4] or ['skin0','skin7']:
    v,b,w,valid=read(k)
    for j,bid in enumerate(bids):
        take=np.where(np.isin(b[:,0],[bid-1,bid])&(v[:,1]<.164)&valid)[0]
        pose=feet[:,j,:]
        h=np.abs(pose-[1.92,0,-1.97])
        nearbed=(h[:,0]<1.46)&(h[:,2]<1.29)
        tr=(np.abs(pose[:,0]-3.28)<1.07)&(np.abs(pose[:,2]+.22)<1.38)
        bowl=(np.abs(pose[:,0]+2.21)<.79)&(np.abs(abs(pose[:,2])-.77)<.7)
        for kind,keep in [('bed',nearbed),('dish',bowl),('tray',tr)]:
            ids=np.where(keep&actual)[0]
            if len(ids)==0:continue
            if k.startswith('fur'):take=take[::4]
            world=skin(v,b,w,take,F[ids])
            x,y,z=np.moveaxis(world,-1,0)
            if kind=='bed':
                dx=(x-1.92)/1.15
                dz=(z+1.97)/(1.15*.889)
                rad=(abs(dx)**(2./.76)+abs(dz)**(2./.76))**(.76/2)
                hit=y-bed(world)
            elif kind=='dish':
                rad=np.minimum(np.hypot(x+2.10,z-.76),np.hypot(x+2.26,z+.78))
                hit=np.maximum(rad-.3288,y-.162)
            else:
                rad=(abs(x-3.28)**(2/.29)+abs((z+.22)/1.2)**(2/.29))**(.29/2)
                hit=np.maximum(rad-.654,y-.248)
            a,t=np.unravel_index(np.argmin(hit),hit.shape)
            i=ids[a]
            p=world[a,t].astype(float)
            norm=pose[i]+np.array([np.sin(yaw[i]),0,np.cos(yaw[i])])*.072
            print(k,kind,j,'deep,n,frame',round(float(hit[a,t]*250),2),sum(hit.min(1)<-.005),i,'radius',round(rad[a,t],3),'p',p.round(3),'toe',norm.round(3),'offset',(p-norm).round(3),'yaw',round(yaw[i],2),flush=True)
            del world
