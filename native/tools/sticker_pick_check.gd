extends SceneTree
## Standalone geometry tests. No game files or player profiles are modified.
const CAT=preload("res://actors/feline.gd")
var cat
var camera:Camera3D
var bad=[]
var zones={}
var times=[]
var applied=[]
var active_vertices=[]
var visited=[]
var tris=[]
var reprojection:=0.
var checks:=0
var applied_count:=0
var switches:=0
var nearest_error:=0.
var reference_checks:=0
const POINTS={
	"head":[Vector3(.01,1.356,1.01),Vector3(.0,.52,1.)],
	"nose":[Vector3(.0,1.128,1.09),Vector3.BACK],
	"cheek":[Vector3(.244,1.204,.873),Vector3(1.,0.,.29)],
	"ear":[Vector3(-.201,1.454,.786),Vector3.BACK],
	"neck":[Vector3(.164,1.122,.604),Vector3.RIGHT],
	"chest":[Vector3(0.,.856,.755),Vector3.BACK],
	"foreleg":[Vector3(-.15,.334,.43),Vector3.LEFT],
	"forepaw":[Vector3(-.15,.078,.61),Vector3.BACK],
	"hindleg":[Vector3(.166,.303,-.61),Vector3.RIGHT],
	"hindpaw":[Vector3(.161,.071,-.442),Vector3.RIGHT],
	"back":[Vector3(-.06,1.224,-.04),Vector3.UP],
	"flank":[Vector3(.261,.815,.031),Vector3.RIGHT],
	"belly":[Vector3(.0,.515,-.084),Vector3.DOWN],
	"rump":[Vector3(.113,.789,-.799),Vector3.FORWARD],
	"tail":[Vector3(.0,.985,-1.514),Vector3.RIGHT]
}

func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():quit(1);return
	run.call_deferred()

func expect(condition:bool,reason:String):
	checks+=1
	if not condition:
		if bad.size()<20:printerr("FAIL ",reason)
		bad.append(reason)

func summary(a):
	if a.is_empty():return []
	a.sort()
	return [snappedf(a[a.size()/2],.001),snappedf(a[int(a.size()*.95)],.001),snappedf(a[-1],.001)]

func aim(target:Vector3,from:Vector3):
	camera.position=target+from.normalized()*2.
	camera.look_at(target,Vector3.UP if absf(from.normalized().y)<.92 else Vector3.FORWARD)

func test_ray(pos:Vector2,preview=false):
	var started=Time.get_ticks_usec()
	var hit=cat.note.preview(camera,pos) if preview else cat.note.pick(camera,pos)
	times.append((Time.get_ticks_usec()-started)*.001)
	var picker=cat.note.picker
	active_vertices.append(picker.touched)
	visited.append(picker.visited)
	tris.append(picker.tested)
	if hit.is_empty():return {}
	if preview:expect(cat.note.ghost.visible,"No placement cursor")
	zones[hit.zone]=zones.get(hit.zone,0)+1
	var err=camera.unproject_position(hit.world).distance_to(pos)
	reprojection=maxf(reprojection,err)
	expect(err<.1,"Reprojection "+str(err))
	return hit

func test_attach(hit):
	cat.note.start(1,3)
	cat.sticker="custom"
	var started=Time.get_ticks_usec()
	var success=cat.note.attach(hit)
	applied.append((Time.get_ticks_usec()-started)*.001)
	expect(success,"Failed to attach "+str(hit))
	if success:
		applied_count+=1
		expect(not cat.note.ghost.visible,"Placement was not hidden")
		expect(cat.note.anchor_world().distance_to(hit.world)<.00008,"Anchor lost")
		var arr=cat.note.custom.mesh.surface_get_arrays(0)
		expect(arr[Mesh.ARRAY_VERTEX].size()>=3 and arr[Mesh.ARRAY_INDEX].size()>=3,"No triangles")
		expect(arr[Mesh.ARRAY_BONES].size()==4*arr[Mesh.ARRAY_VERTEX].size(),"Invalid bone count")
		var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
		var indices:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
		var covers=false
		for j in range(0,indices.size(),3):
			if Geometry2D.is_point_in_polygon(Vector2(.5,.5),PackedVector2Array([uv[indices[j]],uv[indices[j+1]],uv[indices[j+2]]])):
				covers=true
				break
		expect(covers,"No center on patch "+hit.zone)
		cat.note.hold=true
		cat.note.cycle=3
		cat.note.tick("idle",1./60.)
		expect(cat.note.custom.visible and cat.note.hold and cat.note.cycle==3,"Lost paper state")
	return success

