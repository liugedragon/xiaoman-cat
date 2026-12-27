extends Node3D
const Feline=preload("res://actors/feline.gd")
const Habitat=preload("res://interior/apartment.gd")
const Props=preload("res://props/objects.gd")
const Life=preload("res://systems/life.gd")
const Lens=preload("res://systems/lens.gd")
const Controls=preload("res://ui/hud.gd")
const Sound=preload("res://fx/foley.gd")
var cat=Feline.new()
var room=Habitat.new()
var props=Props.new()
var life=Life.new()
var cam=Lens.new()
var hud=Controls.new()
var sound=Sound.new()
var breathing=AudioStreamPlayer.new()
var details=preload("res://actors/details.gd").new()
var frozen=false
var showing=false
var travel=0.
var walking=0.
var taking=false
var start_button=0
var teaser=preload("res://props/teaser.gd").new()
var spot=preload("res://props/sunspot.gd").new()
var held_ball=false
var throw_velocity=Vector2.ZERO
var ball_at=Vector2.ZERO
var grab_age=0.
var ball_speed_decay=0.
var update_sky=0.
var qa=OS.get_cmdline_user_args().has("--qa")
var auto_test=false
var paper_clock=0.
const ALBUM="user://Photos"

func _ready():
	Engine.max_fps=120
	Input.use_accumulated_input=false
	get_window().min_size=Vector2i(960,600)
	for item in [room,cat,props,sound,cam,life,teaser,spot,hud]:
		add_child(item)
	breathing.stream=preload("res://fx/soft_purr.res")
	breathing.volume_db=-80.
	add_child(breathing)
	props.items["perch"]=room.perch
	props.items["bird"]=room.bird
	life.setup(cat,props.items)
	details.setup(cat)
	room.bird_chirp.connect(func():_cue("bird"))
	life.cue.connect(_cue)
	hud.setup(life)
	cat.touch.discovered.connect(hud.note_event)
	hud.request.connect(_request)
	room.set_day(life.state.hour)
	room.set_rain(life.state.get("rain",false))
	_request("volume")
	cam.tick(1.,life,cat,room,false)
	_request("quality")
	if qa and OS.get_cmdline_user_args().has("--review"):
		auto_test=true
		_review.call_deferred()

func _cue(key):
	if key=="light_miss":
		hud.note_event("light_miss")
		return
	if key=="light_return":return
	if key=="invite_bird":
		room.call_bird()
		return
	if key=="land" and life.action=="jump_up":hud.note_event("land_up")
	if key=="chirrup":hud.note_event("chirrup")
	if key=="catch_lure":
		teaser.held=.12
		hud.note_event(key)
	if key=="ball" and life.action=="pounce" and life.completed:
		hud.note_event("pounce")
	props.react(key)
	if life.state.music and not auto_test:sound.react(key)

func _process(dt):
	if auto_test:return
	if held_ball and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):ball_release()
	if cat.touch.captured and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):end_touch(false)
	_update(minf(dt,.12))

func _update(dt):
	if not frozen and not showing and not taking:
		if hud.day_auto:
			life.state.hour+=dt/75.
			if life.state.hour>=24.:
				life.state.hour-=24.
				life.state.days+=1
		cat.daylight=room.day_fraction
		if held_ball:
			grab_age+=dt
			ball_speed_decay+=dt
			if ball_speed_decay>.06:throw_velocity*=exp(-dt*10.)
			life.ball_up=0.
			life.ball_speed=Vector2.ZERO
			life.until=life.age+1.13
			life.facing=life._angle(life._at("ball")-life._here())
		room.tick(dt)
		teaser.tick(dt,cam,life)
		if spot.on:spot.tick(dt,cam,life)
		life.dragging_ball=held_ball
		cat.touch.tick(life,cam,dt)
		life.tick(dt,cam.yaw)
		details.sync(life.action,dt)
		if held_ball:props.items.ball.position.y=.184
		props.tick(dt,life,cat)
		var foot=floor(cat.walk_cycle/PI)
		if foot!=walking and life.speed>.22:
			_cue("step")
		walking=foot
		update_sky+=dt
		if update_sky>.32:
			room.set_day(life.state.hour)
			update_sky=0.
	var rumble=cat.touch.purr if not frozen and not showing and life.state.music and not auto_test else 0.
	if rumble>.006:
		if not breathing.playing:breathing.play()
		breathing.volume_db=linear_to_db(.251*rumble)
	elif breathing.playing:breathing.stop()
	room.set_contact(cat)
	# Let a still cursor stay at a catchable world point instead of leading
	# the cat forward forever as the camera follows.
	if (not spot.on and (not teaser.on or not teaser.screen_drive)) or life.in_perch_sequence() or showing:
		cam.tick(dt,life,cat,room,showing)
	if teaser.on:teaser.align_pointer(cam,life)
	hud.contact.update_contact(cat,cam,dt,hud.visible and not cam.film and not showing and not frozen)
	if hud.placing and not auto_test:
		paper_clock+=dt
		if paper_clock>=.018:
			paper_clock=0.
			preview_paper(get_viewport().get_mouse_position())

