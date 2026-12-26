extends SceneTree
var app
var cam
var cat
var props
var life
var actor
var dest=ProjectSettings.globalize_path("res://../checks/bengal/")
var filename=""
var photo=false
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):
		quit(1);return
	run.call_deferred()
func run():
	var options=OS.get_cmdline_user_args()
	photo=options.has("--close")
	filename=options[-1]
	app=load("res://interior/apartment.gd").new()
	root.add_child(app)
	app.set_day(9.4)
	cam=Camera3D.new()
	cam.fov=32.
	root.add_child(cam)
	cat=load("res://actors/feline.gd").new()
	root.add_child(cat)
	props=load("res://props/objects.gd").new()
	root.add_child(props)
	props.hide()
	props.items.perch=app.perch
	props.items.bird=app.bird
	life=load("res://systems/life.gd").new()
	root.add_child(life)
	life.setup(cat,props.items)
	cat.room_items=props.items
	cat.side=1
	cat.next_blink=21.
	actor=load("E:/cat/native/tools/bengal_plus_stage.gd").new()
	actor.bind(cat)
	var sheet=Image.create_empty(452*4,334*4,false,Image.FORMAT_RGB8)
	var trials=[
		["sit",1.2,.13,0.],["sit",.12,1.24,0.],["sit",.12,2.76,0.],["sleep",2.1,.24,0.],
		["walk",1.2,1.48,1.16],["walk",.21,1.48,1.16],["walk",.14,-1.42,1.16],["crawl",2.,1.53,.435],
		["eat",2.,1.45,0.],["stretch",1.2,1.43,0.],["scoop",.87,1.42,0.],["dig",.96,-1.36,0.],
		["lick",.9,1.21,0.],["lick",1.04,.29,0.],["remove",.76,1.1,0.],["groom",.88,.21,0.]]
	if photo:
		trials=[
		["sit",1.2,0.,0.],["sit",.14,.6,0.],["sit",.12,1.35,0.],["sit",.12,2.8,0.],
		["idle",1.,.0,0.],["idle",.81,-.43,0.],["lean",.74,.59,0.],["lean",1.,1.2,0.],
		["walk",1.3,.03,.77],["walk",.13,.77,.77],["groom",1.,.28,0.],["groom",.12,.95,0.],
		["alert",.39,.03,0.],["sleep",1.7,.12,0.],["sleep",.28,.9,0.],["sleep",.29,1.61,0.]]
	for i in trials.size():
		var tr=trials[i]
		actor.action=tr[0]
		var n=roundi(tr[1]*60.)
		for j in n:
			cat.pose(tr[0],j/60.,tr[3],.37 if i==4 or i==5 else 0.,1./60.)
			actor.tick()
		var h=.73 if tr[0]!="sleep" else .44
		var dist=1.71 if photo else 3.87
		var aim=cat.skull.position+Vector3(0.,-.039,.0) if photo else Vector3(0,h,-.02)
		cam.position=aim+Vector3(dist*sin(tr[2]),.26 if photo else .62,dist*cos(tr[2]))
		cam.look_at(aim)
		await frame(sheet,i)
	print("sheet ",sheet.save_png(dest+filename+".png"))
	quit()

func frame(image,i):
	app.apply_camera(cam)
	app.set_contact(cat)
	for j in 4:await process_frame
	await RenderingServer.frame_post_draw
	var snap=root.get_texture().get_image()
	snap.convert(Image.FORMAT_RGB8)
	if snap.get_width()!=452:snap.resize(452,334)
	image.blit_rect(snap,Rect2i(0,0,452,334),Vector2i((i%4)*452,(i/4)*334))
