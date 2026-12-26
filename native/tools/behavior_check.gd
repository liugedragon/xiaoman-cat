extends SceneTree
## Integration checks for the live feather, interrupted grooming and habit memory.
## Start with --headless --path game --script ../tools/behavior_check.gd -- --qa.
var life
var cat
var cue_log:= []
var actions:= []
var issues:= []
var held:=false
var frames:=0
var world_lure:=Vector3.ZERO

func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):
		printerr("Use isolated mode -- --qa")
		quit(1)
		return
	_run.call_deferred()

func _check(condition, detail):
	if not condition:
		issues.append(detail)
		printerr("FAIL ",detail)

func _show_lure(pos:Vector3):
	held=true
	world_lure=pos

func _hide_lure():
	held=false
	life.lure_release()

func _frame():
	frames+=1
	if held:
		life.lure_at(world_lure)
	life.tick(1./40.,.29)
	if not cat.position.is_finite() or absf(cat.position.x)>3.451 or absf(cat.position.z)>2.21:
		_check(false, "Left safe floor "+str(cat.position))
		quit(1)

func _advance(seconds:float):
	for i in ceili(seconds*40.):_frame()

func _until(kind:String,limit:float):
	for i in ceili(limit*40.):
		if life.action==kind:return true
		_frame()
	_check(false,"Expected "+kind+", found "+life.action+" at "+str(cat.position))
	return false

func _cue(key:String):
	cue_log.append(key)
	if key=="catch_lure":
		var paw=cat.to_global(cat.front_paws[0 if cat.side<0 else 1])
		_check(paw.distance_to(world_lure)<.162,"Captured without reaching the feather")
		_check(held,"Captured after release")

func _memory_roundtrip():
	var actual:=ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var safe:=ProjectSettings.globalize_path("res://../checks/life_fixture/XiaomanWindow").simplify_path().trim_suffix("/")
	if actual.to_lower()!=safe.to_lower():
		print("Persistence skipped outside disposable test fixture.")
		return
	var io=load("res://systems/memory.gd").new()
	io.isolated=false
	var old=io.defaults()
	old.erase("bond")
	old.erase("places")
	old.profile_version=1
	old.likes=19
	old.name="小喜"
	old.journal=["groom","play"]
	old.extension=Vector3(1.,2.,3.)
	_check(io.store(old)==OK,"Could not make profile v1")
	var data=io.read_profile()
	_check(data.profile_version==2 and data.bond>12.,"Did not migrate previous bond")
	_check(data.journal==old.journal and data.name==old.name and data.extension==old.extension,"Migration lost old fields")
	data.bond=61.88
	data.places[1][0]=.84
	data.places[0][1]=.54
	_check(io.store(data)==OK,"Could not save migrated habits")
	var saved=io.read_profile()
	_check(saved.places==data.places and is_equal_approx(saved.bond,data.bond),"Did not preserve learned preferences")
	print("Profile v1 to v2 migration + extension + place preferences OK")

func _chase_trials():
	# All placements deliberately have space for both the cat and a paw.
	var rng:=RandomNumberGenerator.new()
	rng.seed=187102
	var trials:=0
	var longest:=0.
	for i in 48:
		var p:=Vector2(rng.randf_range(-2.85,2.55),rng.randf_range(-1.25,2.08))
		if not life.paths.is_clear(p,.205):continue
		cue_log.clear()
		actions.clear()
		life.state.trait=i%3
		_show_lure(Vector3(p.x,rng.randf_range(.08,.22),p.y))
		var start:=frames
		_frame()
		var ok:bool=_until("hold_lure",12.)
		longest=maxf(longest,(frames-start)/40.)
		if not ok:
			print("Unreachable test lure ",p," actions ",actions)
		_check(cue_log.count("catch_lure")==1, "Capture count at "+str(p))
		trials+=1
		_hide_lure()
		_advance(.72)
	print("Feather placements ",trials," longest seconds ",longest)
	# Move continuously, including sudden jumps and stops, then release during pursuit.
	var min_distance:=INF
	for i in 910:
		var x:=2.04*sin(i*.031)
		var z:=1.09*cos(i*.065)
		if not life.paths.is_clear(Vector2(x,z),.12): continue
		_show_lure(Vector3(x,.14+.06*sin(i*.12),z))
		_frame()
		_check(life.paths.is_clear(life._here(),.252),"Cat inside a solid prop")
		min_distance=minf(min_distance,cat.position.distance_to(world_lure))
	_hide_lure()
	_advance(2.23)
	_check(not life.lure.active,"Unreleased after moving target")
	print("Moving feather closest approach ",min_distance)

