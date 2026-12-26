"""Independently re-open the action and inspect all keyed pivots and renders."""
import bpy,numpy as np, json
from pathlib import Path
from mathutils import Vector,Matrix
root=Path(__file__).resolve().parents[1];out=root/'checks/v07'
sc=bpy.context.scene
rig=next(o for o in sc.objects if o.type=='ARMATURE')
body=max((o for o in sc.objects if o.type=='MESH' and o.find_armature()),key=lambda o:len(o.data.vertices))
bones=json.loads((root/'game/actors/bind07.json').read_text())
T=np.fromfile(out/'animation.bin','<f4').reshape(-1,len(bones),4,3)
assert sc.frame_end==len(T) and len(rig.pose.bones)==len(bones)==38 and len(body.data.vertices)==148078
coord=Matrix(((.25,0,0,0),(0,0,-.25,0),(0,.25,0,0),(0,0,0,1)))
errors=[]
for idx,t in enumerate(T):
    sc.frame_set(idx+1)
    for j,(name,pt,_) in enumerate(bones):
        a=Matrix(t[j].T.tolist()+[[0,0,0,1]])
        expected=coord@a@Vector(pt)
        real=rig.pose.bones[name].matrix.translation
        errors.append((real-expected).length*1000.)
print('Positions',len(errors),'mm median, p95, max',np.percentile(errors,[50,95,100]),flush=True)
assert max(errors)<.2
sc.render.engine='BLENDER_WORKBENCH'
sc.display.shading.light='STUDIO';sc.display.shading.color_type='VERTEX'
sc.display.shading.show_cavity=True
sc.display.shading.cavity_type='WORLD';sc.display.shading.show_specular_highlight=False
sc.render.resolution_percentage=100;sc.render.resolution_x=820;sc.render.resolution_y=560
cam=bpy.data.objects.new('Rig QA',bpy.data.cameras.new('Rig QA'))
sc.collection.objects.link(cam);sc.camera=cam
cam.data.type='ORTHO';cam.data.ortho_scale=.774
for idx,rot in [(19,1.32),(94,.38),(149,-.58)]:
    sc.frame_set(idx)
    aim=Vector((0.,.023,.197))
    origin=Vector((np.sin(rot),-np.cos(rot),.22))
    cam.location=aim+origin;cam.rotation_euler=(-origin).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=str(out/('workbench_'+str(idx)+'.png'))
    bpy.ops.render.render(write_still=True)
