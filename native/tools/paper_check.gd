extends SceneTree
## Independent of the HUD. All test hits are snapped to actual skin triangles.
## Short run: --headless --path game --script ../tools/paper_check.gd -- --qa
## --all repeats all positions mirrored and exercises priority interrupts.
const MARKS := {
	"head":[Vector3(.081,1.39,1.01),4],
	"ear":[Vector3(.196,1.485,.824),6],
	"cheek":[Vector3(.219,1.214,.917),4],
	"nose":[Vector3(.006,1.115,1.107),4],
	"neck":[Vector3(.108,1.042,.857),3],
	"chest":[Vector3(.095,.88,.71),2],
	"foreleg":[Vector3(.204,.42,.426),16],
	"forepaw":[Vector3(.213,.093,.583),18],
	"hindleg":[Vector3(.213,.285,-.638),21],
	"hindpaw":[Vector3(.226,.096,-.478),22],
	"back":[Vector3(.062,1.171,.058),1],
	"flank":[Vector3(.242,.883,-.126),1],
	"belly":[Vector3(.142,.624,.036),1],
	"rump":[Vector3(.18,.945,-.699),0],
	"tail":[Vector3(.049,.986,-1.62),32]
}
const START := {
	"head":"reach","ear":"paper_flick","cheek":"paper_rub","nose":"paper_sneeze",
	"neck":"paper_rub","chest":"paper_bib","foreleg":"paper_paw","forepaw":"paper_paw",
	"hindleg":"paper_kick","hindpaw":"paper_kick","back":"crawl","flank":"paper_turn",
	"belly":"paper_turn","rump":"paper_freeze","tail":"paper_tail"
}
var h
var l
var c
var failures:={}
var steps:=0
var trials:=0
var hz:=45.
var side:=1
var phases:=[]
var observed:={}
var positions:={}
var test_zone:=""
var closest:=INF
var shell_min:=INF
var side_peak:=0.
var left_air:=false
var all:=false

func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():
		quit(2)
		return
	all="--all" in OS.get_cmdline_user_args()
	run.call_deferred()

func expect(ok:bool,what:String):
	if ok:return
	if not failures.has(what):printerr("FAIL ",what," ",test_zone," ",l.action," ",c.sticker," ",phases)
	failures[what]=int(failures.get(what,0))+1

func _changed(key:String):
	phases.append(key)
	observed[key]=int(observed.get(key,0))+1

func frame():
	steps+=1
	l.tick(1./hz,0.)
	expect(c.skull.global_position.is_finite() and c.position.is_finite(),"skeleton")
	if l.paper.active and c.note.custom.visible:
		var hit:Vector3=c.note.anchor_world()
		expect(hit.is_finite(),"bound")
		if l.action=="remove":
			var idx=10 if c.side<0 else 18
			var toe:Vector3=c.to_global(c.rig.get_bone_pose(idx)*(c.rest[idx][0]+Vector3(0,0,.122)))
			closest=minf(closest,toe.distance_to(hit))
		if l.action=="paper_turn":side_peak=maxf(side_peak,absf(c.head_yaw))
		for p in c.front_paws+c.hind_paws:
			expect(p.is_finite() and c.to_global(p).y>.031,"ground")
		if l.action in ["reach","lick","remove"]:
			var paw:Vector3=c.front_paws[0 if c.side<0 else 1]
			var local:Vector3=c.skull.transform.affine_inverse()*paw
			shell_min=minf(shell_min,(local/Vector3(.29,.251,.315)).length())
	if l.paper.active and c.note.launched:left_air=true

func wait_for(key:String,seconds:float)->bool:
	for i in int(seconds*hz):
		if l.action==key:return true
		frame()
	expect(false,"missed "+key)
	return false

func reset_pose():
	if l.paper.active:l.remove_sticker()
	l._place(Vector2.ZERO)
	c.rotation.y=0.
	l.speed=0.
	l.camera_angle=0.
	l.route.clear()
	l.destination=""
	l.facing=0.
	l._switch("sit",8.9)
	for i in int(.68*hz):frame()

func pick_mark(zone:String,sg:int)->Dictionary:
	var p:Vector3=MARKS[zone][0]
	var bone:int=MARKS[zone][1]
	if sg<0:
		p.x=-p.x
		if bone==6:bone-=1
		elif bone>=15 and bone<23:bone-=8
	var id:=str(c.active_style)+"_"+zone+str(sg)
	if not positions.has(id):
		positions[id]=c.note.picker.remap({"zone":zone,"side":sg,"bone":bone,"rest":p})
	return positions[id]

