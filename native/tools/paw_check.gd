extends SceneTree
## Probes against the actual vessel cross-sections. 4 game units = 1 m.
## Only rigid walls and base count; neither food nor water nor loose granules are a wall.
const FOOT_RADIUS = .08
const FOOT_HEIGHT = .056
const CENTER = Vector3(0.,-.004,.075)
const BOWL = [[.0001,.012],[.199,.012],[.208,.007],[.22,.002],[.24,.002],
	[.248,.011],[.253,.024],[.276,.035],[.298,.06],[.316,.09],[.327,.135],
	[.3288,.148],[.326,.157],[.319,.162],[.309,.162],[.301,.155],[.298,.141],
	[.291,.113],[.279,.093],[.256,.07],[.221,.053],[.173,.05],[.001,.05]]
const LITTER = [[.0001,.006],[.52,.006],[.57,.016],[.598,.032],[.632,.164],
	[.638,.212],[.651,.224],[.654,.231],[.647,.243],[.631,.248],[.608,.246],
	[.597,.231],[.587,.168],[.549,.065],[.49,.047],[.0001,.047]]
const POSES = {"feed":"eat","water":"scoop","drink":"drink","sand":"dig"}
const INTERVAL=1./60.
const CASES=[Vector2(0.,0.),Vector2(-.19,1.73),Vector2(.18,-1.11),
	Vector2(1.18,.56),Vector2(-1.17,.46),Vector2(-1.32,-1.05),Vector2(2.21,-.28)]
var cat
var life
var props
var stats={}
var sample_count:=0
var job:=""
var stage:=""
var start_idx:=0
var timeouts:=0
var bowl_polygon:=PackedVector2Array()
var stand:=0.
var tray:=0.
var dig_hits:=0
var splash_hits:=0

func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):
		quit(1)
		return
	_run.call_deferred()

func _poly(values:Array,lower:float)->PackedVector2Array:
	var polygon:=PackedVector2Array()
	for p in values:
		polygon.append(Vector2(p[0],(p[1]-maxf(0.,p[1]-.077)*lower)*FOOT_RADIUS/FOOT_HEIGHT))
	return polygon

func _overlap(local:Vector3,kind:String)->float:
	var polygon=bowl_polygon
	var radius=Vector2(local.x,local.z).length()
	if kind=="litter":
		if maxf(absf(local.x),absf(local.z)/1.2)>.80 or local.y>.35:return -1.
		# _turned(profile=2) uses x=r cos^0.29; z=1.2r sin^0.29.
		var power:=2./.29
		radius=pow(pow(absf(local.x),power)+pow(absf(local.z)/1.2,power),1./power)
		var lower:=.87*(1.-smoothstep(.29,.56,absf(local.z))) if local.x<-.4 else 0.
		polygon=_poly(LITTER,lower)
	elif radius>.45 or local.y>.245:return -1.
	var p:=Vector2(radius,local.y*FOOT_RADIUS/FOOT_HEIGHT)
	var dist:=999.
	for j in polygon.size():
		var near:=Geometry2D.get_closest_point_to_segment(p,polygon[j-1],polygon[j])
		dist=minf(dist,p.distance_squared_to(near))
	var inside:=Geometry2D.is_point_in_polygon(p,polygon)
	return FOOT_RADIUS + (1. if inside else -1.)*sqrt(dist)

func _sample():
	life.tick(INTERVAL,.29)
	sample_count+=1
	var paws=cat.front_paws+cat.hind_paws
	for kind in ["food","water","litter"]:
		var origin:Vector3=props.items[kind].global_position
		if cat.position.distance_to(origin)>2.1:continue
		var key=kind+" "+stage
		if not stats.has(key):
			stats[key]={"hits":0,"inner":0,"strong":0,"peak":0.,"rear":0,"frames":0,"tag":"","counts":{}}
		var s:Dictionary=stats[key]
		var hit:=false
		for j in 4:
			var center:Vector3=cat.to_global(paws[j]+CENTER)
			var rel:Vector3=center-origin
			var delta:=_overlap(rel,kind)
			if delta<=0.:continue
			s.hits+=1
			hit=true
			if j>1:s.rear+=1
			if delta>.08:s.inner+=1
			if delta>.02:s.strong+=1
			var action_key=job+"_"+life.action
			s.counts[action_key]=s.counts.get(action_key,0)+1
			if delta>s.peak:
				s.peak=delta
				s.tag="%s, source %d paw %d at %s %.3fs local %s root %s yaw %.2f"%[job,start_idx,j,life.action,life.age,rel.snapped(Vector3.ONE*.001),cat.position.snapped(Vector3.ONE*.01),cat.rotation.y]
		if hit:s.frames+=1

func _trial(key:String,i:int):
	start_idx=i
	job=key
	var point:Vector2=CASES[i]
	if i==4 or i==5:point.x+=stand
	elif i==6:point.x-=tray
	cat.position=Vector3(point.x,0,point.y)
	cat.rotation.y=.29
	life.route.clear()
	life.destination=""
	life.speed=0.
	life._switch("sit",6.)
	for _j in 85:life.tick(INTERVAL,.29)
	life.command(job)
	# Optional spacing experiment changes the in-memory test route only.
	if not life.route.is_empty() and (stand!=0. or tray!=0.):
		var dest=life.route.back()
		if key=="sand":
			dest.x-=tray
		else:
			dest.x+=stand
		life.route=life.paths.route(point,dest)
		var target=life._at({"water":"water","drink":"water","feed":"food","sand":"litter"}[key])
		life.destination_yaw=life._angle(target-dest)
	stage="approach"
	for j in 900:
		_sample()
		if life.action!= "walk":break
	if life.action!=POSES[job]:
		print("Dock incomplete ",life.action)
		timeouts+=1
		return
	stage="use"
	for j in 720:
		_sample()
		if job=="water" and life.action=="notice":break
		if job=="sand" and life.action=="idle":break
		if life.action=="groom":break
	stage="depart"
	var out:Vector2=CASES[(i+1)%4]
	life.command("point",Vector3(out.x,0,out.y))
	for j in 900:
		_sample()
		if life.action!="walk":break

func _run():
	bowl_polygon=_poly(BOWL,0.)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stand="):stand=arg.trim_prefix("--stand=").to_float()
		if arg.begins_with("--tray="):tray=arg.trim_prefix("--tray=").to_float()
	cat=load("res://actors/feline.gd").new()
	props=load("res://props/objects.gd").new()
	life=load("res://systems/life.gd").new()
	for node in [cat,props,life]:root.add_child(node)
	life.setup(cat,props.items)
	life.cue.connect(func(id):
		if id=="sand":dig_hits+=1
		if id=="splash":splash_hits+=1)
	for key in POSES:
		for i in CASES.size():_trial(key,i)
	for key in stats:
		var s=stats[key]
		print("%s: %.1f mm peak, %d frames, %d contacts (%d rear, %d >5 mm, %d center inside) %s %s" % [key,s.peak*250.,s.frames,s.hits,s.rear,s.strong,s.inner,s.counts,s.tag])
	print("Frames ",sample_count,"  trials ",POSES.size()*CASES.size(),"  incomplete ", timeouts,"  sand ",dig_hits,"  splash ",splash_hits)
	var blocked=0
	for group in stats.values():blocked+=group.hits
	quit(0 if timeouts==0 and blocked==0 and dig_hits>0 and splash_hits>0 else 1)
