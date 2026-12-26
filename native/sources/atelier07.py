"""Blender 5.x. Load Xiaoman.blend, then run this in background mode.
Shape keys drive both the editable scene and evaluated meshes for Godot.
--from-edit uses a manually sculpted version of either key without recreating it.
"""
import bpy,sys,numpy as np
from pathlib import Path
root=Path(__file__).resolve().parents[1]
out=root/'checks/v07'
out.mkdir(exist_ok=True,parents=True)
sys.path.insert(0,str(root/'sources'))
from paw_sculpt06 import deform as paws
from ear07 import deform as pinnae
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
    pinnae(result,p,zone,tom)
    # Short-haired domestic cat, defined parietal plane and sharper whisker
    # pad transition. Keep the registered corneal and mouth landmarks fixed.
    X-=s*head*bell(j+.032,.075)*smooth(.173,.262,a)*(.014-.008*tom)
    X+=s*head*bell(j+.118,.058)*smooth(.134,.225,a)*.0046
    Y-=head*.019*bell(j+.141,.05)*smooth(.142,.241,a)
    Y+=head*.007*bell(j-.132,.078)*smooth(.135,.222,a)
    Z+=head*.009*bell(a-.123,.03)*bell(j+.089,.049)*smooth(.031,.12,h)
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
    # Never pull the two sides of a continuous breast across one another.
    # The medial fold blends into the sternum at the dorsal end of ulna.
    limb=shank*smooth(.036,.112,a)
    X+=limb*(x-s*.153)*.155
    Z+=limb*(z-.405)*.110
    # Raise the hanging sternum between the forelimbs. Model the two
    # muscular shoulders running back to the elbows rather than a round bib.
    rib=body*bell(y-.648,.225)*smooth(.314,.648,z)
    keel=bell(a,.117)
    Z-=rib*(.076+.063*keel)
    Y+=body*.079*bell(y-.556,.129)*bell(a,.126)*smooth(.056,.427,z)
    Z+=body*.032*bell(y-.568,.172)*bell(a-.168,.053)*smooth(.372,.515,z)
    X-=s*body*.016*bell(y-.836,.163)*bell(z-.451,.244)*smooth(.14,.259,a)
    # An oblique depression between the humerus and the rib cage.
    z0=.276+(y-.66)*.59
    X+=s*body*(.017*bell(z-z0-.127,.086)-.023*bell(z-z0,.077))*smooth(.116,.238,a)*bell(y-.807,.224)
    # Shorten the visual neck, taper the waist and shape the hindquarters.
    X-=x*body*.065*bell(z+.228,.22)*bell(y-.89,.291)
    X-=s*body*.024*bell(y-.755,.188)*bell(z+.512,.192)*smooth(.153,.27,a)
    Y+=body*.022*bell(y-.602,.208)*bell(z+.228,.24)
    X+=x*body*.065*bell(y-1.092,.139)*bell(z-.61,.19)
    X-=s*head*.009*bell(j-.09,.057)*smooth(.153,.231,a)
    # Trace the photographed arc from the cheekbone to the neck.
    X+=s*head*.009*bell(j+.066,.105)*smooth(.128,.23,a)*tom
    # Turn the cheekbone under the eye into the mandibular angle. Preserve
    # the frontal registration of the nose, lips, cornea and whisker pads.
    cheek_plane=head*bell(h-.039,.134)*smooth(.139,.228,a)
    X-=s*cheek_plane*.013*bell(j+.133,.064)
    X+=s*cheek_plane*.006*bell(j-.011,.071)
    Y-=cheek_plane*.004*bell(j+.114,.069)
    X-=s*head*.009*bell(j+.051,.09)*smooth(.13,.25,a)*(1.-tom)
    # Blend the cranial vault into the root of the ear.
    X+=s*head*.007*bell(j-.126,.067)*smooth(.104,.227,a)
    Z+=body*.019*bell(y-1.015,.084)*bell(z-.723,.15)*bell(a,.18)
    # Outer ilium through the leading edge of the thigh. Correct excessive
    # barrel width without narrowing the hocks or reducing pad clearance.
    sidegate=smooth(.071,.265,a)
    haunch=body*bell(z+.447,.294)*smooth(.353,.69,y)*smooth(1.27,1.02,y)
    X-=s*sidegate*haunch*(.027+.026*tom)
    # Shape the oblique flank fold and let the lumbar line rise toward the pelvis.
    Y+=body*.023*bell(z+.314,.231)*bell(y-1.174,.219)
    Y+=body*(.026+.012*tom)*bell(z+.163,.201)*bell(y-.575,.149)
    Z-=body*.018*bell(z+.188,.111)*bell(y-.68,.102)*smooth(.045,.165,a)
    # The neck tapers behind the jaw. Retain the original forehead strip.
    shoulder=body*bell(z-.442,.211)*bell(y-1.002,.197)
    X-=s*sidegate*shoulder*.014
    X-=s*sidegate*body*bell(z-.67,.127)*bell(y-1.123,.168)*(.024+.008*tom)
    Z-=body*.025*bell(z-.638,.116)*bell(y-.809,.175)*bell(a,.132)
    # Paired ridges over each scapula; no change in the dorsal midline.
    blade=body*bell(z-(.375-(y-.953)*.555),.084)*bell(y-1.074,.201)
    Y+=.019*blade*bell(a-.147,.061)
    X+=s*.013*blade*sidegate
    X-=s*.009*body*bell(z-.458,.069)*bell(y-.995,.145)*sidegate
    paws(result,p,zone,tom)
    tail=(zone>.7)*smooth(.91,1.38,-z)
    X+=x*tail*(.083+.103*tom)
    Y+=(y-.985)*tail*(.083+.103*tom)
    return result
