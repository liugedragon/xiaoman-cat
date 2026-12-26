extends SceneTree
var room=Node3D.new()
var cam=Camera3D.new()
var env=Environment.new()
var done=0
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():quit(1);return
	run.call_deferred()

func review(file,index,imgs):
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	var code=doc.append_from_file("E:/cat/native/sources/public_models/"+file+".glb",state)
	if code!=OK:
		print(file," rejected ",code)
		return
	var asset=doc.generate_scene(state)
	room.add_child(asset)
	var box=AABB()
	for part in asset.find_children("*","MeshInstance3D",true,false):
		var sub=part.global_transform*part.get_aabb()
		if box.size.length()<.0001:box=sub
		else:box=box.merge(sub)
		print(file,part.name," tris ",part.mesh.get_faces().size()/3," material ",part.get_active_material(0))
	asset.scale*=1.76/box.size.y
	asset.position=-box.get_center()*1.76/box.size.y+Vector3.UP*.88
	print("Bounds ",index," ",file," ",box)
	for v in 3:
		var angle=[.05,1.37,3.34][v]
		var target=Vector3(0,.88,0.)
		cam.position=target+Vector3(sin(angle)*4.,.51,cos(angle)*4.)
		cam.look_at(target)
		for j in 6:await process_frame
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.save_png("E:/cat/native/checks/v04/candidate_"+file+str(v)+".png")
		im.resize(445,305,Image.INTERPOLATE_LANCZOS)
		imgs.blit_rect(im,Rect2i(0,0,445,305),Vector2i(v*445,index*305))
	room.remove_child(asset)
	asset.queue_free()
func run():
	root.add_child(room)
	room.add_child(cam)
	cam.fov=31.2
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("8d9186")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("fff7e9")
	env.ambient_light_energy=.52
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=.89
	env.tonemap_white=4.0
	env.ssao_enabled=true
	env.ssao_radius=.24
	cam.environment=env
	for side in [-1,1]:
		var key=DirectionalLight3D.new()
		room.add_child(key)
		key.rotation_degrees=Vector3(-35.,28. if side==1 else -128.,0.)
		key.shadow_enabled=true
		key.light_energy=1.08 if side>0 else .71
	var g=MeshInstance3D.new()
	g.mesh=PlaneMesh.new()
	g.mesh.size=Vector2(16.,16.)
	g.material_override=StandardMaterial3D.new()
	g.material_override.albedo_color=Color("cec9b9")
	room.add_child(g)
	var list=OS.get_cmdline_user_args().slice(1)
	var images=Image.create_empty(445*3,305*list.size(),false,Image.FORMAT_RGB8)
	for i in list.size():
		await review(list[i],i,images)
	images.save_png("E:/cat/native/checks/v04/candidates_"+str(list.size())+".png")
	quit()
