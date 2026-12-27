extends SceneTree
# Film a native run. Only commands, time of day and the camera are directed.
var h
var frame=0
var watch=0
var state=0
var previous=""
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():quit(1);return
	seed(729)
	h=load("res://home.tscn").instantiate()
	root.add_child.call_deferred(h)

func _process(_dt):
	if not h.is_node_ready():return false
	if frame==0:
		h.set_process(false)
		h.hud.hide()
		h.hud.day_auto=false
		h.life.rng.seed=563
		h.life.state.hour=15.6
		h.room.set_day(15.6)
		h.hud.set_coat(0)
		h.cam.goal_elevation=.135
		h.cam.goal_yaw=.702
		h.cam.goal_distance=3.84
		h.cat.next_blink=.75
		for i in 31:h._update(1./60.)
	if frame==30:
		h.cam.reset_cam()
		h._request("window")
	if h.life.action=="bird_watch":
		if state==0:
			state=1
			watch=frame
		var t=(frame-watch)/30.
		if state==1 and t>1.64:
			h._request("rain")
			state=2
		if state==2 and t>3.62:
			h._request("rain")
			state=3
		if t>3.62:
			h.life.state.hour=15.6+6.15*smoothstep(3.62,6.17,t)
			h.room.set_day(h.life.state.hour)
		if state==3 and t>6.84:
			h._request("window")
			state=4
	if state==4 and h.life.action=="idle":
		h._request("call")
		state=5
		watch=frame
	if state==5:
		var p=smoothstep(.1,1.91,(frame-watch)/30.)
		h.cam.goal_distance=4.9-1.78*p
		h.cam.goal_yaw=.29+.37*p
	h._update(1./30.)
	if previous!=h.life.action:
		previous=h.life.action
		print(frame," ",previous," hour ",h.life.state.hour)
	frame+=1
	return frame>677 or (state==5 and frame-watch>76)
