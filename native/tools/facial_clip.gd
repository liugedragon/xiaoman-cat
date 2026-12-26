extends SceneTree
## A fixed-rate performance reel of the actual game controller. Poses are
## triggered explicitly and the camera stays on the face to show deformation.
var h
var cat
var camera
var frame:=0
var rate:=30.
var center:=Vector3.ZERO
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():quit(1);return
	seed(3)
	h=load("res://home.tscn").instantiate()
	root.add_child.call_deferred(h)
func _process(_dt):
	if not h.is_node_ready():return false
	if frame==0:
		h.auto_test=true
		cat=h.cat
		camera=h.cam
		h.hud.hide()
		h.hud.set_coat(8 if "--tom" in OS.get_cmdline_user_args() else 0)
		h.room.set_day(10.)
		cat.next_blink=.63
		cat.rotation.y=0.
		cat.timer=.0
		center=cat.skull.global_position+Vector3(.0,-.02,.147)
	var t:=float(frame)/rate
	var index:=0
	var starts:=[0.,.85,1.93,3.63,5.11,6.38]
	for j in starts.size():
		if t>=starts[j]:index=j
	var key:String=["sit","alert","smell","lean","groom","hiss"][index]
	var age:float=t-starts[index]
	var look:float=.17*sin(age*3.18) if key=="alert" else .0
	for i in 2:
		cat.pose(key,age+i*.5/rate,0.,look,.5/rate)
		h.details.sync(key,.5/rate)
	h.room.tick(1./rate)
	h.room.set_contact(cat)
	var aim:Vector3=cat.skull.global_position+cat.skull.global_basis*Vector3(0.,-.039,.154)
	center=center.lerp(aim,.33)
	var angle:=.084+.76*smoothstep(.66,2.63,t)-.99*smoothstep(3.16,5.47,t)+.293*smoothstep(5.63,7.17,t)
	var alt:=.03-.19*smoothstep(1.87,2.76,t)+.33*smoothstep(3.17,4.24,t)-.29*smoothstep(5.77,6.86,t)
	var radius:=1.43+.28*smoothstep(4.76,5.54,t)+.087*smoothstep(6.38,7.23,t)
	camera.global_position=center+Vector3(sin(angle),alt,cos(angle))*radius
	camera.global_position.y=maxf(.16,camera.global_position.y)
	camera.look_at(center)
	camera.dof.dof_blur_far_distance=radius+.41
	h.room.apply_camera(camera)
	if frame%20==0:print("Pose ",key," ",frame)
	frame+=1
	return frame>245
