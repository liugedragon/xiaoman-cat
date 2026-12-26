extends SceneTree
# Reproducible single-shot playthrough. Use --fixed-fps 30 and -- --qa.
var h
var frame=0
const FPS=30
var stage=0
var style=7
func _initialize():
	var flags=OS.get_cmdline_user_args()
	if "--qa" not in flags:quit(1);return
	if "--fitted" in flags:style=6
	seed(17)
	h=load("res://home.tscn").instantiate()
	root.add_child.call_deferred(h)
func _process(_dt):
	if not h.is_node_ready():return false
	var t=frame/float(FPS)
	if frame==0:
		h.set_process(false)
		h.hud.hide()
		h.hud.day_auto=false
		h.hud.set_coat(style)
		h.cam.goal_yaw=.43
		h.cam.goal_distance=3.63
		h.cam.goal_elevation=.105
		h.cam.tick(1.,h.life,h.cat,h.room,false)
		h.cat.next_blink=5.6
		h.life.rng.seed=537
	if stage==0:
		h.cam.goal_yaw=.43-.93*smoothstep(.25,4.13,t)
		h.cam.goal_distance=3.63-.55*smoothstep(.49,1.22,t)+1.76*smoothstep(3.62,4.97,t)
		if frame==29 or frame==47 or frame==103:h.life.command("head")
		if frame==150:
			h.cam.reset_cam()
			h._request("window")
			stage=1
	elif stage==1 and h.life.action=="bird_watch" and h.life.age>1.75:
		h._request("rain")
		stage=2
	elif stage==2 and h.life.action=="bird_watch" and h.life.age>3.46:
		h._request("knead")
		stage=3
	elif stage==3 and h.life.action=="knead" and h.life.age>2.36:
		stage=4
	h._update(1./FPS)
	if frame%15==0:print(frame," ",h.life.action," ",snappedf(h.life.age,.01)," stage ",stage)
	frame+=1
	return frame>990 or stage==4
