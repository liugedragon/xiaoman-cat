extends SceneTree
var h
var tag="review"
var seconds=0.
var id=0
var page
var rows=[]
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():
		quit(2)
		return
	tag=OS.get_cmdline_user_args()[-1].validate_filename()
	seed(17)
	run.call_deferred()
func frame():
	h._update(1./60.)
	seconds+=1./60.
func step(t):
	for _i in roundi(t*60.):frame()
func wait_for(key,t,secs=24.):
	for j in int(secs*60):
		if h.life.action==key and h.life.age>=t:return
		frame()
	push_warning("missed "+key+" had "+h.life.action)
func snap(title):
	for j in 11:await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path="E:/cat/native/checks/v04/"+tag
	if id%9==0:
		page=Image.create_empty(384*3,240*3,false,Image.FORMAT_RGB8)
	var p=h.cat.global_position
	var f=h.cam.unproject_position(h.cat.skull.global_position)
	var data=[title,snappedf(seconds,.01),h.life.action,snappedf(h.life.age,.01),str(p.snapped(Vector3.ONE*.01)),str(f.round())]
	print("View ",id," ",data)
	rows.append(data)
	img.save_png(path+"_"+title+".png")
	img.resize(384,240,Image.INTERPOLATE_LANCZOS)
	page.blit_rect(img,Rect2i(0,0,384,240),Vector2i((id%3)*384,((id%9)/3)*240))
	page.save_png(path+"_sheet"+str(id/9)+".png")
	id+=1
func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	h.cat.next_blink=99.
	step(.53)
	await snap("home")
	h._request("window")
	wait_for("jump_up",.16)
	await snap("prep")
	step(.41)
	await snap("up")
	step(.41)
	await snap("touch")
	wait_for("bird_watch",.74)
	await snap("bird")
	step(1.94)
	await snap("bird2")
	h._request("rain")
	step(.36)
	await snap("rain")
	h._request("window")
	wait_for("jump_down",.49)
	await snap("down")
	step(.89)
	await snap("floor")
	h._request("rain")
	h._request("knead")
	wait_for("knead",1.35)
	await snap("knead")
	step(.35)
	await snap("knead2")
	wait_for("sleep",1.21)
	await snap("sleep")
	h.life._switch("stretch",2.84)
	step(1.19)
	await snap("yawn")
	h._request("head")
	step(.374)
	await snap("face")
	h._request("head")
	step(1.25)
	await snap("loop")
	h._request("head")
	step(1.28)
	await snap("release")
	h._request("back")
	wait_for("crawl",1.81)
	await snap("back")
	h._request("box")
	wait_for("box",1.5)
	await snap("box")
	h._request("feed")
	wait_for("eat",1.52)
	await snap("eat")
	h._request("water")
	wait_for("scoop",.95)
	await snap("scoop")
	wait_for("wet",.43)
	await snap("wet")
	h._request("sand")
	wait_for("dig",1.27)
	await snap("dig")
	h._request("call")
	step(1.4)
	await snap("alert")
	h._request("pet")
	step(.73)
	await snap("lean")
	h.hud.open_page("profile")
	step(.64)
	await snap("profile")
	h.hud.open_page("settings")
	await snap("options")
	h.hud.open_page("book")
	await snap("book")
	var f=FileAccess.open("E:/cat/native/checks/v04/"+tag+"_camera.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(rows))
	f.close()
	quit()
