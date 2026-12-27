extends SceneTree
## Isolated checks for convergence, lid continuity, delayed pupil response
## and local cheek contact. No external inputs or player profiles.
var h
var c
var d
var step=1./60.
var frames=0
var faults={}
var metrics=[]
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():quit(2);return
	run.call_deferred()
func verify(ok,key):
	if not ok:faults[key]=int(faults.get(key,0))+1
func advance(key:String,elapsed:float):
	c.pose(key,elapsed,0.,0.,step)
	d.sync(key,step)
	frames+=1
	verify(d.gaze.is_finite() and absf(d.gaze.x)<=.264 and absf(d.gaze.y)<=.241,"gaze finite")
	verify(d._lid>=0. and d._lid<=1.,"lid limits")
	verify(is_finite(d._aperture) and d._aperture>=1. and d._aperture<2.2,"pupil bounds")
	for m in c.eye_materials:
		verify(absf(m.get_shader_parameter("lid")-d._lid)<.00001,"both eyes synchronized")
		verify(m.get_shader_parameter("gaze")==d.gaze,"shared gaze")
func hold(key:String,duration:float):
	for i in ceili(duration/step):advance(key,i*step)
func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	c=h.cat
	d=h.details
	for index in 9:
		h.hud.set_coat(index)
		for hz in [30,60,120]:
			step=1./hz
			c.next_blink=9999.
			c.daylight=1.
			hold("sit",1.6)
			c.next_blink=c.timer+.2
			var met=0
			for i in ceili(.43*hz):
				advance("sit",i*step)
				if d._lid>.98:met+=1
			verify(met>0 and met<ceili(.135*hz),"brief lid closure")
			c.next_blink=9999.
			# Compare the two frames bracketing the light switch, not a
			# frame before the preceding 430 ms blink interval.
			var day:float=d._aperture
			c.daylight=.08
			advance("sit",0.)
			verify(absf(d._aperture-day)<.021,"light response gradual")
			hold("sit",1.9)
			var night:float=d._aperture
			verify(night>day+.28,"dilation in shade")
			c.daylight=1.
			for s in [-1,1]:
				# Keep the target in a known quadrant of the camera-independent
				# head frame, moving it to the other side between fixations.
				for n in ceili(hz*.44):
					c.lure_local=c.skull.transform*Vector3(.53*s,.26*s,1.17)
					advance("track_lure",n*step)
				verify(s*d.gaze.x>.114 and s*d.gaze.y>.025,"lure quadrants")
			for s in [-1,1]:
				c.touch.pressure=1.
				c.touch.zone="cheek"
				c.touch.cheek=s
				hold("lean",.48)
				verify(s*d.face_jowl.y>.7,"cheek pressure tracks side")
			c.touch.pressure=0.
			c.touch.zone=""
			c.touch.cheek=0.
			hold("alert",.43)
			verify(absf(d._contact_side)<.009,"release")
			metrics.append([index,hz,snappedf(day,.001),snappedf(night,.001),met])
	print("styles ",9," rates 30/60/120, frames ",frames," failures ",faults)
	print("style, fps, day/night control signal, closed frames ",metrics)
	quit(0 if faults.is_empty() else 1)
