extends SceneTree
var h
var tag:=""
var images:=[]
var close_view:=false
var root_dir:="E:/cat/native/checks/v06/maw/"
var cam
var head
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():quit(1);return
	tag=OS.get_cmdline_user_args()[-1].validate_filename()
	close_view="--contact" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(root_dir)
	run.call_deferred()
func step(n):
	for i in n:h._update(1./60.)
func snap(s:String,yaw:float,pitch:float,d:float,center=Vector3(0.,-.084,.132)):
	var at:Vector3=head.global_position+center
	cam.position=at+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*d
	cam.look_at(at)
	h.room.apply_camera(cam)
	cam.dof.dof_blur_far_distance=d+.47
	for j in 9:await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(root_dir+tag+"_"+s+".png")
	images.append(img)
	print("snap ",s," ",h.life.action," ",snappedf(h.cat.hiss_open,.001)," yaw ",snappedf(h.cat.head_yaw,.01)," pitch ",snappedf(h.cat.pitch,.01))
func set_style(style:int):
	h.hud.set_coat(style)
	h.cam.goal_yaw=0.
	h.cat.rotation.y=0.
	h.cam.yaw=0.
	h.cat.next_blink=200.
	h.life.facing=0.
func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	h.hud.hide()
	head=h.cat.skull
	cam=h.cam
	set_style(8)
	step(52)
	h._request("hiss")
	step(8)
	await snap("begin",.08,-.27,1.145)
	step(3)
	await snap("mid",0.,-.33,1.145)
	step(8)
	await snap("full",0.,-.14,1.15)
	await snap("below",0.,-.41,1.15)
	await snap("profile",.92,-.133,1.17)
	await snap("edge",1.48,-.13,1.16)
	await snap("low",.012,-.194,3.38,Vector3(0.,-.622,.18))
	await snap("high",-.22,.332,1.183)
	step(16)
	await snap("soft",.24,-.31,1.22)
	for i in [0,6,7]:
		set_style(i)
		step(2)
		await snap("type"+str(i),.09,-.232,1.19)
	if close_view:
		set_style(8)
		step(5)
		await snap("inner",.043,-.374,.718,Vector3(0.,-.135,.246))
		await snap("corner",-.677,-.28,.69,Vector3(0.,-.106,.24))
		await snap("jawline",1.167,-.48,.71,Vector3(0.,-.115,.237))
		step(39)
		await snap("relax",-.18,-.148,1.19)
	var canvas=Image.create_empty(1560,325*(images.size()/4),false,Image.FORMAT_RGB8)
	for i in images.size():
		var im=images[i]
		im.resize(390,325,Image.INTERPOLATE_LANCZOS)
		canvas.blit_rect(im,Rect2i(0,0,390,325),Vector2i((i%4)*390,(i/4)*325))
	canvas.save_png(root_dir+tag+"_sheet.png")
	quit()
