extends SceneTree
var h
var errors=[]
var cpu=[]
var wall=[]
var trial=0
var anchor=0
var across=[]
var result=""
func _initialize():
	if "--qa" not in OS.get_cmdline_user_args():quit(1);return
	result=OS.get_cmdline_user_args()[-1]
	start.call_deferred()

func start():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	Engine.max_fps=0
	for i in 35:await process_frame
	var old=not h.teaser.has_method("align_pointer")
	var wh=h.get_viewport().get_visible_rect().size
	h.teaser.activate(h.cam,wh*.5,h.life,true)
	anchor=Time.get_ticks_usec()
	for i in 310:
		var now=Time.get_ticks_usec()
		if i>=30:wall.append((now-anchor)*.001)
		anchor=now
		var t=(i-30)/60.
		var screen=wh*Vector2(.50+.241*sin(t*5.1),.696+.077*cos(t*8.2))
		if i>=210:screen=wh*Vector2(.196+.58*abs(sin(t*3.1)),.414+.333*cos(t*4.51))
		h.teaser.aim(h.cam,screen,h.life)
		h._update(1./60.)
		if i>=30:
			var err=h.cam.unproject_position(h.teaser.pivot.global_position).distance_to(screen)
			if i<210:errors.append(err)
			else:across.append(err)
			cpu.append((Time.get_ticks_usec()-now)*.001)
		await process_frame
	h.teaser.stop(h.life)
	var metrics={"floor_pixels":stats(errors),"full_pixels":stats(across),"cpu_ms":stats(cpu),"frame_ms":stats(wall),"viewport":str(wh),"source":result}
	print(JSON.stringify(metrics))
	var f=FileAccess.open("E:/cat/native/checks/v05/"+result+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(metrics,"  "))
	f.close()
	quit(0 if old or (errors.max()<1. and across.max()<1.) else 1)
func stats(vals):
	vals.sort()
	return [snappedf(vals[vals.size()/2],.001),snappedf(vals[int(vals.size()*.95)],.001),snappedf(vals[-1],.001)]
