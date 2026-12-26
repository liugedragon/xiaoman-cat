extends SceneTree
## Native QA only. APPDATA must be inside native/checks/coat_test.
## --headless --path game --script ../tools/coat_check.gd -- --qa
const CAT=preload("res://actors/feline.gd")
const LIFE=preload("res://systems/life.gd")
const PROPS=preload("res://props/objects.gd")
const HUD=preload("res://ui/hud.gd")
const DETAILS=preload("res://actors/details.gd")
const STORAGE=preload("res://systems/memory.gd")
const ORDER=[0,1,2,3,4,5,6,7,8,6,7,1,7,0,6,0,8,7]
const STEP=1./75.
var pet
var life
var props
var hud
var details
var samples:={}
var failures:=[]
var checks:=0
var rotations:=0
var frames:=0
var expected_nodes:=0
var stages:=[]
var sounds:=[]
var max_note_err:=0.
var max_weight_err:=0.
var resource_counts:={}

func _initialize():
	var real_path:=ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/").to_lower()
	var fixture:=ProjectSettings.globalize_path("res://../checks/coat_test/").simplify_path().trim_suffix("/").to_lower()
	if not OS.get_cmdline_user_args().has("--qa") or not real_path.begins_with(fixture+"/") or not real_path.ends_with("/xiaomanwindow"):
		printerr("Refused unsafe save path ",real_path," expected beneath ",fixture)
		quit(2)
		return
	print("Coat QA using disposable path ",real_path)
	_run.call_deferred()

func check(ok:bool,label:String):
	checks+=1
	if not ok and not label in failures:
		failures.append(label)
		printerr("FAIL ",label)

func _spawn():
	pet=CAT.new()
	life=LIFE.new()
	hud=HUD.new()
	details=DETAILS.new()
	for n in [pet,life,hud]:root.add_child(n)
	life.memory.isolated=false
	life.setup(pet,props.items)
	details.setup(pet)
	hud.setup(life)
	life.changed.connect(func(key):stages.append(key))
	life.cue.connect(func(key):sounds.append(key))
	expected_nodes=pet.rig.get_child_count()
	print("Opened coat #",life.state.coat," name ",life.state.name," visits ",life.state.visits," journal ",life.state.journal)
	check(life.state.coat==pet.active_style,"Save and actor disagree on startup")

func _dispose():
	life.save_game()
	life.memory.isolated=true
	hud.free()
	life.free()
	pet.free()
	details=null

func _frame():
	life.tick(STEP,.29)
	details.sync(life.action,STEP)
	frames+=1
	check(pet.global_transform.is_finite() and pet.skull.global_transform.is_finite(),"invalid transform")
	check(pet.active_style==life.state.coat,"actor and state changed out of step")

func _wait(key:String,secs:float):
	for i in ceili(secs/STEP):
		if life.action==key:return
		_frame()
	check(false,"did not reach "+key)

