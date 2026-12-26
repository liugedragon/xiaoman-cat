extends SceneTree
var errors:={}
var frames:=0
var visible_frames:=0
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):quit(1);return
	run.call_deferred()

func check(ok:bool,key:String):
	if not ok:errors[key]=int(errors.get(key,0))+1

func run():
	var h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	var c=h.cat
	var mouth=c.mouth
	var geom:Mesh=mouth.interior.mesh
	var data=geom.surface_get_arrays(0)
	for p in data[Mesh.ARRAY_VERTEX]:check(p.is_finite(),"finite position")
	for v in data[Mesh.ARRAY_NORMAL]:check(v.length()>.97,"unit normals")
	var count=c.skull.get_child_count()
	print("Jaw geometry ",geom.surface_get_array_len(0)," vertices, ",geom.surface_get_array_index_len(0)/3," triangles")
	for id in 9:
		h.hud.set_coat(id)
		for n in [15,60,120]:
			h.life.command("hiss")
			var peak:=0.
			for j in ceili(2.1*n):
				h.life.tick(1./n,0.)
				frames+=1
				if n==60 and j==24:h.life.command("pet")
				if n==120 and j==70:h.life.command("head")
				check(mouth.visible==(c.hiss_open>.075),"lip visibility")
				check(geom==mouth.interior.mesh,"stable geometry")
				check(c.skull.get_child_count()==count,"stable rig children")
				if mouth.visible:
					visible_frames+=1
					check(absf(mouth.material.get_shader_parameter("opening")-c.hiss_open)<.00005,"pose synchronized")
				peak=maxf(peak,c.hiss_open)
			check(peak>.9,"full movement")
			check(not mouth.visible,"retracted on interruption")
	print("Mouth frames ",frames," visible ",visible_frames," errors ",errors)
	quit(0 if errors.is_empty() else 1)
