extends SceneTree
var h
var faults=[]
var shots=false
var tag=""
var points=[]
func _initialize():
	var flags=OS.get_cmdline_user_args()
	if not "--qa" in flags:quit(1);return
	shots="--views" in flags
	tag=flags[-1]
	seed(2028)
	run.call_deferred()
func check(ok,topic):
	if not ok:faults.append(topic)
	print("PASS " if ok else "FAIL ",topic)
func step(n):
	for i in n:h._update(1./60.)
func button(down,pos):
	var e=InputEventMouseButton.new()
	e.position=pos
	e.global_position=pos
	e.pressed=down
	e.button_index=MOUSE_BUTTON_LEFT
	root.push_input(e,true)
func move(p):
	var e=InputEventMouseMotion.new()
	e.position=p
	e.global_position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)
func head_pos(local):
	return h.cam.unproject_position(h.cat.skull.to_global(local))
func snap(label):
	if not shots:return
	for i in 8:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("E:/cat/native/checks/v08/"+tag+"_"+label+".png")
func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.set_process(false)
	h.hud.day_auto=false
	h.cat.next_blink=12.
	step(52)
	for j in 4:await process_frame
	await snap("home")
	h.hud.open_page("profile")
	step(29)
	await snap("profile")
	h.hud.set_coat(8)
	h.hud.close()
	step(38)
	await snap("tom")
	var yaw=h.cam.goal_yaw
	var pos=head_pos(Vector3(.144,-.066,.174))
	button(true,pos)
	check(h.cat.touch.captured,"cat surface captured")
	for i in 75:
		pos=head_pos(Vector3(.162+.04*cos(i*.14),-.063+.046*sin(i*.145),.162))
		move(pos)
		step(1)
	print("hold ",h.life.action," ",h.cat.touch.zone," ",h.cat.touch.pressure," ",h.cat.touch.purr," ",h.life.state.journal)
	check(h.life.action=="lean" and h.cat.touch.started and h.cat.touch.cheek>.25,"directional head response")
	check(h.cat.touch.purr>.1 and h.breathing.playing,"purr on sustained strokes")
	check(h.life.state.journal.has("purr"),"recorded a purr")
	check(is_equal_approx(yaw,h.cam.goal_yaw),"no camera rotation")
	await snap("cheek")
	button(false,pos)
	step(90)
	check(h.cat.touch.pressure<.001 and not h.breathing.playing and not h.cat.touch.captured,"release fades out")
	h.hud.set_coat(0)
	h.life._switch("sit",30.)
	step(64)
	pos=head_pos(Vector3(.025,-.231,.136))
	button(true,pos)
	step(38)
	print("neck ",h.cat.touch.zone," ",h.cat.touch.chin)
	check(h.cat.touch.chin>.1,"chin lift")
	await snap("chin")
	h._request("teaser")
	check(h.teaser.on and not h.cat.touch.captured,"toy interrupts")
	h._request("teaser")
	button(false,pos)
	h.life._switch("sit",30.)
	step(108)
	var point=h.cam.unproject_position(h.cat.to_global(h.cat.front_paws[1]+Vector3(0.,.01,.056)))
	button(true,point)
	step(36)
	var part=h.cat.touch.zone
	button(false,point)
	print(part," ",h.life.action)
	check(h.life.action=="groom","forepaw wash")
	step(80)
	h._request("sticker")
	button(true,head_pos(Vector3(.01,-.12,.288)))
	button(false,head_pos(Vector3(.01,-.12,.288)))
	check(h.life.paper.active and not h.cat.touch.captured,"paper takes priority")
	h._request("end_paper")
	print("Faults ",faults)
	for player in h.sound._channels:player.stop()
	h.breathing.stop()
	h.queue_free()
	for i in 9:await process_frame
	quit(0 if faults.is_empty() else 1)
