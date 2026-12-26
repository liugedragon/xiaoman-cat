"""Create a separate editable in-place sequence from the Godot bind palette.
Run on Xiaoman07.blend with Blender 5.1. Keep the rest rig for re-export.
"""
from pathlib import Path
import bpy, json, numpy as np, math
from mathutils import Matrix,Vector,Quaternion
root=Path(__file__).resolve().parents[1]
scene=bpy.context.scene
body=next(x for x in scene.objects if x.type=='MESH' and x.find_armature())
rig=body.find_armature()
mesh=body.data
spec=json.loads((root/'game/actors/bind07.json').read_text())
bones=[rig.pose.bones[x[0]] for x in spec]
assert len(bones)==38
pose=np.fromfile(root/'checks/v07/animation.bin','<f4').reshape(-1,len(bones),4,3)
assert len(pose)==180
coord=Matrix(((.25,0,0,0),(0,0,-.25,0),(0,.25,0,0),(0,0,0,1)))
back=coord.inverted()
rig.animation_data_clear()
rig.name='Xiaoman | 38-bone performance'
scene.render.fps=30
scene.frame_start=1;scene.frame_end=len(pose)
for n,t in [(1,'Walk'),(65,'Slow down'),(89,'Sit'),(104,'Look'),(141,'Lean')]:
    scene.timeline_markers.new(t,frame=n)
for pb in bones:
    pb.bone.inherit_scale='NONE'
    pb.rotation_mode='QUATERNION'
previous={}
def converted(frame):
    result={}
    for i,pb in enumerate(bones):
        a=frame[i]
        skin=Matrix(a.T.tolist()+[[0,0,0,1]])
        result[pb.name]=coord@skin@back@pb.bone.matrix_local
    return result
for i,T in enumerate(pose):
    world=converted(T)
    for b in bones:
        v=b.bone
        parent={} if not b.parent else dict(parent_matrix=world[b.parent.name],parent_matrix_local=b.parent.bone.matrix_local)
        local=v.convert_local_to_pose(world[b.name],v.matrix_local,invert=True,**parent)
        position,q,sc=local.decompose()
        if b.name in previous and previous[b.name].dot(q)<0:q.negate()
        previous[b.name]=q.copy()
        b.location=position;b.rotation_quaternion=q;b.scale=sc
        world[b.name]=v.convert_local_to_pose(Matrix.LocRotScale(position,q,sc),v.matrix_local,**parent)
        for key in ['location','rotation_quaternion','scale']:
            b.keyframe_insert(data_path=key,frame=i+1,group=b.name)
rig.animation_data.action.name="Walk, settle, listen, lean | 30fps in place"
# Set a viewport-colour preview on the mesh. The material node tree and
# packed reference remain editable. No raster textures are modified.
src=np.load(root/'sources/cat.npz')
x,y,z=src['arr_0'].T
zone=src['arr_4'][:,0]
def ramp(a,b,x):
    u=np.clip((x-a)/(b-a),0,1);return u*u*(3-2*u)
rgb=np.empty((len(x),4),'f');rgb[:,3]=1.
v=np.abs(x)
band=np.cos(34*z+3.2*y+2.7*np.sin(7.8*y+3.4*z)+.73*np.sin(21*z-10*y))
dorsum=ramp(.48,1.22,y)
base=(1.-.23*ramp(.2,1.,band))*(1.-.11*dorsum)
rgb[:,:3]=np.array([.84,.48,.19])*base[:,None]
bib=ramp(.39,.69,z)*ramp(1.19,.89,y)
rgb[:,:3]+=bib[:,None]*np.array([.017,.111,.132])
ear=zone==.5;tail=zone>.7
rgb[ear,:3]=np.array([.73,.413,.232])
rgb[tail,:3]=(.54+.39*ramp(-.64,.42,np.cos(41.*z[tail]+.41*np.sin(y[tail]*39.))))[:,None]*np.array([.75,.41,.18])
tex=bpy.data.images['tom_ref.png']
w,h=tex.size[:]
pic=np.empty(w*h*4,'f')
tex.pixels.foreach_get(pic)
pic=pic.reshape(h,w,4)
uv=np.empty((len(mesh.loops),2),'f')
mesh.uv_layers['Face'].data.foreach_get('uv',uv.ravel())
corner=np.empty(len(mesh.loops),'i')
mesh.loops.foreach_get('vertex_index',corner)
per=np.zeros((len(x),2),'f')
per[corner]=uv
xi=np.clip((per[:,0]*w).astype(int),0,w-1);yi=np.clip((per[:,1]*h).astype(int),0,h-1)
mix=ramp(.719,.907,z)*ramp(.913,1.033,y)*(zone==0)*(1.-ramp(.236,.277,v))
rgb[:,:3]=rgb[:,:3]*(1.-mix[:,None])+pic[yi,xi,:3]*mix[:,None]
attribute=mesh.color_attributes.new(name='Walk preview',type='FLOAT_COLOR',domain='POINT')
attribute.data.foreach_set('color',rgb.ravel())
mesh.color_attributes.active_color=attribute
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        view=area.spaces.active
        view.shading.type='SOLID';view.shading.color_type='VERTEX'
        view.shading.light='STUDIO';view.shading.show_cavity=True
        view.shading.cavity_type='WORLD';view.shading.curvature_ridge_factor=.35
        view.overlay.show_overlays=False
        view.region_3d.view_location=(0,.05,.203)
        view.region_3d.view_rotation=Vector((1.12,-1.57,.407)).to_track_quat('Z','Y')
        view.region_3d.view_distance=1.1
        view.region_3d.view_perspective='ORTHO'
# Compare the live dependency graph with the intended matrices after baking.
err=[]
for fr in [1,12,25,59,82,89,108,119,142,159,179]:
    scene.frame_set(fr)
    target=converted(pose[fr-1])
    for b in bones:
        err.append((b.matrix.translation-target[b.name].translation).length*1000)
        if fr==1 or err[-1]>9.:print(fr,b.name,round(err[-1],5),flush=True)
print('KEYS',len(pose),len(bones),'position deviation in mm [median, max]',np.median(err),max(err))
assert max(err)<.2
import sys
sys.path.insert(0,str(root/'sources'))
from preview07 import setup
setup(body,rig,src,pic)
scene.frame_set(22)
rig['Notes']='In-place. Body motion baked from the desktop game, facial shader controls and coat fibres remain in Godot.'
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/'sources/Xiaoman07-Motion.blend'),compress=True)