func release():
	cat.note.release_custom()
	var origin=cat.note.air_origin
	cat.note.release_custom()
	expect(cat.note.air_origin==origin and not cat.note.custom.visible and cat.note.launched and cat.sticker=="","Bad release")

# Reference only: skin every vertex independently in the camera's frame,
# then use signed projected areas to find the frontmost triangle at center.
# This deliberately avoids the interactive octree and ray/triangle code.
func compare_front():
	var geometry=cat.rig.get_node("Coat").mesh.surface_get_arrays(0)
	var points:PackedVector3Array=geometry[Mesh.ARRAY_VERTEX]
	var bones:PackedInt32Array=geometry[Mesh.ARRAY_BONES]
	var w:PackedFloat32Array=geometry[Mesh.ARRAY_WEIGHTS]
	var idx:PackedInt32Array=geometry[Mesh.ARRAY_INDEX]
	var xf:Array[Transform3D]=[]
	var model_view=camera.global_transform.affine_inverse()*cat.global_transform
	for b in cat.rig.get_bone_count():
		xf.append(cat.rig.get_bone_global_pose(b))
	for i in points.size():
		var original=points[i]
		points[i]=Vector3.ZERO
		for j in range(4*i,4*i+4):
			if w[j]>0.:points[i]+=xf[bones[j]]*original*w[j]
		# Quantized weights need not sum to exactly 1. Apply the model-view
		# translation once after skinning, as the renderer does.
		points[i]=model_view*points[i]
	var best=INF
	for off in range(0,idx.size(),3):
		var a=points[idx[off]]
		var b=points[idx[off+1]]
		var c=points[idx[off+2]]
		if (a.x>0. and b.x>0. and c.x>0.) or (a.x<0. and b.x<0. and c.x<0.):continue
		var u=b.x*c.y-b.y*c.x
		var v=c.x*a.y-c.y*a.x
		var t=a.x*b.y-a.y*b.x
		if not ((u<=0. and v<=0. and t<=0.) or (u>=0. and v>=0. and t>=0.)):continue
		if absf(u+v+t)<1.e-12:continue
		var depth=-(u*a.z+v*b.z+t*c.z)/(u+v+t)
		if depth>0.:best=minf(best,depth)
	var hit=cat.note.pick(camera,root.get_visible_rect().size*.5)
	expect(is_finite(best) and not hit.is_empty(),"No front triangle")
	if hit.is_empty():return
	var delta=absf(best+camera.to_local(hit.world).z)
	nearest_error=maxf(nearest_error,delta)
	reference_checks+=1
	expect(delta<.0001,"Not frontmost, error "+str(delta))

