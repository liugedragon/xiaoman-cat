extends SceneTree
## Fixed-rate independent motion and contact sampling. No user profiles written.
const DT=1./60.
var cat
var props
var life
var joints:FileAccess
var frames=[]
var label=""
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):
		quit(1);return
	main.call_deferred()
func _v(v):
	return [v.x,v.y,v.z]
func remember(key,age,speed):
	var chain=PackedFloat32Array()
	for j in cat.rig.get_bone_count():
		var t=cat.rig.get_bone_pose(j)
		for v in [t.basis.x,t.basis.y,t.basis.z,t.origin]:
			chain.append(v.x);chain.append(v.y);chain.append(v.z)
	joints.store_buffer(chain.to_byte_array())
	var f=[]
	for p in cat.front_paws+cat.hind_paws:f.append(_v(cat.to_global(p)))
	var v=cat.tongue
	frames.append([label,key,age,speed,_v(cat.global_position),cat.rotation.y,cat.side,f,
		_v(v.position),_v(v.scale),v.rotation.x,v.visible,cat.walk_cycle,cat.lift,cat.pads._locked.duplicate(),cat.pads._flight.duplicate()])
func hold(key,sec,v=0.,spin=0.,drift=true):
	for i in roundi(sec/DT):
		if drift:cat.position+=cat.global_basis.z*v*DT
		cat.rotation.y+=spin*DT
		cat.pose(key,i*DT,v,0.,DT)
		remember(key,i*DT,v)
func cmd(key,sec,point=Vector3.ZERO):
	life.command(key,point)
	for i in roundi(sec/DT):
		life.tick(DT,.29)
		remember(life.action,life.age,life.speed)
func main():
	cat=load("res://actors/feline.gd").new()
	props=load("res://props/objects.gd").new()
	life=load("res://systems/life.gd").new()
	for n in [cat,props,life]:root.add_child(n)
	life.setup(cat,props.items)
	var name=OS.get_cmdline_user_args()[-1]
	var path=ProjectSettings.globalize_path("res://../checks/anatomy/locks_"+name)
	joints=FileAccess.open(path+".bin",FileAccess.WRITE)
	label="straight"
	hold("sit",1.)
	hold("walk",2.77,1.15)
	hold("walk",1.2,1.47)
	hold("walk",.56)
	hold("crawl",2.,.55)
	hold("idle",.8)
	label="turn"
	hold("walk",.25,0.,4.15)
	hold("walk",.35,.28,3.65)
	hold("walk",.8,1.15,1.5)
	hold("walk",.6,1.15,-1.0)
	hold("walk",.75,0.,-4.15)
	hold("sit",1.)
	label="rest"
	hold("sleep",2.7)
	hold("stretch",2.85)
	hold("sit",1.6)
	hold("groom",4.8)
	label="interrupt"
	for i in 6:
		cat.side=-1 if i%2 else 1
		hold("groom",.4+.128*i)
		hold("alert",.211)
		hold("walk",.55,.92,-1.1)
		hold("stalk",.83)
		hold("pounce",.67)
		hold("lean",.55)
	label="route"
	cat.room_items=props.items
	cat.position=Vector3.ZERO
	cat.rotation.y=0.
	life.state.rapid=true
	life.state.fun=true
	life.state.food=.83
	for job in [["box",6.],["feed",8.],["water",10.5],["drink",6.],["rest",7.3],["sand",8.35],["head",4.8],["back",5.],["play",4.45]]:
		cmd(job[0],job[1])
	label="switch"
	for j in 4:
		cmd("head",.35+.22*j)
		cmd("pet",.14)
		cmd("water",3.21+.19*j)
		cmd("sand",.97+j*.3)
		cmd("feed",2.4)
		cmd("drink",1.55)
	joints.close()
	var list=FileAccess.open(path+".json",FileAccess.WRITE)
	list.store_string(JSON.stringify(frames))
	list.close()
	print("captured ",frames.size()," frames")
	quit(0)
