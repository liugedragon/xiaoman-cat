extends SceneTree
# Native movie capture. Run with --fixed-fps 30. The same camera and
# event sequence also run in the 0.5 project snapshot.
var h
var f=0
var angle=1.11
var previous=""
var caption=Label.new()
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():quit(2);return
	seed(121)
	h=load("res://home.tscn").instantiate()
	root.add_child.call_deferred(h)

func setup():
	h.set_process(false)
	h.hud.set_coat(8)
	h.hud.hide()
	h.hud.day_auto=false
	h.life.state.hour=18.55
	h.life._place(Vector2(-1.13,-.14))
	h.room.set_day(18.55)
	h.cat.rotation.y=angle
	h.cat.next_blink=4.45
	h.life.rng.seed=63
	h.cam.yaw=angle
	h.cam.goal_yaw=angle
	h.cam.goal_distance=4.
	h.cam.goal_elevation=.036
	h.life.command("point",Vector3(1.35,0,1.1))
	for j in 16:h._update(1./60.)
	caption.text="  v"+ProjectSettings.get_setting("application/config/version").left(3)+"  "
	caption.add_theme_font_size_override("font_size",23)
	caption.add_theme_color_override("font_color",Color("fffaf1"))
	var bg=StyleBoxFlat.new()
	bg.bg_color=Color("182d27df")
	bg.set_corner_radius_all(17)
	bg.content_margin_bottom=4
	bg.content_margin_top=4
	caption.add_theme_stylebox_override("normal",bg)
	root.add_child(caption)
	caption.position=Vector2(root.get_visible_rect().size.x*.5-406,29)

func _process(_delta):
	if not h.is_node_ready():return false
	if f==0:setup()
	if f==36 or f==179:h._request("hiss")
	if f==140:h.life._switch("sit",6.)
	if f==239:h.life.command("head")
	var t=f/30.
	var cam=h.cam
	h._update(1./30.)
	var pan=1.335-.99*smoothstep(.06,1.38,t)-.298*smoothstep(1.54,2.87,t)+.875*smoothstep(3.31,5.03,t)-.78*smoothstep(5.14,6.32,t)+.34*smoothstep(7.46,9.5,t)
	var el=.097-.101*smoothstep(.15,1.66,t)+.106*smoothstep(3.42,5.,t)
	var close=smoothstep(5.32,6.42,t)-smoothstep(7.63,8.84,t)
	var d=4.88-1.13*smoothstep(.04,1.26,t)-1.15*close+.286*smoothstep(3.22,4.35,t)
	var center=h.cat.to_global(Vector3(0,.764+close*.249,.05+.176*smoothstep(.05,1.22,t)+.187*close))
	cam.global_position=center+Vector3(sin(pan+angle)*cos(el),sin(el),cos(pan+angle)*cos(el))*d
	cam.look_at(center)
	h.room.apply_camera(cam)
	cam.dof.dof_blur_amount=.085
	cam.dof.dof_blur_far_distance=d+.51
	if previous!=h.life.action:
		print(f," ",h.life.action)
		previous=h.life.action
	f+=1
	return f>319
