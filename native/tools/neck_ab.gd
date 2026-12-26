extends SceneTree
# Use with both the baseline and the working project. Same camera, pose
# inputs, and 30 Hz clock on each side. No save reads or writes.
var h
var frame=0
var version=""
var caption=Label.new()
func _initialize():
	if "--qa" not in OS.get_cmdline_user_args():
		quit(2)
		return
	seed(17)
	version=ProjectSettings.get_setting("application/config/version").left(3)
	h=load("res://home.tscn").instantiate()
	root.add_child.call_deferred(h)

func _process(_dt):
	if not h.is_node_ready():return false
	var cat=h.cat
	var cam=h.cam
	var t=frame/30.
	if frame==0:
		h.auto_test=true
		h.hud.hide()
		cat.rotation.y=0.
		cat.next_blink=5.21
		h.room.set_day(9.5)
		cat.daylight=h.room.day_fraction
		caption.text="  v"+version+"  "
		caption.add_theme_font_size_override("font_size",25)
		caption.add_theme_color_override("font_color",Color("fff7e6"))
		var bg=StyleBoxFlat.new()
		bg.bg_color=Color("152c26e6")
		bg.set_corner_radius_all(16)
		bg.content_margin_top=4
		bg.content_margin_bottom=5
		caption.add_theme_stylebox_override("normal",bg)
		root.add_child(caption)
		caption.position=Vector2(root.get_visible_rect().size.x*.5-403.,32.)
		for i in 44:cat.pose("sit",0.,0.,0.,1./60.)
		print("Model ",version," viewport ",root.get_visible_rect())
	var look=.73*smoothstep(.91,1.87,t)-1.16*smoothstep(2.31,3.36,t)+.42*smoothstep(3.87,4.65,t)
	var action="sit" if t<4.9 else "lean"
	cat.pose(action,t if t<4.9 else t-4.9,0.,look,1./30.)
	if version=="0.4":h.details.sync(action,1./30.)
	var a=1.37-.72*smoothstep(3.82,6.83,t)
	var d=2.22+.68*smoothstep(3.71,6.24,t)
	var target=Vector3(0.,1.14,.59).lerp(Vector3(0.,1.04,.45),smoothstep(3.89,6.4,t))
	cam.global_position=target+Vector3(sin(a),-.038+.14*smoothstep(3.95,6.75,t),cos(a))*d
	cam.look_at(target)
	cam.dof.dof_blur_far_distance=d+.33
	cam.dof.dof_blur_amount=.084
	h.room.set_contact(cat)
	h.room.apply_camera(cam)
	frame+=1
	return frame>228
