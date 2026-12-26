extends SceneTree
## Run on the native project with --headless --script .../window_check.gd -- --qa.
## --room uses the actual interior, otherwise test against only the marker pair.
## --strict turns the contact-volume audit into assertions.
const VESSELS=preload("res://props/objects.gd")
const CAT=preload("res://actors/feline.gd")
const MIND=preload("res://systems/life.gd")
const CORNER := Vector3(-2.93,1.10,-3.14)
const SHAPE := Vector3(1.9,1.10,1.88)
const ROOST := Vector3(-2.12,2.70,-5.42)
var actor
var life
var objects
var bird
var perch
var room
var args:=OS.get_cmdline_user_args()
var issues:={}
var phases:=[]
var audio:=[]
var frames:=0
var travel:=0.
var dt:=1./80.
var elapsed:=0.
var event_history:=[]
var strict:=false
var stamp:={}
var max_jump:=0.
var max_speed:=0.
var max_penetration:={}
var last_pads:=[]
var knead_extreme:=[0.,0.]
var knead_pairs:=0
var last_sign:=0.
var trigger_sounds:=0

func _initialize():
	if not args.has("--qa"):
		printerr("Use a disposable profile with -- --qa.")
		quit(1)
		return
	strict=args.has("--strict")
	_run.call_deferred()

func _fail(ok:bool,reason:String):
	if ok:return
	if not issues.has(reason):printerr("FAIL ",reason," at ",life.action," ",snappedf(life.age,.001)," root ",actor.position)
	issues[reason]=issues.get(reason,0)+1

func _cue(name:String):
	audio.append(name)
	if name=="invite_bird":
		trigger_sounds+=1
		if is_instance_valid(room):room.call_bird()
	if name=="land":
		_fail(life.lookout.grounded,"landing signaled while in air")
		_fail(actor.global_position.distance_to(actor.jump_goal_global)<.001,"landing without destination contact")

func _phase(name:String):
	phases.append(name)
	event_history.append("%s %.3f"%[name,elapsed])

func _measure_foot():
	var pads=actor.front_paws+actor.hind_paws
	var dif=actor.front_paws[0].y-actor.front_paws[1].y
	if life.action=="knead" and life.age>.5 and life.age<4.83:
		var sg:=signf(dif)
		if absf(dif)>.025:
			if sg!=last_sign:knead_pairs+=1
			last_sign=sg
		knead_extreme[0]=minf(knead_extreme[0],dif)
		knead_extreme[1]=maxf(knead_extreme[1],dif)
	var current:=[]
	for i in 4:
		var world:Vector3=actor.to_global(pads[i]+Vector3(0.,-.004,.075))
		_fail(world.is_finite(),"non-finite paw")
		var local:Vector3=world-perch.global_position
		var outside_x:=maxf(0.,absf(local.x)-SHAPE.x*.5)
		var outside_z:=maxf(0.,absf(local.z)-SHAPE.z*.5)
		var edge:=Vector2(outside_x,outside_z).length()
		var label=life.action+("_fore" if i<2 else "_hind")
		if edge<.08:
			var depth:=.056*sqrt(maxf(0.,1.-pow(edge/.08,2.)))-local.y
			if depth>max_penetration.get(label,0.):
				max_penetration[label]=depth
				stamp[label]="%d %.3f paw %s"%[i,life.age,world.snapped(Vector3.ONE*.001)]
			if strict:_fail(depth<.021,"paw inside perch: "+label)
		if strict:_fail(world.y>=.034,"paw below ground")
		current.append(world)
	last_pads=current

func _tick():
	frames+=1
	elapsed+=dt
	if is_instance_valid(room):room.tick(dt)
	var prior:Vector3=actor.global_position
	life.tick(dt,.29)
	var cur:Vector3=actor.global_position
	var span:=cur.distance_to(prior)
	travel+=span
	max_speed=maxf(max_speed,span/dt)
	_fail(span<12.*dt+.012,"root teleport")
	_fail(cur.is_finite() and cur.y>=-.001,"root invalid")
	_fail(absf(cur.x)<=3.451 and cur.z>=-3.21 and cur.z<=2.21,"outside navigable world")
	_fail(life.in_perch_sequence() or cur.y<.14,"ground action in air")
	if life.action in ["jump_up","jump_down"]:max_jump=maxf(max_jump,cur.y)
	if life.action in ["bird_watch","perch_turn"]:
		_fail(cur.distance_to(life.lookout.shelf_point)<.001,"position drifts over perch")
	if not room and is_instance_valid(bird):
		bird.global_position=ROOST+Vector3(.72*sin(elapsed*2.26),.15*cos(elapsed*1.27),0.)
	_measure_foot()

func _advance(time:float):
	for i in ceili(time/dt):_tick()

func _until(key:String,limit:=15.) -> bool:
	for i in ceili(limit/dt):
		if life.action==key:return true
		_tick()
	_fail(false,"missing "+key)
	return false

