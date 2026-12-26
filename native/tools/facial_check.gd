extends SceneTree
## Use --headless --path game --script ../tools/facial_check.gd -- --qa
## Omit --headless and pass --measure to read real shader offsets as well.
var h
var c
var d
var failures:={}
var samples:=[]
var checked:=0
var largest:=0.
const STEP=1./60.
const DRIVES=["face_eye","face_nose","face_jowl","face_pin"]
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():quit(2);return
	run.call_deferred()
func check(ok:bool,what:String):
	if ok:return
	if not failures.has(what):printerr("FAIL ",what)
	failures[what]=int(failures.get(what,0))+1
func tick(act:String,n:int):
	for i in n:
		c.pose(act,STEP*(i+1),0.,.0,STEP)
		var prev:Vector4=d.face_nose
		d.sync(act,STEP)
		checked+=1
		largest=maxf(largest,prev.distance_to(d.face_nose))
		check(c.skull.position.is_finite() and d.face_eye.is_finite() and d.face_nose.is_finite() and d.face_jowl.is_finite(),"finite channels")
	for name in DRIVES:
		for mat in c.mats+[d.whisker]:
			check(mat.get_shader_parameter(name)==d.get(name),"shared "+name)
func add_frame(key:String):
	samples.append([key,d.face_eye,d.face_nose,d.face_jowl,d.face_pin])
func run():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	d=h.details
	c=h.cat
	c.next_blink=999.
	var shafts:=0
	for item in c.skull.get_children():
		if not item is MeshInstance3D or item.material_override!=d.whisker:continue
		shafts+=1
		var data=item.mesh.surface_get_arrays(0)
		var coords:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
		var norm:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
		check(coords[0].y==0. and is_equal_approx(coords[-1].y,1.),"free tip")
		check(norm[0]==norm[-1],"one follicle")
	check(shafts==24,"all whiskers")
	for id in 9:
		h.hud.set_coat(id)
		tick("sit",49)
		if id==0:add_frame("rest")
		tick("alert",24)
		check(d.face_eye.x>.97,"alert")
		if id==0:add_frame("alert")
		tick("smell",8)
		check(d.face_nose.x>.64,"inhale")
		if id==0:add_frame("inhale")
		tick("smell",7)
		check(d.face_nose.x<.29,"sniff pause")
		tick("lean",33)
		check(d.face_eye.y>.89 and absf(d.face_jowl.y)>.35,"closed touch")
		if id==0:add_frame("lean")
		tick("groom",9)
		check(d.face_nose.z>.72 and absf(d.face_jowl.z)>.44,"groom")
		if id==0:add_frame("groom")
		tick("hiss",22)
		check(d.face_nose.w>.88 and d.face_nose.y<-.33,"hiss")
		if id==0:add_frame("hiss")
		tick("sleep",49)
		check(d.face_eye.z>.9 and d.face_nose.w<.008,"release hiss")
		if id==0:add_frame("sleep")
		tick("sit",45)
		var hit=c.note.picker.remap({"rest":Vector3(.094,1.33,1.02),"zone":"head","side":1,"bone":4})
		check(h.life.place_sticker(hit),"custom hit")
		for i in 7:h._update(STEP)
		check(d._protect_lid>.71 and d.face_pin.w>.08,"contact "+str(id))
		if id==0:add_frame("eye_sticker")
		h.life.remove_sticker()
		for i in 17:h._update(STEP)
		check(d._protect_lid==0. and d.face_pin.w==.0,"release note")
	print("Styles 9, tagged hairs ",shafts,", body frames ",checked,", max envelope step ",snappedf(largest,.0001))
	if "--measure" in OS.get_cmdline_user_args():await gpu()
	print("Face failures ",failures)
	quit(0 if failures.is_empty() else 1)

func gpu():
	# One row per captured performance. Each texel stores the displacement
	# computed by the production include on a specified site in skull space.
	var vp=SubViewport.new()
	vp.size=Vector2i(672,samples.size()*4)
	vp.disable_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var shader=Shader.new()
	shader.code="""shader_type canvas_item;
render_mode unshaded;
#include "res://actors/facial.gdshaderinc"
void fragment(){
	int k=int(UV.x*14.);
	vec3 probe=vec3(0.);
	if(k==1)probe=vec3(.11,.003,.175);
	if(k==2)probe=vec3(-.11,.003,.175);
	if(k==3)probe=vec3(.056,-.134,.234);
	if(k==4)probe=vec3(-.056,-.134,.234);
	if(k==5)probe=vec3(.117,.067,.174);
	if(k==6)probe=vec3(.132,-.046,.191);
	if(k==7)probe=vec3(.026,-.116,.275);
	if(k==8)probe=vec3(.081,-.127,.259);
	if(k==9)probe=vec3(-.081,-.127,.259);
	if(k==10)probe=vec3(.192,-.081,.139);
	if(k==11)probe=vec3(-.192,-.081,.139);
	if(k==12)probe=face_pin.xyz;
	vec3 norm=vec3(0.,0.,1.);
	vec3 shift=cat_face_delta(probe,norm);
	if(k==13)shift=vec3(.012);
	COLOR=vec4(vec3(.5)+26.*shift,1.);
}
"""
	for row in samples.size():
		var patch=ColorRect.new()
		patch.size=Vector2(672,4)
		patch.position=Vector2(0,4*row)
		var mat=ShaderMaterial.new()
		mat.shader=shader
		for i in DRIVES.size():mat.set_shader_parameter(DRIVES[i],samples[row][i+1])
		patch.material=mat
		vp.add_child(patch)
	for i in 6:await process_frame
	await RenderingServer.frame_post_draw
	var im=vp.get_texture().get_image()
	im.save_png("E:/cat/native/checks/v07/facial/probes.png")
	var neutral:Color=im.get_pixel(24,1)
	var scale:Color=im.get_pixel(24+13*48,1)-neutral
	print("Reference ",neutral," scale ",scale)
	check(absf(scale.r)>.176,"shader calibration")
	print("Additional displacement in mm. Orbit L/R, tooth root L/R, brow, under-eye, nostril, muzzle L/R, cheek L/R, paper anchor")
	for row in samples.size():
		var mm:=[]
		for k in range(1,13):
			var diff:Color=im.get_pixel(24+k*48,1+row*4)-neutral
			var dist:=3.*Vector3(diff.r,diff.g,diff.b).length()/maxf(.001,scale.r)
			mm.append(snappedf(dist,.01))
			check(dist<4.4,"excursion")
			if k in [1,2,12]:check(dist<.08,"protected centers")
			if k in [3,4]:check(dist<.16,"protected sockets")
		print(samples[row][0]," ",mm)
		if row==1:check(mm[4]>1.,"real brow lift")
		if row==2:check(mm[6]>.5,"real nostril movement")
