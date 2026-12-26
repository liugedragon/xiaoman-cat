extends SceneTree
## Clock boundaries, use-based hunger and idempotent low-stock meals.
var life
var events:=[]
var sounds:=[]
var notices:=[]
var faults:=[]
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):
		quit(1)
		return
	_run.call_deferred()

func _check(ok:bool, text:String):
	if not ok:
		faults.append(text)
		printerr(text)

func _clock(days:int,hour:float):
	life.state.days=days
	life.state.hour=hour
	life.tick(.01,.1)
	
func _time(dt:float):
	for i in ceili(dt*40.):life.tick(.025,.1)

func _until(action:String):
	for i in range(500):
		if life.action==action:return
		life.tick(.025,.1)
	_check(false,"Expected "+action+" but cat reached "+life.action)

func _round_trip():
	var actual:=ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var safe:=ProjectSettings.globalize_path("res://../checks/life_fixture/XiaomanWindow").simplify_path().trim_suffix("/")
	if actual.to_lower()!=safe.to_lower():
		print("Persistence test skipped outside disposable profile")
		return
	var io=load("res://systems/memory.gd").new()
	io.isolated=false
	_check(io.store(life.state)==OK,"failed to save temporary profile")
	var from_disk=io.read_profile()
	_check(from_disk.auto_feed==life.state.auto_feed,"lost dispenser toggle")
	_check(from_disk.feeder_slot==life.state.feeder_slot,"lost meal ledger")
	_check(from_disk.ask_after==life.state.ask_after,"lost feeding request cooldown")
	_check(from_disk.food==life.state.food,"reloading silently manufactured food")
	life.state=from_disk
	print("Feeder state restored from fixture")

func _run():
	var actor=load("res://actors/feline.gd").new()
	var props=load("res://props/objects.gd").new()
	life=load("res://systems/life.gd").new()
	for node in [actor,props,life]:root.add_child(node)
	life.setup(actor,props.items)
	life.cue.connect(func(sound):sounds.append(sound))
	life.changed.connect(func(event):events.append(event))
	life.message.connect(func(note):notices.append(note))
	_check(life.state.auto_feed,"Expected automatic meals by default")
	life.state.food=.13
	_clock(0,6.999)
	_check(life.state.food==.13,"early refill")
	_clock(0,7.)
	_check(life.state.food==1. and sounds.count("food")==1,"breakfast failed")
	life.state.food=.0
	for i in 26:
		_clock(0,6.8)
		_clock(0,7.1)
	_round_trip()
	_clock(0,7.3)
	_check(life.state.food==0. and sounds.count("food")==1,"same morning repeated")
	life.state.food=.225
	_clock(0,18.15)
	_check(life.state.food==.225,"overfilled a sufficiently full dish")
	life.state.food=0.
	_clock(0,18.6)
	_check(life.state.food==0.,"late payment for a nonempty dish")
	life.state.auto_feed=false
	_clock(1,7.01)
	_round_trip()
	life.state.auto_feed=true
	_clock(1,8.)
	_check(life.state.food==0.,"re-enabled feeder produced a missed meal")
	life.state.food=.22
	_clock(1,18.)
	_check(life.state.food==1. and sounds.count("food")==2,"dinner threshold")
	for i in 12:
		life.state.food=.12
		for h in [21.,9.5,15.5,18.15]:_clock(1,h)
	_check(sounds.count("food")==2,"preset clock cycling duplicated dinner")
	print("Two refills across 26 rewinds and 12 preset rotations; slots ",life.state.feeder_slot)
	events.clear()
	sounds.clear()
	notices.clear()
	life.state.hour=6.9
	life.state.days=2
	life.state.hunger=99.
	life.state.food=0.
	life.state.play=5.
	life.state.toilet=9.
	life.state.sleep=7.
	life._autonomy()
	_until("request_food")
	_check(events.has("smell"),"Did not check the dish first")
	_check(not events.has("eat"),"Ate from an empty dish")
	_check(life.state.hunger>=99.,"Hunger was satisfied by an empty dish")
	_check(sounds.count("meow")==1,"No request sound")
	_round_trip()
	_clock(2,7.)
	_until("eat")
	_time(2.)
	_check(life.state.food<.999 and life.state.food>.77,"Bite count out of range")
	_check(life.state.hunger<97.,"No hunger change after eating")
	_check(sounds.count("food")==1 and sounds.has("nibble"),"Refill or bite feedback missing")
	print("Empty bowl response ",events," cues ",sounds)
	life.state.auto_feed=false
	life.state.food=0.
	life.state.hunger=93.
	events.clear()
	_time(91.)
	_check(not events.has("request_food"),"Repeated request inside cooldown")
	_check(life.state.food==0.,"Stock created with auto feeding disabled")
	life.command("feed")
	_check(life.state.food==1.,"Manual refill disabled")
	print("Feeding faults ",faults.size())
	quit(0 if faults.is_empty() else 1)
