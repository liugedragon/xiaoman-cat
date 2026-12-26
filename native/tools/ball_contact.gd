extends SceneTree
## Check the passive pad / yarn contacts independently of hunting.
const PAW=preload("res://systems/paw_ball.gd")
var cat
var props
var life
var clip:=0
var contacts:=0
var samples:=0
var impact_frames:=0
var worst:=0.
var worst_setup:=[]
var marks:=[]
var qa=OS.get_cmdline_user_args().has("--qa")
var faults:=[]
var rng:=RandomNumberGenerator.new()
var case_name:=""

func _initialize():
	if not qa:
		quit(2)
		return
	_run.call_deferred()

func _ok(condition:bool,what:String):
	if not condition:
		printerr("FAIL ",what)
		faults.append(what)

func _cue(name:String):
	if name=="ball":
		contacts+=1
		marks.append(life.action)

func _inspect():
	if life.action not in PAW.MODES or life.dragging_ball or life.destination=="pounce":return
	var ball:Vector3=props.items.ball.global_position
	for i in 4:
		samples+=1
		var pivot:Vector3=cat.front_paws[i] if i<2 else cat.hind_paws[i-2]
		var pad:Vector3=cat.to_global(pivot+PAW.PIVOT_TO_PAD)
		var diff:=ball-pad
		var height:float=diff.y/(PAW.PAW_HALF_HEIGHT+life.ball_y)
		var radius:float=(PAW.PAW_RADIUS+life.ball_y)*sqrt(maxf(0.,1.-height*height))
		var overlap:=radius-Vector2(diff.x,diff.z).length()
		if overlap>.0001:
			clip+=1
			if overlap>worst:
				worst=overlap
				worst_setup=[case_name,life.action,life.age,i,cat.position,pad,ball]

func _tick(dt:=1./60.):
	life.tick(dt,.29)
	_inspect()

func _until(key:String,time:float):
	for i in int(time*60):
		if life.action==key:return
		_tick()
	_ok(false,"Timeout reaching "+key)

func _position(x:float,z:float):
	cat.position=Vector3(x,0,z)
	life.ball_speed=Vector2.ZERO
	life.ball_up=0.
	life.speed=0.
	life.dragging_ball=false
	life.destination=""
	life.route.clear()
	life._switch("sit",3.)
	cat.rotation.y=0.
	for i in 50:_tick()

func _simple(held:bool):
	case_name="held" if held else "straight"
	_position(0.,0.)
	var p:=Vector3(-.147,.122,.982)
	props.items.ball.position=p
	var before:=contacts
	life.command("point",Vector3(0.,0.,1.42))
	life.dragging_ball=held
	for i in 119:_tick()
	var d:=p.distance_to(props.items.ball.position)
	if held:
		_ok(d<.00001 and contacts==before,"Dragged toy moved")
	else:
		_ok(d>.28 and contacts>before,"No passive touch on walk")
	print(case_name," displacement ",d,"  audio events ",contacts-before)
	life.dragging_ball=false

func _landing():
	case_name="landing"
	_position(0.,0.)
	life.command("window")
	_until("bird_watch",10.)
	var marker:Vector3=life.lookout.floor_point
	var paw=Vector3(-.154,0.,.622).rotated(Vector3.UP,life.lookout.heading_down)
	var p:Vector3=marker+Vector3.UP*life.ball_y+paw
	props.items.ball.global_position=p
	life.ball_speed=Vector2.ZERO
	life.ball_up=0.
	var baseline:=contacts
	life.command("window")
	_until("jump_down",2.)
	_until("idle",2.)
	var d:=p.distance_to(props.items.ball.global_position)
	print("Landing displacement ",d,"  audio events ",contacts-baseline)
	_ok(d>.14 and contacts>baseline and marks.back()=="jump_down","Unresolved dismount ball")
	_ok(life.state.moments.get("brush_ball",0)>0,"No passive contact recorded")

func _run():
	rng.seed=33831
	cat=load("res://actors/feline.gd").new()
	props=load("res://props/objects.gd").new()
	life=load("res://systems/life.gd").new()
	for node in [cat,props,life]:root.add_child(node)
	var post:=Node3D.new()
	post.position=Vector3(-2.93,1.10,-3.14)
	root.add_child(post)
	props.items["perch"]=post
	life.setup(cat,props.items)
	life.cue.connect(_cue)
	_simple(false)
	_simple(true)
	_landing()
	var baseline:=contacts
	for trial in 84:
		case_name="route "+str(trial)
		_position(0.,0.)
		var a:=rng.randf_range(-PI,PI)
		var offset:=Vector3(rng.randf_range(-.18,.18),life.ball_y,rng.randf_range(.48,1.21)).rotated(Vector3.UP,a)
		if not life.paths.is_clear(Vector2(offset.x,offset.z),.17):continue
		props.items.ball.position=offset
		life.command("point",Vector3(0,0,1.47).rotated(Vector3.UP,a))
		for i in 115:_tick(rng.randf_range(.009,.029))
		_ok(life.paths.is_clear(life._at("ball"),.119),"Ball exited a valid position")
	_ok(worst<.012,"Significant overlap")
	print("Random path contacts ",contacts-baseline,"  sampled feet ",samples,"  penetrations ",clip,"  peak mm ",worst*250.,"  setup ",worst_setup)
	print("Ball faults ",faults.size())
	quit(1 if not faults.is_empty() else 0)
