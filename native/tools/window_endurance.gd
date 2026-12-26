extends SceneTree
## A seeded run through multiple in-game days with real room geometry and actors.
## Invoke via the native executable in editor mode:
## --headless --path game --script ../tools/window_endurance.gd -- --qa --seconds=3600
const ARC_ACTIONS := ["jump_up","bird_watch","perch_turn","jump_down"]
const REQUESTS := ["head","back","window","play","call","point","watch","feed",
	"rest","knead","water","sand","box","groom","pet","drink","lure","short_lure"]
const Timeouts := {"jump_up":1.32,"bird_watch":24.9,"perch_turn":1.32,"jump_down":1.24,"knead":5.54,"walk":18.32}
const FEATHER := Vector3(.64,.142,.21)
var habit
var cat
var room
var objects
var seedgen:=RandomNumberGenerator.new()
var errors:={}
var current_mode:="solo"
var actions:={}
var cues:={}
var seconds:=3600.
var trials:=48
var launches:=0
var landings:=0
var wire_held:=false
var feather:=Vector3.ZERO
var tick_count:=0
var jump_stats:={"dawn":0,"noon":0,"evening":0,"night":0,"rain":0}
var longest_action:={}
var max_speed:=0.
var airborne_hits:=0
var requests:=0
var min_step:=100.
var movements:=0.
var day_number:=0
var saved_root:=Vector3.ZERO
var dt:=1./30.
var commands_sent:={}
var elapsed:=0.
var pending_history:=[]
var body_clip:=0
var ground_clip:=0
var low_time:=0.
var empty_time:=0.
var hungry_time:=0.
var meal_log:=[]

func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):
		printerr("Use -- --qa")
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):seconds=arg.trim_prefix("--seconds=").to_float()
		elif arg.begins_with("--trials="):trials=arg.trim_prefix("--trials=").to_int()
	seedgen.seed=96456
	_run.call_deferred()

func _assert(pass_ok:bool,what:String):
	if pass_ok:return
	if not errors.has(what):
		printerr("FAIL ",current_mode," ",what," at ",snappedf(elapsed,.001)," s / ",habit.action," ",snappedf(habit.age,.003)," / ",cat.position," / ",pending_history)
	errors[what]=errors.get(what,0)+1

func _cue(key:String):
	cues[key]=cues.get(key,0)+1
	if current_mode=="solo" and key=="food":
		meal_log.append(["refill",snappedf(elapsed,.1),snappedf(habit.state.hour,.01)])
	match key:
		"invite_bird":
			launches+=1
			room.call_bird()
		"land":
			landings+=1
			_assert(cat.global_position.distance_to(cat.jump_goal_global)<.005,"bad touchdown")
		"catch_lure":_assert(wire_held,"captured an invisible lure")

func _action(action:String):
	actions[action]=actions.get(action,0)+1
	if current_mode=="solo" and action in ["eat","request_food"]:
		meal_log.append([action,snappedf(elapsed,.1),snappedf(habit.state.hour,.01),snappedf(habit.state.food,.01),snappedf(habit.state.hunger,.1)])
	if action=="jump_up":
		var phase:String=["dawn","noon","evening","night"][habit._period()]
		jump_stats[phase]+=1
		if habit.state.get("rain",false):jump_stats.rain+=1