func run():
	if "--views" in OS.get_cmdline_user_args():
		await views()
		return
	cat=CAT.new()
	root.add_child(cat)
	camera=Camera3D.new()
	camera.fov=32.
	root.add_child(camera)
	var styles=[0,6,7]
	var explicit_tom=ResourceLoader.exists("res://actors/tom.res")
	if explicit_tom:styles.append(8)
	for style in styles:
		cat.change_style(style)
		if style==8 and cat.rig.get_node("Coat").mesh.resource_path!="res://actors/tom.res":
			print("Testing new tom mesh before UI integration")
			cat.rig.get_node("Coat").mesh=load("res://actors/tom.res")
		var loaded=Time.get_ticks_usec()
		expect(cat.note.picker.ready(),"Missing index "+str(style))
		print("Style ",style," loaded in ",.001*(Time.get_ticks_usec()-loaded),"ms")
		for b in cat.rig.get_bone_count():cat.rig.set_bone_pose(b,Transform3D.IDENTITY)
		var actual={}
		for name in POINTS:
			var pt=POINTS[name]
			aim(pt[0],pt[1])
			var hit=test_ray(camera.unproject_position(pt[0]),true)
			if hit.is_empty():
				actual[name]="miss"
				expect(false,"Missed "+name+" coat "+str(style))
				continue
			actual[name]=hit.zone
			expect(hit.zone==name,"Test "+str(style)+" "+name+" got "+hit.zone+" at "+str(hit.rest))
			if test_attach(hit):release()
		print("Canonical ",style," ",actual)
		aim(Vector3.ZERO,Vector3.BACK)
		expect(cat.note.preview(camera,Vector2(-4000,-4000)).is_empty() and not cat.note.ghost.visible,"False hit")
		# The body is now posed continuously, with both camera and world root moving.
		var active=0
		for i in 84:
			var mode=["sit","walk","groom","crawl","sleep","stretch","idle"][i/12]
			cat.rotation.y=.65*sin(i*.271)
			cat.position=Vector3(.33*cos(i*.128),0.,.162*sin(i*.145))
			cat.pose(mode,(i%12)/30.,.95 if mode=="walk" else 0.,.4*sin(i*.19),1./30.)
			var target:Vector3=cat.skull.global_position if i%2==0 else cat.to_global(cat.rig.get_bone_global_pose(1)*Vector3(0,.939,.02))
			var view=Vector3(sin(.7*i),.2+.27*cos(i*.4),cos(.7*i))
			aim(target,view)
			if i in [6,19,32,41,58,67,78] and "--exact" in OS.get_cmdline_user_args():compare_front()
			var hit=test_ray(camera.unproject_position(target)+Vector2(29.*cos(i),15.*sin(1.3*i)))
			if hit.is_empty():continue
			active+=1
			if i%15==0 and test_attach(hit):
				for j in 7:
					cat.pose(mode,(i%12)/30.+j/60.,0.,.47,1./60.)
					expect(cat.note.anchor_world().is_finite(),"Non-finite anchor")
				release()
		print("Dynamic ",style," samples ",active," /84")
		expect(active>=80,"Too many misses "+str(active))
		cat.position=Vector3.ZERO
		cat.rotation.y=0.
	# Simulate repeated style changes while a paper tag is active.
	cat.change_style(0)
	for i in 40:cat.pose("sit",.02*i,0.,.13,.02)
	var at=cat.skull.global_position
	aim(at,Vector3(.43,.38,1.))
	var result=test_ray(camera.unproject_position(at))
	expect(not result.is_empty(),"Expected face before switching")
	if not result.is_empty() and test_attach(result):
		var order=[1,2,3,4,5,6,7,0,7,6,3,7,0]
		if explicit_tom:order.append_array([8,7,8,6,8,0])
		for style in order:
			cat.change_style(style)
			cat.pose("sit",.9,0.,.13,.02)
			expect(cat.note.custom_hit.mesh==cat.rig.get_node("Coat").mesh.resource_path.get_file().get_basename(),"Failed to remap")
			expect(cat.note.custom.visible and cat.note.anchor_world().is_finite(),"Invisible after remap")
			if style==0:
				expect(cat.note.custom_hit.rest.distance_to(result.rest)<.000001,"Drift after a round trip")
			switches+=1
		release()
	for z in POINTS:expect(zones.has(z),"Missing region "+z)
	if reference_checks>0:print("Full-surface comparisons ",reference_checks," maximum depth error ",nearest_error)
	print("Timings [median p95 max] ms pick ",summary(times)," attach ",summary(applied)," vertices ",summary(active_vertices)," octants ",summary(visited)," faces ",summary(tris))
	print("Shots ",times.size()," stickers ",applied_count," coat swaps ",switches," classified ",zones," max reprojection ",reprojection," px checks ",checks," faults ",bad.size())
	quit(0 if bad.is_empty() else 1)

