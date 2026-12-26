"""Read the two local GLB candidates. Decode meshoptimizer and de-quantize in a QA copy only."""
import json,struct,pathlib,subprocess,sys
root=pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools/sculpt_lib'))
import numpy as np
from scipy.spatial.transform import Rotation
output=root/'checks/anatomy'
src=root/'sources/public_models'
output.mkdir(exist_ok=True)
def read(stem):
 b=(src/(stem+'.glb')).read_bytes()
 l=struct.unpack_from('<I',b,12)[0]; g=json.loads(b[20:20+l])
 return g,b[28+l:]
g,bin=read('integumentary')
code="""
const fs=require('fs');
const {MeshoptDecoder:d}=require('meshoptimizer');
d.ready.then(()=>{
 const b=fs.readFileSync(process.argv[1]);
 const end=b.readUInt32LE(12)+20;
 const j=JSON.parse(b.toString('utf8',20,end));
 const out=Buffer.alloc(j.buffers[1].byteLength);
 for(const view of j.bufferViews){
  const ext=view.extensions.EXT_meshopt_compression;
  const target=new Uint8Array(ext.count*ext.byteStride), off=end+8+ext.byteOffset;
  d.decodeGltfBuffer(target,ext.count,ext.byteStride,b.subarray(off,off+ext.byteLength),ext.mode,ext.filter||'NONE');
  out.set(target,view.byteOffset);
 }
 process.stdout.write(out);
});
"""
raw=subprocess.run(['node','-e',code,str(src/'integumentary.glb')],stdout=subprocess.PIPE,cwd=output,check=True).stdout
assert len(raw)==g['buffers'][1]['byteLength']
def accessor(g,i,b):
 a=g['accessors'][i]
 view=g['bufferViews'][a['bufferView']]
 off=a.get('byteOffset',0)+view.get('byteOffset',0)
 typ={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}[a['componentType']]
 el=np.dtype(typ).itemsize
 count={'VEC3':3,'VEC4':4,'SCALAR':1,'MAT4':16}[a['type']]
 arr=np.ndarray((a['count'],count),dtype=typ,buffer=b,offset=off,strides=(view.get('byteStride',el*count),el))
 if a.get('normalized',False):
  arr=np.maximum(arr.astype('f')/float(np.iinfo(typ).max),-1.)
 return arr
buf=bytearray()
views=[];arrs=[]
for i,a in enumerate(g['accessors']):
 arr=accessor(g,i,raw);arrs.append(arr)
 s=arr.tobytes();views.append(dict(buffer=0,byteOffset=len(buf),byteLength=len(s),target=34963 if i<5 else 34962))
 buf.extend(s);buf+=b'\0'*(-len(s)%4)
 a['bufferView']=i;a.pop('byteOffset',None);a.pop('normalized',None)
 if i>=5:a['componentType']=5126
 if 'max'in a:
  a['max']=arr.max(0).tolist();a['min']=arr.min(0).tolist()
g.pop('extensionsRequired',None);g.pop('extensionsUsed',None)
g['bufferViews']=views;g['buffers']=[dict(byteLength=len(buf))]
s=json.dumps(g,separators=(',',':')).encode('utf-8');s+=b' '*(-len(s)%4)
out=struct.pack('<III',0x46546c67,2,28+len(s)+len(buf))+struct.pack('<II',len(s),0x4E4F534A)+s+struct.pack('<II',len(buf),0x004E4942)+buf
(output/'anatomy_decoded.glb').write_bytes(out)
print('Anatomy')
for n in g['nodes']:
 p=arrs[g['meshes'][n['mesh']]['primitives'][0]['attributes']['POSITION']]*n['scale']+n['translation']
 print(n['name'],len(p),p.min(0).round(4),p.max(0).round(4))
 if n['mesh']==0:np.save(output/'skin.npy',p)
g,b=read('bicolor_cat')
print('Bicolor')
for i,n in enumerate(g['nodes']):
 print(i,n.get('name',''),n.get('mesh',''))
print('Animation',g['animations'][0]['name'])
print('Min/max',len(g['animations'][0]['channels']),max(float(g['accessors'][s['input']]['max'][0]) for s in g['animations'][0]['samplers']))
for m in g['meshes']:
 for p in m['primitives']:
  arr=accessor(g,p['attributes']['POSITION'],b)
  print(len(arr),arr.min(0),arr.max(0))
