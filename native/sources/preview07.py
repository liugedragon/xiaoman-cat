"""Non-destructive viewport detail for the editable armature study."""
import bpy, numpy as np, math
def setup(body,rig,source,photo):
    # Smooth only the motion preview. Never bake this into the rest surface.
    smoothing=body.modifiers.new("Skin relaxation | viewport","SMOOTH")
    smoothing.iterations=6
    smoothing.factor=.66
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.shading.show_specular_highlight=False
    def create(name,xyz,faces,shade):
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata(np.ascontiguousarray(xyz[:,[0,2,1]]*np.array([.25,-.25,.25])),[],faces)
        mesh.update()
        mesh.polygons.foreach_set('use_smooth',np.ones(len(faces),dtype=bool))
        color=mesh.color_attributes.new(name="Pigment",type='FLOAT_COLOR',domain='POINT')
        color.data.foreach_set('color',np.ascontiguousarray(shade,'f').ravel())
        mesh.color_attributes.active_color=color
        node=bpy.data.objects.new(name,mesh)
        bpy.context.scene.collection.objects.link(node)
        node.parent=rig
        node.vertex_groups.new(name='Skull').add(list(range(len(xyz))),1.,'REPLACE')
        node.modifiers.new('Skull attachment','ARMATURE').object=rig
        mat=bpy.data.materials.new(name)
        mat.use_nodes=True
        tree=mat.node_tree
        attr=tree.nodes.new('ShaderNodeAttribute');attr.attribute_name='Pigment'
        bsdf=next(n for n in tree.nodes if n.type=='BSDF_PRINCIPLED')
        attr.location=(-310,120)
        tree.links.new(attr.outputs['Color'],bsdf.inputs['Base Color'])
        bsdf.inputs['Roughness'].default_value=.23 if 'Iris' in name else .71
        mesh.materials.append(mat)
        return node
    for sign in (-1,1):
        a,r=np.meshgrid(np.arange(96)*math.tau/96,np.linspace(.0001,1.08,36))
        X=(r*np.cos(a)).ravel();Y=(r*np.sin(a)).ravel()
        Z=np.sqrt(np.maximum(0.,1.-(r.ravel()/1.08)**2))
        theta=sign*.36
        first=.056*X
        z=.0245*Z+.004-.014*np.maximum(0.,1.-Z)**2
        coords=np.column_stack([sign*.11+first*np.cos(theta)+z*np.sin(theta),.003+.039*Y+.010*X*sign,.175+z*np.cos(theta)-first*np.sin(theta)])
        coords+=np.array([0.,1.244,.817])
        xscreen=(216 if sign>0 else 111)+X*23
        yscreen=(111 if sign>0 else 114)-Y*16.6-4.*X*sign
        pupil=np.sqrt(((X+.168*sign)/.613)**2+((Y-.058)/.746)**2)
        pigment=np.clip(1.-(r.ravel()-.8)*5.,0.,1.)*np.clip((pupil-.921)*6.,0.,1.)
        shade=photo[np.int32(349-yscreen),np.int32(xscreen)].copy()
        shade[:,:3]=shade[:,:3]*.25+np.array([.022,.014,.009])+.81*pigment[:,None]*np.array([.225,.175,.062])
        flare=np.exp(-((X+.239)**2+(Y-.304)**2)*185)
        shade[:,:3]+=flare[:,None]*.81
        faces=[]
        for i in range(35):
            for j in range(96):
                k=i*96+j;u=i*96+(j+1)%96
                faces.append([k,k+96,u+96,u])
        create('Iris '+('L' if sign==1 else 'R'),coords,faces,shade)
    # Renderable tapered whisker tubes. Shape follows the same skull-local
    # coordinates used by the game; facial flexion remains a runtime effect.
    p=[];faces=[]
    for s in (-1,1):
        for j in range(9):
            a=j*5.23+s*.72
            start=len(p)
            for k in range(16):
                t=k/15
                x=.066+.009*math.sin(a)+t*(.234+.069*math.sin(a*.873))
                y=-.157+.0048*j+.005*math.cos(a)+t*(j-4)*.018-t*t*(.045+.035*math.cos(a*.71))
                z=.237+.061*math.sin(t*2.97)-t*t*(.112+.061*math.cos(a))
                rad=.00125*(1.-t*.92)
                for m in range(6):
                    theta=m*math.tau/6
                    p.append([s*x,1.244+y+rad*math.cos(theta),.817+z+rad*math.sin(theta)])
                    if k>0:
                        b=start+k*6+m;c=start+k*6+(m+1)%6
                        faces.append([b-6,c-6,c,b])
    create('Vibrissae',np.array(p),faces,np.tile([.849,.764,.586,1.],(len(p),1)))
