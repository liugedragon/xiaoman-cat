"""Load raw mesh data from Mint's CC0 Bengal Cat unmodified GLB."""
import numpy as np
import sys,json,struct
from pathlib import Path
root=Path(__file__).resolve().parents[1]
target=root/'checks/bengal'
target.mkdir(parents=True,exist_ok=True)
with open(root/'sources/public_models/bengal-cat.glb','rb') as fd:
    fd.read(12)
    size,_=struct.unpack('<II',fd.read(8))
    doc=json.loads(fd.read(size))
    size,_=struct.unpack('<II',fd.read(8))
    block=fd.read(size)
def raw(k):
    view=doc['bufferViews'][k]
    return block[view['byteOffset']:view['byteOffset']+view['byteLength']]
def geom():
    data=[np.frombuffer(raw(k),'f' if k<3 else 'I').reshape(-1,n).copy() for k,n in enumerate([3,3,2,3])]
    return data
def textures():
    for k in doc["images"]:
        dest=target/(k["name"]+".jpg")
        if not dest.exists():dest.write_bytes(raw(k['bufferView']))
def plot(p,i,j,cols=93,rows=39,limits=None):
    if limits is None:
        a=p.min(0);b=p.max(0)
    else:
        a,b=map(np.array,limits)
    x=np.rint((p[:,i]-a[i])/(b[i]-a[i])*(cols-1)).astype(int)
    y=np.rint((p[:,j]-a[j])/(b[j]-a[j])*(rows-1)).astype(int)
    t=np.zeros((rows,cols),int)
    np.add.at(t,(y.clip(0,rows-1),x.clip(0,cols-1)),1)
    for k,line in reversed(list(enumerate(t))):
        print(f'{a[j]+(b[j]-a[j])*k/(rows-1):.3f}', ''.join(' .oO$#'[min(s,5)] for s in line))
    print(f'{a[i]:.3f} to {b[i]:.3f}')
