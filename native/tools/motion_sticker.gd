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
	life.command("head")
	var sheet=Image.create_empty(452*4,334*4,false,Image.FORMAT_RGB8)
	var sn=0
	for i in range(230):
		life.tick(1./60.,0.)
		if life.action=="reach" and sn<3 and life.age>=life.until*[.42,.67,.88][sn]:
			sn+=1
		elif life.action=="lick" and sn in [3,4,5] and life.age>=life.until*[.2,.52,.79][sn-3]:
			sn+=1
		elif life.action=="remove" and sn>=6 and sn<12 and life.age>=life.until*[.2,.36,.47,.51,.64,.77][sn-6]:
			sn+=1
		else:continue
		cam.position=Vector3(2.34*sin(.19+1.25*((sn-1)%3)/2.),1.33,2.34*cos(.19+1.25*((sn-1)%3)/2.)+.51)
		cam.look_at(Vector3(0,1.144,.51))
		app.apply_camera(cam)
		app.set_contact(cat)
		await memo(sn-1,sheet)
	for i in 4:
		cat.sticker="back"
		for k in 45:cat.pose("crawl",.03*k,.42,0.,1./40.)
		cam.position=Vector3(2.51*sin(1.29+.578*i),1.79,2.51*cos(1.29+.578*i))
		cam.look_at(Vector3(0.,.712,0.))
		app.apply_camera(cam)
		app.set_contact(cat)
		await memo(i+12,sheet)
	print("sn ",sn)
	print(sheet.save_png("E:/cat/native/checks/highspeed.png"))
	quit()
func memo(k,sheet):
	for j in 3:await process_frame
	await RenderingServer.frame_post_draw
	var snap=root.get_texture().get_image()
	snap.convert(Image.FORMAT_RGB8)
	if snap.get_width()!=452:snap.resize(452,334)
	sheet.blit_rect(snap,Rect2i(0,0,452,334),Vector2i(k%4*452,k/4*334))
