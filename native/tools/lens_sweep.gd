extends SceneTree
var room
var life
var lens
var cat
var props
var root3d
var stats={}
var watched=0.
var bird_visible_s=0.
var ready_qa=false

func _initialize():run.call_deferred()

func run():
	if not OS.get_cmdline_user_args().has("--qa"):
		printerr("Use -- --qa")
		quit(1)
		return
	root3d=Node3D.new()
	root.add_child(root3d)
	room=load("res://interior/apartment.gd").new()
	props=load("res://props/objects.gd").new()
	cat=load("res://actors/feline.gd").new()
	life=load("res://systems/life.gd").new()
	lens=load("res://systems/lens.gd").new()
	for node in [room,cat,props,lens,life]:root3d.add_child(node)
	props.items.perch=room.perch
	props.items.bird=room.bird
	life.setup(cat,props.items)
	assert(life.memory.isolated)
	life.cue.connect(_cue)
	room.bird_chirp.connect(_register)
	life.state.hour=9.5
	life.state.quality=1
	root.msaa_3d=Viewport.MSAA_DISABLED
	root.use_taa=true
	room.set_day(life.state.hour)
	for j in 3:update(.03)
	lens.tick(1.,life,cat,room,false)
	root.size=Vector2i(1440,900)
	for fps in [12.,24.,30.,60.,120.]:
		lens.reset_cam()
		var dt=1./fps
		var misses=0
		var count=0
		var maxyaw=0.
		var maxzoom=0.
		var top=1.
		var bottom=0.
		var max_motion=0.
		var previous=Vector3.ZERO
		var in_air=false
		var watched=0.
		life.command("window")
		for j in int(28.*fps):
			var angle=lens.yaw
			var z0=lens.fov
			update(dt)
			if not life.in_perch_sequence():
				if watched>.25:break
				continue
			if life.action=="bird_watch":watched+=dt
			var box=lens.get_viewport().get_visible_rect()
			var points=[]
			for i in 2:
				var s=i*2-1
				points.append(cat.skull.to_global(Vector3(.264*s,.348,-.055)))
				points.append(cat.to_global(cat.front_paws[i]+Vector3(0.,-.066,.133)))
				points.append(cat.to_global(cat.hind_paws[i]+Vector3(0.,-.061,.133)))
			count+=1
			maxyaw=maxf(maxyaw,absf(angle_difference(angle,lens.yaw))/dt)
			maxzoom=maxf(maxzoom,absf(z0-lens.fov)/dt)
			if previous!=Vector3.ZERO:max_motion=maxf(max_motion,lens.position.distance_to(previous)/dt)
			previous=lens.position
			var off=false
			for p in points:
				var q=lens.unproject_position(p)/box.size
				if minf(q.x,q.y)<0. or maxf(q.x,q.y)>1.:off=true
				top=minf(top,q.y)
				bottom=maxf(bottom,q.y)
			if off:misses+=1
		print("fps ",fps," labels ",count," misses ",misses," y range ",snappedf(top,.001),"..",snappedf(bottom,.001)," max change fov: ",snappedf(maxzoom,.01),"/s; cam speed ",snappedf(max_motion,.01),"; yaw ",snappedf(maxyaw,.01))
		assert(watched>1.)
		await process_frame
	quit()

func update(dt):
	room.tick(dt)
	life.tick(dt,lens.yaw)
	props.tick(dt,life,cat)
	room.set_contact(cat)
	lens.tick(dt,life,cat,room,false)
func _cue(key):
	if key=="invite_bird":room.call_bird()
func _register():stats.chirp=true