func _frame():
	var step:=dt
	if current_mode=="interrupt":
		step=seedgen.randf_range(.009,.052)
		if tick_count%30==0:step=.115
	tick_count+=1
	elapsed+=step
	var old:=cat.global_position as Vector3
	var old_state:String=habit.action
	var old_age:float=habit.age
	var prior_day:=floori(elapsed/1800.)
	if current_mode=="solo":
		habit.state.hour=fposmod(5.+elapsed/75.,24.)
		habit.state.days=prior_day
		if tick_count%15==1:
			var next_rain:=int(elapsed/310.)%3==1
			if next_rain!=bool(habit.state.get("rain",false)):
				habit.state.rain=next_rain
				room.set_rain(next_rain)
			room.set_day(habit.state.hour)
			habit.state.trait=int(elapsed/600.)%3
	room.tick(step)
	if current_mode=="solo":
		if habit.state.food<.22:low_time+=step
		if habit.state.food<.001:empty_time+=step
		if habit.state.hunger>=90.:hungry_time+=step
	if wire_held:habit.lure_at(feather)
	habit.tick(step,.31+1.72*sin(.037*elapsed))
	var pos:Vector3=cat.global_position
	var dist:=old.distance_to(pos)
	var speed:=dist/step
	movements+=dist
	max_speed=maxf(speed,max_speed)
	longest_action[old_state]=maxf(longest_action.get(old_state,0.),old_age)
	_assert(pos.is_finite() and pos.y>=-.001,"invalid coordinates")
	_assert(pos.z>-4.1 and pos.z<=2.21 and absf(pos.x)<=3.451,"outside room")
	_assert(speed<13.3,"teleport")
	_assert(habit.action not in Timeouts or habit.age<Timeouts.get(habit.action,INF),"stalled "+habit.action)
	var in_window:bool=habit.in_perch_sequence()
	_assert(in_window==(habit.action in ARC_ACTIONS),"animation ownership mismatch")
	if in_window:
		_assert(not habit.lure.active and cat.sticker.is_empty(),"conflicting flight")
		if habit.action=="bird_watch" or habit.action=="perch_turn":
			_assert(pos.distance_to(habit.lookout.shelf_point)<.005,"missed perch marker")
	elif pos.y>.136:
		_assert(false,"left airborne")
	var local:Vector3=pos-room.perch.global_position
	if absf(local.x)<.951 and absf(local.z)<.941 and local.y<-.005:
		body_clip+=1
		_assert(false,"root inside cabinet")
	for toe in cat.front_paws+cat.hind_paws:
		var p:Vector3=cat.to_global(toe+Vector3(0,-.004,.075))
		_assert(p.is_finite(),"invalid paw")
		if p.y<-.005:
			ground_clip+=1
			_assert(false,"paw center below floor")
		var a:Vector3=p-room.perch.global_position
		if absf(a.x)<.94 and absf(a.z)<.93 and a.y<-.005:
			airborne_hits+=1
			_assert(false,"paw center inside cabinet")
	for k in ["play","hunger","sleep","toilet","thirst","bond"]:
		_assert(habit.state[k]>=0. and habit.state[k]<=100.,"need out of range")
	_assert(habit.state.food>=0. and habit.state.food<=1.,"stock out of range")
	if old_state=="jump_down" and habit.action!=old_state:
		_assert(launches*2==landings,"missing landing event")

func _advance(n:float):
	var end:=elapsed+n
	while elapsed<end:_frame()

func _until(action:String,limit:float):
	var end:=elapsed+limit
	while elapsed<end and habit.action!=action:_frame()
	_assert(habit.action==action,"failed to reach "+action)

func _settle():
	wire_held=false
	habit.lure_release()
	var limit:=elapsed+6.
	if habit.in_perch_sequence():habit.command("window")
	while habit.in_perch_sequence() and elapsed<limit:_frame()
	_assert(not habit.in_perch_sequence(),"never returned to floor")
	_assert(habit.lookout.pending.is_empty(),"orphaned deferred command")

func _request(key:String):
	requests+=1
	commands_sent[key]=commands_sent.get(key,0)+1
	pending_history.append(key)
	if pending_history.size()>7:pending_history.pop_front()
	if key in ["lure","short_lure"]:
		wire_held=true
		feather=FEATHER+Vector3(seedgen.randf_range(-1.,.3),0,seedgen.randf_range(-.7,.7))
		habit.lure_at(feather)
		if key=="short_lure":
			_advance(.08)
			wire_held=false
			habit.lure_release()
		return
	if wire_held:
		wire_held=false
		habit.lure_release()
	habit.command(key,Vector3(seedgen.randf_range(-5.,5.),0.,seedgen.randf_range(-5.,5.)))

