extends SceneTree
## Time-based, uncut QA take from the current 3D scene. Click via raycasts.
var h
var f=0
var last_action=""
var stamp=0
var state="ready"
var point=Vector2.ZERO
var hits=[]
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():
		quit(1)
		return
	seed(114)
	h=load("res://home.tscn").instantiate()
	root.add_child.call_deferred(h)
func face(local:Vector3):
	return h.cam.unproject_position(h.cat.skull.to_global(local))
func press_pixel(p:Vector2):
	var info=h.cat.note.pick(h.cam,p)
	print("Clicked ",info.get("zone","miss")," ",p)
	hits.append(info.get("zone","miss"))
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.position=p
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		h._unhandled_input(e)
func _process(_delta):
	if not h.is_node_ready():return false
	var t=f/30.
	var cam=h.cam
	if f==0:
		h.set_process(false)
		h.hud.hide()
		h.hud.day_auto=false
		h.hud.set_coat(8)
		cam.yaw=0.
		cam.goal_yaw=0.
		cam.goal_distance=2.18
		cam.goal_elevation=.033
		h.cat.rotation.y=0.
		h.cat.next_blink=8.
		h.life.rng.seed=181
		for i in 42:h._update(1./60.)
	if f==35:h._request("hiss")
	if f==111:h._request("sticker")
	if f>=111 and f<128:h.cat.note.preview(cam,face(Vector3(.007,-.113,.289)))
	if f==128:press_pixel(face(Vector3(.007,-.113,.289)))
	if f==174:h._request("peel")
	if f>=190 and f<207:h.cat.note.preview(cam,face(Vector3(.016,.118,.204)))
	if f==207:press_pixel(face(Vector3(.016,.118,.204)))
	if f==222:h._request("loop_paper")
	if f==284:h._request("loop_paper")
	if f==317:h._request("peel")
	if f>=332 and f<349:
		point=cam.unproject_position(h.cat.to_global(h.cat.front_paws[1]+Vector3(0,.003,.055)))
		h.cat.note.preview(cam,point)
	if f==349:press_pixel(point)
	if f==421:h._request("end_paper")
	if f==465:
		h._request("light")
		h.spot.aim(cam,cam.unproject_position(h.cat.global_position+Vector3(.56,.012,.778)),h.life)
	if f==623 and h.spot.on:h._request("light")
	if f<465:
		cam.goal_distance=2.18+1.83*smoothstep(2.8,4.25,t)-1.19*smoothstep(6.6,8.,t)+1.71*smoothstep(9.11,11.,t)+.35*smoothstep(13.1,15.,t)
		cam.goal_yaw=-.5*smoothstep(1.8,3.86,t)+.77*smoothstep(4.25,6.5,t)+.47*smoothstep(8.,10.,t)
		cam.goal_elevation=.033+.175*smoothstep(2.44,4.32,t)+.243*smoothstep(10.4,14.9,t)
	h._update(1./30.)
	if last_action!=h.life.action:
		print(f," ",h.life.action," ",h.life.title)
		last_action=h.life.action
	f+=1
	if f==652:print("Clicked zones ",hits," light ",h.life.state.moments.get("light_miss",0))
	return f>=652