def to_bl(p):return np.ascontiguousarray(p[:,[0,2,1]]*np.array([.25,-.25,.25]),'f')
def to_game(p):return p[:,[0,2,1]]*np.array([4.,4.,-4.],'f')
if '--from-edit' not in sys.argv:
    # Two new helper joints, each parented to the thorax. Their rest frames
    # are specified in the same coordinate space as the runtime palette.
    import json
    rig=obj.find_armature()
    spec=json.loads((root/'game/actors/bind07.json').read_text(encoding='utf-8'))
    bpy.context.view_layer.objects.active=rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for name,h,t in spec[36:]:
        bone=rig.data.edit_bones.new(name)
        bone.head=to_bl(np.asarray([h]))[0]
        bone.tail=to_bl(np.asarray([t]))[0]
        bone.parent=rig.data.edit_bones['Chest']
    bpy.ops.object.mode_set(mode='OBJECT')
    rig.select_set(False)
    bpy.context.view_layer.objects.active=obj
    rig.data.name='Feline | 38 deform bones'
    obj.vertex_groups.clear()
    groups=[obj.vertex_groups.new(name=it[0]) for it in spec]
    weights=np.load(out/'palette.npz')
    for i,(js,ws) in enumerate(zip(weights['b'],weights['w'])):
        for bi,wi in zip(js,ws):
            if wi>1.e-8:groups[int(bi)].add([i],float(wi),'REPLACE')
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
# Use the saved Blender weights when exporting edited shape keys.
if '--from-edit' in sys.argv:
    B=np.zeros_like(src['arr_5']);W=np.zeros_like(src['arr_6'])
    for i,vert in enumerate(mesh.vertices):
        links=sorted(vert.groups,key=lambda q:-q.weight)[:4]
        for j,link in enumerate(links):B[i,j]=link.group;W[i,j]=link.weight
    assert W.sum(1).min()>.001 and B.max()<38
    W=W/W.sum(1,keepdims=True)
    np.savez(out/'palette.npz',b=B,w=W)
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
    bpy.ops.wm.save_as_mainfile(filepath=str(root/'sources/Xiaoman07.blend'),compress=True)
