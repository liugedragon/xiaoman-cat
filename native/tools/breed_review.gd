extends SceneTree
var h
var c
var id="initial"
var frames=[]
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):quit(2);return
	id=OS.get_cmdline_user_args()[-1].validate_filename()
	run.call_deferred()
func capture(title,az,alt,radius,center):
	var cam=h.cam
	cam.global_position=center+Vector3(sin(az)*cos(alt),sin(alt),cos(az)*cos(alt))*radius
	cam.look_at(center)
	cam.dof.dof_blur_far_distance=radius+.33
	cam.dof.dof_blur_amount=.084
	h.room.apply_camera(cam)
	h.room.set_contact(c)
	for _i in 10:await process_frame
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.save_png("E:/cat/native/checks/v04/"+id+"_"+title+".png")
	frames.append(im)
func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	h.hud.hide()
	c=h.cat
	c.next_blink=999.
	for i in 12:
		var mode=i%3
		c.rotation.y=0.
		c.change_style([0,6,7][mode])
		var action=["sit","walk","groom","sleep"][i/3]
		h.room.set_day(10.)
		c.daylight=h.room.day_fraction
		c.timer=0.
		c.walk_cycle=0.
		for j in 62:
			c.pose(action,(j+1)*.018,1.1 if action=="walk" else 0.,0.,.018)
		h.details.sync(action,.02)
		h.room.set_contact(c)
		var center=Vector3(0,.83,.041)
		if i>=9:center.y=.39
		var radius=[3.94,4.,2.89,3.2][i/3]
		if i>=6 and i<9:center=Vector3(0,.987,.195)
		var rad=[.51,1.26,-.33,.86][i/3]
		await capture(str(i),rad,[.12,.18,.09,.27][i/3],radius,center)
	var page=Image.create_empty(1440,1260,false,Image.FORMAT_RGB8)
	for i in frames.size():
		var im=frames[i]
		im.resize(480,315,Image.INTERPOLATE_LANCZOS)
		page.blit_rect(im,Rect2i(0,0,480,315),Vector2i(i%3*480,i/3*315))
	page.save_png("E:/cat/native/checks/v04/"+id+"_all.png")
	quit()
