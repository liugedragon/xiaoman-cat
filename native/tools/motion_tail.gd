extends SceneTree
var checks={}
var max_bend:=0.
var max_stretch:=0.
var fail_frames:=0
var tick:=0
var hits:={}
var worst:={}
var worst_angle=[]
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):
		quit(1)
		return
	run.call_deferred()
func run():
	var cat=load("res://actors/feline.gd").new()
	var props=load("res://props/objects.gd").new()
	var life=load("res://systems/life.gd").new()
	root.add_child(cat)
	root.add_child(props)
	root.add_child(life)
	life.setup(cat,props.items)
	cat.room_items=props.items
	var model=cat.tail_contact
	for key in ["box","water","rest","sand","feed","head","back","play","box","watch","rest","point","drink","box","head","rest","call"]:
		var err=0.
		life.command(key,Vector3(.5,0.,1.))
		for i in 255:
			life.tick(1./30.,0.)
			var prev=Vector3.ZERO
			var path=model.joints
			var hit=false
			tick+=1
			for j in 13:
				var delta=path[j+1]-path[j]
				max_stretch=maxf(max_stretch,absf(.101-delta.length()))
				if j>0 and delta.angle_to(prev)>max_bend:
					max_bend=delta.angle_to(prev)
					worst_angle=[key,i,j]
				prev=delta
				for a in [0.,.5,1.]:
					var p=path[j].lerp(path[j+1],a)
					var radius=.076-.029*(j+a)/13.
					for k in model.kinds.size():
						var gap=model._prop(p,k,radius).distance_to(p)
						var shape=model.kinds[k]
						if gap>.001:
							hit=true
							if gap>worst.get(shape,0.):
								worst[shape]=gap
								hits[shape]=[key,i,j,p,life.action,cat.position]
						err=maxf(err,gap)
			if hit:fail_frames+=1
		checks[key]=maxf(checks.get(key,0.),err)
	print("Frames ",tick," risk ",fail_frames," max bend ",rad_to_deg(max_bend)," at ",worst_angle," stretch ",max_stretch)
	print("Worst corrections ",worst," at ",hits)
	print("By action ",checks)
	var out=FileAccess.open(ProjectSettings.globalize_path("res://../checks/motion_tail.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify({"tested":tick,"risk":fail_frames,"angle_deg":rad_to_deg(max_bend),"stretch":max_stretch,"gaps":checks}))
	out.close()
	quit()
