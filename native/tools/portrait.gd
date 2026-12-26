extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var cat=load("res://actors/feline.gd").new()
	root.add_child(cat)
	var cam=Camera3D.new()
	cam.fov=31
	root.add_child(cam)
	var l=DirectionalLight3D.new()
	l.light_energy=1.06
	l.shadow_enabled=true
	root.add_child(l)
	l.rotation_degrees=Vector3(-48,-33,0)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("8f9485")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("fff4e9")
	env.ambient_light_energy=.59
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.ssao_enabled=true
	env.ssao_radius=.19
	env.ssao_intensity=3.
	cam.environment=env
	var gr=MeshInstance3D.new()
	var fl=PlaneMesh.new()
	fl.size=Vector2(14,14)
	gr.mesh=fl
	root.add_child(gr)
	for i in 4:
		var k=["sit","walk","groom","sleep"][i]
		for j in 40:
			cat.pose(k,.04*j,.5 if i==1 else 0.,0.,.038)
		cam.position=[Vector3(1.09,1.34,4.3),Vector3(4.,1.54,1.27),Vector3(-1.9,1.43,3),Vector3(.9,1.09,3.9)][i]
		cam.look_at(Vector3(0,[.85,.81,.80,.45][i],0))
		for j in 6:await process_frame
		await RenderingServer.frame_post_draw
		print(root.get_texture().get_image().save_png("E:/cat/native/checks/portrait"+str(i)+".png"))
	quit()