func views():
	var room=load("res://home.tscn").instantiate()
	root.add_child(room)
	room.auto_test=true
	room.hud.hide()
	cat=room.cat
	camera=room.cam
	cat.next_blink=999.
	cat.rotation.y=0.
	cat.position=Vector3.ZERO
	room.room.set_day(9.5)
	var tag=OS.get_cmdline_user_args()[-1].validate_filename()
	var board=Image.create_empty(4*394,4*262,false,Image.FORMAT_RGB8)
	var names=["head","cheek","nose","ear","neck","chest","foreleg","forepaw","back","flank","hindleg","hindpaw","rump","tail","belly","head"]
	for i in names.size():
		var key=names[i]
		var style=[0,6,7,0,7,0,6,7,6,7,0,6,7,0,0,0][i]
		if i in [5,15] and ResourceLoader.exists("res://actors/tom.res"):style=8
		cat.change_style(style)
		var pt=POINTS[key]
		if key=="belly":pt=[Vector3(.119,.52,-.084),Vector3.DOWN]
		for b in cat.rig.get_bone_count():cat.rig.set_bone_pose(b,Transform3D.IDENTITY)
		aim(pt[0],pt[1])
		var contact=cat.note.pick(camera,camera.unproject_position(pt[0]))
		if contact.is_empty():continue
		var mode="sit" if i<6 or i==15 else "walk"
		for j in 72:
			cat.pose(mode,.01667*j,0.,.02,.01667)
		room.details.sync(mode,.01667)
		var position=cat.note.picker.anchor(contact)
		var normal=(cat.rig.get_bone_global_pose(contact.bone).basis*contact.rest_normal).normalized()
		var direction=normal
		if key in ["head","cheek","ear","nose","chest"]:direction=Vector3(.26,.16,1.) if key!="cheek" else Vector3(1.,.08,.5)
		if key=="tail":direction=Vector3(1.,.39,-.5)
		if key=="rump":direction=Vector3(.84,.12,-.98)
		if key in ["foreleg","forepaw","hindleg","hindpaw"]:direction=Vector3(contact.side,.41,.53)
		if key=="forepaw":direction=Vector3(-.33,.27,1.)
		if key=="belly":direction=Vector3(.86,-.245,.047)
		if key=="neck":direction=Vector3(.9,.15,-.46)
		var focus=position.lerp(cat.skull.global_position if i<6 or i==15 else cat.position+Vector3(0,.74,0),.21)
		var distance=1.83 if mode=="sit" else 2.17
		if key=="belly":
			distance=1.45
			focus.y-=.12
		camera.global_position=focus+direction.normalized()*distance
		camera.look_at(focus,Vector3.UP if absf(direction.normalized().y)<.93 else Vector3.FORWARD)
		camera.dof.dof_blur_far_distance=distance+.42
		room.room.apply_camera(camera)
		room.room.set_contact(cat)
		var pixel=camera.unproject_position(position)
		var hit=test_ray(pixel,true)
		expect(not hit.is_empty() and hit.zone==key,"No visible sticker on "+key)
		if hit.is_empty():continue
		print("View ",i," ",key," ",cat.note.picker.active_key," ",hit.zone," ",hit.rest)
		if i!=15:test_attach(hit)
		for _j in 9:await process_frame
		await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.resize(394,262,Image.INTERPOLATE_LANCZOS)
		board.blit_rect(image,Rect2i(0,0,394,262),Vector2i((i%4)*394,(i/4)*262))
		if i!=15:release()
		cat.note.flying.hide()
		cat.note.air_time=2.
	board.save_png("E:/cat/native/checks/pick_test/"+tag+".png")
	quit(0 if bad.is_empty() else 1)
