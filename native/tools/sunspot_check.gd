extends SceneTree
## --headless --path game --script ../tools/sunspot_check.gd -- --qa
## Optional GPU contact sheet (--stills) uses the same inputs and contact timing.
const LIGHT=preload("res://props/sunspot.gd")
var home
var spot
var life
var cat
var cam
var shots:=[]
var errors:={}
var cues:={}
var count:=0
var elapsed:=0.
var hz:=60.
var max_offset:=0.
var phases:=[]
var found:=false
var max_touch:=0.
var capture:=false

func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):quit(2);return
	capture=OS.get_cmdline_user_args().has("--stills")
	run.call_deferred()

func check(ok:bool,key:String):
	if ok:return
	if not errors.has(key):printerr("FAIL ",key," ",life.action," ",life.age," ",spot.target," cat ",cat.position)
	errors[key]=int(errors.get(key,0))+1

func _cue(id):
	cues[id]=int(cues.get(id,0))+1
	if id=="light_miss":
		var paw:Vector3=cat.to_global(cat.front_paws[0 if cat.side<0 else 1])
		max_touch=maxf(max_touch,paw.distance_to(spot.target))
		check(spot.gone and not spot.visible,"vanished on contact")
		check(paw.distance_to(spot.target)<.162,"must actually cover light")

func reset():
	if spot.on:spot.stop(life)
	cat.position=Vector3.ZERO
	cat.rotation.y=0.
	life.camera_angle=0.
	life.facing=0.
	life.route.clear()
	life.destination=""
	life.speed=0.
	life._switch("sit",9.)
	for i in 48:frame()
	phases.clear()

func frame():
	count+=1
	elapsed+=1./hz
	spot.tick(1./hz,cam,life)
	life.tick(1./hz,cam.yaw)
	if capture:
		home.details.sync(life.action,1./hz)
		home.room.set_contact(cat)
	if spot.on:
		check(spot.gone!=spot.visible,"spot visibility")
		check(not life.completed or life.in_perch_sequence(),"no toy possession")
		check(life.action!="hold_lure","not feather hold")
		check(life.state.moments.get("catch_lure",0)==0,"not feather score")
		check(life.state.moments.get("miss_lure",0)==0,"not feather miss")

func wait_for(act:String,duration:float):
	for i in ceili(hz*duration):
		if life.action==act:return true
		frame()
	check(false,"missed "+act)
	return false

func cursor(x:float,z:float)->Vector2:
	return cam.unproject_position(Vector3(x,.012,z))

func still():
	if not capture:return
	for i in 7:await process_frame
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(440,275,Image.INTERPOLATE_LANCZOS)
	shots.append(im)

func run():
	home=load("res://home.tscn").instantiate()
	root.add_child(home)
	home.auto_test=true
	cat=home.cat
	life=home.life
	cam=home.cam
	if capture:
		cam.goal_elevation=.49
		cam.goal_yaw=.72
		cam.goal_distance=4.22
		cam.tick(1.,life,cat,home.room,false)
	spot=LIGHT.new()
	home.add_child(spot)
	life.cue.connect(_cue)
	life.changed.connect(func(s):phases.append(s))
	for rate in [15,60,120]:
		hz=rate
		reset()
		spot.start(cam,cursor(.16,.937),life)
		check(spot.target.distance_to(Vector3(.16,.012,.937))<.002,"world projection")
		var seen:=false
		var dormant:=false
		var mark:=elapsed
		if capture and rate==15:
			home.hud.hide()
			await still()
		for i in int(hz*9.):
			frame()
			if capture and rate==15:
				if shots.size()==1 and life.action=="strike_lure" and life.age>.12:await still()
				if shots.size()==2 and spot.gone:await still()
				if shots.size()==3 and life.action=="seek_lure":await still()
				if shots.size()==4 and life.action=="light_groom" and life.age>.43:await still()
				if shots.size()==5 and spot.repeats>0 and not spot.gone:await still()
			if spot.gone:dormant=true
			if not spot.gone and dormant:seen=true
			if spot.repeats>=3:break
		print(rate," Hz ",phases," time ",snappedf(elapsed-mark,.01)," contacts ",spot.repeats)
		check(spot.repeats>=3 and seen,"three loops at "+str(rate))
		check("light_groom" in phases and "seek_lure" in phases,"search and groom")
		spot.stop(life)
		check(not spot.on and not spot.visible and not life.lure.active and life.lure.light==null,"off")
	if capture:check(shots.size()==6,"six visual checks")
	if capture and shots.size()==6:
		var sheet=Image.create_empty(1320,550,false,Image.FORMAT_RGB8)
		for j in 6:sheet.blit_rect(shots[j],Rect2i(0,0,440,275),Vector2i((j%3)*440,(j/3)*275))
		print("Save ",sheet.save_png("E:/cat/native/checks/light_spot.png"))
	hz=60.
	reset()
	spot.start(cam,cursor(.04,.95),life)
	for i in 120:
		var pt=cursor(.814*sin(i*.16),.86+.342*cos(i*.17))
		spot.aim(cam,pt,life)
		max_offset=maxf(max_offset,pt.distance_to(cam.unproject_position(spot.global_position)))
		frame()
	check(max_offset<.04,"pointer precision")
	check(spot.repeats==0,"moving light must escape")
	life.command("pet")
	frame()
	check(life.action=="lean" and not spot.on and not spot.visible,"pet interrupts")
	reset()
	spot.start(cam,cursor(.19,.93),life)
	wait_for("seek_lure",4.)
	spot.aim(cam,cursor(-1.19,.35),life)
	for j in 70:frame()
	check(not spot.gone and spot.target.distance_to(Vector3(-1.19,.012,.35))<.01,"follow hidden move")
	life.command("head")
	frame()
	check(cat.sticker=="face" and not spot.on,"sticker interrupts")
	life.remove_sticker()
	reset()
	life.command("window")
	if wait_for("jump_up",14.):
		spot.start(cam,cursor(.05,.93),life)
		check(life.lookout.active and spot.waiting,"wait for ground")
		wait_for("track_lure",6.)
		check(not life.lookout.active and absf(cat.position.y)<.01,"no aborted landing")
		spot.stop(life)
	reset()
	var f:=Vector3(.01,.122,.96)
	for i in 220:
		life.lure_at(f)
		frame()
		if cues.get("catch_lure",0)==1:break
	check(cues.get("catch_lure",0)==1 and life.state.moments.get("catch_lure",0)==1,"feather catch after stop")
	check(cues.get("light_miss",0)>=10 and cues.get("light_return",0)>=6,"events")
	print("Events ",cues," pointer max px ",max_offset," max paw distance ",max_touch)
	print("Sunspot tests ",count," frames, failures ",errors)
	quit(0 if errors.is_empty() else 1)
