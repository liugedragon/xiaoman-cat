extends SceneTree
var pet
var props
var life
var cam
var app
var up
var down
var other
var labels=[]
var records:FileAccess
var dest=""
var with_render=false
const frames=96.
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):
		quit(1);return
	run.call_deferred()
func bind_pose():
	var data=PackedFloat32Array()
	for j in 36:
		var t=pet.rig.get_bone_pose(j)
		for v in [t.basis.x,t.basis.y,t.basis.z,t.origin]:
			data.append(v.x);data.append(v.y);data.append(v.z)
	records.store_buffer(data.to_byte_array())
	var p=pet.global_position
	labels.append([life.action,life.age,[p.x,p.y,p.z],pet.rotation.y,pet.flex_toes.x,pet.flex_toes.y,pet.jump.airborne])

func shot(image,i:int,dist:float,az:float,h:float,y:float):
	var anchor=pet.position+Vector3.UP*y
	cam.position=pet.position+Vector3(sin(az)*dist,h,cos(az)*dist)
	cam.look_at(anchor)
	app.apply_camera(cam)
	app.set_contact(pet)
	for _k in 2:await process_frame
	await RenderingServer.frame_post_draw
	var snap=root.get_texture().get_image()
	snap.convert(Image.FORMAT_RGB8)
	if snap.get_width()!=452:snap.resize(452,334)
	image.blit_rect(snap,Rect2i(0,0,452,334),Vector2i((i%4)*452,(i/4)*334))

func run():
	with_render=DisplayServer.get_name()!="headless"
	dest=ProjectSettings.globalize_path("res://../checks/bengal/"+OS.get_cmdline_user_args()[-1])
	if with_render:
		up=Image.create_empty(452*4,334*4,false,Image.FORMAT_RGB8)
		down=up.duplicate()
		other=up.duplicate()
		app=load("res://interior/apartment.gd").new()
		root.add_child(app)
		cam=Camera3D.new()
		cam.fov=34
		root.add_child(cam)
	pet=load("res://actors/feline.gd").new()
	props=load("res://props/objects.gd").new()
	life=load("res://systems/life.gd").new()
	for n in [pet,props,life]:root.add_child(n)
	if with_render:
		app.set_day(9.5)
		props.items.perch=app.perch
		props.items.bird=app.bird
		app.call_bird()
	else:
		var perch=Node3D.new()
		root.add_child(perch)
		perch.position=Vector3(-2.93,1.1,-3.14)
		props.items.perch=perch
	pet.room_items=props.items
	life.setup(pet,props.items)
	life.state.coat=6
	var rig=load("E:/cat/native/tools/bengal_adapter.gd").new()
	rig.bind(pet)
	records=FileAccess.open(dest+".bin",FileAccess.WRITE)
	var seen={}
	var left=false
	life.command("window")
	var samples={
		"jump_up":[.02,.133,.185,.25,.32,.37,.445,.52,.66,.755,.799,.831,.88,.93,1.07,1.179],
		"jump_down":[.008,.1,.17,.22,.25,.31,.415,.51,.604,.69,.715,.742,.789,.833,.916,1.08],
		"bird_watch":[.06,1.24,2.55],
		"perch_turn":[.1,.47,.78,1.043],
		"knead":[.01,.523,.729,.965,1.05,1.51,2.72,4.16,5.23]}
	for i in 3200:
		if with_render:app.tick(1./frames)
		life.tick(1./frames,.35)
		rig.action=life.action
		rig.tick()
		if life.action=="bird_watch" and life.age>2.68:life.command("window")
		if life.action=="jump_down":left=true
		if left and not life.lookout.active:
			left=false
			life.command("knead")
		if life.action=="sleep":break
		if not samples.has(life.action):continue
		bind_pose()
		var k=seen.get(life.action,0)
		if k>=samples[life.action].size() or life.age<samples[life.action][k]:continue
		seen[life.action]=k+1
		if not with_render:continue
		match life.action:
			"jump_up":await shot(up,k,4.21,1.38,1.53,.85)
			"jump_down":await shot(down,k,4.21,1.21,1.44,.81)
			"bird_watch":await shot(other,k,3.58,[1.18,.41,1.67][k],1.49,.84)
			"perch_turn":await shot(other,k+3,3.17,1.19,2.42,.7)
			"knead":await shot(other,k+7,3.05,[.19,-.61,.97][k%3],1.16,.695)
	records.close()
	var data=FileAccess.open(dest+".json",FileAccess.WRITE)
	data.store_string(JSON.stringify(labels))
	data.close()
	print("Window action snapshots ",seen," sampled ",labels.size())
	if with_render:
		up.save_png(dest+"_up.png")
		down.save_png(dest+"_down.png")
		other.save_png(dest+"_other.png")
	quit(0 if seen.get("knead",0)>0 else 2)