func _materials(style:int):
	var group:=style if style>=6 else 0
	var names:Array={0:["cat","guard"],6:["bengal","bengal_guard"],7:["spotted_body","spotted_fur"],8:["tom","tom_guard"]}[group]
	var coat=pet.rig.get_node("Coat")
	check(HUD.COATS.size()==9 and style<HUD.COATS.size() and not HUD.COATS[style].is_empty(),"missing coat label "+str(style))
	for i in 2:
		var surface=coat if i==0 else pet.fur
		var key:String=names[i]
		var path:="res://actors/"+key+".res"
		check(surface.mesh!=null,"null mesh "+key)
		if surface.mesh==null:continue
		check(surface.mesh.resource_path==path,"incorrect resource "+key+" got "+surface.mesh.resource_path)
		check(surface.material_override.get_shader_parameter("style")==(8 if style==8 else mini(6,style)),"wrong coat shader #"+str(style))
		check(surface.skin==coat.skin and surface.skin.get_bind_count()==pet.rig.get_bone_count(),"wrong skin bind")
		check(surface.mesh.get_surface_count()>0,"empty surface")
		if not resource_counts.has(key):
			resource_counts[key]=surface.mesh.surface_get_array_len(0)
			var format=surface.mesh.surface_get_format(0)
			check((format&Mesh.ARRAY_FORMAT_BONES)!=0 and (format&Mesh.ARRAY_FORMAT_WEIGHTS)!=0,"unskinned "+key)
	for mat in pet.eye_materials:
		check(mat.get_shader_parameter("coat_id")==(8 if style==8 else mini(6,style)),"wrong eye shader #"+str(style))
	check(pet.rig.get_child_count()==expected_nodes,"duplicate node after coat swap")
	check(pet.note.patches.size()==2,"missing paper nodes")
	var src=samples.spotted if style==7 else samples.ordinary
	for k in ["face","back"]:
		var patch=pet.note.patches[k]
		check(patch.skin==coat.skin,"sticker skin detached "+k)
		var surface=patch.mesh.surface_get_arrays(0)
		var points:PackedVector3Array=surface[Mesh.ARRAY_VERTEX]
		var weights:PackedFloat32Array=surface[Mesh.ARRAY_WEIGHTS]
		var bones:PackedInt32Array=surface[Mesh.ARRAY_BONES]
		check(points.size()==src[k].size() and points.size()==143,"bad note vertices "+k)
		for i in mini(points.size(),src[k].size()):
			var vertex=src[k][i]
			var expected:=Vector3(vertex[0][0],vertex[0][1],vertex[0][2])
			var err:=points[i].distance_to(expected)
			max_note_err=maxf(max_note_err,err)
			check(err<.0001,"wrong paper surface #"+str(style)+" "+k)
			for j in 4:
				var bid:int=bones[4*i+j]
				var w:float=weights[4*i+j]
				max_weight_err=maxf(max_weight_err,absf(w-float(vertex[3][j])))
				check(bid>=0 and bid<pet.rig.get_bone_count(),"invalid paper bone")
				if w>.0002:check(bid==int(vertex[2][j]),"wrong sticker bind "+k)
				check(absf(w-float(vertex[3][j]))<.0001,"wrong paper weights #"+str(style))

func _cycle(label:String,states:Array,count:=1):
	var start:=rotations
	var all:={}
	for rep in count:
		for id in ORDER:
			var prev=life.action
			var time_before=life.age
			var cycle_before=pet.note.cycle
			var before=pet.global_transform
			var active=pet.note.hold
			var ph=pet.walk_cycle
			hud.set_coat(id)
			check(life.action==prev and time_before==life.age,"coat reset action "+label)
			check(pet.global_transform==before and ph==pet.walk_cycle,"coat reset position "+label)
			check(pet.note.cycle==cycle_before and pet.note.hold==active,"sticker cycle reset "+label)
			check(pet.active_style==id,"actor did not switch to "+str(id))
			_materials(id)
			_frame()
			check(life.action in states,"unexpected action during "+label+" got "+life.action)
			if label=="forehead":
				check(pet.note.patches.face.visible and not pet.note.patches.back.visible,"wrong forehead visibility")
			if label=="back":
				check(pet.note.patches.back.visible and not pet.note.patches.face.visible,"wrong back visibility")
			if label=="flight_up" or label=="flight_down":
				check(not life.lookout.grounded and life.in_perch_sequence(),"not actually airborne during "+label)
			all[id]=true
			rotations+=1
	check(all.size()==9,"Not all coats covered "+label)
	print("Stage ",label," switched ",rotations-start," times. Final ",life.action," at ",snappedf(life.age,.01),"s")

