extends Node3D
## A patch of reflected light on the floor. There is deliberately no prop mass,
## collider or grip, and the feather itself is never moved by this tool.
const EDGE=Vector2(2.19,1.46)
const HEIGHT=.012
const GLINT=preload("res://props/sunspot.gdshader")
var on:=false
var gone:=false
var target:=Vector3.ZERO
var last:=Vector2.ZERO
var repeats:=0
var waiting:=false
var primary:=Vector3.ZERO
var moved:=false
var glow:=MeshInstance3D.new()
var bounce:=OmniLight3D.new()
var mat:=ShaderMaterial.new()
var fade:=0.
var clock:=0.
var old_target:=Vector3.ZERO
var motion:=Vector2.ZERO

func _ready():
	var disk:=PlaneMesh.new()
	disk.size=Vector2(.48,.41)
	glow.mesh=disk
	mat.shader=GLINT
	glow.material_override=mat
	glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	bounce.position.y=.112
	bounce.omni_range=.41
	bounce.light_color=Color("ffe1a1")
	bounce.light_energy=1.1
	bounce.shadow_enabled=false
	add_child(bounce)
	hide()

func abandon():
	on=false
	waiting=false
	gone=false
	hide()

func stop(life):
	if life.lure.light==self:life.lure_release()
	abandon()

func _project(cam:Camera3D,mouse:Vector2,life)->Vector3:
	var origin:=cam.project_ray_origin(mouse)
	var ray:=cam.project_ray_normal(mouse)
	# Aiming above the carpet should sweep along its far edge, without
	# projecting through the walls or sending the chase target to infinity.
	var depth:=clampf((origin.y-HEIGHT)/maxf(-ray.y,.012),.02,origin.length()+4.)
	var world:=origin+ray*depth
	var point:=Vector2(world.x,world.z).clamp(-EDGE,EDGE)
	# Cut around the food bowls at the left edge and the foot of the bed.
	# Keep the spot and its pursuit target identical, including at a rim.
	if not life.paths.is_clear(point,.109):
		var shrink:=point.normalized()*.048
		for i in 45:
			point-=shrink
			if life.paths.is_clear(point,.109):break
	return Vector3(point.x,HEIGHT,point.y)

func start(cam:Camera3D,mouse:Vector2,life):
	if on:stop(life)
	if life.lure.active:life.lure.stop()
	on=true
	gone=false
	repeats=0
	waiting=life.in_perch_sequence()
	fade=.74
	motion=Vector2.ZERO
	clock=0.
	last=mouse
	primary=_project(cam,mouse,life)
	# A button press near the bottom UI should start the game in sight.
	# The first real pointer motion immediately takes over.
	var over:=cam.get_viewport().gui_get_hovered_control()
	if over is BaseButton and over.get_global_rect().has_point(mouse):
		var first:Vector3=life.cat.global_position+life.cat.global_basis.z*.963
		var p=Vector2(first.x,first.z).clamp(-EDGE,EDGE)
		if life.paths.is_clear(p,.109):primary=Vector3(p.x,HEIGHT,p.y)
	target=primary
	old_target=target
	global_position=target
	show()
	if waiting:
		life.lookout.defer_command(life,"window",Vector3.ZERO)
	else:_engage(life)

func _engage(life):
	life.lure.light=self
	life.lure_at(target)

func aim(cam:Camera3D,mouse:Vector2,life):
	if not on:return
	if mouse.distance_squared_to(last)<.015:return
	last=mouse
	moved=true
	primary=_project(cam,mouse,life)
	if not gone:
		target=primary
		global_position=target

func vanish(life):
	if gone or not on:return
	gone=true
	moved=false
	repeats+=1
	hide()
	life._record("light_miss")
	life.cue.emit("light_miss")

func return_light(life):
	if not gone or not on:return
	target=primary
	if not moved:
		# A short sideways hop repeats the joke if the hand stays still.
		# Keep the sparkle reachable from the cat's current stance.
		var here:Vector2=life._here()
		var base:=Vector2(primary.x,primary.z)-here
		var turn:float=[-.44,.48,-.27,.33][repeats%4]
		for theta in [turn,-turn,turn*.49,0.]:
			var next:=here+base.normalized().rotated(theta)*.963
			if next.abs().x>EDGE.x or next.abs().y>EDGE.y:continue
			if not life.paths.clear_line(here,next,.125):continue
			target=Vector3(next.x,HEIGHT,next.y)
			break
	gone=false
	old_target=target
	global_position=target
	fade=.18
	mat.set_shader_parameter("fade",fade)
	bounce.light_energy=.16
	show()
	life._record("light_return")
	life.cue.emit("light_return")
	life.lure_at(target)

func tick(dt:float,_cam:Camera3D,life):
	if not on:return
	clock+=dt
	if waiting:
		if life.in_perch_sequence():
			if life.lookout.pending!="leave":abandon()
			return
		waiting=false
		if life.action!="idle":
			abandon()
			return
		_engage(life)
	if life.lure.light!=self:
		abandon()
		return
	if gone:return
	var v:=(target-old_target)/maxf(.0001,dt)
	motion=motion.lerp(Vector2(v.x,v.z),1.-exp(-dt*19.))
	old_target=target
	fade=move_toward(fade,1.,dt*7.6)
	mat.set_shader_parameter("fade",fade)
	bounce.light_energy=fade*(1.12+.071*sin(clock*7.3))
	if motion.length_squared()>.016:
		glow.rotation.y=lerp_angle(glow.rotation.y,-motion.angle(),1.-exp(-dt*26.))
	glow.scale.x=1.+minf(.42,motion.length()*.062)
	life.lure_at(target)