func _stress():
	current_mode="interrupt"
	var stages:=["jump_up","bird_watch","perch_turn","jump_down"]
	for i in trials:
		habit.state.trait=i%3
		habit.state.hour=fposmod(i*6.7,24.)
		habit.state.rain=(i%4==0)
		room.set_day(habit.state.hour)
		room.set_rain(habit.state.rain)
		_request("window")
		_until("jump_up",17.)
		if stages[i%4]!="jump_up":
			_until("bird_watch",2.)
			if i%4>=2:
				_request("window")
				_until(stages[i%4],1.6)
		_advance(seedgen.randf_range(.11,.69))
		_request(REQUESTS[i%REQUESTS.size()])
		for k in seedgen.randi_range(1,7):
			_advance(seedgen.randf_range(.01,.115))
			_request(REQUESTS[seedgen.randi_range(0,REQUESTS.size()-1)])
		if i%6==4:habit._switch("stalk",.43)
		var limit:=elapsed+6.
		while habit.in_perch_sequence() and elapsed<limit:_frame()
		_advance(seedgen.randf_range(.04,1.6))
		_settle()
		_assert(cat.position.y<.14,"new task started in air")
		_assert(landings==launches*2,"interrupted landing mismatch")
	print("Interruption trials ",trials," requests ",requests," commands ",commands_sent)

func _run():
	room=load("res://interior/apartment.gd").new()
	cat=load("res://actors/feline.gd").new()
	objects=load("res://props/objects.gd").new()
	habit=load("res://systems/life.gd").new()
	for node in [room,cat,objects,habit]:root.add_child(node)
	objects.items.bird=room.bird
	objects.items.perch=room.perch
	habit.cue.connect(_cue)
	habit.changed.connect(_action)
	habit.setup(cat,objects.items)
	if not habit.lookout.available or not habit.memory.isolated:
		printerr("missing perch or no --qa")
		quit(1)
		return
	var t0:=Time.get_ticks_msec()
	for hr in [8.,13.,18.,23.]:
		var result:=[]
		for rainy in [false,true]:
			habit.state.hour=hr
			habit.state.rain=rainy
			for j in 3:
				habit.state.trait=j
				result.append(snappedf(habit.lookout.appeal(habit),.001))
		print("Window weights ",hr," clear then rainy by trait ",result)
	habit.state.rain=false
	habit.state.trait=0
	habit.state.hour=5.
	_advance(seconds)
	print("Autonomous ",seconds," seconds, actions ",actions)
	print("Perch visits by time ",jump_stats,", cues ",cues)
	print("Food low ",snappedf(low_time,.01),"s  empty ",snappedf(empty_time,.01),"s  hunger>=90 ",snappedf(hungry_time,.01),"s")
	print("Meal observations ",meal_log)
	if seconds>=1800.:
		_assert(actions.get("jump_up",0)>2,"no spontaneous watching")
		_assert(actions.get("knead",0)>0,"no spontaneous kneading")
		_assert(jump_stats.night==0,"spontaneous window visit after dark")
		_assert(actions.get("eat",0)>0 and actions.get("sleep",0)>0 and actions.get("dig",0)>0,"homeostatic behavior missing")
	_settle()
	_stress()
	print("Flights ",launches,"  landings ",landings,"  peak speed ",snappedf(max_speed,.01))
	print("Root/cabinet ",body_clip,"  paw/cabinet ",airborne_hits,"  paw under floor ",ground_clip)
	print("Steps ",tick_count,"  simulated time ",snappedf(elapsed,.01),"  real time ",(Time.get_ticks_msec()-t0)*.001,"s  errors ",errors)
	quit(0 if errors.is_empty() else 1)
