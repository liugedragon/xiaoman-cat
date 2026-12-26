"""Blender 5.x. Load Xiaoman.blend, then run this in background mode.
Shape keys drive both the editable scene and evaluated meshes for Godot.
--from-edit uses a manually sculpted version of either key without recreating it.
"""
import bpy,sys,numpy as np
from pathlib import Path
root=Path(__file__).resolve().parents[1]
out=root/'checks/v05'
out.mkdir(exist_ok=True,parents=True)
obj=next(x for x in bpy.context.scene.objects if x.type=='MESH' and x.find_armature())
mesh=obj.data
src=np.load(root/'sources/cat.npz')
ref=src['arr_0']
zone=src['arr_4'][:,0]
assert len(ref)==len(mesh.vertices)
def smooth(a,b,t):
    u=np.clip((t-a)/(b-a),0,1)
    return u*u*(3-2*u)
def bell(x,w):return np.exp(-(x/w)**2)
def deform(p,tom):
    # Work in the common bind pose; keep forehead, back anchors and corneas still.
    x,y,z=p.T
    a=np.abs(x);s=np.sign(x)
    result=p.copy()
    X,Y,Z=result.T
    j=y-1.244
    h=z-.817
    ears=(zone==.5)
    body=(zone==0)
    head=body*smooth(.87,1.12,y)*smooth(.454,.76,z)
    # Break up the spherical skull into a temporal plane, high zygomatic arch,
    # jowl, and tapered transition behind the lower jaw.
    cheek=head*smooth(.115,.242,a)*bell(j+.073,.145)*bell(h-.019,.226)
    X+=s*cheek*(.009-.006*tom)
    Y-=cheek*(.005+.005*tom)
    X+=s*head*(.024*tom-.009)*bell(j-.09,.057)*smooth(.135,.205,a)
    cap=head*bell(h+.063,.148)*smooth(.116,.218,j)
    Y+=cap*(.007-.019*tom)
    Y-=head*bell(j+.18,.076)*smooth(.117,.212,a)*.008
    X+=s*head*tom*.007*bell(j+.168,.07)*smooth(.11,.21,a)
    Z+=head*tom*.021*bell(j+.219,.048)*bell(a-.11,.049)*smooth(.1,.20,h)
    # Cushion on each whisker pad, shallow tear trench, lower lip bevel.
    Z+=head*smooth(.128,.244,h)*(.006+.002*tom)*bell(j+.152,.046)*bell(a-.06,.049)
    Z-=head*smooth(.117,.169,h)*.006*bell(j+.045,.018)*bell(a-.078,.026)
    Z+=head*smooth(.14,.22,h)*.008*bell(j+.222,.035)*bell(a,.075)
    X+=x*head*.063*bell(j+.15,.052)*smooth(.174,.244,h)*tom
    # Cartilage rises on the pinna rim, inner ear is cupped in depth.
    u=np.clip((j-.073)/.264,0,1)
    width=np.maximum(.119*(1-u)**.56*(1+.15*np.sin(u*np.pi)),.0006)
    lateral=(a-.17-.066*u)/width
    front=smooth(-.005,.031,h+.028+.049*u+.041*lateral*(1-u)**.66)
    cup=ears*front*np.sin(u*np.pi)
    Z+=cup*(.012*bell(np.abs(lateral)-.76,.14)-.021*bell(lateral,.59))
    X+=s*ears*u*(.013+.026*tom)
    Y-=ears*u*(.009+.044*tom)
    # Body: withers, oblique flank and inguinal fold. Do not scale a whole limb.
    torso=body*smooth(.48,.777,y)*smooth(.72,.39,z)*smooth(-.88,-.625,z)
    side=torso*smooth(.092,.233,a)
    X+=s*side*(.008*bell(z-.394,.142)*bell(y-.94,.236)-.023*bell(z+.197,.164)+.012*bell(z+.531,.207))
    X+=s*side*tom*.029*bell(y-.85,.29)*smooth(.39,-.24,z)
    Y-=torso*(.018+.025*tom)*bell(z+.096,.28)*smooth(.8,.58,y)
    # Taper from scapula to elbow. Separate the forearm profile from
    # the brisket instead of inflating a spherical mass at chest height.
    breast=body*smooth(.55,.729,y)*smooth(1.16,.967,y)*smooth(-.15,.35,z)
    X-=s*(.019+.015*tom)*smooth(.133,.287,a)*breast
    Z-=body*(.028+.016*tom)*bell(y-.824,.192)*smooth(.52,.695,z)*bell(a,.169)
    shank=body*smooth(.20,.335,y)*smooth(.803,.557,y)*smooth(.066,.245,z)
    X+=shank*(x-s*.153)*.11
    Z+=shank*(z-.438)*.059
    # Deepen the toe clefts only on top, preserve the entire sole.
    base=np.where(z>0,.150,.162)
    paw=body*smooth(.018,.057,y)*smooth(.143,.09,y)*smooth(.054,.112,z-np.where(z>0,.523,-.495))
    grooves=sum(bell(a-base-k*.0385,.0066) for k in [-1,0,1])
    Y-=grooves*paw*.008
    Z-=grooves*paw*.006
    tail=(zone>.7)*smooth(.91,1.38,-z)
    X+=x*tail*(.083+.103*tom)
    Y+=(y-.985)*tail*(.083+.103*tom)
    return result
