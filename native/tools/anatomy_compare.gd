extends SceneTree
const FOLDER="E:/cat/native/checks/anatomy/"
const ASSETS="E:/cat/native/sources/public_models/"
var stage=Node3D.new()
var cam=Camera3D.new()
var env=Environment.new()
var ground
var headless=false
var panel=Image.create_empty(1440,1050,false,Image.FORMAT_RGB8)
var cell=Vector2i.ZERO

func _initialize(): run.call_deferred()
func run():
	headless=DisplayServer.get_name()=="headless"
	root.add_child(stage)
	stage.add_child(cam)
	cam.current=true
	cam.fov=31.2
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("78796f")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("fff6ec")
	env.ambient_light_energy=.56
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.02
	env.tonemap_white=4.5
	env.ssao_enabled=true
	env.ssao_radius=.34
	cam.environment=env
	for i in 2:
		var key=DirectionalLight3D.new()
		stage.add_child(key)
		key.rotation_degrees=Vector3(-33.,-35. if i==0 else 121.,0.)
		key.shadow_enabled=true
		key.light_energy=1.37 if i==0 else .747
	ground=MeshInstance3D.new()
	ground.mesh=PlaneMesh.new()
	ground.mesh.size=Vector2(16.,16.)
	ground.material_override=StandardMaterial3D.new()
	ground.material_override.albedo_color=Color("b3b09e")
	stage.add_child(ground)
	root.msaa_3d=Viewport.MSAA_4X
	var doc=GLTFDocument.new()
	for kind in ["integumentary","bicolor","xiaoman"]:
		var anchor=Node3D.new()
		stage.add_child(anchor)
		var asset
		var player:AnimationPlayer
		var anim="";
		var parts=[]
		if kind=="xiaoman":
			asset=load("res://actors/feline.gd").new()
			anchor.add_child(asset)
			for j in 38:asset.pose("walk",0.,0.,0.,.045)
			parts=[asset.rig.get_node("Coat")]
		else:
			var filename=FOLDER+"anatomy_decoded.glb" if kind=="integumentary" else ASSETS+"bicolor_cat.glb"
			var data=GLTFState.new()
			var err=doc.append_from_file(filename,data)
			print(kind," read ",err)
			if err!=OK:continue
			asset=doc.generate_scene(data)
			anchor.add_child(asset)
			var players=asset.find_children("*","AnimationPlayer",true,false)
			if players.size()>0:
				player=players[0]
				anim=player.get_animation_list()[0]
				print(kind," animation ",player.get_animation_list()," length ",player.get_animation(anim).length)
				player.play(anim)
				player.pause()
				player.seek(0.,true)
			for part in asset.find_children("*","MeshInstance3D",true,false):
				var count=part.mesh.surface_get_array_len(0)
				print(kind," ",part.name," vertex count ",count," local ",part.get_aabb()," global ",part.global_transform*part.get_aabb())
				if (kind=="integumentary" and count==80068) or (kind=="bicolor" and count>1900):parts.append(part)
		for j in 4:await process_frame
		if parts.is_empty():
			print("EMPTY ",kind)
			anchor.queue_free()
			continue
		var points=sample(parts)
		if not points.size():continue
		var bb=calculate(points)
		print(kind," pose bounds ",bb)
		# File conventions differ. All final silhouettes face camera, +Z.
		if kind=="integumentary":anchor.rotation.y=PI
		var k=1.60/maxf(.001,bb.size.y)
		anchor.scale=Vector3.ONE*k
		anchor.position=-(anchor.basis*Vector3(bb.get_center().x,bb.position.y,bb.get_center().z))
		var views=[Vector3(.044,1.15,5.01),Vector3(4.68,1.04,0.),Vector3(2.82,1.53,3.97),Vector3(0.,5.,.01)]
		for j in 4:await process_frame
		var frame=sample(parts)
		var box=calculate(frame)
		print(kind," normalized bounds ",box)
		write_points(kind,frame)
		for i in views.size():
			cam.position=views[i]
			cam.look_at(Vector3(0,.8,0))
			await shot(kind+str(i))
		cam.projection=Camera3D.PROJECTION_ORTHOGONAL
		cell.y=["integumentary","bicolor","xiaoman"].find(kind)
		for idx in 3:
			cell.x=idx
			cam.size=2.422 if idx>0 else 1.968
			cam.position=Vector3(0,.8,0)+[Vector3(0.,0.,5.),Vector3(5.,0.,0.),Vector3(3.214,.699,3.83)][idx]
			cam.look_at(Vector3(0,.8,0))
			await shot(kind+"_ortho"+str(idx))
		cam.projection=Camera3D.PROJECTION_PERSPECTIVE
		if player:
			for i in 6:
				player.seek(.44+1.42*i,true)
				for kf in 5:await process_frame
				var pose=sample(parts)
				write_points(kind+"_step"+str(i),pose)
				print(kind," pose ",i,calculate(pose))
				cam.position=Vector3(3.985,1.526,2.268)
				cam.look_at(Vector3(0,.8,0))
				await shot(kind+"_step"+str(i))
		stage.remove_child(anchor)
		anchor.queue_free()
		await process_frame
	panel.save_png(FOLDER+"silhouettes.png")
	print("QA COMPLETE")
	quit()

func sample(parts):
	var output=PackedVector3Array()
	for part in parts:
		var g=part.mesh
		if part.skin and not headless:
			var baked=part.bake_mesh_from_current_skeleton_pose()
			if baked:g=baked
		var p=part.global_transform*g.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		output.append_array(p)
	return output

func write_points(id,p):
	var f=FileAccess.open(FOLDER+id+".bin",FileAccess.WRITE)
	f.store_buffer(p.to_byte_array())
	f.close()

func calculate(p):
	var box=AABB(p[0],Vector3.ZERO)
	for point in p:box=box.expand(point)
	return box

func shot(id):
	if headless:return
	for j in 6:await process_frame
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	assert(im.save_png(FOLDER+id+".png")==OK)
	if "_ortho" in id:
		im.convert(Image.FORMAT_RGB8)
		im.resize(480,336,Image.INTERPOLATE_LANCZOS)
		panel.blit_rect(im,Rect2i(0,0,480,336),Vector2i(480*cell.x,350*cell.y+7))
