extends SceneTree
# Icons originate from the same skinned character and materials as the game.
# Run with the game project, --resolution 580x580 and -- --qa --bake-icons.
var cat
func _initialize():
	if "--bake-icons" not in OS.get_cmdline_user_args() or "--qa" not in OS.get_cmdline_user_args():quit(2);return
	run.call_deferred()
func run():
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color.TRANSPARENT
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("ffefe1")
	env.ambient_light_energy=.46
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=.774
	root.transparent_bg=true
	root.msaa_3d=Viewport.MSAA_4X
	for item in [[-47.,-36.,1.34,"fff2d9"],[-38.,140.,1.16,"ffe9c9"],[-15.,27.,.51,"e3f1fc"]]:
		var sun=DirectionalLight3D.new()
		sun.rotation_degrees=Vector3(item[0],item[1],0)
		sun.light_energy=item[2]
		sun.light_color=Color(item[3])
		root.add_child(sun)
	cat=load("res://actors/feline.gd").new()
	root.add_child(cat)
	cat.next_blink=99.
	var fx=load("res://actors/details.gd").new()
	fx.setup(cat)
	var cam=Camera3D.new()
	cam.environment=env
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect=Camera3D.KEEP_HEIGHT
	root.add_child(cam)
	var atlas=Image.create_empty(480,480,false,Image.FORMAT_RGBA8)
	for j in 9:
		cat.change_style(j)
		cat.timer=.48
		for i in 59:
			cat.pose("sit",i/60.,0.,.071,1./60.)
			fx.sync("sit",1./60.)
		var target=cat.skull.global_position+Vector3(0.,-.02,.09)
		cam.position=target+Vector3(.595,.152,3.)
		cam.size=.745 if j==8 else .775
		cam.look_at(target)
		for n in 6:await process_frame
		await RenderingServer.frame_post_draw
		var snap=root.get_texture().get_image()
		snap.convert(Image.FORMAT_RGBA8)
		var sz=snap.get_size()
		var width=mini(sz.x,sz.y)
		var im=snap.get_region(Rect2i((sz.x-width)/2,(sz.y-width)/2,width,width))
		im.resize(160,160,Image.INTERPOLATE_LANCZOS)
		for y in 160:
			for x in 160:
				var color=im.get_pixel(x,y)
				var r=Vector2(x-79.5,y-79.5).length()
				color.a*=1.-smoothstep(77.,79.,r)
				im.set_pixel(x,y,color)
		im.fix_alpha_edges()
		atlas.blit_rect(im,Rect2i(0,0,160,160),Vector2i(j%3*160,j/3*160))
	var err=atlas.save_png(ProjectSettings.globalize_path("res://ui/portraits.png"))
	print("Coats 9 portrait atlas ",err)
	quit(err)
