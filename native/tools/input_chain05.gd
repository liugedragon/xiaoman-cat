extends SceneTree
var h
var bad=[]
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():quit(1);return
	run.call_deferred()
func test(ok,label):
	if not ok:bad.append(label)
	print("PASS " if ok else "FAIL ",label)
func time(n):
	for i in n:h._update(1./60.)
func key(k,down=true):
	var e=InputEventKey.new()
	e.pressed=down
	e.keycode=k
	e.physical_keycode=k
	root.push_input(e,true)
func motion(p):
	var e=InputEventMouseMotion.new()
	e.position=p
	e.global_position=p
	root.push_input(e,true)
func click(p,button=MOUSE_BUTTON_LEFT):
	motion(p)
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.position=p
		e.global_position=p
		e.pressed=down
		e.button_index=button
		root.push_input(e,true)
func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.set_process(false)
	h.hud.set_coat(8)
	h.cam.yaw=0.
	h.cam.goal_yaw=0.
	h.cat.rotation.y=0.
	time(52)
	for i in 6:await process_frame
	var p=h.hud.sticker_btn.get_global_rect().get_center()
	print("HUD at ",p)
	click(p)
	test(h.hud.placing,"pointer on free placement tool")
	var nose=h.cam.unproject_position(h.cat.skull.to_global(Vector3(.004,-.119,.296)))
	motion(nose)
	h.preview_paper(nose)
	test(h.cat.note.ghost.visible,"ghost on moving muzzle")
	click(nose)
	test(h.life.action=="paper_sneeze" and h.cat.note.custom.visible,"mouse press and release on nose")
	key(KEY_L)
	test(h.cat.note.hold,"loop")
	time(32)
	key(KEY_X)
	test(not h.life.paper.active,"peel")
	click(nose,MOUSE_BUTTON_RIGHT)
	test(not h.hud.placing,"right-click ends placement")
	key(KEY_G)
	time(23)
	test(h.life.action=="hiss" and h.cat.hiss_open>.71,"hiss")
	time(145)
	key(KEY_T)
	p=h.cam.unproject_position(Vector3(.5,.133,.83))
	motion(p)
	time(1)
	test(h.teaser.on and h.cam.unproject_position(h.teaser.pivot.global_position).distance_to(p)<1.,"feather follows event")
	for i in 365:
		time(1)
		if h.life.state.moments.get("catch_lure",0)>0:break
	test(h.life.state.moments.get("catch_lure",0)>0,"catch stationary toy")
	key(KEY_T,false)
	test(not h.teaser.on,"feather release")
	key(KEY_Q)
	time(2)
	test(h.spot.on and not h.teaser.on,"light mode")
	key(KEY_B)
	test(h.hud.placing and not h.spot.on,"switch to paper")
	key(KEY_ESCAPE)
	test(not h.hud.placing,"escape exits mode")
	print("Failed ",bad)
	quit(0 if bad.is_empty() else 1)
