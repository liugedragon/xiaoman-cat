extends SceneTree
var room
var cam
var cat
var props
var root3d
var stats={}

func _initialize():
	run.call_deferred()

func run():
	root3d=Node3D.new()
	root.add_child(root3d)
	room=load("res://interior/apartment.gd").new()
	root3d.add_child(room)
	props=load("res://props/objects.gd").new()
	root3d.add_child(props)
	cat=load("res://actors/feline.gd").new()
	root3d.add_child(cat)
	cam=Camera3D.new()
	cam.fov=31.2
	cam.near=.034
	root3d.add_child(cam)
	root.msaa_3d=Viewport.MSAA_2X
	room.bird_chirp.connect(_register)
	room.bird.until_next=.003
	room.tick(.012)
	var a=Vector3(-6.58,3.11,-.82)
	var b=Vector3(-2.55,1.98,-3.92)
	var c=Vector3(-2.12,2.724,-5.42)
	var d=Vector3(-2.03,2.798,-4.257)
	room.tick(.07)
	assert(room.bird.visible)
	assert(room.perch.get_meta("size").is_equal_approx(Vector3(1.9,1.1,1.88)))
	await shot("home",Vector3(1.38,1.62,4.73),Vector3(0,.83,.174),9.5,false)
	await shot("dim",Vector3(1.38,1.62,4.73),Vector3(0,.83,.174),20.,false)
	await shot("dimRain",Vector3(1.38,1.62,4.73),Vector3(0,.83,.174),20.,true)
	await shot("dusk",Vector3(1.38,1.62,4.73),Vector3(0,.83,.174),17.7,false)
	await shot("wide",Vector3(-.49,3.51,5.78),Vector3(-.71,.87,-1.72),14.,false)
	cat.position=room.perch.position
	cat.rotation.y=2.76
	fast(1.13)
	await shot("landing",a,b,9.5,false)
	fast(.53)
	await shot("sit",a,b,9.5,false)
	await shot("catRain",a,b,9.5,true)
	await shot("catNoon",a,b,13.4,false)
	await shot("catDusk",a,b,17.6,false)
	await shot("catNight",a,b,21.5,false)
	await shot("catRainNight",a,b,21.5,true)
	await shot("garden",Vector3(-3.75,3.13,.485),Vector3(-2.56,2.01,-3.754),9.5,false)
	await shot("gardenRain",Vector3(-3.75,3.13,.485),Vector3(-2.56,2.01,-3.754),9.5,true)
	await shot("bird",d,c,10.,false)
	await shot("birdWest",Vector3(-2.91,2.76,-4.318),c,10.,false)
	await shot("birdEast",Vector3(-1.516,2.87,-4.043),c,10.,false)
	await shot("birdRain",d,c,10.,true)
	await shot("birdNight",d,c,20.,false)
	fast(3.14)
	await shot("tilt",d,c,16.,false)
	fast(4.42)
	await shot("preen",d,c,11.,false)
	fast(11.442)
	await shot("flap",d,room.bird.position,16.,false)
	await shot("close",Vector3(-6.14,2.68,-2.21),Vector3(-2.74,2.06,-3.91),12.,false)
	await shot("side",Vector3(-4.511,2.75,-4.13),Vector3(-2.85,1.95,-3.16),9.5,false)
	await shot("reverse",Vector3(-1.051,2.32,-4.11),Vector3(-2.85,1.95,-3.16),11.5,false)
	fast(2.35)
	assert(not room.bird.visible)
	assert(stats.size()>0)
	print("CHIRPS ",stats.size())
	room.call_bird()
	fast(23.44)
	assert(not room.bird.visible)
	print("PERCH CHECKED; nodes=",get_node_count())
	quit()

func _register():
	stats[room.bird.elapsed]=room.bird.position

func fast(time):
	for i in int(time*40.):room.tick(.025)

func shot(k,position,aim,hour,rain):
	room.set_rain(rain)
	room.set_day(hour)
	for j in 18:cat.pose("sit",.51,0.,0.,.054)
	cam.position=position
	cam.look_at(aim)
	room.apply_camera(cam)
	room.set_contact(cat)
	if DisplayServer.get_name()=="headless":return
	for j in 5:await process_frame
	await RenderingServer.frame_post_draw
	print(k," ",root.get_texture().get_image().save_png("E:/cat/native/checks/sill-"+k+".png"))