func _check_arc():
	travel=0.
	life.command("window")
	print("Approach route ",life.route)
	_until("jump_up")
	var to_launch:=elapsed
	var travel_to_launch:=travel
	_fail(life.lookout.active,"inactive ascent")
	_fail(actor.global_position.distance_to(life.lookout.floor_point)<.059,"bad start")
	_until("bird_watch",2.)
	var angle_min:=1.4
	var angle_max:=-1.4
	for i in ceili(3.2/dt):
		_tick()
		angle_min=minf(angle_min,actor.head_yaw)
		angle_max=maxf(angle_max,actor.head_yaw)
	if not room:
		_fail(angle_max-angle_min>.2,"head does not track bird")
		bird.hide()
		var last:Vector3=life.lookout.last_sight
		_advance(.82)
		_fail(life.lookout.last_sight==last,"follows invisible bird")
		bird.show()
	print("Rise travel %.3f, approach %.2fs, height %.3f, yaw %.3f to %.3f"%[travel_to_launch,to_launch,max_jump,angle_min,angle_max])
	_until("perch_turn",21.)
	_until("jump_down",2.)
	_until("idle",2.)
	_fail(phase_order(),"flight order")
	_fail(audio.count("land")==2,"expected two landings")
	_fail(0<audio.count("chirrup") and audio.count("chirrup")<4,"missing or excessive chatter")
	print("Visit ",event_history)
	print("Signals ",audio)
	_fail(actor.global_position.distance_to(life.lookout.floor_point)<.01,"missed floor endpoint")

func phase_order()->bool:
	var takeoff=phases.find("jump_up")
	var seated=phases.find("bird_watch")
	var turn=phases.find("perch_turn")
	var drop=phases.find("jump_down")
	return takeoff>=0 and takeoff<seated and seated<turn and turn<drop

func _check_knead():
	life.command("knead")
	_until("knead",16.)
	_check_pad()
	var mark:Vector3=actor.global_position
	_until("sleep",6.)
	_fail(actor.global_position.distance_to(mark)<.003,"jumping from knead to sleep")
	_fail(audio.has("purr"),"no purr while kneading")
	if strict:_fail(knead_pairs>=5,"no alternating toe motion")
	print("Kneading ",knead_pairs," alternations; range ",knead_extreme)
	life.command("knead")
	_fail(life.action=="knead","did not settle directly when already on pad")
	_advance(2.)
	life.command("pet")
	_advance(.08)
	_fail(life.action=="lean","kneading interrupted badly")

func _check_pad():
	_fail(actor.global_position.y>.1 and actor.global_position.y<.14,"not on pad")
	_fail(life._here().distance_to(life._at("bed"))<.12,"kneads off cushion")

func _check_queue():
	phases.clear()
	audio.clear()
	life.command("window")
	_until("jump_up")
	_advance(.43)
	life.command("food")
	life.command("feed")
	life.lure_at(Vector3(-.4,.14,.7))
	life.lure_release()
	life.command("head")
	_fail(life.action=="jump_up","premature airborne interrupt")
	_until("jump_down",3.)
	_advance(.41)
	_fail(life.action=="jump_down","airborne descent incomplete")
	life.command("sand")
	_fail(actor.sticker=="","stale paper while in air")
	_until("dig",14.)
	_fail(not phases.has("reach") and not phases.has("eat"),"earlier deferred command ran")
	_fail(audio.count("land")==2,"no landing on interrupt")
	life.command("window")
	_until("bird_watch")
	life.command("window")
	_until("jump_down",2.)
	life.command("play")
	life.command("call")
	for i in ceili(9./dt):
		life.lure_at(Vector3(-.31,.17,.26))
		_tick()
		if life.action=="hold_lure":break
	_fail(life.action=="hold_lure","lure refused after dismount")
	life.lure_release()
	_advance(1.7)
	print("Interruptions ",phases)

func _run():
	actor=CAT.new()
	objects=VESSELS.new()
	life=MIND.new()
	for node in [actor,objects,life]:root.add_child(node)
	if args.has("--room"):
		room=load("res://interior/apartment.gd").new()
		root.add_child(room)
		bird=room.bird
		perch=room.perch
	else:
		perch=Node3D.new()
		bird=Node3D.new()
		root.add_child(perch)
		root.add_child(bird)
		perch.position=CORNER
		bird.position=ROOST
		perch.set_meta("size",SHAPE)
	objects.items.perch=perch
	objects.items.bird=bird
	life.setup(actor,objects.items)
	life.cue.connect(_cue)
	life.changed.connect(_phase)
	print("Lookout ",life.lookout.available," floor ",life.lookout.floor_point," top ",life.lookout.shelf_point)
	if not life.lookout.available:quit(2);return
	_check_arc()
	_check_knead()
	_check_queue()
	print("Maximum speed %.3f, perch penetration game units "%max_speed,max_penetration,stamp)
	print("Steps ",frames,", faults ",issues)
	quit(0 if issues.is_empty() else 1)
