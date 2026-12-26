extends SceneTree
# An uninterrupted pass through the apartment with real route planning,
# plant/foot contacts and automatic head focus. No root warps after frame 0.
var h
var f=0
var cat
var cam
var last=""
var center:Vector3
func _initialize():
	if "--qa" not in OS.get_cmdline_user_args():quit(2);return
	seed(1125)
	h=load("res://home.tscn").instantiate()
	root.add_child.call_deferred(h)
func _process(_d):
	if not h.is_node_ready():return false
	if f==0:
		h.set_process(false)
		h.hud.hide()
		h.hud.day_auto=false
		h.hud.set_coat(0 if "--tabby" in OS.get_cmdline_user_args() else 8)
		h.life.rng.seed=86
		cat=h.cat
		cam=h.cam
		h.life.state.hour=10.65
		h.room.set_day(10.65)
		h.life._place(Vector2(-1.66,.89))
		cat.rotation.y=2.005
		cam.goal_yaw=.20
		cam.yaw=.20
		cam.goal_distance=4.02
		cat.next_blink=3.84
		cat.pads.reset()
		h.life.command("point",Vector3(1.71,0,-.605))
		for i in 25:h._update(1./60.)
		center=cat.global_position+Vector3(0.,.758,.02)
	if f==132:h._request("call")
	if f==196:h._request("pet")
	if f==256:h._request("window")
	var t=f/30.
	h._update(1./30.)
	if h.life.action!=last:
		print(f," ",h.life.action," ",cat.global_position)
		last=h.life.action
	var yaw=.48+.314*smoothstep(.17,2.73,t)-.808*smoothstep(2.97,5.41,t)+.713*smoothstep(5.41,8.72,t)-1.33*smoothstep(8.81,11.46,t)
	var lift=.12+.11*smoothstep(2.,4.,t)-.133*smoothstep(4.56,6.54,t)+.194*smoothstep(7.78,10.68,t)
	var close=smoothstep(4.39,6.48,t)-smoothstep(7.29,8.97,t)
	var dist=4.02+.45*smoothstep(1.43,3.36,t)-2.22*close+.78*smoothstep(8.98,11.43,t)
	var body=cat.global_position+Vector3(0,.77-.304*cat.dive,.091)
	var target=body.lerp(cat.skull.global_position+Vector3(0.,-.067,.047),.844*close)
	center=center.lerp(target,.35)
	cam.global_position=center+Vector3(sin(yaw)*cos(lift),sin(lift),cos(yaw)*cos(lift))*dist
	cam.look_at(center)
	h.room.apply_camera(cam)
	cam.dof.dof_blur_far_distance=dist+.41
	cam.dof.dof_blur_amount=.095
	f+=1
	return f>341
