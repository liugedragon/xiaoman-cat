extends SceneTree
var h
var frame=0
var fps=60
func _initialize():
	if "--qa" not in OS.get_cmdline_user_args():quit(1);return
	h=load("res://home.tscn").instantiate()
	root.add_child.call_deferred(h)
func _process(_dt):
	if not h.is_node_ready():return false
	var t=frame/float(fps)
	if frame==0:
		h.set_process(false)
		h.hud.hide()
		h.cam.film=true
		h.cam.goal_yaw=.105
		h.cam.goal_distance=3.36
		h.cam.goal_elevation=.093
		h.cam.tick(1.,h.life,h.cat,h.room,false)
		h.cam.slide.y=.075
		h.cat.next_blink=7.5
		h.life.rng.seed=537
	if frame==42:h.life.command("head")
	if frame==85:h.life.command("head")
	if frame==298:h.life.command("head")
	if frame==352:h.life.command("call")
	h.cam.goal_yaw=.105-.79*smoothstep(1.24,3.86,t)+.79*smoothstep(3.96,6.29,t)
	h.cam.goal_distance=3.36-.89*smoothstep(.39,1.55,t)+.53*smoothstep(4.66,6.,t)
	h._update(1./fps)
	if frame%30==0:print(frame," ",h.life.action," cycle ",h.cat.note.cycle," lock ",h.cat.note.hold)
	frame+=1
	return frame>411
