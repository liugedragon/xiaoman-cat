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
	await shot("home")
	life.command("window")
	for i in 920:
		update(.025)
		var k=life.action
		var t=life.age
		if k=="walk" and not stats.has(k) and life.cat.position.x< -2.62:
			stats[k]=true
			await shot(k)
		if k in ["jump_up","jump_down","perch_turn"]:
			for value in [.14,.43,.61,.81,.97,1.08]:
				if absf(t-value)<.013:
					var id=k+str(value)
					if not stats.has(id):
						stats[id]=true
						await shot(id)
		if k=="bird_watch":
			watched+=.025
			if room.bird.visible:
				var screen=lens.unproject_position(room.bird.global_position)
				if screen.x>0 and screen.y>0 and screen.x<root.size.x and screen.y<root.size.y:bird_visible_s+=.025
			if t>.66 and not stats.has("landed"):
				stats.landed=true
				await shot("landed")
			if t>2.99 and not stats.has("cloudy"):
				stats.cloudy=true
				room.set_rain(true)
				await shot("rain")
				room.set_rain(false)
			if t>4.9 and not stats.has("dim"):
				stats.dim=true
				room.set_day(20.1)
				await shot("night")
				cat.change_style(5)
				await shot("night-black")
				room.set_day(9.5)
				cat.change_style(0)
			if t>8.86 and not stats.has("depart"):
				stats.depart=true
				await shot("depart")
			if t>11.9 and not stats.has("empty"):
				stats.empty=true
				await shot("empty")
		if k=="idle" and watched>1.0:
			await shot("finish")
			break
	print("Events ",stats.keys())
	print("ON THE PERCH ",watched," SCREEN BIRD TIME ",bird_visible_s)
	assert(watched>2.5 and stats.has("landed") and stats.has("chirrup"))
	assert(stats.has("jump_down0.61"))
	quit()

func _register():stats.chirp=true

func _cue(key):
	if key=="invite_bird":room.call_bird()
	if key in ["land","chirrup"]:stats[key]=true

func update(dt):
	room.tick(dt)
	life.tick(dt,lens.yaw)
	props.tick(dt,life,cat)
	room.set_contact(cat)
	lens.tick(dt,life,cat,room,false)

func shot(k):
	print(k, " cam=",lens.position," cat=",cat.position)
	if DisplayServer.get_name()=="headless":return
	for j in 9:await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("E:/cat/native/checks/visit-"+k+".png")==OK)
