extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var scene_root=Node3D.new()
	root.add_child(scene_root)
	var obj=load("res://interior/apartment.gd").new()
	scene_root.add_child(obj)
	var cat=load("res://actors/feline.gd").new()
	scene_root.add_child(cat)
	var cam=Camera3D.new()
	cam.fov=31.2
	scene_root.add_child(cam)
	var dof=CameraAttributesPractical.new()
	cam.attributes=dof
	dof.dof_blur_far_distance=5.4
	dof.dof_blur_far_transition=3.8
	dof.dof_blur_amount=.061
	var home=Vector3(1.38,1.62,4.73)
	var side=Vector3(-3.41,1.78,2.8)
	var angles=[home,home,Vector3(0,1.45,4.5),Vector3(0,1.45,4.5),Vector3(1.1,1.7,3.12),side,side,Vector3(2.56,1.43,1.17),Vector3(0,3.65,8.7),Vector3(.72,1.67,-3.84)]
	var hours=[9.5,9.5,9.5,9.5,18.,10.5,20.,14.,13.5,9.5]
	for i in angles.size():
		obj.set_rain(i in [1,2,4,6,7])
		obj.set_day(hours[i])
		cam.position=angles[i]
		cam.look_at(Vector3(0,.83,0))
		dof.dof_blur_far_enabled=i in [0,1]
		obj.apply_camera(cam)
		obj.set_contact(cat)
		if DisplayServer.get_name()=="headless":continue
		for j in 6:await process_frame
		await RenderingServer.frame_post_draw
		print(root.get_texture().get_image().save_png("E:/cat/native/checks/habitat"+str(i)+".png"))
	print("room nodes = ",get_node_count())
	quit()
