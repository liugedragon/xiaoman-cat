extends SceneTree
var h
var tag
var images=[]
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():quit(1);return
	tag=OS.get_cmdline_user_args()[-1]
	run.call_deferred()
func step(n):
	for i in n:h._update(1./60.)
func snap(n,a,d,alt=.055):
	var center=h.cat.skull.global_position+Vector3(0,-.048,.108)
	var cam=h.cam
	cam.position=center+Vector3(sin(a),alt,cos(a))*d
	cam.look_at(center)
	h.room.apply_camera(cam)
	cam.dof.dof_blur_far_distance=d+.49
	for j in 7:await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png("E:/cat/native/checks/v05/"+tag+"_"+str(n)+".png")
	images.append(img)
	print(n," ",h.life.action," ",h.cat.hiss_open," lid ",h.cat.eye_materials[0].get_shader_parameter("lid"))
func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	h.hud.hide()
	h.hud.set_coat(8)
	h.cam.goal_yaw=0.
	h.cat.rotation.y=0.
	h.cam.yaw=0.
	h.cat.next_blink=200.
	step(64)
	await snap(0,.0,1.47)
	await snap(1,.72,1.87)
	await snap(2,1.52,1.77)
	h._request("hiss")
	step(12)
	await snap(3,0.,1.51,-.06)
	step(13)
	await snap(4,0.,1.53,-.12)
	await snap(5,.71,1.59,-.06)
	await snap(6,1.46,1.65,-.06)
	step(17)
	await snap(7,.03,2.73,-.15)
	step(101)
	h.hud.set_coat(0)
	step(54)
	await snap(8,.23,1.85,.09)
	var canvas=Image.create_empty(1470,945,false,Image.FORMAT_RGB8)
	for i in images.size():
		var texture=images[i]
		texture.resize(490,315,Image.INTERPOLATE_LANCZOS)
		canvas.blit_rect(texture,Rect2i(0,0,490,315),Vector2i((i%3)*490,(i/3)*315))
	canvas.save_png("E:/cat/native/checks/v05/"+tag+"_sheet.png")
	quit()
