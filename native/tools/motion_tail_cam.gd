extends SceneTree
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):
		quit(1)
		return
	run.call_deferred()
func run():
	var app=load("res://interior/apartment.gd").new()
	root.add_child(app)
	var cat=load("res://actors/feline.gd").new()
	root.add_child(cat)
	var props=load("res://props/objects.gd").new()
	root.add_child(props)
	var life=load("res://systems/life.gd").new()
	root.add_child(life)
	life.setup(cat,props.items)
	cat.room_items=props.items
	var cam=Camera3D.new()
	cam.fov=31
	root.add_child(cam)
	life.state.preferred_paw=1
	life.state.rapid=true
	life.state.fun=true
	life.command("box")
	var frames=[48,59,69,73,79,86,93,104,118,124,135,149,160,174,192,228]
	var sheet=Image.create_empty(452*4,334*4,false,Image.FORMAT_RGB8)
	for i in 229:
		life.tick(1./30.,0.)
		if i not in frames:continue
		cam.position=props.items.box.position+Vector3(.23,4.69,1.03)
		cam.look_at(props.items.box.position+Vector3(0.,.34,.2))
		app.apply_camera(cam)
		app.set_contact(cat)
		await memo(frames.find(i),sheet)
	print(sheet.save_png("E:/cat/native/checks/tail_box.png"))
	quit()
func memo(k,sheet):
	for j in 3:await process_frame
	await RenderingServer.frame_post_draw
	var snap=root.get_texture().get_image()
	snap.convert(Image.FORMAT_RGB8)
	if snap.get_width()!=452:snap.resize(452,334)
	sheet.blit_rect(snap,Rect2i(0,0,452,334),Vector2i(k%4*452,k/4*334))
