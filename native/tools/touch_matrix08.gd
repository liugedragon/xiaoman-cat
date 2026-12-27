extends SceneTree
## Exercise the continuous hand path separately from the desktop input tests.
var h
var c
var fails=[]
var checks=0
var samples=0
var dt=.016667
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():quit(2);return
	call_deferred("run")
func expect(ok,where):
	checks+=1
	if not ok:
		if not where in fails:printerr("Failed ",where)
		fails.append(where)
func step(duration):
	for k in ceili(duration/dt):
		h._update(dt)
		samples+=1
func reset():
	h.end_touch(false)
	c.rotation.y=0.
	h.cam.goal_yaw=.04
	h.cam.goal_elevation=.14
	h.cam.goal_distance=4.1
	h.life._switch("sit",33.)
	h.life.last_pet=-30.
	h.life.last_hiss=-30.
	c.pads.reset()
	step(.96)
func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	c=h.cat
	h.hud.day_auto=false
	for rate in [30,60,120]:
		dt=1./rate
		for id in 9:
			h.hud.set_coat(id)
			for s in [-1.,1.]:
				reset()
				var p=h.cam.unproject_position(c.skull.to_global(Vector3(.152*s,-.063,.169)))
				var began=c.touch.press(h.life,h.cam,p)
				step(.985)
				expect(began and c.touch.started and c.touch.cheek*s>.1,"cheek %d %d %d"%[rate,id,s])
				expect(c.touch.purr>.01 and h.life.action=="lean","purr %d %d"%[rate,id])
				var ref=c.touch.area
				step(.29)
				expect(ref.distance_to(c.touch.area)<.001,"hand point moved")
				h.end_touch(true)
				step(1.2)
				expect(c.touch.pressure<.001 and not c.touch.captured,"release")
			reset()
			var selected=h.cam.unproject_position(c.to_global(c.front_paws[1]+Vector3(0,.015,.047)))
			expect(c.touch.press(h.life,h.cam,selected),"foot press")
			step(.37)
			expect(c.touch.paw>.23 and c.front_paws[1].y-c.front_paws[0].y>.018,"paw flex %d %d"%[id,rate])
			h.end_touch(true)
			expect(h.life.action=="groom" and c.side==1,"wash touched paw %d %d"%[id,rate])
		reset()
		# Slow drag over dorsal surface and a fast reversal in the same space.
		h.cam.goal_yaw=1.54
		h.cam.goal_elevation=.85
		step(.92)
		var entered=false
		var registered=false
		for n in rate:
			var u=n/float(rate)
			var r=Vector3(.052,1.207,.43-.87*u)
			var id=2 if r.z>.21 else (1 if r.z>-.203 else 0)
			var p=h.cam.unproject_position(c.to_global(c.rig.get_bone_global_pose(id)*r))
			if not entered:entered=c.touch.press(h.life,h.cam,p)
			else:c.touch.move_pointer(p)
			step(dt*.96)
			if c.touch.passed>.39 and c.touch.spine>.15:registered=true
		expect(registered,"back stroke %d"%rate)
		h.end_touch(false)
		reset()
		var pivot=h.cam.unproject_position(c.skull.global_position)
		c.touch.approach(h.life,h.cam,pivot+Vector2(165,-38))
		step(.26)
		expect(c.touch.gaze.x>.19 and c.head_yaw>.079,"cursor tracking")
		step(1.9)
		expect(c.touch.gaze.length()<.001 and c.touch.attention<.004,"release gaze")
	print("Touch regression 9 coats 3 rates, ",samples," frames, ",checks," checks, failures ",fails.size()," ",fails.slice(0,8))
	quit(0 if fails.is_empty() else 1)