func _run():
	_memory_roundtrip()
	cat=load("res://actors/feline.gd").new()
	root.add_child(cat)
	var equipment=load("res://props/objects.gd").new()
	root.add_child(equipment)
	life=load("res://systems/life.gd").new()
	root.add_child(life)
	life.cue.connect(_cue)
	life.changed.connect(func(key):actions.append(key))
	life.setup(cat,equipment.items)
	_check(life.memory.isolated,"Expected isolated save")
	var seen:=[]
	for hour in [6.,12.,18.,23.]:
		life.state.hour=hour
		seen.append(life.favorite_place())
	print("Initial preferences morning noon evening night ",seen)
	_check(seen[0]!=seen[3] and seen[2]!=seen[3],"No daily preference change")
	life.state.hour=6.
	life.command("groom")
	_advance(1.71)
	var progress=life.age
	life.command("call")
	_check(life.action=="alert","Calling during grooming should pause it")
	_until("groom",2.)
	_check(life.age>=progress,"Grooming restarted instead of resuming")
	life.command("call")
	life.command("feed")
	_advance(2.)
	_check(life.interrupted.is_empty(),"Interrupted task survived a conflicting command")
	life.command("water")
	_until("wet",6.)
	_advance(.51)
	var paw=cat.side
	life.command("call")
	_until("wet",2.)
	_check(cat.side==paw and life.age>=.5,"Lost the wet paw during interruption")
	life.command("point",Vector3(0,0,0))
	_advance(3.5)
	print("Interruptions resumed ",life.state.moments.get("resume_groom"))
	actions.clear()
	cue_log.clear()
	var prior_yaw:float=cat.head_yaw
	var planned_yaw:=angle_difference(cat.rotation.y,life._angle(Vector2(1.87,.93)-life._here()))
	_show_lure(Vector3(1.87,.125,.93))
	_advance(.16)
	print("Head yaw ",prior_yaw," to ",cat.head_yaw," target ",planned_yaw)
	_check(absf(cat.head_yaw-planned_yaw)<absf(prior_yaw-planned_yaw),"Head did not turn to the moving feather")
	_until("strike_lure",6.)
	_advance(.07)
	_show_lure(Vector3(-1.06,.182,1.76))
	_until("seek_lure",1.52)
	_check(not cue_log.has("catch_lure"),"Feather moved away but cat still caught it")
	_until("hold_lure",8.5)
	_advance(2.5)
	_check(cue_log.count("catch_lure")==1,"One stationary target should give exactly one capture")
	_show_lure(Vector3(1.46,.22,-.36))
	_advance(.43)
	_until("hold_lure",8.5)
	_check(cue_log.count("catch_lure")==2,"Reacquisition did not result in a second capture")
	_hide_lure()
	_advance(1.65)
	_check(not life.lure.active and life.action=="groom","Did not exit after a catch")
	print("Feather pursuit and real hits ",actions," ",cue_log)
	actions.clear()
	cue_log.clear()
	for visit in 2:
		life.command("box")
		_until("box",8.)
		_advance(6.)
	print("Two morning returns ",life.state.places[0]," preferred ",life.favorite_place())
	_check(life.favorite_place()=="纸箱","Morning box experience did not change preference")
	life.state.hour=23.
	_check(life.favorite_place()=="软垫","Learning did not distinguish time of day")
	life.state.hour=6.
	_show_lure(Vector3(.15,.105,1.44))
	_until("hold_lure",9.)
	_check(cue_log.has("catch_lure"),"Could not leave the carton to chase")
	_hide_lure()
	life.command("rest")
	_until("sleep",7.)
	_show_lure(Vector3(-1.,.08,.87))
	_until("hold_lure",10.)
	_hide_lure()
	_advance(1.8)
	_check(cue_log.count("catch_lure")==2,"Could not leave the bed to chase")
	print("Carton and bed approach ",actions)
	actions.clear()
	cue_log.clear()
	_show_lure(equipment.items.water.position+Vector3(0,.15,0))
	_advance(3.5)
	_check(not cue_log.has("catch_lure"),"Caught feather inside inaccessible water dish")
	_hide_lure()
	_advance(2.1)
	_check(not life.lure.active,"Still chasing after release")
	_show_lure(Vector3(1.,.14,1.))
	_advance(.18)
	_hide_lure()
	life.command("pet")
	_advance(.31)
	_check(life.action=="lean" and not life.lure.active,"Interruption of lure did not release aim")
	life.state.bond=70.
	life.command("call")
	_advance(7.)
	_check(life.state.moments.get("greet",0)>0,"A familiar person did not get greeted")
	print("Human greeting and preference ",life.affinity_label()," / ",life.favorite_place())
	_chase_trials()
	print("Behavior test completed. Steps ",frames,", failures ",issues.size())
	quit(0 if issues.is_empty() else 1)
