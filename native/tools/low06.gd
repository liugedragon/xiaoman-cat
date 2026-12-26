extends SceneTree
var h
var c
var tag
var path="E:/cat/native/checks/v06/"
var shots=[]
func _initialize():
	if "--qa" not in OS.get_cmdline_user_args():quit(1);return
	tag=OS.get_cmdline_user_args()[-1]
	seed(115)
	run.call_deferred()
func location():
	c.position=Vector3(-.91,0.,.06)
	c.rotation.y=1.11
	c.next_blink=99.
func animate(action,n,speed=0.,look=0.):
	for i in n:
		c.pose(action,(i+1)/60.,speed,look,1./60.)
		h.details.sync(action,1./60.)
func shot(title,az,elev,dist,focus,hr,fur=true):
	var cam=h.cam
	c.fur.visible=fur
	h.room.set_day(hr)
	c.daylight=h.room.day_fraction
	var center=c.to_global(focus)
	cam.global_position=center+Vector3(sin(az+1.11)*cos(elev),sin(elev),cos(az+1.11)*cos(elev))*dist
	cam.look_at(center)
	cam.dof.dof_blur_far_distance=dist+.52
	cam.dof.dof_blur_amount=.093
	h.room.set_contact(c)
	h.room.apply_camera(cam)
	for i in 11:await process_frame
	await RenderingServer.frame_post_draw
	var pic=root.get_texture().get_image()
	pic.convert(Image.FORMAT_RGB8)
	pic.save_png(path+tag+"_"+title+".png")
	print(title,"  ",pic.get_size(),"  ",hr)
	shots.append(pic)
func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	h.hud.hide()
	c=h.cat
	h.hud.set_coat(8)
	location()
	animate("walk",63)
	animate("hiss",30,0.,.24)
	var center=Vector3(0,.81,.295)
	await shot("hiss",.253,.016,3.45,center,18.55)
	await shot("skin",.253,.016,3.45,center,18.55,false)
	await shot("rim",.253,.016,3.45,center,9.83)
	await shot("side",1.29,.09,3.92,Vector3(0,.82,.03),12.11)
	animate("idle",85)
	await shot("idle",.08,.041,3.65,center,15.4)
	await shot("behind",2.547,.13,4.33,Vector3(0,.77,-.22),11.52)
	animate("walk",71,1.13,-.02)
	await shot("stride",1.436,.074,4.3,Vector3(0,.76,.025),16.7)
	await shot("step",.53,.012,3.94,Vector3(0,.73,.08),9.5)
	animate("sit",75)
	await shot("sit",.11,.032,3.83,Vector3(0,.805,.04),13.258)
	animate("hiss",31,0.,.16)
	await shot("seated",1.06,.096,3.82,Vector3(0,.814,.042),17.9)
	animate("groom",58)
	await shot("wash",.3,.11,3.25,Vector3(0,.804,.115),14.3)
	h.hud.set_coat(0)
	animate("idle",85)
	await shot("tabby",.396,.114,3.81,center,18.51)
	animate("walk",73,1.11)
	await shot("walk",1.36,.043,4.25,Vector3(0,.767,.113),11.26)
	var page=Image.create_empty(1440,928,false,Image.FORMAT_RGB8)
	shots.remove_at(5)
	for i in shots.size():
		var pic=shots[i]
		pic.resize(360,309,Image.INTERPOLATE_LANCZOS)
		page.blit_rect(pic,Rect2i(0,0,360,309),Vector2i(i%4*360,i/4*309))
	page.save_png(path+tag+"_all.png")
	quit()
