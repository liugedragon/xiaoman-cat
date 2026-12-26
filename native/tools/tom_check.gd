extends "paper_check.gd"
## Regression checks using the real 8th index mesh and pose controller.
var hisses:=0
func _hear(key):
	if key=="hiss":hisses+=1

func steps_for(seconds:float):
	for i in roundi(seconds*hz):frame()

func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	l=h.life
	c=h.cat
	l.changed.connect(_changed)
	l.cue.connect(_hear)
	l.state.fun=true
	l.state.rapid=true
	h.hud.set_coat(8)
	expect(c.active_style==8,"tom selected")
	expect(c.rig.get_node("Coat").mesh.resource_path=="res://actors/tom.res","tom mesh")
	var bone=c.rig.get_node("Coat").mesh.surface_get_array_len(0)
	print("Tom vertices ",bone)
	for sg in [1,-1]:
		side=sg
		hz=30. if sg==1 else 60.
		l.state.preferred_paw=sg
		for zone in MARKS:play(zone)
	expect(hisses==0,"no unsolicited hiss")
	reset_pose()
	l.command("pet")
	expect(l.action=="lean","gentle pet")
	steps_for(.245)
	l.command("pet")
	expect(l.action=="hiss","second pet")
	steps_for(.3)
	l.command("pet")
	expect(hisses==1,"single hiss")
	steps_for(2.3)
	for i in 2:
		l.command("pet")
		steps_for(.2)
	expect(hisses==1,"pet cooldown")
	print("Touch twice and cooldown ",hisses)
	for pair in [["rest","sleep"],["feed","eat"]]:
		l.command(pair[0])
		if wait_for(pair[1],25.):
			# A very short trip from the center can end inside the preceding
			# pet's eight-second cooldown. Test a rested, independent interaction.
			steps_for(maxf(.34,l.last_hiss+8.1-l.elapsed))
			l.command("pet")
			expect(l.action=="hiss","disturb "+pair[1])
			steps_for(2.1)
			expect(l.action==pair[1],"resume "+pair[1])
			print("Disturbed and resumed ",pair[1]," count ",hisses)
	reset_pose()
	steps_for(10.)
	reset_pose()
	var before:=hisses
	l.state.rain=true
	frame()
	expect(l.action=="hiss" and hisses==before+1,"rain")
	l.state.rain=false
	steps_for(2.7)
	reset_pose()
	l.state.rain=true
	frame()
	expect(hisses==before+1,"rain cooldown")
	l.state.rain=false
	steps_for(36.)
	reset_pose()
	before=hisses
	apply_mark("ear",1)
	l.toggle_sticker_loop()
	l.state.rain=true
	steps_for(5.2)
	expect(hisses==before and c.note.hold and l.paper.active,"no interruption")
	l.remove_sticker()
	reset_pose()
	frame()
	expect(hisses==before,"no stale scare")
	l.props.ball.position=c.to_global(Vector3(0.,.124,.665))
	l.ball_speed=Vector2(-1.2,0.)
	frame()
	expect(hisses==before+1 and l.action=="hiss","rolling toy")
	l.command("hiss")
	expect(hisses==before+2 and l.action=="hiss","explicit hiss")
	print("Hisses ",hisses," environmental ",l.state.moments.get("startle",0))
	print("Tom sticker trials ",trials," steps ",steps," failures ",failures)
	quit(0 if failures.is_empty() else 1)
