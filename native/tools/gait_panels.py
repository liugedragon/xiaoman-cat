"""Find the actual parts of the body touching carton panels and the perch."""
from gait_profile import *
for k in [x for x in sys.argv[3:] if x!='--box'] or ['skin8']:
    v,b,w,valid=read(k)
    fore=np.isin(b[:,0],[7,8,9,10,15,16,17,18])
    hind=np.isin(b[:,0],[11,12,13,14,19,20,21,22])
    mask=actual&(abs(loc[:,0]+1.03)<2.36)&(abs(loc[:,2]+2.62)<2.15)
    total=0
    for region,take in [('fore',fore),('hind',hind),('head',np.isin(b[:,0],[4,5,6])),('tail',(b[:,0]>=23)&(b[:,0]<36)),('body',(b[:,0]<4)|(b[:,0]>=36))]:
        ids=np.nonzero(mask)[0]
        ix2=np.nonzero(take&valid)[0]
        ix2=ix2[::max(1,len(ix2)//860)]
        world=skin(v,b,w,ix2,F[mask])
        x,y,z=np.moveaxis(world,-1,0)
        # Actual half-extents of rigid flaps, lips and panels, including local scale.
        dx=(x+1.03)/1.15
        dz=(z+2.62)/1.245
        at_sill=np.maximum.reduce([abs(x+2.93)-.95,abs(z+3.14)-.94,y-1.1])
        at_side=np.maximum.reduce([abs(abs(dx)-.744)-.0125,abs(dz)-.65,y-.80])
        at_rear=np.maximum.reduce([abs(dx)-.742,abs(dz+.638)-.012,y-.79])
        at_front=np.maximum.reduce([abs(abs(dx)-.632)-.112,abs(dz-.637)-.012,y-.80])
        for key,metric in [('side',at_side),('back',at_rear),('front',at_front),('perch',at_sill)]:
            overlap=(metric<0).any(1)
            if not overlap.any():continue
            total+=int(overlap.sum())
            if '--box' in sys.argv:
                print(k,region,key,[int((overlap&(label[ids]==o)).sum()) for o in np.unique(label[ids])],flush=True)
                continue
            a,t=np.unravel_index(metric.argmin(),metric.shape)
            i=ids[a]
            print(k,region,key,int(overlap.sum()),'peak',round(float(metric.min())*250.,3),'frame',i,'bone',b[ix2[t],0],'rest',v[ix2[t]].round(3),'job',label[i],world[a,t].round(3),'root',loc[i].round(3),'yaw',round(yaw[i],3),flush=True)
    print(k,'panel intersection counts by region and frame',total)
