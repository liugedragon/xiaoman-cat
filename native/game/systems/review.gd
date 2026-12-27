extends RefCounted
# Explicit --qa --review only. Isolated profile. Output confined to the local dev folder.
func step(home, n):
	for i in n:home._update(1./30.)
func snap(home,id):
	for i in 11:await home.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img=home.get_viewport().get_texture().get_image()
	var dir="E:/cat/native/checks" if OS.has_feature("editor") else OS.get_executable_path().get_base_dir().path_join("review")
	DirAccess.make_dir_recursive_absolute(dir)
	print("FRAME ",id,"  ",home.life.action,"  ",img.get_size(),"  ",img.save_png(dir.path_join(id+".png")))
func run(h):
	step(h,20)
	await snap(h,"01_home")
	h.hud.hide()
	await snap(h,"00_plain")
	h.hud.show()
	h.hud.open_page("profile")
	step(h,28)
	await snap(h,"02_profile")
	h.hud.close()
	h._request("head")
	step(h,11)
	await snap(h,"03_face")
	h._request("head")
	step(h,104)
	await snap(h,"15_loop")
	h._request("head")
	step(h,40)
	h._request("back")
	step(h,74)
	await snap(h,"04_back")
	h._request("water")
	for i in 500:
		h._update(1./30.)
		if h.life.action=="scoop" and h.life.age>.74:break
	await snap(h,"05_water")
	h._request("feed")
	for i in 500:
		h._update(1./30.)
		if h.life.action=="eat" and h.life.age>.87:break
	await snap(h,"06_feed")
	h._request("rest")
	for i in 500:
		h._update(1./30.)
		if h.life.action=="sleep" and h.life.age>1.36:break
	h.life.state.hour=18.62
	h.room.set_day(18.62)
	await snap(h,"07_sleep")
	h._request("call")
	h.life.state.hour=10.1
	h.cam.goal_distance=2.16
	h.cam.goal_yaw=.35
	step(h,46)
	h.hud.hide()
	while h.cat.timer>h.cat.next_blink-.2:step(h,1)
	await snap(h,"08_near")
	h.cam.reset_cam()
	h.hud.show()
	h.hud.open_page("book")
	step(h,20)
	await snap(h,"09_book")
	h.hud.open_page("settings")
	await snap(h,"10_options")
	h.hud.close()
	for i in range(1,8):
		h.hud.set_coat(i)
		h._request("call")
		step(h,35)
		await snap(h,"style"+str(i))
	h.hud.set_coat(7)
	h.cam.reset_cam()
	h.life.command("head")
	step(h,11)
	await snap(h,"20_public_wash")
	step(h,115)
	h.hud.set_coat(0)
	h._request("camera")
	h.cam.goal_yaw=.41
	h.cam.goal_distance=2.32
	h.life.command("pet")
	step(h,40)
	await snap(h,"11_film")
	h._request("camera")
	h.cam.reset_cam()
	h.life.command("box")
	for j in 490:
		h._update(1./30.)
		if h.life.action=="box" and h.life.age>1.2:break
	await snap(h,"12_box")
	h.life.command("play")
	step(h,154)
	h.life.command("sand")
	for j in 505:
		h._update(1./30.)
		if h.life.action=="dig" and h.life.age>1.05:break
	await snap(h,"13_dig")
	h.life.command("call")
	step(h,45)
	h._request("pause")
	h._request("pause")
	h.cam.goal_distance=5.2
	h.cam.goal_elevation=.46
	step(h,45)
	h.props.items.ball.position=Vector3(1.03,.122,.3)
	h.held_ball=h.ball_press(h.cam.unproject_position(h.props.items.ball.global_position))
	var released=h.held_ball
	h.ball_drag(h.cam.unproject_position(Vector3(.12,.18,.77)))
	step(h,16)
	h.ball_release()
	step(h,49)
	print("Ball test ",released," position ",h.props.items.ball.position)
	h.hud.hide()
	h.cam.reset_cam()
	h.life.command("head")
	step(h,11)
	await snap(h,"14_hidden")
	step(h,125)
	h.life._place(Vector2(0,0))
	h.cat.rotation.y=.0
	h.cam.reset_cam()
	h.cam.goal_elevation=.185
	h.life.command("call")
	step(h,60)
	h.hud.show()
	h._request("rain")
	step(h,16)
	await snap(h,"16_rain")
	h._request("teaser")
	h.teaser.screen_drive=false
	h.teaser.target=Vector3(1.11,.12,.44)
	h.teaser.end=h.teaser.target
	step(h,10)
	await snap(h,"17_lure")
	for j in 260:
		step(h,1)
		if h.life.action=="hold_lure":break
	await snap(h,"18_catch")
	h._request("teaser")
	step(h,58)
	await snap(h,"19_search")
	print("Catch count ",h.life.state.moments.get("catch_lure",0))
	h.hud.set_coat(7)
	h._request("rain")
	h.cam.reset_cam()
	h._request("window")
	for i in 650:
		step(h,1)
		if h.life.action=="jump_up" and h.life.age>=.585:break
	await snap(h,"21_leap")
	for i in 300:
		step(h,1)
		if h.life.action=="bird_watch" and h.life.age>1.85:break
	await snap(h,"22_roost")
	h.hud.set_coat(6)
	h._request("rain")
	step(h,60)
	await snap(h,"23_drizzle")
	h._request("knead")
	for i in 560:
		step(h,1)
		if h.life.action=="knead" and h.life.age>1.14:break
	await snap(h,"24_knead")
	h.hud.set_coat(8)
	h._request("rain")
	h.life._place(Vector2(0,.19))
	h.cat.rotation.y=0.
	h.life._switch("sit",11.)
	h.cam.reset_cam()
	h.cam.goal_yaw=0.
	h.cam.goal_distance=4.07
	h.cam.goal_elevation=.122
	step(h,48)
	h.cat.next_blink=h.cat.timer+10.
	h.hud.open_page("profile")
	step(h,36)
	await snap(h,"25_tom_profile")
	h.hud.close()
	step(h,31)
	await snap(h,"26_tom")
	h.hud.hiss_btn.pressed.emit()
	step(h,12)
	await snap(h,"27_hiss")
	step(h,74)
	h.hud.sticker_btn.pressed.emit()
	var pos=h.cam.unproject_position(h.cat.skull.to_global(Vector3(0,-.118,.295)))
	var hit=h.cat.note.preview(h.cam,pos)
	h.hud.update_paper(hit.get("label",""))
	await snap(h,"28_place")
	print("Free click ",h.stick_here(pos)," at ",hit.get("zone",""))
	step(h,6)
	h._request("loop_paper")
	step(h,5)
	await snap(h,"29_nose")
	h._request("peel")
	h._request("end_paper")
	step(h,46)
	h.cam.goal_elevation=.47
	h.cam.goal_distance=5.35
	step(h,24)
	h._request("light")
	h.spot.aim(h.cam,h.cam.unproject_position(Vector3(.66,.012,.92)),h.life)
	step(h,6)
	await snap(h,"30_light")
	for i in 360:
		step(h,1)
		if h.spot.gone:break
	print("Light touches ",h.life.state.moments.get("light_miss",0))
	step(h,13)
	await snap(h,"31_empty")
	if h.spot.on:h._request("light")
	# The reported angle is almost parallel to the floor, with the sun
	# behind the character and uneven side light across the guard hairs.
	h.hud.hide()
	h.hud.day_auto=false
	h.life.state.hour=18.55
	h.room.set_day(18.55)
	h.life._place(Vector2(-.91,.06))
	h.cat.rotation.y=1.11
	h.cat.next_blink=h.cat.timer+30.
	h.cam.reset_cam()
	h.cam.yaw=1.11
	h.cam.goal_yaw=1.11
	h.life.command("point",Vector3(1.15,0.,1.11))
	step(h,15)
	h._request("hiss")
	step(h,15)
	check_lens(h,.235,.017,3.51)
	await snap(h,"32_low")
	h.cat.fur.hide()
	await snap(h,"33_mesh")
	h.cat.fur.show()
	check_lens(h,1.21,.072,4.08)
	await snap(h,"34_profile")
	step(h,75)
	h.life._switch("sit",8.)
	step(h,53)
	check_lens(h,.43,.11,3.88)
	await snap(h,"35_rest")
	h._request("hiss")
	step(h,15)
	check_lens(h,.07,-.035,3.61)
	await snap(h,"36_seated")
	step(h,90)
	h.life._place(Vector2.ZERO)
	h.life._switch("sit",60.)
	h.cat.rotation.y=0.
	h.cam.reset_cam()
	h.cam.goal_yaw=.12
	h.cam.goal_distance=3.74
	h.cam.goal_elevation=.125
	h.life.state.hour=10.4
	h.room.set_day(10.4)
	h.hud.show()
	step(h,55)
	var hand=h.cam.unproject_position(h.cat.skull.to_global(Vector3(.148,-.076,.18)))
	var success=h.cat.touch.press(h.life,h.cam,hand)
	for j in 44:
		var p=h.cat.skull.to_global(Vector3(.15+.028*sin(j*.26),-.064+.028*cos(j*.26),.161))
		h.cat.touch.move_pointer(h.cam.unproject_position(p))
		step(h,1)
	print("Stroke ",success," ",h.cat.touch.zone," purr ",h.cat.touch.purr)
	await snap(h,"37_cheek")
	h.end_touch(true)
	step(h,54)
	h.hud.set_coat(0)
	h.life._switch("sit",60.)
	step(h,48)
	hand=h.cam.unproject_position(h.cat.skull.to_global(Vector3(.01,-.232,.177)))
	h.cat.touch.press(h.life,h.cam,hand)
	step(h,36)
	await snap(h,"38_chin")
	h.end_touch(true)
	h.life.state.hour=21.6
	h.room.set_day(21.6)
	h.cam.goal_distance=4.23
	h.cam.goal_yaw=-.56
	step(h,107)
	await snap(h,"39_night")
	h.hud.open_page("profile")
	step(h,33)
	await snap(h,"40_coats")
	print("END QA")

func check_lens(h,yaw,pitch,dist):
	var aim=h.cat.to_global(Vector3(0.,.764,.222))
	var dir=Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	h.cam.global_position=aim+h.cat.global_basis*dir*dist
	h.cam.look_at(aim)
	h.room.apply_camera(h.cam)
	h.cam.dof.dof_blur_far_distance=dist+.48
