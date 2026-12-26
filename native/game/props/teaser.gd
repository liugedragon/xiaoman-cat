extends Node3D
## A world-space feather. Keep the target still when only the camera is moving.
var on=false
var pinned=false
var target=Vector3.ZERO
var end=Vector3.ZERO
var vel=Vector3.ZERO
var last=Vector2(-500,-500)
var held=0.
var ticker=0.
var pivot=Node3D.new()
var jewel=Node3D.new()
var cord=ImmediateMesh.new()
var thread=StandardMaterial3D.new()
var shade:MeshInstance3D
var direction=0.

func _ready():
	hide()
	add_child(pivot)
	pivot.add_child(jewel)
	var rng=RandomNumberGenerator.new()
	rng.seed=215584
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var axis=Vector3(-.32+i*.245,.17+.32*float(i%2),1).normalized()
		var across=Vector3.UP.cross(axis).normalized()
		var tint=[Color("245b62"),Color("f0c489"),Color("b24125"),Color("558b85")][i].srgb_to_linear()
		var length=.27+rng.randf()*.102
		for k in 82:
			var s=k/82.
			var r=axis*s*length+Vector3.UP*(.038*sin(s*PI)-.049*s*s)
			var width=pow(sin(s*PI),.57)*.041*(.82+rng.randf()*.18)
			for j in [-1,1]:
				var p=r+across*j*width+axis*(.05*sin(PI*s)) + Vector3.UP*.006
				var col=tint*(.84+.36*rng.randf())*(.56 if k%17<4 else 1.)
				for a in [r,p,p+axis*.0035,r,p+axis*.0035,r+axis*.005]:
					st.set_color(col)
					st.set_normal(Vector3.UP)
					st.add_vertex(a)
	var shaft=MeshInstance3D.new()
	shaft.mesh=st.commit()
	var fm=StandardMaterial3D.new()
	fm.cull_mode=BaseMaterial3D.CULL_DISABLED
	fm.vertex_color_use_as_albedo=true
	shaft.material_override=fm
	jewel.add_child(shaft)
	for info in [[.060,"bc4c29",.0],[.031,"d4a04c",-.062],[.023,"ead0a2",-.092]]:
		var bead=MeshInstance3D.new()
		bead.mesh=SphereMesh.new()
		bead.mesh.radius=info[0]
		bead.mesh.height=info[0]*2.
		bead.position.z=info[2]
		var col=StandardMaterial3D.new()
		col.albedo_color=Color(info[1])
		col.metallic=.54 if info[0]<.05 else .03
		col.roughness=.36
		bead.material_override=col
		jewel.add_child(bead)
	var string=MeshInstance3D.new()
	string.mesh=cord
	thread.albedo_color=Color("743622")
	thread.cull_mode=BaseMaterial3D.CULL_DISABLED
	string.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(string)

# The bead is constrained to the view ray. Only the individual feathers trail
# the wrist. Never snap the displayed position to a navigation grid cell.
var screen_drive=false
var _previous=Vector3.ZERO
var _depth=4.8
var _view_anchor=Vector3.ZERO

func align_pointer(cam:Camera3D,life):
	if not on or not screen_drive:return
	var start=cam.project_ray_origin(last)
	var ray=cam.project_ray_normal(last)
	var far_edge:float=_depth+1.36
	# Aiming above the carpet lifts the lure into the air at its far edge.
	# Limit the depth against the real room bounds, preserving x/y on screen.
	for axis in [0,2]:
		if absf(ray[axis])<.0001:continue
		var half_room=(3.27 if axis==0 else 2.05)
		var distance=(signf(ray[axis])*half_room-start[axis])/ray[axis]
		if distance>.01:far_edge=minf(far_edge,distance)
	var dist=far_edge
	if ray.y<-.0001:dist=minf(dist,(start.y-.132)/-ray.y)
	dist=maxf(.15,dist)
	var pt=start+ray*dist
	var height:float=life.paths.floor_height(Vector2(pt.x,pt.z))
	if height>.005 and pt.y<height+.132 and ray.y<-.0001:
		pt=start+ray*maxf(.15,(start.y-height-.132)/-ray.y)
	target=pt
	end=pt
	pivot.global_position=pt

func aim(cam:Camera3D,mouse:Vector2,life):
	if not on:return
	if last.distance_squared_to(mouse)>4.:held=0.
	last=mouse
	align_pointer(cam,life)

func activate(cam,mouse,life,lock):
	on=true
	pinned=lock
	screen_drive=true
	_view_anchor=life.cat.global_position
	_depth=cam.global_position.distance_to(_view_anchor)
	last=Vector2(-500,-500)
	aim(cam,mouse,life)
	held=0.
	_previous=end
	vel=Vector3.ZERO
	show()

func stop(life):
	if on:life.lure_release()
	on=false
	pinned=false
	screen_drive=false
	hide()

func tick(dt,cam,life):
	if not on:return
	ticker+=dt
	held=maxf(0.,held-dt)
	if screen_drive:align_pointer(cam,life)
	else:
		end=target
		pivot.global_position=end
	vel=(end-_previous)/maxf(.0001,dt)
	_previous=end
	if vel.length()>.26:direction=atan2(-vel.x,-vel.z)
	var flick=sin(ticker*17.)
	var floor_pos=life.paths.floor_target(Vector2(end.x,end.z))
	var actual=Vector2(end.x,end.z)
	# A lure over a solid obstacle is visible but too high for a ground strike.
	var bait=Vector3(floor_pos.x,end.y,floor_pos.y)
	if floor_pos.distance_to(actual)>.14:bait.y=maxf(.65,end.y)
	life.lure_at(bait)
	jewel.rotation.y=lerp_angle(jewel.rotation.y,direction,1.-exp(-dt*11.))
	jewel.rotation.x=.16*flick
	jewel.rotation.z=.57*sin(ticker*13.)

	var tip=end+Vector3.UP*3.7+cam.global_basis.x*.84+cam.global_basis.z*.65
	var start=jewel.global_transform*Vector3(0,0,-.092)
	cord.clear_surfaces()
	cord.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,thread)
	var side=cam.global_basis.x*.0043
	for i in 17:
		var t=i/16.
		var p=start.lerp(tip,t)+cam.global_basis.x*(.23*sin(PI*t)+.027*sin(ticker*4.+t*3.14)*sin(PI*t))
		p.y-=sin(t*PI)*.18
		cord.surface_add_vertex(p-side)
		cord.surface_add_vertex(p+side)
	cord.surface_end()
