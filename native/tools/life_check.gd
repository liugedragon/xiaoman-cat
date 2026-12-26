extends SceneTree
## Run with --headless --path game --script ../tools/life_check.gd -- --qa.
var pet
var life
var equipment
var sequence: Array = []
var errors: Array = []
var sounds: Array = []

func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):
		printerr("Append -- --qa for isolated tests.")
		quit(1)
		return
	_run.call_deferred()

func _test(c, why):
	if not c:
		errors.append(why)
		printerr(why)

func _step(seconds: float, yaw:=0.0):
	for i in ceili(seconds*30.):
		life.tick(1./30.,yaw)
		if not pet.position.is_finite() or absf(pet.position.x)>3.451 or absf(pet.position.z)>2.21:
			_test(false, "Off rug: "+str(pet.position))
			break

func _probe(key,steps,secs):
	sequence.clear()
	sounds.clear()
	life.command(key)
	_step(secs)
	print("%s : %s %s at %s"%[key, sequence, sounds,pet.position.snapped(Vector3.ONE*.01)])
	for phase in steps:_test(sequence.has(phase),"Missing "+phase+" for "+key)

func _test_save():
	# This optional test is allowed only in the project's disposable fixture.
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var safe := ProjectSettings.globalize_path("res://../checks/life_fixture/XiaomanWindow").simplify_path().trim_suffix("/")
	if actual.to_lower()!=safe.to_lower():
		print("Skipped save test outside the fixture")
		return
	var io=load("res://systems/memory.gd").new()
	io.isolated=false
	var first=io.defaults()
	first.name="晚照"
	first.journal=["play","cat"]
	first.play_seconds=17.6
	first.photo_settings={"zoom":.8}
	_test(io.store(first)==OK,"First save failed")
	first.name="朝露"
	_test(io.store(first)==OK,"Second save failed")
	var loaded=io.read_profile()
	_test(loaded.name=="朝露","New profile unavailable")
	_test(loaded.journal==first.journal,"Journal lost")
	_test(loaded.photo_settings==first.photo_settings,"Extension field lost")
	_test(FileAccess.file_exists(io.SLOT+".bak"),"No backup after second write")
	print("Round-trip save checked in disposable fixture.")

func _run():
	_test_save()
	pet=load("res://actors/feline.gd").new()
	root.add_child(pet)
	equipment=load("res://props/objects.gd").new()
	root.add_child(equipment)
	life=load("res://systems/life.gd").new()
	root.add_child(life)
	life.cue.connect(func(s):sounds.append(s))
	life.changed.connect(func(s):sequence.append(s))
	life.setup(pet,equipment.items)
	_test(life.memory.isolated,"Production save used in test!")
	_test(life.action=="sit","Expected a quiet start")
	_step(3.)
	_probe("head",["reach","lick","remove"],10.99)
	_test(sequence.count("lick")>=5 and sequence.count("lick")<=7,"Rapid sticker should interrupt five to seven times")
	_test(pet.sticker=="","Unresolved sticker")
	_probe("back",["crawl"],6)
	_test(pet.sticker=="","Back sticker did not clear")
	_probe("call",["alert"],2.)
	_probe("pet",["lean"],.3)
	life.command("pet")
	_step(.2)
	life.command("pet")
	_test(life.action=="hiss","Expected a boundary after rapid contact")
	_probe("play",["stalk","pounce"],5.9)
	_test(life.state.moments.get("catch",0)>0,"Ball was not touched")
	_probe("feed",["eat"],7.2)
	_test(life.state.food<.95,"Food was not eaten")
	_test(sounds.has("nibble"),"Missing bite events")
	_probe("water",["scoop","wet"],10.5)
	_test(sounds.count("splash")==2,"Expected 2 wet paw contacts")
	_probe("sand",["dig","inspect"],10.8)
	_test(sounds.has("sand"),"No sand was moved")
	_probe("rest",["sleep"],6.1)
	_probe("box",["box"],7.3)
	_probe("watch",["watch"],5.3)
	life.state.fun=false
	_probe("head",["reach","remove"],4.)
	_test(sequence.count("lick")==0,"Joke leaked into natural mode")
	_probe("back",["notice"],3)
	_probe("drink",["drink"],4.8)
	_test(sounds.has("drink"),"Missing drink events")
	_probe("point",["smell"],3.)
	var poi=equipment.items.water.position
	life.command("point",poi)
	_step(5.)
	_test(life._here().distance_to(life._at("water"))>.52,"Walked inside water bowl")
	life.state.fun=true
	sequence.clear()
	_step(325.)
	print("Unattended simulation: ", sequence.slice(0,65))
	_test(sequence.size()>32,"Idle simulation stalled")
	_test(sequence.has("eat") and sequence.has("sleep") and sequence.has("dig"),"Missing homeostatic actions")
	print("Household elapsed ",life.elapsed,", moments ",life.state.moments)
	# A command during a fine motor action must invalidate the suspended goal.
	life.command("head")
	_step(1.)
	life.command("feed")
	_step(2.)
	_test(pet.sticker=="","Interrupt left a paper behind")
	_probe("box",["box"],7.3)
	_probe("back",["walk","crawl"],6.2)
	_probe("rest",["sleep"],7.)
	_probe("play",["walk","stalk","pounce"],9.2)
	for i in range(180):
		var commands = ["head","back","water","sand","feed","call","point","rest","box","play","watch"]
		var k = commands[(i*21)%commands.size()]
		life.command(k,Vector3(4.*sin(i*3.),0.,3.12*cos(i*6.)))
		_step(.09+abs(sin(i*.9))*.96,i*.311)
	_test(life.state.food>=0. and life.state.food<=1.,"Bad stock")
	print("Stress test completed. Simulated seconds ",life.elapsed)
	print("Fault count ",errors.size())
	quit(1 if errors.size() else 0)