func preview_paper(pos):
	if not hud.placing:return {}
	var hit={}
	if not showing and start_button==0 and not taking and get_viewport().gui_get_hovered_control()==null:
		hit=cat.note.preview(cam,pos)
	else:cat.note.hide_preview()
	hud.update_paper(hit.get("label",""))
	return hit

func paper_mode(on:bool):
	if held_ball:ball_release()
	if teaser.on:toggle_feather(false)
	start_button=0
	cat.note.hide_preview()
	hud.placement(on)
	if not on:hud.update_paper("")

func stick_here(pos:Vector2)->bool:
	var hit=cat.note.pick(cam,pos)
	if hit.is_empty():
		hud.toast("瞄准猫咪的毛，拖动画面可以转到另一侧。",1.35)
		return false
	if frozen:_request("pause")
	var attached=life.place_sticker(hit)
	hud.update_paper("")
	return attached

func toggle_light():
	if spot.on:
		spot.stop(life)
	else:
		if frozen:_request("pause")
		spot.start(cam,get_viewport().get_mouse_position(),life)
		hud.toast("在地毯上移动光斑，停一停，看看它抓到了什么。",2.1)
	hud.sparkle.add_theme_stylebox_override("normal",hud._style(hud.TINT if spot.on else Color.TRANSPARENT,12,10,6))

func toggle_feather(lock:bool):
	if cat.touch.captured:end_touch(false)
	if spot.on:toggle_light()
	if hud.placing:paper_mode(false)
	if teaser.on:
		teaser.stop(life)
		hud.teaser.add_theme_stylebox_override("normal",hud._style(Color.TRANSPARENT,12,10,6))
	else:
		if frozen:_request("pause")
		if held_ball:ball_release()
		teaser.activate(cam,get_viewport().get_mouse_position(),life,lock)
		hud.teaser.add_theme_stylebox_override("normal",hud._style(hud.TINT,12,10,6))
		hud.toast("在地毯上移动鼠标，停一下，等它扑过来。",1.9)

func _request(key):
	if cat.touch.captured:end_touch(false)
	if held_ball:ball_release()
	if hud.placing and key not in ["sticker","loop_paper","peel","end_paper","pause","lens","time","rain","volume"]:paper_mode(false)
	if spot.on and key not in ["light","pause","shot","rain","time","volume"]:toggle_light()
	if teaser.on and key not in ["teaser","pause","shot","rain","time","volume"]:toggle_feather(false)
	match key:
		"sticker":paper_mode(not hud.placing)
		"loop_paper":
			if not life.toggle_sticker_loop():hud.toast("先在猫身上贴一张纸片。",1.2)
			hud.update_paper("")
		"peel":
			life.remove_sticker()
			hud.update_paper("")
		"end_paper":
			life.remove_sticker()
			paper_mode(false)
		"opened":showing=true
		"light":toggle_light()
		"teaser":toggle_feather(true)
		"rain":
			life.state.rain=not life.state.get("rain",false)
			room.set_rain(life.state.rain)
			_request("volume")
			hud.refresh()
			hud.toast("雨落在窗上。" if life.state.rain else "窗外放晴了。",1.6)
		"volume":
			sound.set_rain(life.state.get("rain",false) and life.state.music and not auto_test)
		"closed":showing=false
		"exit":
			life.save_game()
			get_tree().quit()
		"fullscreen":
			var win=get_window()
			win.mode=Window.MODE_WINDOWED if win.mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN] else Window.MODE_FULLSCREEN
		"quality":
			cat.fur.visible=life.state.quality>0
			get_viewport().use_taa=life.state.quality>0
			get_viewport().msaa_3d=Viewport.MSAA_DISABLED if life.state.quality>0 else Viewport.MSAA_2X
		"time":room.set_day(life.state.hour)
		"camera":
			cam.film=not cam.film
			hud.visible=true
			hud.set_film(cam.film)
		"lens":cam.reset_cam()
		"aperture":
			cam.aperture=not cam.aperture
			hud.toast("浅景深" if cam.aperture else "清晰背景",1.2)
		"shot":capture()
		"album":
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ALBUM))
			OS.shell_open(ProjectSettings.globalize_path(ALBUM))
		"pause":
			frozen=not frozen
			hud.paused=frozen
			hud.refresh()
			hud.toast("时间暂停，仍然可以调整镜头。" if frozen else "继续陪伴",1.4)
		_:
			if frozen:_request("pause")
			life.command(key)
	
