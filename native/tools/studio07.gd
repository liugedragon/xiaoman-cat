extends SceneTree
# Fixed lens and fixed clock, independent of rendering speed or save data.
var h
var c
var tag
var path="E:/cat/native/checks/v07/"
var shots=[]
var timings=[]
var matrices
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():quit(1);return
	tag=OS.get_cmdline_user_args()[-1]
	seed(127)
	run.call_deferred()

func step(action,n,speed=0.,look=0.):
	for i in n:
		c.pose(action,(i+1)/60.,speed,look,1./60.)
		h.details.sync(action,1./60.)

func photo(title,a,d,target,e=.088):
	var cam=h.cam
	cam.global_position=target+Vector3(sin(a)*cos(e),sin(e),cos(a)*cos(e))*d
	cam.look_at(target)
	h.room.set_contact(c)
	h.room.apply_camera(cam)
	cam.dof.dof_blur_far_distance=d+.37
	cam.dof.dof_blur_amount=.06
	for i in 10:await process_frame
	await RenderingServer.frame_post_draw
	var pic=root.get_texture().get_image()
	pic.convert(Image.FORMAT_RGB8)
	pic.save_png(path+tag+"_"+title+".png")
	shots.append(pic)
	timings.append([title,c.walk_cycle,c.gait])
	var values=PackedFloat32Array()
	for i in c.rig.get_bone_count():
		var t=c.rig.get_bone_pose(i)
		for v in [t.basis.x,t.basis.y,t.basis.z,t.origin]:values.append_array([v.x,v.y,v.z])
	matrices.store_buffer(values.to_byte_array())
	print(title,"  ",pic.get_size())

func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	h.hud.hide()
	h.props.hide()
	matrices=FileAccess.open(path+tag+".bin",FileAccess.WRITE)
	c=h.cat
	h.room.set_day(10.2)
	c.daylight=h.room.day_fraction
	for k in [0,8]:
		h.hud.set_coat(k)
		c.position=Vector3.ZERO
		c.rotation.y=0.
		c.timer=0.
		c.next_blink=99.
		c.walk_cycle=0.
		c.pads.reset()
		var key=str(k)+"_"
		step("walk",94)
		var center=Vector3(0,.795,0.)
		await photo(key+"profile",1.55,3.97,center,.073)
		await photo(key+"stand",.603,3.67,center,.142)
		step("walk",59,1.147,.063)
		await photo(key+"walk",1.27,4.07,center,.102)
		step("walk",16,1.147,-.16)
		await photo(key+"pass",-.86,4.12,center,.136)
		step("sit",91,0.,.19)
		await photo(key+"sit",.46,3.71,center,.105)
		await photo(key+"front",.236,1.94,c.skull.position+Vector3(0,-.05,.066),.066)
		step("hiss",27,0.,.06)
		await photo(key+"hiss",.261,2.45,c.skull.position+Vector3(0,-.106,.052),-.07)
		step("groom",52)
		await photo(key+"groom",-.45,3.06,center,.166)
	matrices.close()
	var page=Image.create_empty(1568,1008,false,Image.FORMAT_RGB8)
	for i in shots.size():
		var pic=shots[i]
		pic.resize(392,252,Image.INTERPOLATE_LANCZOS)
		page.blit_rect(pic,Rect2i(0,0,392,252),Vector2i(i%4*392,i/4*252))
	page.save_png(path+tag+"_all.png")
	var notes=FileAccess.open(path+tag+".json",FileAccess.WRITE)
	notes.store_string(JSON.stringify(timings))
	notes.close()
	quit()
