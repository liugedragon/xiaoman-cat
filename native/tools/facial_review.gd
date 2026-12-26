extends SceneTree
var h
var cat
var details
var mode:=""
var tag:=""
var views:=[]
var out:="E:/cat/native/checks/v07/facial/"
var dt:=1./60.
var signals=[]
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):quit(1);return
	var flags:=OS.get_cmdline_user_args()
	tag=flags[-1].validate_filename()
	if "--stick" in flags:mode="stick"
	if "--compare" in flags:mode="compare"
	if "--styles" in flags:mode="styles"
	DirAccess.make_dir_recursive_absolute(out)
	seed(51)
	run.call_deferred()
func pose(key:String,n:int):
	for i in n:
		cat.pose(key,(i+1)*dt,0.,.16 if key=="alert" else .0,dt)
		details.sync(key,dt)
		h.room.tick(dt)
func drive(n):
	for i in n:h._update(dt)
func inspect(title:String,theta:float,alt:float,range_m:float,center=Vector3(0,-.031,.114)):
	var cam=h.cam
	var hh:Transform3D=cat.skull.global_transform
	cam.global_position=hh*(center+Vector3(sin(theta)*cos(alt),sin(alt),cos(theta)*cos(alt))*range_m)
	cam.look_at(hh*center,hh.basis.y)
	cam.dof.dof_blur_far_distance=range_m+.47
	cam.dof.dof_blur_amount=.082
	h.room.apply_camera(cam)
	h.room.set_contact(cat)
	for i in 8:await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out+tag+"_"+title+".png")
	views.append(img)
	print(title," ",details.face_eye.snapped(Vector4.ONE*.01)," ",details.face_nose.snapped(Vector4.ONE*.01)," ",details.face_jowl.snapped(Vector4.ONE*.01)," pin ",details.face_pin)
func pair(label:String,a:float,e:float,r:float,mid=Vector3(0.,-.048,.118)):
	var args=[details.face_eye,details.face_nose,details.face_jowl]
	details.face_eye=Vector4.ZERO
	details.face_nose=Vector4.ZERO
	details.face_jowl=Vector4.ZERO
	for m in cat.mats+[details.whisker]:details._sync_face(m)
	await inspect(label+"_off",a,e,r,mid)
	details.face_eye=args[0]
	details.face_nose=args[1]
	details.face_jowl=args[2]
	for m in cat.mats+[details.whisker]:details._sync_face(m)
	await inspect(label+"_on",a,e,r,mid)
func style(id:int):
	h.hud.set_coat(id)
	cat.next_blink=999.
	cat.rotation.y=0.
	h.cam.yaw=0.
	h.life.facing=0.
	cat.daylight=h.room.day_fraction
func sticker(key:String,pt:Vector3,bone:int):
	h.life.remove_sticker()
	h.life._switch("sit",30.)
	drive(45)
	var hit=cat.note.picker.remap({"zone":key,"side":1,"rest":pt,"bone":bone})
	h.life.place_sticker(hit)
	drive(12)
func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	h.hud.hide()
	cat=h.cat
	details=h.details
	h.room.set_day(9.45)
	style(0)
	pose("sit",40)
	match mode:
		"compare":
			pose("alert",28)
			await pair("alert",.18,.12,.91,Vector3(0.,.038,.132))
			pose("smell",23)
			await pair("sniff",.62,.08,.83,Vector3(0.,-.087,.199))
			pose("groom",9)
			await pair("wash",-.18,.07,1.119)
			pose("lean",34)
			await pair("blink",.49,.037,1.14)
			style(8)
			pose("hiss",29)
			await pair("flare",.308,-.18,1.38)
			style(7)
			pose("sit",28)
			pose("smell",22)
			await pair("bengal",.99,.0,.94,Vector3(0.,-.083,.182))
		"styles":
			for id in 9:
				style(id)
				pose("sit",32)
				pose("alert",22)
				await inspect("alert"+str(id),.29,.09,1.48)
				pose("groom",11)
				await inspect("groom"+str(id),-.27,.11,1.58)
				pose("hiss",30)
				await inspect("hiss"+str(id),-.24,-.36,1.48)
		"stick":
			for id in [0,7,8]:
				style(id)
				sticker("nose",Vector3(.013,1.136,1.116),4)
				await inspect("nose"+str(id),.21,.04,1.24)
				sticker("cheek",Vector3(.228,1.159,.928),4)
				await inspect("cheek"+str(id),1.16,.23,1.31)
				sticker("head",Vector3(.094,1.33,1.02),4)
				await inspect("head"+str(id),.38,.15,1.38)
				drive(22)
				await inspect("lick"+str(id),.52,.15,1.68)
				h.life.remove_sticker()
		_:
			for act in ["sit","alert","smell","lean","groom","hiss","sleep","watch","stalk","lick","drink","eat"]:
				pose(act,12 if act=="groom" else (23 if act=="smell" else 38))
				await inspect(act,.21,.05,1.45)
	var cols:=3 if mode=="styles" else 4
	var pane:=Image.create_empty(428*cols,321*ceili(float(views.size())/cols),false,Image.FORMAT_RGB8)
	for j in views.size():
		var frame=views[j]
		frame.resize(428,321,Image.INTERPOLATE_LANCZOS)
		pane.blit_rect(frame,Rect2i(0,0,428,321),Vector2i((j%cols)*428,(j/cols)*321))
	print("Saved ",pane.save_png(out+tag+"_sheet.png"))
	quit()
