"""Archive the sculpt and bind weights in an editable Blender scene.
Runtime fur, eyes and motion remain in the native project.
"""
import bpy,numpy as np,json,sys
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
bpy.context.preferences.filepaths.save_version=0
bpy.context.preferences.filepaths.use_load_ui=False
bengal='--bengal' in sys.argv
direct='--mint' in sys.argv
if direct:
    name='BengalMint'
    # Packed, static source albedo on the exact fitted 36-bone body. All
    # vertices that are duplicated across UV boundaries retain their weights.
    archive=np.load(root/'checks/bengal/hybrid.npz')
    pts,normal,source_uv,ids,w,f=[archive['arr_'+str(i)] for i in range(6)]
    assert len(pts)==42739 and len(f)==77584
    uv=np.stack([.5+pts[:,0]*1.55,.554-(pts[:,1]-1.244)*1.548],1)
    clr=np.zeros((len(pts),4),dtype='f')
    def smooth(a,b,v):
        t=np.clip((v-a)/(b-a),0,1)
        return t*t*(3-2*t)
    clr[:,3]=smooth(.82,.97,pts[:,2])*smooth(.93,1.07,pts[:,1])*(1.-smooth(1.38,1.47,pts[:,1]))*(1.-smooth(.14,.22,abs(pts[:,0])))
else:
    archive=np.load(root/('sources/bengal_fit.npz' if bengal else 'sources/cat.npz'))
    name="Bengal" if bengal else "Xiaoman"
    pts,normal,uv,uv2,clr,ids,w,f=[archive['arr_'+str(i)] for i in range(8)]
def co(p):return Vector((p[0]*.25,-p[2]*.25,p[1]*.25))
rig=bpy.data.armatures.new('Cat • 36 deform bones')
ob=bpy.data.objects.new('Xiaoman • Bind pose',rig)
scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active=ob
ob.select_set(True)
bones=json.loads((root/'game/actors/bind.json').read_text())
bpy.ops.object.mode_set(mode='EDIT')
for i,(bone_label,a,b) in enumerate(bones):
    bone=rig.edit_bones.new(bone_label);bone.head=co(a);bone.tail=co(b)
    idx=None
    if i in [1,2,3,4]:idx=i-1
    elif i in [5,6]:idx=4
    elif i>=23:idx=i-1 if i!=23 else 0
    elif i>=7:idx=i-1 if (i-7)%4 else (2 if (i-7)%8==0 else 0)
    if idx is not None:bone.parent=rig.edit_bones[bones[idx][0]]
bpy.ops.object.mode_set(mode='OBJECT')
rig.display_type='STICK'
data=bpy.data.meshes.new('Shorthair')
tri=f.reshape(-1,3)[:,::-1]
data.from_pydata([co(p) for p in pts],[],tri.tolist())
cat=bpy.data.objects.new(name+' | editable mesh',data);scene.collection.objects.link(cat)
cat.parent=ob
mod=cat.modifiers.new('Anatomy','ARMATURE');mod.object=ob
ids=ids.astype('i')
groups=[cat.vertex_groups.new(name=n[0]) for n in bones]
for i in range(len(pts)):
    for j in range(4):
        if w[i,j]>.000001:groups[ids[i,j]].add([i],float(w[i,j]),'REPLACE')
x,y,z=pts.T
main_uv=np.stack([np.clip((.8-z)/1.66,.012,.991)+.44*np.maximum(y-1.19,0.)+x*.11,np.clip((1.276-y)/.803,.043,.981)+abs(x)*.28],1)
main_uv[clr[:,0]>.71]=uv[clr[:,0]>.71]
if direct:
    main_uv=source_uv
    cat["body_source"]="Mint Bengal Cat | https://mint.gg/free-3d-models/bengal-cat | CC0 1.0. Subdivided, rest pose recalibrated and skinned."
    cat["lookdev"]="The static colour preview retains Mint UV. Runtime irises, tail bands, face shading and hair are in Godot."
mask=clr[:,3].copy()
mask[clr[:,0]>.71]=0
mask[clr[:,0]==.5]=1
for label,uvs in [('Body',main_uv),('Face',uv)]:
    layer=data.uv_layers.new(name=label)
    coords=uvs.copy();coords[:,1]=1-coords[:,1]
    layer.data.foreach_set('uv',np.ascontiguousarray(coords[tri.flatten()].flatten(),'f'))
data.attributes.new(name="FaceBlend",type="FLOAT",domain="POINT").data.foreach_set("value",np.ascontiguousarray(mask,'f'))
m=bpy.data.materials.new('Fur | '+name)
if not m.use_nodes:m.use_nodes=True
n=m.node_tree.nodes
ln=m.node_tree.links
base=next(t for t in n if t.type=='BSDF_PRINCIPLED')
base.inputs['Roughness'].default_value=.86
mix=n.new('ShaderNodeMixRGB');mix.location=(-535,150)
src=n.new('ShaderNodeAttribute');src.attribute_name='FaceBlend';src.location=(-845,420)
ln.new(src.outputs['Fac'],mix.inputs[0])
for i,(file,uvname) in enumerate([('mackerel_coat','Body'),('mackerel_head','Face')]):
    tex=n.new('ShaderNodeTexImage')
    img=root/'checks/bengal/diffuse.jpg' if direct and i==0 else root/'game/art'/(file+'.png')
    tex.image=bpy.data.images.load(str(img))
    tex.image.pack()
    tex.location=(-875,120-325*i)
    inp=n.new('ShaderNodeUVMap');inp.uv_map=uvname;inp.location=(-1120,120-325*i)
    ln.new(inp.outputs[0],tex.inputs['Vector'])
    ln.new(tex.outputs['Color'],mix.inputs[i+1])
if bengal:
    atlas=archive['atlas'].copy()
    atlas[:,:3]=np.power(np.clip(atlas[:,:3],0,1),2.37)*np.array([.88,.755,.642])
    data.color_attributes.new(name="Rosettes",type='FLOAT_COLOR',domain='POINT').data.foreach_set('color',np.ascontiguousarray(atlas.flatten(),'f'))
    attr=n.new('ShaderNodeAttribute');attr.attribute_name="Rosettes";attr.location=(-573,-144)
    over=n.new('ShaderNodeMixRGB');over.location=(-260,150)
    ln.new(attr.outputs['Alpha'],over.inputs[0]);ln.new(mix.outputs[0],over.inputs[1]);ln.new(attr.outputs['Color'],over.inputs[2])
    mix=over
    cat["body_source"]="Bengal Cat — https://mint.gg/free-3d-models/bengal-cat — CC0 1.0. Fitted form and colour transferred onto custom topology."
ln.new(mix.outputs[0],base.inputs['Base Color'])
data.materials.append(m)
data.polygons.foreach_set('use_smooth',np.ones(len(tri),bool))
data.update()
scene.unit_settings.system='METRIC'
bpy.context.view_layer.objects.active=cat
cat.select_set(True);ob.select_set(False)
for space in bpy.context.screen.areas:
    if space.type=='VIEW_3D':
        sp=space.spaces.active;sp.region_3d.view_distance=1.18;sp.region_3d.view_location=(0,.11,.21)
        sp.shading.color_type='TEXTURE';sp.overlay.show_floor=False
if direct:
    data.uv_layers.active_index=0
    n.active=next(t for t in n if t.type=='TEX_IMAGE' and t.image.name.startswith("diffuse"))
bpy.ops.wm.save_as_mainfile(filepath=str(root/('sources/'+name+'.blend')),compress=True)
print('Skin',len(data.vertices),len(rig.bones))