func capture():
	if taking:return
	taking=true
	var visible_before=hud.visible
	hud.hide()
	await RenderingServer.frame_post_draw
	var path="E:/cat/native/checks" if qa else ProjectSettings.globalize_path(ALBUM)
	DirAccess.make_dir_recursive_absolute(path)
	var file=Time.get_datetime_string_from_system().replace(":","-")+"-"+str(Time.get_ticks_msec())+".png"
	var err=get_viewport().get_texture().get_image().save_png(path.path_join(file))
	hud.visible=visible_before
	hud.toast("照片已存入相册。   设置  /  照片目录" if err==OK else "照片保存失败，请检查磁盘空间。")
	taking=false

func ball_press(pos):
	if showing or frozen or cam.film or cam.is_position_behind(props.items.ball.global_position):return false
	var center=props.items.ball.global_position
	var radius=cam.unproject_position(center+cam.global_basis.x*.153).distance_to(cam.unproject_position(center))
	if pos.distance_to(cam.unproject_position(center))>max(18.,radius):return false
	if Geometry3D.segment_intersects_sphere(cam.global_position,center,cat.skull.global_position,.315).size()>0:return false
	if life.in_perch_sequence() or life.paths.inside_box(life._here()):return false
	grab_age=0.
	throw_velocity=Vector2.ZERO
	ball_at=life._at("ball")
	life.ball_speed=Vector2.ZERO
	life.ball_up=0.
	life.route.clear()
	life.resume_key=""
	cat.sticker=""
	life._switch("stalk",2.,"毛线球在动。看看它会往哪跑。")
	return true

func ball_drag(pos):
	var hit=Plane(Vector3.UP,.18).intersects_ray(cam.project_ray_origin(pos),cam.project_ray_normal(pos))
	if hit==null:return
	var next=Vector2(hit.x,hit.z)
	if not life.paths.is_clear(next,.157):return
	var delta=next-ball_at
	throw_velocity=throw_velocity.lerp((delta/maxf(.013,ball_speed_decay)).limit_length(5.4),.58)
	ball_speed_decay=0.
	var ball=props.items.ball
	ball.position=Vector3(next.x,.184,next.y)
	ball.rotation.x+=delta.y/.122
	ball.rotation.z-=delta.x/.122
	ball_at=next

func ball_release():
	if not held_ball:return
	held_ball=false
	life.ball_speed=throw_velocity
	life.ball_up=.29
	if life.action=="stalk":
		life.until=life.age+clampf(.41+throw_velocity.length()*.22,.43,1.57)
		_cue("ball")
		if grab_age<.20 and travel<5:life.command("play")

func click_world(mouse):
	var origin=cam.project_ray_origin(mouse)
	var ray=cam.project_ray_normal(mouse)
	var floor_point=Plane(Vector3.UP,0).intersects_ray(origin,ray)
	var near=1e5
	var key=""
	for p in [cat.skull.global_position,cat.global_position+Vector3(0,.65,.07),cat.global_position+Vector3(0,.26,0)]:
		var hit=Geometry3D.segment_intersects_sphere(origin,origin+ray*18.,p,.394)
		if hit.size()>0 and origin.distance_to(hit[0])<near:near=origin.distance_to(hit[0]);key="pet"
	for k in props.items:
		if k=="perch":
			var to_frame=room.perch.global_transform.affine_inverse()
			var deck=AABB(Vector3(-.956,-1.10,-.94),Vector3(1.91,1.10,1.88))
			var hit_point=deck.intersects_segment(to_frame*origin,to_frame*(origin+ray*18.))
			if hit_point!=null and hit_point.distance_to(to_frame*origin)<near:
				near=hit_point.distance_to(to_frame*origin)
				key="window"
			continue
		if k=="bird" and not room.bird.is_visible_in_tree():continue
		var radius={"box":.78,"litter":.65,"bed":.87,"ball":.208,"bird":.34}.get(k,.348)
		var pos=props.items[k].global_position+Vector3.UP*(.39 if k=="box" else (.0 if k=="ball" else .114))
		var hit=Geometry3D.segment_intersects_sphere(origin,origin+ray*18.,pos,radius)
		if hit.size()>0 and origin.distance_to(hit[0])<near:
			near=origin.distance_to(hit[0])
			key={"food":"feed","litter":"sand","bed":"rest","ball":"play","bird":"window"}.get(k,k)
	if not key.is_empty():
		_request(key)
	elif floor_point!=null:
		if frozen:_request("pause")
		life.command("point",floor_point)

