extends SceneTree
var room
var life
var lens
var cat
var props
var root3d
var stats={}
var watched=0.
var bird_visible_s=0.
var hud=null

func _initialize():run.call_deferred()

func run():
	if not OS.get_cmdline_user_args().has("--qa"):
		printerr("Use -- --qa")
		quit(1)
		return
	root3d=Node3D.new()
	root.add_child(root3d)
	room=load("res://interior/apartment.gd").new()
	props=load("res://props/objects.gd").new()
	cat=load("res://actors/feline.gd").new()
	life=load("res://systems/life.gd").new()
	lens=load("res://systems/lens.gd").new()
	for node in [room,cat,props,lens,life]:root3d.add_child(node)
	props.items.perch=room.perch
	props.items.bird=room.bird
	life.setup(cat,props.items)
	if OS.get_cmdline_user_args().has("--hud"):
		hud=load("res://ui/hud.gd").new()
		root.add_child(hud)
		hud.setup(life)
	assert(life.memory.isolated)
	life.cue.connect(_cue)
	room.bird_chirp.connect(_register)
	life.state.hour=9.5
	life.state.quality=1
	root.msaa_3d=Viewport.MSAA_DISABLED
	root.use_taa=true
	room.set_day(life.state.hour)
	for j in 3:update(.03)
	lens.tick(1.,life,cat,room,false)
	var res=DisplayServer.window_get_size()
	label="%sx%s" % [res.x,res.y]
	if hud:label="ui-"+label
	if DisplayServer.get_name()=="headless":
		root.size=Vector2i(1280,800)
	print("starting ",label," viewport ",lens.get_viewport().get_visible_rect().size)
	life.command("window")
	for i in 1580:
		update(1./60.)
		record(life.action)
		if life.action=="bird_watch" and room.bird.phase==2:
			record("bird",true)
		if life.action=="bird_watch" and life.age>7.43:
			await snap("bird")
		if life.action=="jump_up" and life.age>.612:
			await snap("jump")
		if life.action=="jump_down" and life.age>.44:
			await snap("lower")
		if life.action=="idle" and rows.has("bird_watch"):break
	life.command("knead")
	for i in 1200:
		update(1./60.)
		record(life.action)
		if life.action=="knead" and life.age>.96:
			await snap("knead")
		if life.action!="knead" and rows.has("knead"):break
	life.command("head")
	for i in 540:
		update(1./60.)
		record(life.action)
		if life.action=="lick" and life.age>.162:await snap("sticker")
		if life.action=="alert" and life.age>.6:break
	for id in rows.keys():
		var r=rows[id]
		print(id," count ",r[0]," misses ",r[1]," bounds [",snappedf(r[2].x,.001),",",snappedf(r[2].y,.001),"]-[",snappedf(r[3].x,.001),",",snappedf(r[3].y,.001),"]")
	var saved_start=lens.yaw
	var saved_d=lens.distance
	lens.drag(Vector2(71.,-58.),false)
	lens.drag(Vector2(-43.,33.),true)
	lens.zoom(-1)
	for i in 86:lens.tick(.016,life,cat,room,false)
	assert(not lens.assist)
	assert(absf(angle_difference(lens.yaw,saved_start-.0063*71.))<.016)
	assert(absf(lens.distance-clampf(saved_d*exp(-.105),1.55,6.8))<.021)
	lens.reset_cam()
	life.command("window")
	for j in 1270:
		update(.025)
		if life.action=="bird_watch" and life.age>.87:break
	var dragstart=lens.yaw
	var dragdist=lens.distance
	lens.drag(Vector2(106.,-25.),false)
	lens.zoom(1)
	for i in 86:lens.tick(.016,life,cat,room,false)
	assert(absf(angle_difference(lens.yaw,dragstart-.0063*106.))<.016)
	assert(absf(lens.distance-clampf(dragdist*exp(.105),1.55,6.8))<.021)
	var walls=0
	var intrusions=0
	var highest=0.
	var lowest=0.
	lens.zoom(12)
	for j in 4:
		for i in 100:
			lens.goal_yaw=i*TAU/100.
			lens.goal_elevation=[-.064,.18,.467,1.28][j]
			lens.slide=Vector2(sin(i*.23+j)*1.48,cos(i*.37+2.*j)*1.05)
			lens.tick(.36,life,cat,room,false)
			walls+=1
			highest=maxf(highest,lens.position.y)
			lowest=minf(lowest,lens.position.z)
			if not lens.position.is_finite() or lens.position.y<.125 or lens.position.y>9.79 or lens.position.z< -4.17 or lens.position.z>7.78 or absf(lens.position.x)>8.19:intrusions+=1
	lens.reset_cam()
	for i in 150:lens.tick(.016,life,cat,room,false)
	assert(lens.assist and absf(lens.framing-1.)<.01)
	print("manual controls: pass; orbits ",walls," beyond wall ",intrusions," min z ",lowest," highest y ",highest)
	assert(intrusions==0)
	print("FINISHED")
	quit()

var rows={}
var captures={}
var label=""

func record(id:String,bird_only=false):
	var rect=lens.get_viewport().get_visible_rect()
	if not rows.has(id):rows[id]=[0,0,Vector2(2.,2.),Vector2(-2.,-2.)]
	var r=rows[id]
	var points=[]
	if bird_only:
		for delta in [Vector3(-.225,.17,.06),Vector3(.242,-.115,-.08),Vector3.ZERO]:
			points.append(room.bird.global_position+delta)
	else:
		for i in 2:
			var s=i*2.-1.
			points.append(cat.skull.to_global(Vector3(s*.257,.344,-.061)))
			points.append(cat.skull.to_global(Vector3(0.,-.08,.287)))
			points.append(cat.to_global(cat.front_paws[i]+Vector3(0.,-.058,.114)))
			points.append(cat.to_global(cat.hind_paws[i]+Vector3(0.,-.065,.12)))
	r[0]+=1
	var out=false
	for pt in points:
		var uv=lens.unproject_position(pt)/rect.size
		r[2]=r[2].min(uv)
		r[3]=r[3].max(uv)
		if not rect.has_point(lens.unproject_position(pt)):out=true
	if out:r[1]+=1

func update(dt):
	room.tick(dt)
	life.tick(dt,lens.yaw)
	props.tick(dt,life,cat)
	room.set_contact(cat)
	lens.tick(dt,life,cat,room,false)

func _register():stats.chirp=true
func _cue(key):
	if key=="invite_bird":room.call_bird()

func snap(k):
	if captures.has(k) or DisplayServer.get_name()=="headless":return
	captures[k]=true
	if hud:
		hud.refresh()
		hud.toast_panel.hide()
	for n in 10:await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("E:/cat/native/checks/lens-"+label+"-"+k+".png")==OK)
