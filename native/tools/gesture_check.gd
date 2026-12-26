extends SceneTree
var home
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():quit(2);return
	play.call_deferred()
func play():
	home=load("res://home.tscn").instantiate()
	root.add_child(home)
	home.auto_test=true
	home.hud.hide()
	var cam=home.cam
	var cat=home.cat
	var life=home.life
	var image=Image.create_empty(420*4,305*5,false,Image.FORMAT_RGB8)
	for i in 40:home._update(.0166)
	life.command("head")
	var snapshots=[.0,.09,.16,.22,.32,.38,.45,.54,.63,.72,1.0,1.42]
	var i=0
	var elapsed=0.
	var last=""
	var removing=0
	var rate=120.
	for f in 500:
		home._update(1./rate)
		elapsed+=1./rate
		if last!=life.action:print("%.3f  "%elapsed,life.action)
		last=life.action
		if i<12 and elapsed<snapshots[i]:continue
		if i>=12:
			if life.action!="remove":continue
			if life.age<.072*(i-12):continue
		var a=cat.rotation.y+[.14,-1.08,-.71,.03][i%4]
		var anchor=cat.skull.global_position+Vector3(0,-.077,.045)
		cam.position=anchor+Vector3(sin(a),.095,cos(a))*2.
		cam.look_at(anchor)
		home.room.apply_camera(cam)
		for j in 6:await process_frame
		await RenderingServer.frame_post_draw
		var pic=root.get_texture().get_image()
		pic.convert(Image.FORMAT_RGB8)
		if pic.get_width()!=420:pic.resize(420,305,Image.INTERPOLATE_LANCZOS)
		image.blit_rect(pic,Rect2i(0,0,420,305),Vector2i(i%4*420,i/4*305))
		i+=1
		if i==20:break
	print("frames ",i," result ",image.save_png("E:/cat/native/checks/sweep.png"))
	quit(0 if i==20 else 1)
