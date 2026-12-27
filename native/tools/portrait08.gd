extends SceneTree
# Low and eye-level comparison, identical phase and lens for each checkpoint.
var h
var c
var d
var cam
var tag
var dest=ProjectSettings.globalize_path("res://../checks/v08/portrait/").simplify_path()+"/"
var samples=[]
var sheet
var style_id=8
var frames=0
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():quit(2);return
	tag=OS.get_cmdline_user_args()[-1].validate_filename()
	DirAccess.make_dir_recursive_absolute(dest)
	if "--pair" in OS.get_cmdline_user_args():
		compare.call_deferred()
		return
	seed(112214)
	run.call_deferred()

func compare():
	var fields=[
		["8_front",Rect2i(240,68,600,508)],
		["8_eyes",Rect2i(190,215,700,244)],
		["8_blink1",Rect2i(190,232,700,217)],
		["8_hiss",Rect2i(248,124,584,472)],
		["8_night",Rect2i(188,113,684,430)]]
	var height=0
	for entry in fields:height+=roundi(entry[1].size.y*564./entry[1].size.x)
	var board=Image.create_empty(1128,height,false,Image.FORMAT_RGB8)
	for side in 2:
		var source="old" if side==0 else tag
		var y=0
		for entry in fields:
			var file=dest+source+"_"+entry[0]+".png"
			if not FileAccess.file_exists(file):
				printerr("Missing ",file)
				quit(2)
				return
			var crop=Image.load_from_file(file).get_region(entry[1])
			crop.convert(Image.FORMAT_RGB8)
			crop.resize(564,roundi(entry[1].size.y*564./entry[1].size.x),Image.INTERPOLATE_LANCZOS)
			board.blit_rect(crop,Rect2i(Vector2i.ZERO,crop.get_size()),Vector2i(side*564,y))
			y+=crop.get_height()
	print("Comparison ",board.save_png(dest+"comparison.png"))
	quit()
func step(action,ticks,look=0.,start=0.):
	for k in ticks:
		c.pose(action,start+k/60.,0.,look,1./60.)
		d.sync(action,1./60.)
func set_style(idx,hour=10.2):
	style_id=idx
	h.hud.set_coat(idx)
	h.room.set_day(hour)
	c.rotation.y=0.
	c.timer=0.
	c.next_blink=1000.
	c.daylight=h.room.day_fraction
	d.brightness=c.daylight
	step("sit",52)
func snap(label:String,az:=.0,el:=.066,distance:=1.23,focus:=Vector3(0.,-.02,.118),local:=true):
	var cf=c.skull.global_transform
	var aim=cf*focus
	var dir=Vector3(sin(az)*cos(el),sin(el),cos(az)*cos(el))
	cam.global_position=aim+(cf.basis*dir if local else dir)*distance
	cam.look_at(aim,cf.basis.y if local else Vector3.UP)
	cam.dof.dof_blur_far_distance=distance+.47
	cam.dof.dof_blur_amount=.063
	h.room.apply_camera(cam)
	h.room.set_contact(c)
	for i in 7:await process_frame
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.save_png(dest+tag+"_"+label+".png")
	samples.append([label,d.gaze.x,d.gaze.y,c.eye_materials[0].get_shader_parameter("lid"),c.hiss_open])
	im.resize(424,267,Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(im,Rect2i(0,0,424,267),Vector2i((frames%4)*424,(frames/4)*267))
	frames+=1
func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	h.hud.hide()
	c=h.cat
	d=h.details
	cam=h.cam
	h.props.hide()
	var ids=[8,0]
	if "--all" in OS.get_cmdline_user_args():ids=range(9)
	var check="--all" in OS.get_cmdline_user_args()
	sheet=Image.create_empty(1696,(9 if check else 6)*267,false,Image.FORMAT_RGB8)
	for idx in ids:
		set_style(idx)
		var prefix=str(idx)+"_"
		await snap(prefix+"front",.031,.06,1.36)
		await snap(prefix+"side",1.02,.064,1.31)
		if not check:
			await snap(prefix+"eyes",.16,.01,.675,Vector3(0.,.003,.164))
			step("alert",27,.42)
			await snap(prefix+"look",-.43,.05,1.51)
			c.next_blink=c.timer+.158
			step("sit",4)
			await snap(prefix+"blink1",.02,.0,.81,Vector3(0.,.003,.164))
			step("sit",3)
			await snap(prefix+"blink2",.02,.0,.81,Vector3(0.,.003,.164))
			step("sit",2)
			await snap(prefix+"blink3",.02,.0,.81,Vector3(0.,.003,.164))
			step("sit",40)
		step("lean",39)
		await snap(prefix+"lean",.64,.054,1.23)
		step("hiss",32)
		await snap(prefix+"hiss",.01,-.12,1.45,Vector3(0.,-.074,.104),false)
		if not check:
			await snap(prefix+"fang",.75,-.28,1.29,Vector3(0.,-.16,.124))
			set_style(idx,21.4)
			await snap(prefix+"night",-.35,.11,1.37)
			step("hiss",32)
			await snap(prefix+"dark",.21,-.11,1.62,Vector3(0.,-.074,.104),false)
	sheet.save_png(dest+tag+"_sheet.png")
	var file=FileAccess.open(dest+tag+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(samples,"  "))
	file.close()
	print("Rendered ",frames," snapshots for ",tag,". Saved ",dest)
	quit()
