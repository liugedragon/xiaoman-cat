extends Node3D
## Paper conforms to the skinned rest mesh. Motion and projection share one clock.
const NOTE_SHADER=preload("res://actors/note.gdshader")
var owner_cat
var patches={}
var flying:MeshInstance3D
var air_time=2.
var air_origin=Vector3.ZERO
var air_spin=Basis.IDENTITY
var air_direction=Vector3.ZERO
var launched=false
var mode=1
var cycle=0
var loops=4
var hold=false
var period=.365
var first=true
var current=""
var played=0.
var contact=false
var lift=0.
var effort=0.
var extension=0.
var tongue=0.
var dip=0.
var rate=1.
var paw_marker=Vector3.ZERO
var picker=preload("res://actors/sticker_picker.gd").new()
var custom_hit:Dictionary={}
var _base_hit:Dictionary={}
var custom:MeshInstance3D
var ghost:MeshInstance3D
var _custom_mesh:Mesh

func bind_to(cat):
	owner_cat=cat
	swap_surface(false)
	picker.configure(cat)
	custom=MeshInstance3D.new()
	cat.rig.add_child(custom)
	custom.name="Paper_surface"
	custom.skeleton=".."
	custom.skin=cat.rig.get_node("Coat").skin
	custom.extra_cull_margin=2.8
	custom.material_override=ShaderMaterial.new()
	custom.material_override.shader=NOTE_SHADER
	custom.hide()
	ghost=MeshInstance3D.new()
	add_child(ghost)
	ghost.name="Placement"
	ghost.mesh=QuadMesh.new()
	ghost.material_override=ShaderMaterial.new()
	ghost.material_override.shader=NOTE_SHADER
	ghost.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.transparency=.34
	ghost.hide()
	flying=MeshInstance3D.new()
	add_child(flying)
	flying.top_level=true
	flying.mesh=QuadMesh.new()
	flying.mesh.size=Vector2(.137,.115)
	flying.material_override=ShaderMaterial.new()
	flying.material_override.shader=NOTE_SHADER
	flying.hide()

func pick(cam:Camera3D,pixel:Vector2)->Dictionary:
	return picker.pick(cam,pixel)

func preview(cam:Camera3D,pixel:Vector2)->Dictionary:
	var hit=pick(cam,pixel)
	if hit.is_empty():
		hide_preview()
		return {}
	var z:Vector3=hit.normal
	if z.dot(-cam.project_ray_normal(pixel))<0.:z=-z
	var x=cam.global_basis.x.slide(z)
	if x.length_squared()<.001:x=cam.global_basis.y.cross(z)
	x=x.normalized()
	var dims=picker.size_for(hit.zone)
	if ghost.mesh.size!=dims:ghost.mesh.size=dims
	ghost.global_transform=Transform3D(Basis(x,z.cross(x),z),hit.world+z*(picker.clearance(hit.zone)+.005))
	ghost.show()
	return hit

func hide_preview():
	ghost.hide()

func attach(hit:Dictionary)->bool:
	hide_preview()
	var corrected=picker.remap(hit)
	if corrected.is_empty():return false
	var body=picker.patch(corrected)
	if not body:return false
	custom_hit=corrected
	_base_hit=corrected
	_custom_mesh=picker.skin
	custom.mesh=body
	custom.material_override.set_shader_parameter("peel",0.)
	custom.material_override.set_shader_parameter("shiver",.44)
	custom.show()
	patches.face.hide()
	patches.back.hide()
	launched=false
	air_time=2.
	flying.hide()
	return true

func anchor_world()->Vector3:
	if custom_hit.is_empty():return Vector3.INF
	if _custom_mesh!=picker.coat.mesh or picker.skin!=_custom_mesh:
		if not _rebind():return Vector3.INF
	return picker.anchor(custom_hit)

func _rebind()->bool:
	# Always reproject from the original hit. Cycling through unrelated
	# body topologies must not accumulate drift toward the next nearest face.
	var adjusted=picker.remap(_base_hit)
	if adjusted.is_empty():return false
	var body=picker.patch(adjusted)
	if not body:return false
	custom_hit=adjusted
	_custom_mesh=picker.skin
	custom.mesh=body
	return true

func _forget_custom():
	custom_hit={}
	_base_hit={}
	_custom_mesh=null
	custom.hide()

func _launch_custom():
	if launched or custom_hit.is_empty():return
	var at=anchor_world()
	if not at.is_finite():return
	var pose=owner_cat.rig.get_bone_global_pose(custom_hit.bone)
	var rot=owner_cat.global_basis*pose.basis
	var z=(rot*custom_hit.rest_normal).normalized()
	var x=(rot*custom_hit.right).slide(z).normalized()
	launched=true
	air_time=0.
	air_origin=at+z*.026
	air_spin=Basis(x,z.cross(x),z)
	air_direction=z*1.32+Vector3.UP*1.13+x*owner_cat.side*.58
	air_direction.y=maxf(air_direction.y,.72)
	flying.mesh.size=picker.size_for(custom_hit.zone)
	custom.hide()

func release_custom():
	if custom_hit.is_empty():return
	_launch_custom()
	_forget_custom()
	owner_cat.sticker=""