func _input(e):
	if not auto_test and cat.touch.captured:
		if e is InputEventMouseMotion:
			cat.touch.move_pointer(e.position)
			get_viewport().set_input_as_handled()
			return
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and not e.pressed:
			end_touch(true)
			get_viewport().set_input_as_handled()
			return
		if (e is InputEventMouseButton or e is InputEventKey) and e.pressed:end_touch(false)
	if not auto_test and spot.on and e is InputEventMouseMotion:
		spot.aim(cam,e.position,life)
	if not auto_test and teaser.on and e is InputEventMouseMotion:
		teaser.aim(cam,e.position,life)
	if not auto_test and teaser.on and not teaser.pinned and e is InputEventKey and e.keycode==KEY_T and not e.pressed:
		toggle_feather(false)

func _unhandled_input(e):
	if taking or auto_test:return
	if e is InputEventKey and e.keycode==KEY_T and not e.echo and not showing and not cam.film:
		if (e.pressed and not teaser.on) or (not e.pressed and teaser.on and not teaser.pinned):toggle_feather(false)
		return
	if e is InputEventKey and e.pressed and not e.echo:
		ball_release()
		if e.keycode==KEY_ESCAPE:
			if spot.on:
				toggle_light()
				return
			if hud.placing:
				paper_mode(false)
				return
			if teaser.on:
				toggle_feather(false)
				return
			if showing:hud.close()
			elif not hud.visible:hud.show()
			elif cam.film:_request("camera")
			else:hud.open_page("settings")
			return
		if e.keycode==KEY_F11:_request("fullscreen")
		if showing:return
		if not cam.film:
			if e.keycode==KEY_Q:_request("light")
			if e.keycode==KEY_B:_request("sticker")
			if e.keycode==KEY_G:_request("hiss")
			if e.keycode==KEY_L:_request("loop_paper")
			if e.keycode==KEY_X:_request("peel")
		if e.keycode==KEY_W:_request("window")
		if e.keycode==KEY_K:_request("knead")
		if e.keycode==KEY_Y:_request("rain")
		if e.keycode==KEY_H:hud.visible=not hud.visible
		if e.keycode==KEY_F:_request("camera")
		if e.keycode==KEY_P:capture()
		if e.keycode==KEY_SPACE:_request("pause")
		if e.keycode==KEY_R:_request("lens")
		if e.keycode in [KEY_TAB,KEY_J]:
			hud.show()
			if cam.film:_request("camera")
			hud.open_page("profile" if e.keycode==KEY_TAB else "book")
		if e.keycode>=KEY_0 and e.keycode<=KEY_9:_request(Controls.DOCK[(e.keycode-KEY_0+9)%10])
	if teaser.on and e is InputEventMouseMotion:return
	if e is InputEventMouseButton:
		if spot.on and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			if e.pressed:toggle_light()
			return
		if teaser.on and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			if e.pressed:toggle_feather(false)
			return
		if e.pressed:
			if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				cam.zoom(-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
			else:
				start_button=e.button_index
				travel=0.
				if start_button==MOUSE_BUTTON_LEFT and not hud.placing:
					held_ball=ball_press(e.position)
					if not held_ball and not frozen and not showing and not cam.film and not e.shift_pressed:
						if cat.touch.press(life,cam,e.position):start_button=0
		elif e.button_index==start_button:
			start_button=0
			if held_ball:
				ball_release()
				return
			if hud.placing and travel<6:
				if e.button_index==MOUSE_BUTTON_RIGHT:paper_mode(false)
				elif e.button_index==MOUSE_BUTTON_LEFT:stick_here(e.position)
				return
			if travel<6 and e.button_index==MOUSE_BUTTON_LEFT:
				if showing:hud.close()
				elif not cam.film:click_world(e.position)
	if e is InputEventMouseMotion and start_button in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT] and e.button_mask:
		travel+=e.relative.length()
		if held_ball:ball_drag(e.position)
		else:cam.drag(e.relative,start_button==MOUSE_BUTTON_RIGHT)
	elif e is InputEventMouseMotion and not e.button_mask and not (showing or frozen or cam.film or hud.placing or spot.on):
		cat.touch.approach(life,cam,e.position)

func end_touch(allow_tap):
	cat.touch.finish(life,allow_tap)
	start_button=0

func _notification(what):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if is_instance_valid(cat) and cat.touch.captured:end_touch(false)
		if is_instance_valid(spot) and spot.on:toggle_light()
		if is_instance_valid(teaser) and teaser.on:toggle_feather(false)
		if is_instance_valid(hud) and hud.placing:cat.note.hide_preview()
		ball_release()
		Engine.max_fps=18 if not auto_test else 75
		start_button=0
	if what==NOTIFICATION_WM_WINDOW_FOCUS_IN:Engine.max_fps=120

func _review():
	var suite=load("res://systems/review.gd").new()
	await suite.run(self)
	get_tree().quit()
