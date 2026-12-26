extends SceneTree
## Bake the game's local bone transforms at 30 Hz. Four substeps per frame
## give continuous contacts at the source; the Blender timeline is in place.
var c
var f
var time=0.
const FPS=30
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):quit(1);return
	run.call_deferred()
func pose(action,age,speed,look):
	for j in 4:
		time+=1./120.
		c.position.z+=speed/120.
		c.pose(action,age+j/120.,speed,look,1./120.)
func run():
	c=load("res://actors/feline.gd").new()
	root.add_child(c)
	c.change_style(8)
	c.rotation.y=0.
	c.next_blink=99.
	for i in 46:pose("walk",i/30.,1.06,.0)
	f=FileAccess.open("E:/cat/native/checks/v07/animation.bin",FileAccess.WRITE)
	var summary=[]
	for frame in 180:
		var t=frame/30.
		var v=1.06*(1.-smoothstep(2.13,2.85,t))
		var action="walk" if frame<88 else ("sit" if frame<140 else "lean")
		var age=t if frame<88 else t-(88./30. if frame<140 else 140./30.)
		var gaze=.056*sin(t*3.)+.624*smoothstep(3.2,3.88,t)-.747*smoothstep(4.06,4.64,t)
		pose(action,age,v,gaze)
		var a=PackedFloat32Array()
		for j in c.rig.get_bone_count():
			var b=c.rig.get_bone_pose(j)
			for x in [b.basis.x,b.basis.y,b.basis.z,b.origin]:
				a.append_array([x.x,x.y,x.z])
		f.store_buffer(a.to_byte_array())
		summary.append([frame,action,v,gaze,c.walk_cycle,c.pads._locked.duplicate()])
	f.close()
	var log=FileAccess.open("E:/cat/native/checks/v07/animation.json",FileAccess.WRITE)
	log.store_string(JSON.stringify(summary))
	log.close()
	print("Frames ",summary.size()," bones ",c.rig.get_bone_count())
	quit()
