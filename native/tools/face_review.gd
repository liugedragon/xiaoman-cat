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
	c.next_blink=99.
	for i in 12:
		c.rotation.y=0.
		c.change_style([0,0,0,0,0,1,2,3,4,5,0,0][i])
		var action=["sit","sit","sit","sit","sit","sit","sit","sit","sit","sit","lick","groom"][i]
		h.room.set_day(20.4 if i==3 else 9.5)
		c.daylight=h.room.day_fraction
		c.timer=0.
		for j in 50:
			c.pose(action,(j+1)*.018,0.,0.,.018)
		var center=c.skull.global_position
		var radius=[1.4,1.45,1.5,1.45,3.83,1.9,2.,2.,1.86,1.83,1.56,1.61][i]
		if i==4:center=Vector3(0,.84,.12)
		if i>=10:center.y-=.083
		var rad=[0.,.64,1.37,-.28,.45,.195,-.32,.19,-.3,.24,.35,-.61][i]
		await capture(str(i),rad,[.06,.14,-.085,.05,.154,.05,.09,.06,.03,.03,.04,.09][i],radius,center)
	var old=Image.load_from_file("E:/cat/native/checks/v04/a0_2.png")
	if old and not old.is_empty() and frames[2].get_size()==old.get_size():
		old.convert(Image.FORMAT_RGB8)
		var two=Image.create_empty(old.get_width()*2,old.get_height(),false,Image.FORMAT_RGB8)
		two.blit_rect(old,Rect2i(Vector2i.ZERO,old.get_size()),Vector2i.ZERO)
		two.blit_rect(frames[2],Rect2i(Vector2i.ZERO,old.get_size()),Vector2i(old.get_width(),0))
		two.save_png("E:/cat/native/checks/v04/"+id+"_neck.png")
	var page=Image.create_empty(1440,1260,false,Image.FORMAT_RGB8)
	for i in frames.size():
		var im=frames[i]
		im.resize(480,315,Image.INTERPOLATE_LANCZOS)
		page.blit_rect(im,Rect2i(0,0,480,315),Vector2i(i%3*480,i/3*315))
	page.save_png("E:/cat/native/checks/v04/"+id+"_all.png")
	quit()