func swap_surface(spotted:bool):
	var path="res://actors/spotted_note.json" if spotted else "res://actors/note_bind.json"
	var samples=JSON.parse_string(FileAccess.get_file_as_string(path))
	var rig=owner_cat.rig
	for key in ["face","back"]:
		var surface=SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in samples[key].size():
			var row=samples[key][i]
			surface.set_bones(PackedInt32Array(row[2]))
			surface.set_weights(PackedFloat32Array(row[3]))
			surface.set_normal(Vector3(row[1][0],row[1][1],row[1][2]))
			surface.set_uv(Vector2((i%13)/12.,floori(i/13.)/10.))
			surface.add_vertex(Vector3(row[0][0],row[0][1],row[0][2]))
			if i%13>0 and i>=13:
				for v in [i-14,i-13,i,i-14,i,i-1]:surface.add_index(v)
		if patches.has(key):
			patches[key].mesh=surface.commit()
			continue
		var m=MeshInstance3D.new()
		rig.add_child(m)
		m.name="Paper_"+key
		m.mesh=surface.commit()
		m.skeleton=".."
		m.skin=rig.get_node("Coat").skin
		m.extra_cull_margin=2.8
		m.material_override=ShaderMaterial.new()
		m.material_override.shader=NOTE_SHADER
		m.hide()
		patches[key]=m

func start(how:int, count:int):
	_forget_custom()
	mode=how
	hold=false
	loops=count
	contact=false
	cycle=0
	launched=false
	first=true
	current=""
	played=0.
	air_time=2.
	flying.hide()
	flying.mesh.size=Vector2(.137,.115)

func segment(act:String):
	current=act
	played=0.
	rate=1. if mode==1 else (1.32 if mode>=2 else .83)
	if act=="reach":
		contact=false
		first=cycle==0
		period=(.378 if first else [.225,.252,.213,.273][cycle%4])/rate
	elif act=="lick":
		period=[.204,.246,.188,.225][cycle%4]/rate
	elif act=="remove":
		period=.692/rate
	return period

func sample(act:String,time:float):
	if act!=current:segment(act)
	played=time
	var u=clampf(time/period,0.,1.)
	extension=0.
	tongue=0.
	# Pause at neither end. Pull back just far enough to make the next attempt legible.
	if act=="reach":
		lift=smoothstep(.0,.66,u) if first else 1.
		var attack=sin(PI*smoothstep(.05,.97,u))
		dip=0. if first else attack*.197
		effort=smoothstep(.32,.83,u)*(1.-.47*smoothstep(.87,1.,u))
	elif act=="lick":
		lift=1.
		dip=.012*sin(PI*2.*u)
		tongue=sin(PI*clampf((u-.05)/.91,0.,1.))
		effort=.53*(1.-smoothstep(0.,.43,u))
	elif act=="remove":
		lift=1.-smoothstep(.67,1.,u)
		dip=.09*smoothstep(.59,.8,u)
		extension=smoothstep(.09,.48,u)*(1.-smoothstep(.54,.84,u))
		effort=0.

func paw_local(s:int)->Vector3:
	var u=clampf(played/period,0.,1.)
	var x=.050+.043*effort+.58*dip-.003*tongue
	var y=-.321+.111*effort-dip+.022*tongue
	var z=.331+.034*effort+.040*tongue+.029*sin(u*PI)
	if current=="remove":
		x=.061+.126*sin(extension*PI)+.038*extension
		y=-.329+.331*extension-dip
		z=.349+.036*sin(extension*PI)-.053*pow(extension,3)
	return Vector3(s*x,y,z)

func tick(act:String,dt:float):
	var c=owner_cat
	var on_face=c.sticker=="face"
	var on_back=c.sticker=="back"
	if not custom_hit.is_empty():
		if c.sticker.is_empty():release_custom()
		elif not launched and (_custom_mesh!=picker.coat.mesh or picker.skin!=_custom_mesh):
			_rebind()
	var freeform=not custom_hit.is_empty()
	var rising=act=="remove" and on_face
	var strip=smoothstep(.33,.51,played/maxf(period,.001)) if rising else 0.
	if freeform:
		custom.visible=not launched
		custom.material_override.set_shader_parameter("peel",strip)
		if rising and not launched and strip>=.96:_launch_custom()
	elif rising and not launched and strip>=.96:
		launched=true
		air_time=0.
		air_origin=c.skull.to_global(Vector3(0,.13,.216))
		air_spin=c.skull.global_basis
		air_direction=c.global_basis*Vector3(-c.side*1.67,1.25,1.71)
	patches.face.visible=on_face and not launched and not freeform
	patches.back.visible=on_back and not freeform
	if patches.face.visible:
		patches.face.material_override.set_shader_parameter("shiver",.85)
		patches.face.material_override.set_shader_parameter("peel",strip)
	if patches.back.visible:patches.back.material_override.set_shader_parameter("shiver",1.)
	if air_time<1.3:
		var p=air_time
		var pos=air_origin+air_direction*p+Vector3(0,-4.64*p*p,0)
		flying.visible=pos.y>.128
		if flying.visible:
			flying.global_transform=Transform3D(air_spin*Basis.from_euler(Vector3(-.61+p*9.,sin(p*10.),p*5.)),pos)
		air_time+=dt
	else:flying.hide()
	if not on_face and not freeform and current!="":
		current=""
		hold=false
		launched=false
		cycle=0
