extends SceneTree
## 0.8 gait regression: disallow real player files, record the pose palette in world coordinates.
var cat
var props
var life
var dt=1./60.
var output:FileAccess
var logs=[]
var label="sit"
var base=""
var geometry=false
func _initialize():
	if "--qa" not in OS.get_cmdline_user_args():
		quit(2);return
	main.call_deferred()
func _mesh(mesh:Mesh,name:String):
	var f=FileAccess.open(base+name+".mesh",FileAccess.WRITE)
	var a=mesh.surface_get_arrays(0)
	var count=mesh.surface_get_array_len(0)
	f.store_32(count)
	for id in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV]:
		f.store_buffer(a[id].to_byte_array())
	f.close()
	print(name," ",count)
func _v(p):return [p.x,p.y,p.z]
func _record(key:String,age:float,speed:float):
	var chain=PackedFloat32Array()
	for j in cat.rig.get_bone_count():
		var t=cat.global_transform*cat.rig.get_bone_pose(j)
		for v in [t.basis.x,t.basis.y,t.basis.z,t.origin]:chain.append_array([v.x,v.y,v.z])
	output.store_buffer(chain.to_byte_array())
	var feet=[]
	for p in cat.front_paws+cat.hind_paws:feet.append(_v(cat.to_global(p)))
	logs.append([label,key,age,speed,_v(cat.position),cat.rotation.y,feet,cat.pads._locked.duplicate(),[cat.flex_toes.x,cat.flex_toes.y],cat.walk_cycle,cat.pads._flight.duplicate()])
func hold(key,sec,v=0.,spin=0.):
	for i in roundi(sec/dt):
		cat.position+=cat.global_basis.z*v*dt
		cat.rotation.y+=spin*dt
		cat.pose(key,i*dt,v,0.,dt)
		_record(key,i*dt,v)
func cmd(key,sec,point=Vector3.ZERO):
	label=key
	life.command(key,point)
	for i in roundi(sec/dt):
		life.tick(dt,.29)
		_record(life.action,life.age,life.speed)
func main():
	var flags=OS.get_cmdline_user_args()
	var folder=ProjectSettings.globalize_path("res://../checks/v08/gait/")
	DirAccess.make_dir_recursive_absolute(folder)
	base=folder+flags[-1].validate_filename()
	geometry="--mesh" in flags
	cat=load("res://actors/feline.gd").new()
	props=load("res://props/objects.gd").new()
	life=load("res://systems/life.gd").new()
	for n in [cat,props,life]:root.add_child(n)
	var perch=Node3D.new()
	root.add_child(perch)
	perch.position=Vector3(-2.93,1.1,-3.14)
	perch.set_meta("size",Vector3(1.90,1.10,1.88))
	props.items.perch=perch
	life.setup(cat,props.items)
	if geometry:
		for n in [0,6,7,8]:
			cat.change_style(n)
			_mesh(cat.rig.get_node("Coat").mesh,"_skin"+str(n))
			# Bare skin is the contact surface.
		if "--dump-only" in flags:
			quit()
			return
	life.state.coat=int(flags[-2])
	cat.change_style(life.state.coat)
	dt=1./float(flags[-3])
	output=FileAccess.open(base+".bin",FileAccess.WRITE)
	if "--box" in flags:
		for offset in [.105,.175,.24,.325,.41,.49]:
			cat.position=props.items.box.position+Vector3(0.,0.,1.696)
			cat.rotation.y=PI
			cat.pads.reset()
			life.route.clear()
			life.speed=0.
			life._switch("sit",5.)
			for i in 55:life.tick(dt,.29)
			life.command("box")
			life.route[-1]=life._at("box")+Vector2(0.,offset)
			label=str(offset)
			for i in roundi(3.16/dt):
				life.tick(dt,.29)
				_record(life.action,life.age,life.speed)
		finalize()
		return
	label="straight"
	cat.room_items={}
	hold("sit",.5)
	hold("walk",1.1,.36)
	hold("walk",2.4,1.15)
	hold("walk",2.1,1.86)
	label="turn"
	hold("walk",.6,.12,4.15)
	hold("walk",1.,.96,-3.96)
	hold("walk",.48,.86,3.25)
	hold("walk",.42,0.,-4.15)
	hold("crawl",.97,.47)
	hold("sit",1.)
	cat.room_items=props.items
	cat.position=Vector3.ZERO
	cat.rotation.y=0.
	life.rng.seed=42897
	life.state.rapid=true
	life.state.fun=true
	life.state.food=.9
	life._switch("sit",7.6)
	cmd("window",7.)
	cmd("knead",15.5)
	cmd("feed",8.3)
	cmd("box",7.5)
	cmd("water",8.1)
	cmd("drink",4.4)
	cmd("back",3.8)
	cmd("sand",8.7)
	cmd("point",4.1,Vector3(-.91,0,.64))
	cmd("point",5.8,Vector3(2.21,0.,.26))
	cmd("point",4.1,Vector3(-.31,0.,1.28))
	cmd("play",5.3)
	cmd("rest",8.)
	cmd("box",6.6)
	finalize()
func finalize():
	output.close()
	var f=FileAccess.open(base+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(logs))
	f.close()
	print("Captured ",logs.size()," frames at ",roundi(1./dt)," Hz with ",cat.rig.get_bone_count()," bones")
	quit()