def to_bl(p):return np.ascontiguousarray(p[:,[0,2,1]]*np.array([.25,-.25,.25]),'f')
def to_game(p):return p[:,[0,2,1]]*np.array([4.,4.,-4.],'f')
if '--from-edit' not in sys.argv:
    if mesh.shape_keys:obj.shape_key_clear()
    obj.shape_key_add(name='Basis')
    for key,tom in [('Domestic',0.),('OrangeTom',1.)]:
        sk=obj.shape_key_add(name=key,from_mix=False)
        sk.data.foreach_set('co',to_bl(deform(ref,tom)).ravel())
    obj['Notes']='Solo Domestic or OrangeTom at 1.0 to edit. Face, eye and ear animation is handled in Godot.'
keys=mesh.shape_keys.key_blocks
for key,label in [('Domestic','cat'),('OrangeTom','tom')]:
    for k in keys[1:]:k.value=float(k.name==key)
    bpy.context.view_layer.update()
    dg=bpy.context.evaluated_depsgraph_get()
    proxy=obj.evaluated_get(dg)
    final=proxy.to_mesh()
    p=np.empty_like(ref);n=np.empty_like(ref)
    final.vertices.foreach_get('co',p.ravel());final.vertices.foreach_get('normal',n.ravel())
    p=to_game(p);n=to_game(n)/4.
    # Validate winding and topology before allowing this mesh to replace any actor.
    alignment=(n*src['arr_1']).sum(1)
    if np.median(alignment)<0:n*=-1
    n[(n*src['arr_1']).sum(1)<0]=src['arr_1'][(n*src['arr_1']).sum(1)<0]
    print('Sculpt',key,len(p),np.round(np.abs(p-ref).max(0),4),'normal alignment',round(float(np.median(alignment)),3))
    assert np.isfinite(p).all() and len(final.polygons)==len(src['arr_7'])//3
    np.savez(out/(label+'_form.npz'),points=p,normals=n)
    proxy.to_mesh_clear()
if '--from-edit' not in sys.argv:
    mat=mesh.materials[0]
    nt=mat.node_tree
    for nd in nt.nodes:
        if nd.type=='TEX_IMAGE' and 'head' in nd.image.name:
            previous=nd.image
            nd.image=bpy.data.images.load(str(root/'game/art/tom_ref.png'))
            if previous.users==0:bpy.data.images.remove(previous)
            nd.image.pack()
    # Orthographic calibration on the supplied 327 x 350 reference. No image
    # processing here. Record the texture coordinates on the Blender mesh.
    u,v=src['arr_2'].T
    xx=(u-.5)/1.55;yy=(.554-v)/1.548
    xu=164+xx*(483-56*smooth(.115,.282,abs(xx)))
    yv=115-yy*(508-117*smooth(.125,.229,yy))-10*xx
    yv=np.maximum(yv,24+np.maximum(abs(xu-158)-12,0)**2*.0084)
    uvs=np.stack([xu/327,1.-yv/350],axis=1)
    mesh.uv_layers['Face'].data.foreach_set('uv',np.ascontiguousarray(uvs[src['arr_7'].reshape(-1,3)[:,::-1].ravel()].flatten(),'f'))
    x,y,z=ref.T
    face_weight=smooth(.755,.963,z)*smooth(.911,1.083,y)*(zone==0)
    mesh.attributes['FaceBlend'].data.foreach_set('value',np.ascontiguousarray(face_weight,'f'))
    obj['Reference']='User-supplied 327x350. Eyes at (111,114) and (216,111). Centre of nose at (164,176).'
    # Golden tabby with a subtle lighter belly.
    x,y,z=ref.T
    mask=(zone>.7)+smooth(.592,.82,y)*smooth(.822,.54,z)
    mask=np.clip(mask+smooth(.9,1.27,y)*smooth(.76,.48,z),0,1)
    rgba=np.column_stack([.78-.023*mask,.592-.178*mask,.374-.195*mask,np.ones(len(mask))])
    mesh.color_attributes.new(name='TomBody',type='FLOAT_COLOR',domain='POINT').data.foreach_set('color',np.ascontiguousarray(rgba.flatten(),'f'))
    a=nt.nodes.new('ShaderNodeAttribute');a.attribute_name='TomBody';a.location=(-875,150)
    mix=next(n for n in nt.nodes if n.type=='MIX_RGB')
    nt.links.new(a.outputs['Color'],mix.inputs[1])
    obj.name='Orange Tom | editable morphs'
    obj.active_shape_key_index=2
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            s=area.spaces.active;s.shading.type='SOLID';s.shading.color_type='VERTEX'
            s.overlay.show_overlays=False
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(root/'sources/OrangeTom.blend'),compress=True)
