extends SceneTree
## Matched-window, fixed-pose lighting, geometry and frame cost review.
var h
var path=""
var tiles=[]
var names=[]
var slow={}
var profile=false
var solo=false
var wall=[]
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):quit(1);return
	seed(252)
	var args=OS.get_cmdline_user_args()
	path=ProjectSettings.globalize_path("res://../checks/v08/interior/").simplify_path().path_join(args[-1].validate_filename())
	profile=args.has("--profile")
	solo=args.has("--solo")
	run.call_deferred()

func take(id,sky,rain,eye,aim,aperture=.062,wait=10):
	var c=h.cam
	h.room.set_day(sky)
	h.room.set_rain(rain)
	h.cat.daylight=h.room.day_fraction
	for i in 25:h.details.sync("sit",.052)
	c.global_position=eye
	c.look_at(aim)
	c.fov=31.2
	h.room.set_contact(h.cat)
	h.room.apply_camera(c)
	c.dof.dof_blur_amount=aperture
	c.dof.dof_blur_far_distance=c.global_position.distance_to(aim)+.37 if aperture>0 else 85.
	for i in wait:await process_frame
	await RenderingServer.frame_post_draw
	var viewport=root.get_viewport_rid()
	var calls=RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var shadows=RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var im=root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.save_png(path+"_"+id+".png")
	im.resize(416,260,Image.INTERPOLATE_LANCZOS)
	tiles.append(im)
	names.append(id)
	var lum=[]
	for y in range(0,im.get_height(),2):
		for x in range(0,im.get_width(),2):
			var col=im.get_pixel(x,y)
			lum.append(255*col.get_luminance())
	var avg=lum.reduce(func(a,b):return a+b,0.)/float(lum.size())
	lum.sort()
	var entry=[snappedf(avg,.1),snappedf(lum[350],.1),snappedf(lum[-350],.1),calls,shadows]
	if profile and id in ["home","night","bay","rain","wide"]:
		var frame_ticks=[]
		var gpu=[]
		var before=Time.get_ticks_usec()
		for i in 119:
			await process_frame
			var now=Time.get_ticks_usec()
			if i>11:
				frame_ticks.append((now-before)*.001)
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
			before=now
		frame_ticks.sort()
		gpu.sort()
		entry.append_array([snappedf(frame_ticks[53],.01),snappedf(frame_ticks[101],.01),snappedf(gpu[53],.01)])
	slow[id]=entry
	print(id," ",entry)

func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	h.hud.hide()
	h.hud.day_auto=false
	h.cat.next_blink=100.
	Engine.max_fps=0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for i in 31:h._update(1./60.)
	if solo:h.cat.hide();h.props.hide()
	var p=h.cam.global_position
	var aim=h.cam.target_cam
	await take("home",9.5,false,p,aim,.058,24)
	await take("noon",12.3,false,p,aim)
	await take("night",21.7,false,p,aim)
	await take("rain",10.3,true,p,aim)
	h.hud.set_coat(8)
	await take("gold",17.9,false,p,aim)
	await take("close",10.1,false,Vector3(.68,1.31,3.17),Vector3(.0,1.06,.14))
	await take("nook",21.7,false,Vector3(-3.021,1.111,3.74),Vector3(.229,.82,-.117))
	await take("floor",10.55,false,Vector3(2.23,.487,2.41),Vector3(.12,.285,.064))
	await take("sofa",11.3,false,Vector3(-5.76,2.133,-1.23),Vector3(.913,1.002,.381))
	await take("table",10.1,false,Vector3(4.98,1.001,-2.25),Vector3(.43,.713,.03))
	await take("wide",9.62,false,Vector3(.867,4.448,5.478),Vector3(-.03,.431,-.591),.009)
	h.room.call_bird()
	for i in 75:h.room.tick(.0333)
	h.cat.position=Vector3(-3.02,1.1,-3.02)
	h.cat.rotation.y=2.80
	h.cat.pads.reset()
	for i in 64:h.cat.pose("sit",i/60.,0.,.11,.0167)
	var bay=Vector3(-5.885,3.103,.074)
	var spot=Vector3(-2.698,2.12,-3.728)
	await take("bay",10.65,false,bay,spot,.017)
	await take("rainbay",11.3,true,bay,spot,.017)
	await take("evening",18.53,false,bay,spot,.017)
	await take("dark",21.2,true,bay,spot,.017)
	var page=Image.create_empty(1248,1300,false,Image.FORMAT_RGB8)
	for i in tiles.size():
		page.blit_rect(tiles[i],Rect2i(0,0,416,260),Vector2i((i%3)*416,(i/3)*260))
	page.save_png(path+"_sheet.png")
	var file=FileAccess.open(path+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(slow,"  "))
	file.close()
	quit()
