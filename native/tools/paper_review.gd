extends SceneTree
var h
var life
var cat
const POSITIONS=preload("E:/cat/native/tools/paper_check.gd").MARKS
const ANGLES=[
	["head","lick",.51,.28,.16,2.78],
	["ear","paper_flick",.25,.41,.11,2.96],
	["cheek","paper_rub",.38,.9,.13,3.26],
	["nose","paper_sneeze",.48,.12,.17,3.06],
	["neck","paper_rub",.54,.79,.22,3.12],
	["chest","paper_bib",.49,.61,.15,3.49],
	["foreleg","paper_paw",.44,.873,.13,3.73],
	["forepaw","lick",.54,.71,.21,3.1],
	["hindleg","paper_kick",.74,1.8,.2,4.03],
	["hindpaw","paper_kick",.40,1.94,.18,4.07],
	["back","crawl",.32,1.55,.31,3.62],
	["flank","paper_turn",.60,1.62,.23,3.88],
	["belly","paper_turn",.52,.78,.15,4.04],
	["rump","paper_freeze",.68,1.88,.20,4.29],
	["tail","paper_tail",.65,2.02,.34,4.28],
	["tail","paper_chase",.47,1.71,.46,4.51],
	["ear","remove",.46,1.31,.15,3.02],
	["cheek","remove",.46,1.19,.13,3.15],
	["head","remove",.46,.66,.18,3.18],
	["nose","remove",.46,.97,.25,3.02]
]
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):quit(1);return
	run.call_deferred()

func step():
	life.tick(1./60.,0.)
	h.details.sync(life.action,1./60.)
	h.room.set_contact(cat)

func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.hud.hide()
	h.auto_test=true
	cat=h.cat
	life=h.life
	var flags=OS.get_cmdline_user_args()
	var id=flags[-1].validate_filename()
	if flags.has("--mint"):h.hud.set_coat(7)
	if flags.has("--tom"):h.hud.set_coat(8)
	var sheet=Image.create_empty(1728,1350,false,Image.FORMAT_RGB8)
	for k in ANGLES.size():
		life.remove_sticker()
		life._place(Vector2.ZERO)
		cat.rotation.y=0.
		life.facing=0.
		life._switch("sit",20.)
		for j in 74:step()
		var a=ANGLES[k]
		var zone=a[0]
		var pos=POSITIONS[zone]
		var hit=cat.note.picker.remap({"rest":pos[0],"side":1,"bone":pos[1],"zone":zone})
		life.place_sticker(hit)
		for j in 400:
			step()
			if life.action==a[1] and life.age>life.until*a[2]:break
		var cam=h.cam
		var az=cat.rotation.y+a[3]
		var target=cat.global_position+Vector3(0,.93,.15)
		if zone in ["tail","back","rump","hindleg","hindpaw","flank","belly"]:
			target=cat.global_position+Vector3(0,.68,-.09)
		else:target=cat.to_global(Vector3(0,1.09,.54))
		cam.global_position=target+Vector3(sin(az)*cos(a[4]),sin(a[4]),cos(az)*cos(a[4]))*a[5]
		cam.look_at(target)
		cam.dof.dof_blur_far_distance=a[5]+.41
		h.room.apply_camera(cam)
		for i in 6:await process_frame
		await RenderingServer.frame_post_draw
		var pic=root.get_texture().get_image()
		pic.convert(Image.FORMAT_RGB8)
		pic.resize(432,270,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(pic,Rect2i(0,0,432,270),Vector2i((k%4)*432,(k/4)*270))
		if a[1]=="remove":
			var loc=cat.skull.to_local(cat.note.anchor_world())
			var toe=cat.skull.transform.affine_inverse()*(cat.rig.get_bone_pose(18)*(cat.rest[18][0]+Vector3(0,0,.127)))
			print(zone," ",loc," ",toe," diff ",loc-toe," pending ",cat.note.launched)
	print("stills ",sheet.save_png("E:/cat/native/checks/"+id+".png"))
	quit()
