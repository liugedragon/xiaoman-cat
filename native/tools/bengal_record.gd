extends SceneTree
var pet
var life
var frame_out:FileAccess
var frame_idx=0
var poses=[]
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):
		quit(1)
		return
	run.call_deferred()
func take(key:String):
	var data=PackedFloat32Array()
	for id in pet.rig.get_bone_count():
		var t=pet.rig.get_bone_pose(id)
		for v in [t.basis.x,t.basis.y,t.basis.z,t.origin]:
			data.append(v.x)
			data.append(v.y)
			data.append(v.z)
	frame_out.store_buffer(data.to_byte_array())
	var mark=pet.tongue.position
	var span=pet.tongue.scale
	var pos=pet.to_local(props.items.water.global_position)
	var tip=pet.front_paws[0 if pet.side<0 else 1]
	poses.append([key,life.action,life.age,pet.side,pet.note.cycle,[mark.x,mark.y,mark.z],[span.x,span.y,span.z],pet.tongue.rotation.x,pet.tongue.visible,pet.note.launched,[pos.x,pos.y,pos.z],[tip.x,tip.y,tip.z]])
	frame_idx+=1
var props
func run():
	pet=load("res://actors/feline.gd").new()
	props=load("res://props/objects.gd").new()
	life=load("res://systems/life.gd").new()
	root.add_child(pet)
	root.add_child(props)
	root.add_child(life)
	life.setup(pet,props.items)
	pet.room_items=props.items
	life.state.coat=6
	var rig=load("E:/cat/native/tools/bengal_adapter.gd").new()
	rig.bind(pet)
	var path=ProjectSettings.globalize_path("res://../checks/bengal/")
	frame_out=FileAccess.open(path+"motion_frames.bin",FileAccess.WRITE)
	for side in [-1,1]:
		life.state.preferred_paw=side
		life.state.rapid=true
		life.state.fun=true
		life.command("head")
		for i in 340:
			life.tick(1./60.,0.)
			take("face")
			if life.action not in ["reach","lick","remove"]:break
		print("face ",side," loops ",life.preen_count," frames ",frame_idx)
	life.command("back")
	for i in 178:
		life.tick(1./30.,0.)
		if i%3==0:take("back")
	life.command("water")
	for i in 960:
		life.tick(1./60.,0.)
		if life.action=="scoop" or life.action=="wet":take("water")
		if life.action in ["notice","alert"]: break
	pet.position=Vector3.ZERO
	pet.rotation.y=0.
	for action in ["sit","walk","sleep","eat","scoop","dig","alert","hiss","crawl","groom","stretch","wet","strike_lure","hold_lure"]:
		life.action=action
		for i in 80:
			life.age=i/40.
			pet.pose(action,life.age,1.2 if action=="walk" else 0.,0.,1./40.)
			if i%5==0 or i==79:take("body")
	frame_out.close()
	var list=FileAccess.open(path+"motion_frames.json",FileAccess.WRITE)
	list.store_string(JSON.stringify(poses))
	list.close()
	quit()