func _run():
	var cold:=OS.get_cmdline_user_args().has("--reload")
	var io=STORAGE.new()
	io.isolated=false
	var old={"name":"七七","profile_version":2,"trait":2,"coat":5,"visits":11,"likes":42,
		"bond":51.7,"journal":["alert","pounce"],"places":[[.2,.1,.0],[.4,.01,.0],[.3,.12,.7],[.1,.1,.5]],
		"moments":{"probe_v03":113},"unknown_v03":{"custom":3},"rain":true,"rapid":true,"fun":true}
	if not cold:check(io.store(old)==OK,"Unable to stage historical 0.3 profile")
	props=PROPS.new()
	root.add_child(props)
	var porch=Node3D.new()
	root.add_child(porch)
	porch.position=Vector3(-2.93,1.1,-3.14)
	porch.set_meta("size",Vector3(1.9,1.1,1.88))
	var bird=Node3D.new()
	root.add_child(bird)
	bird.position=Vector3(-2.12,2.7,-5.42)
	props.items.perch=porch
	props.items.bird=bird
	samples.ordinary=JSON.parse_string(FileAccess.get_file_as_string("res://actors/note_bind.json"))
	samples.spotted=JSON.parse_string(FileAccess.get_file_as_string("res://actors/spotted_note.json"))
	check(samples.ordinary!=samples.spotted,"ordinary and spotted bindings are identical")
	_spawn()
	if cold:
		check(life.state.coat==7 and pet.active_style==7,"Cold launch lost coat 7")
		check(life.state.name==old.name and life.state.rain==old.rain,"Cold launch lost identity")
		check(life.state.moments.get("probe_v03")==113 and life.state.unknown_v03==old.unknown_v03,"Cold launch lost legacy keys")
		check(life.state.journal.has("crawl") and life.state.journal.has("knead"),"Cold launch lost journal")
		_materials(7)
		for key in ["head","back"]:
			life.command(key)
			for k in 5:_frame()
			var kind="face" if key=="head" else "back"
			check(pet.note.patches[kind].visible,"No sticker on cold launch: "+kind)
			_materials(7)
		_dispose()
		print("Cold start from saved 7, both stickers verified. Failures ",failures.size())
		quit(1 if failures.size() else 0)
		return
	check(life.state.coat==5 and life.state.auto_feed and life.state.visits==12,"0.3 profile migration failed")
	check(life.state.moments.get("probe_v03")==113 and life.state.unknown_v03==old.unknown_v03 and life.state.places==old.places,"legacy fields lost")
	_materials(5)
	_cycle("idle",["sit"])
	life.command("head")
	_wait("lick",2.)
	life.command("head")
	check(pet.note.hold,"Loop did not engage")
	_cycle("forehead",["reach","lick"],3)
	for i in 45:_frame()
	check(pet.note.hold and pet.note.cycle>=3,"Loop prematurely terminated")
	life.command("head")
	_wait("remove",1.1)
	_wait("alert",1.1)
	check(not pet.note.hold and pet.sticker=="","Loop did not end")
	life.command("back")
	for i in 35:_frame()
	_cycle("back",["crawl"])
	life.command("window")
	_wait("jump_up",16.)
	for i in 27:_frame()
	_cycle("flight_up",["jump_up"])
	_wait("bird_watch",2.)
	_cycle("bird",["bird_watch"])
	life.command("window")
	_wait("jump_down",2.)
	for i in 21:_frame()
	_cycle("flight_down",["jump_down"])
	_wait("idle",1.5)
	check(sounds.count("land")==2 and not life.in_perch_sequence(),"Jump sequence interrupted")
	life.command("knead")
	_wait("knead",16.)
	_cycle("knead",["knead"])
	_wait("sleep",7.)
	for i in 76:_frame()
	_cycle("rest",["sleep"],2)
	check(pet.lying>.95 and pet.lid_close>.92,"rest posture was not maintained")
	hud.set_coat(7)
	var previous=life.state.duplicate(true)
	_dispose()
	_spawn()
	check(life.state.coat==7 and life.cat.active_style==7,"saved 7 not restored")
	check(life.state.visits==previous.visits+1,"visit count was lost")
	for k in ["name","coat","trait","bond","likes","places","unknown_v03","rain","auto_feed","rapid","moments","journal"]:
		check(life.state.get(k)==previous.get(k),"Lost persisted property "+k)
	_materials(7)
	life.command("head")
	for i in 4:_frame()
	check(pet.note.patches.face.visible and pet.sticker=="face","No face sticker after reload")
	_materials(7)
	life.command("back")
	for i in 4:_frame()
	check(pet.note.patches.back.visible and not pet.note.patches.face.visible,"Wrong back sticker after reload")
	_materials(7)
	_dispose()
	print("Coat geometry first-surface vertex counts ",resource_counts)
	print("Max sticker rest-vertex error ",max_note_err,"  weight error ",max_weight_err)
	print("Steps ",frames,"  swaps ",rotations,"  checks ",checks,"  failures ",failures.size(),"  ",failures)
	quit(0 if failures.is_empty() else 1)
