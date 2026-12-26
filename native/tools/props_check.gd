extends SceneTree
var state={"food":.92}
var action="drink"
func _initialize():run.call_deferred()
func run():
	var props=load("res://props/objects.gd").new()
	root.add_child(props)
	var cat=Node3D.new()
	cat.set_script(load("res://actors/feline.gd"))
	root.add_child(cat)
	cat.side=1
	cat.position=Vector3(0,0,0)
	var cam=Camera3D.new()
	cam.fov=31
	root.add_child(cam)
	var apartment=load("res://interior/apartment.gd").new()
	root.add_child(apartment)
	apartment.set_day(9.5)
	for i in 6:
		var k=["sit","scoop","dig","sleep","walk","eat"][i]
		action=k
		cat.position=[Vector3.ZERO,Vector3(-1.38,0,-1.08),Vector3(2.32,0,-.31),Vector3(1.92,.115,-1.97),Vector3(-1.03,0,-2.45),Vector3(-1.195,0,.47)][i]
		cat.rotation.y=[0,-1.24,1.46,.04,0,-1.26][i]
		for j in 24:
			cat.pose(k,.04*j,0.,0.,.038)
			if i==1 and j==21:props.react("splash")
			if i==2 and j==22:props.react("sand")
			props.tick(.038,self,cat)
		if DisplayServer.get_name()=="headless":continue
		cam.fov=48 if i==0 else 31
		cam.position=[Vector3(.18,3.3,5.52),Vector3(-2.72,1.48,2.43),Vector3(3.83,1.42,3.56),Vector3(1.25,1.35,1.70),Vector3(-1.54,1.22,1.2),Vector3(-2.23,1.17,3.83)][i]
		cam.look_at(cat.position+Vector3([0,-.34,.31,0,0,-.28][i],[.58,.69,.61,.32,.72,.54][i],0))
		apartment.set_contact(cat)
		apartment.apply_camera(cam)
		for j in 8:await process_frame
		await RenderingServer.frame_post_draw
		print(root.get_texture().get_image().save_png("E:/cat/native/checks/object"+str(i)+".png"))
	print("objects =",props.items.size()," food count =",props._food.visible_instance_count," changed =",props._water_age)
	quit()
