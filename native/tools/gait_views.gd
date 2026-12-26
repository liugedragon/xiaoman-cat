extends SceneTree
## Compare the two recorded world-space gaits on exactly the same mesh and set.
var folder=ProjectSettings.globalize_path("res://../checks/gait05/")
var cat
var room
var props
var cam
var details
var page:Image
const W=540
const H=335
func _initialize():
	if "--qa" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":
		quit(1);return
	run.call_deferred()
func vec(a):
	return Vector3(a[0],a[1],a[2])
func draw(index:int,col:int,row:int,frames,chain:FileAccess,angle:float,center:Vector3,distance:float,coat:int):
	var data=frames[index]
	var anchor=vec(data[4])
	var yaw=data[5]
	var sample=Vector3.ZERO if data[0] in ["turn","straight"] else anchor
	cat.global_position=sample
	cat.rotation.y=yaw
	cat.change_style(coat)
	cat.sit=0.
	cat.gait=1.
	var bytes_per_frame=chain.get_length()/frames.size()
	var count=bytes_per_frame/48
	if bytes_per_frame*frames.size()!=chain.get_length() or bytes_per_frame%48!=0 or count not in [36,38]:
		push_error("Incomplete capture or unknown bone palette")
		quit(2)
		return
	chain.seek(index*bytes_per_frame)
	var pose=chain.get_buffer(bytes_per_frame).to_vector3_array()
	for j in cat.rig.get_bone_count():
		# Legacy motion on current topology uses the chest as a neutral scapula.
		if j>=count:
			cat.rig.set_bone_pose(j,cat.rig.get_bone_pose(2))
			continue
		var k=j*4
		var global_pose=Transform3D(Basis(pose[k],pose[k+1],pose[k+2]),pose[k+3]-anchor+sample)
		var delta=cat.global_transform.affine_inverse()*global_pose
		cat.rig.set_bone_pose(j,delta)
		if j==4:
			cat.skull.transform=Transform3D(delta.basis,delta*cat.rest[4][0])
	for j in 2:
		cat.front_paws[j]=cat.to_local(vec(data[6][j])-anchor+sample)
		cat.hind_paws[j]=cat.to_local(vec(data[6][j+2])-anchor+sample)
	details.sync("walk",.017)
	var target=cat.to_global(center)
	cam.global_position=target+cat.global_basis*Vector3(sin(angle),.16,cos(angle))*distance
	cam.look_at(target)
	room.set_contact(cat)
	room.apply_camera(cam)
	for j in 6:await process_frame
	await RenderingServer.frame_post_draw
	var snap=root.get_texture().get_image()
	snap.convert(Image.FORMAT_RGB8)
	snap.resize(W,H,Image.INTERPOLATE_LANCZOS)
	page.blit_rect(snap,Rect2i(0,0,W,H),Vector2i(col*W,row*H))
	print(index," ",data[0]," ",data[1]," ",data[2])
func run():
	room=load("res://interior/apartment.gd").new()
	cat=load("res://actors/feline.gd").new()
	props=load("res://props/objects.gd").new()
	cam=Camera3D.new()
	for node in [room,cat,props,cam]:root.add_child(node)
	cat.room_items=props.items
	cat.next_blink=999.
	cat.pose("walk",.0,.5,0.,1./60.)
	details=load("res://actors/details.gd").new()
	details.setup(cat)
	room.set_day(9.5)
	cam.fov=31.
	cam.current=true
	page=Image.create_empty(W*2,H*5,false,Image.FORMAT_RGB8)
	var tag=OS.get_cmdline_user_args()[-1].validate_filename()
	for col in 2:
		var key="before" if col==0 else tag
		var chain=FileAccess.open(folder+key+".bin",FileAccess.READ)
		var frames=JSON.parse_string(FileAccess.get_file_as_string(folder+key+".json"))
		await draw(394,col,0,frames,chain,.01,Vector3(0.,.26,.539),1.26,8)
		await draw(400,col,1,frames,chain,PI+.13,Vector3(0.,.27,-.5),1.31,7)
		await draw(1654,col,2,frames,chain,1.53,Vector3(0.,.33,-.53),2.15,8)
		await draw(5816,col,3,frames,chain,.16,Vector3(0.,.355,.53),1.93,0)
		await draw(4465,col,4,frames,chain,2.81,Vector3(0.,.34,-.49),2.33,8)
		chain.close()
	print("Saved ",page.save_png(folder+tag+"_vs_before.png"))
	quit()