func apply_mark(zone:String,sg:int):
	test_zone=zone
	phases.clear()
	trials+=1
	left_air=false
	closest=INF
	shell_min=INF
	side_peak=0.
	var mark:=pick_mark(zone,sg)
	expect(not mark.is_empty() and l.place_sticker(mark),"attach "+zone)
	expect(l.paper.active and c.note.custom.visible,"attached")
	expect(l.paper.zone==zone,"zone")

func complete():
	for i in int(hz*9.):
		if not l.paper.active:break
		frame()
	expect(not l.paper.active,"finite completion")
	expect(c.sticker=="" and not c.note.custom.visible and not c.note.hold,"sticker cleared")
	expect(c.note.air_time<1.2 or left_air,"fly away")

func play(zone:String):
	reset_pose()
	apply_mark(zone,side)
	expect(l.action==START[zone],"start "+zone)
	complete()
	if zone in ["head","cheek","ear","nose"]:
		expect("lick" in phases and "remove" in phases,"paw/lick contact")
		expect(shell_min>.90,"paw shell")
		expect(c.side==side,"handedness")
	if zone in ["forepaw","foreleg"]:expect("lick" in phases,"lick raised wrist")
	if zone in ["tail"]:expect("paper_chase" in phases,"chase")
	if zone in ["belly","flank","rump"]:expect(side_peak>.72,"turn amplitude")
	print("skin ",c.active_style," side ",side," ",zone," ",phases,
		(" nearest toe %.3f ellipsoid %.3f"%[closest,shell_min] if closest<INF else ""))

func loops():
	for zone in MARKS:
		reset_pose()
		apply_mark(zone,1)
		expect(l.toggle_sticker_loop(),"lock "+zone)
		for i in int(hz*5.7):frame()
		expect(l.paper.active and c.note.hold,"locked "+zone)
		expect(l.toggle_sticker_loop(),"release "+zone)
		complete()
	for zone in MARKS:
		reset_pose()
		l.state.fun=false
		apply_mark(zone,-1)
		expect(not l.toggle_sticker_loop(),"normal lock")
		complete()
		expect(not "lick" in phases and not "paper_chase" in phases,"no comedy")
		l.state.fun=true

func interruptions():
	reset_pose()
	for zone in MARKS:
		apply_mark(zone,1)
		for k in 7:frame()
		expect(l.remove_sticker(),"manual peel")
		expect(not l.remove_sticker(),"idempotent")
		frame()
		expect(c.sticker=="" and not c.note.custom.visible and not l.paper.active,"manual cleared")
	for cmd in ["call","hiss","feed","point","back","head","pet","rest","play","water","window"]:
		apply_mark("chest",1)
		frame()
		l.command(cmd)
		frame()
		expect(not l.paper.active and not c.note.custom.visible,"command "+cmd)
	reset_pose()
	apply_mark("tail",1)
	frame()
	l.lure_at(Vector3(.13,.2,1.2))
	frame()
	expect(not l.paper.active and l.lure.active,"lure")
	l.lure_release()
	reset_pose()
	l.command("window")
	if wait_for("jump_up",16.):
		for k in int(hz*.42):frame()
		apply_mark("cheek",1)
		expect(l.paper.waiting and l.lookout.active,"in-flight hold")
		wait_for("paper_rub",6.)
		expect(not l.lookout.active and c.position.y<.03,"after landing")
		complete()
	for key in ["box","sleep"]:
		l.command(key)
		if wait_for(key,17.):
			apply_mark("hindpaw",-1)
			wait_for("paper_kick",8.)
			complete()
	reset_pose()
	apply_mark("tail",1)
	for i in [0,6,7,0]:
		h.hud.set_coat(i)
		frame()
		expect(c.note.custom.visible and c.note.anchor_world().is_finite(),"change shape")
	complete()
	reset_pose()
	for zone in MARKS:
		apply_mark(zone,-1)
		for j in 5:frame()
	expect(l.remove_sticker(),"replacement")

func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	l=h.life
	c=h.cat
	if not c.note.has_method("attach"):
		printerr("Needs the free sticker module")
		quit(3)
		return
	l.changed.connect(_changed)
	l.state.fun=true
	l.state.rapid=true
	for i in ([0,7] if all else [0]):
		h.hud.set_coat(i)
		for sg in ([1,-1] if all else [1]):
			side=sg
			hz=30. if sg==1 else 75.
			l.state.preferred_paw=sg
			for zone in MARKS:play(zone)
	if all:
		hz=30.
		loops()
		interruptions()
	print("Observed ",observed)
	print("Sticker trials ",trials," steps ",steps," failures ",failures)
	quit(0 if failures.is_empty() else 1)
