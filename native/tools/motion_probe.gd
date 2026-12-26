extends SceneTree
var pet
var mesh_data:Array
var selection:Array=[]
var errors:Array=[]
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):
		quit(1)
		return
	run.call_deferred()

func sample():
	var transforms=[]
	for i in pet.bones.size():
		transforms.append(pet.rig.get_bone_pose(i))
	var v:PackedVector3Array=mesh_data[Mesh.ARRAY_VERTEX]
	var b:PackedInt32Array=mesh_data[Mesh.ARRAY_BONES]
	var w:PackedFloat32Array=mesh_data[Mesh.ARRAY_WEIGHTS]
	var lowest=[100.,100.,100.,100.,100.,100.,100.,100.]
	var collision=0
	var inv=pet.skull.transform.affine_inverse()
	for i in selection:
		var owner=b[4*i]
		var x=Vector3.ZERO
		for k in 4:
			if w[4*i+k]>.0001:x+=w[4*i+k]*(transforms[b[4*i+k]]*v[i])
		var catid=0
		if owner>=36:catid=0
		elif owner>=23:catid=7
		elif owner>=7:
			catid=3+int((owner-7)/4)
			if catid==3 or catid==5:
				var q:Vector3=inv*x
				if q.length()<.203:collision+=1
		elif owner>=4:catid=2
		elif owner==3:catid=1
		lowest[catid]=minf(lowest[catid],x.y)
	return [lowest.map(func(val):return roundi(val*1000.)),collision]

func run():
	pet=load("res://actors/feline.gd").new()
	root.add_child(pet)
	mesh_data=load("res://actors/cat.res").surface_get_arrays(0)
	for i in range(0,mesh_data[0].size(),13):selection.append(i)
	for key in ["sit","sleep","eat","walk","dig","scoop","crawl","groom","remove","lick","pounce","stretch","hiss"]:
		var tick=0
		var max_col=0
		var low_y=0
		for i in 90:
			pet.pose(key,i/60.,1.16 if key=="walk" else (.435 if key=="crawl" else 0.),0.,1./60.)
			if i==54 or i==86 or (key in ["groom","remove","lick","crawl"] and i%10==0):
				var s=sample()
				max_col=maxi(s[1],max_col)
				low_y=mini(low_y,s[0].min())
				if i==54:print(key," feet & trunk mm/4 ",s[0]," head-arm contacts ",s[1])
				if i==86:print("  min height ",low_y," max collisions ",max_col)
	for speed in [.43,.87,1.17,1.46]:
		var prev=[]
		var total=0.
		var count=0
		var peak=0.
		for i in 239:
			pet.position.z+=speed/60.
			pet.pose("crawl" if speed<.5 else "walk",i/60.,speed,0.,1./60.)
			var curr=[]
			for point in pet.front_paws+pet.hind_paws:
				curr.append(pet.to_global(point))
			if i>50:
				for j in 4:
					if prev[j].y<.073 and curr[j].y<.073:
						var diff=abs(prev[j].z-curr[j].z)
						total+=diff
						count+=1
						peak=maxf(peak,diff)
			prev=curr
		print("  ",speed," travel. contact slip mean ",snapped(total/count,.00001)," peak ",snapped(peak,.0001))
	quit(1 if errors else 0)
