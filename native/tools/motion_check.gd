extends SceneTree
var cat
var cam
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):
		quit(1)
		return
	start.call_deferred()
func start():
	cat=load("res://actors/feline.gd").new()
	root.add_child(cat)
	cat.side=1
	cam=Camera3D.new()
	cam.fov=32
	root.add_child(cam)
	var l=DirectionalLight3D.new()
	l.light_energy=1.03
	l.shadow_enabled=true
	root.add_child(l)
	l.rotation_degrees=Vector3(-35,21,0)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("aaa895")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("f4e8de")
	env.ambient_light_energy=.59
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.ssao_enabled=true
	env.ssao_radius=.2
	env.ssao_intensity=2.4
	cam.environment=env
	var gr=MeshInstance3D.new()
	var fl=PlaneMesh.new()
	fl.size=Vector2(14,14)
	gr.mesh=fl
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color("b0a999")
	gr.material_override=mat
	root.add_child(gr)
	var image=Image.create_empty(452*4,334*4,false,Image.FORMAT_RGB8)
	var trials=[
		["sit",1.2,.96,0.],["sit",1.4,.08,0.],["sleep",2.,1.42,0.],["sleep",2.1,.24,0.],
		["walk",1.2,1.48,1.16],["walk",.21,1.48,1.16],["walk",.14,-1.42,1.16],["crawl",2.,1.53,.435],
		["eat",2.,1.45,0.],["stretch",1.2,1.43,0.],["scoop",.87,1.42,0.],["dig",.96,-1.36,0.],
		["lick",.9,1.21,0.],["lick",1.04,.29,0.],["remove",.76,1.1,0.],["groom",.88,.21,0.]]
	for i in trials.size():
		var tr=trials[i]
		var n=roundi(tr[1]*60.)
		for j in n:cat.pose(tr[0],j/60.,tr[3],0.,1./60.)
		var h=.73 if i not in [2,3] else .44
		cam.position=Vector3(3.82*sin(tr[2]),1.29,3.82*cos(tr[2]))
		cam.look_at(Vector3(0,h,-.051))
		for j in 4:await process_frame
		await RenderingServer.frame_post_draw
		var snap=root.get_texture().get_image()
		snap.convert(Image.FORMAT_RGB8)
		if snap.get_width()!=452:snap.resize(452,334)
		image.blit_rect(snap,Rect2i(0,0,452,334),Vector2i(i%4*452,i/4*334))
	print(image.save_png("E:/cat/native/checks/motion"+OS.get_cmdline_user_args()[-1]+".png"))
	quit()
