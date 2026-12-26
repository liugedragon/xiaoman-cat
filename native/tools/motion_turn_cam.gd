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
	var cam=Camera3D.new()
	cam.fov=31
	root.add_child(cam)
	var details=load("res://actors/details.gd").new()
	details.setup(cat)
	app.set_day(10.13)
	cat.room_items=props.items
	var cases=[
		["sit",.7,0.,.3,0.],["idle",.72,.84,1.19,0.],["idle",.78,.84,-.64,0.],["idle",.82,-.86,2.62,0.],
		["walk",1.61,.78,1.07,.8],["walk",1.,-.65,.94,1.15],["lean",1.15,0.,.77,0.],["alert",1.,.53,-1.32,0.],
		["eat",1.55,0.,.97,0.],["drink",1.57,0.,-.86,0.],["scoop",.826,0.,1.52,0.],["stretch",1.11,0.,-1.17,0.],
		["sleep",1.55,0.,1.44,0.],["sleep",.11,0.,1.96,0.],["sleep",.12,0.,-.67,0.],["sleep",.9,0.,-1.26,0.]]
	var sheet=Image.create_empty(452*4,334*4,false,Image.FORMAT_RGB8)
	for i in cases.size():
		var trial=cases[i]
		for k in roundi(trial[1]*60.):
			cat.pose(trial[0],k/60.,trial[4],trial[2],1./60.)
			details.sync(trial[0],1./60.)
		var center=cat.skull.position+Vector3(0,-.115,-.064)
		cam.position=center+Vector3(sin(trial[3])*1.78,.37,cos(trial[3])*1.78)
		cam.look_at(center)
		app.apply_camera(cam)
		app.set_contact(cat)
		await memo(i,sheet)
	print(sheet.save_png("E:/cat/native/checks/neck_shoulder_"+OS.get_cmdline_user_args()[-1]+".png"))
	quit()
func memo(k,sheet):
	for j in 3:await process_frame
	await RenderingServer.frame_post_draw
	var snap=root.get_texture().get_image()
	snap.convert(Image.FORMAT_RGB8)
	if snap.get_width()!=452:snap.resize(452,334)
	sheet.blit_rect(snap,Rect2i(0,0,452,334),Vector2i(k%4*452,k/4*334))
