extends RefCounted
## Ray picking against the same triangle indices, weights and current skin matrices
## as the visible body. Hair is not a second collision volume. The octree stores
## no pose and is shared by every coat that uses the same underlying mesh.
const LABELS={
	"head":"头顶","cheek":"脸颊","nose":"鼻尖","ear":"耳朵","neck":"下巴和脖子",
	"chest":"前胸","back":"背部","flank":"腰侧","belly":"肚子","rump":"屁股",
	"foreleg":"前腿","hindleg":"后腿","forepaw":"前爪","hindpaw":"后爪","tail":"尾巴"
}
var coat:MeshInstance3D
var skin:Mesh
var tree
var poses:Array[Transform3D]=[]
var stretch=1.
var pts:PackedVector3Array
var normals:PackedVector3Array
var joints:PackedInt32Array
var weights:PackedFloat32Array
var idx:PackedInt32Array
var transformed:PackedVector3Array
var stamp:PackedInt32Array
var generation=0
var touched=0
var visited=0
var tested=0
var active_key=""

func configure(cat):
	coat=cat.rig.get_node("Coat")
	poses.resize(cat.rig.get_bone_count())

func ready()->bool:
	if skin==coat.mesh:return tree!=null
	skin=coat.mesh
	active_key=skin.resource_path.get_file().get_basename()
	var path="res://actors/"+active_key+"_pick.res"
	tree=load(path) if ResourceLoader.exists(path) else null
	if not tree or tree.source_tag!=active_key or tree.vertex_count!=skin.surface_get_array_len(0) or tree.faces.size()*3!=skin.surface_get_array_index_len(0):
		push_error("Missing or stale picking tree. Rebuild with tools/bake_sticker_pick.gd for "+active_key)
		tree=null
		return false
	var arr=skin.surface_get_arrays(0)
	pts=arr[Mesh.ARRAY_VERTEX]
	normals=arr[Mesh.ARRAY_NORMAL]
	joints=arr[Mesh.ARRAY_BONES]
	weights=arr[Mesh.ARRAY_WEIGHTS]
	idx=arr[Mesh.ARRAY_INDEX]
	transformed.resize(pts.size())
	stamp.resize(pts.size())
	return true

func _refresh_pose():
	generation+=1
	touched=0
	visited=0
	tested=0
	var rig:Skeleton3D=coat.get_parent()
	var scale2=1.
	for b in poses.size():
		poses[b]=rig.get_bone_global_pose(b)
		var r=poses[b].basis.transposed()
		scale2=maxf(scale2,maxf(r.x.length_squared(),maxf(r.y.length_squared(),r.z.length_squared())))
	stretch=sqrt(scale2)

func _posed(i:int)->Vector3:
	if stamp[i]==generation:return transformed[i]
	var value=Vector3.ZERO
	var off=i*4
	for j in range(off,off+4):
		if weights[j]>0.:value+=(poses[joints[j]]*pts[i])*weights[j]
	transformed[i]=value
	stamp[i]=generation
	touched+=1
	return value

func _closest_ray(origin:Vector3,dir:Vector3)->Dictionary:
	_refresh_pose()
	var stack=[0]
	var best=INF
	var best_face=-1
	var best_bary=Vector3.ZERO
	var inv=Vector3(1./dir.x if absf(dir.x)>.00000001 else 1.e12,1./dir.y if absf(dir.y)>.00000001 else 1.e12,1./dir.z if absf(dir.z)>.00000001 else 1.e12)
	var centers:PackedVector3Array=tree.centroid
	var radii:PackedFloat32Array=tree.radius
	var first:PackedInt32Array=tree.begin
	var last:PackedInt32Array=tree.end
	var support:PackedInt32Array=tree.support
	var ids:PackedInt32Array=tree.joints
	var minimum:PackedFloat32Array=tree.common
	var tri:PackedInt32Array=tree.faces
	while not stack.is_empty():
		var n:int=stack.pop_back()
		visited+=1
		var start=support[n]>>6
		var count=support[n]&63
		var center=centers[n]
		var radius=Vector3.ONE*(radii[n]*stretch)
		# Every posed vertex lies inside a box around its shared weighted
		# center plus the convex hull of the remaining joint contributions.
		var lo=poses[ids[start]]*center
		var hi=lo
		if count>1:
			var min_weight=minimum[start]
			var base=lo*min_weight
			for k in range(start+1,start+count):
				var c=poses[ids[k]]*center
				lo=lo.min(c)
				hi=hi.max(c)
				base+=minimum[k]*c
				min_weight+=minimum[k]
			lo=base+(1.-min_weight)*lo
			hi=base+(1.-min_weight)*hi
		var aabb_min=(lo-radius-origin)*inv
		var aabb_max=(hi+radius-origin)*inv
		var near=aabb_min.min(aabb_max)
		var far=aabb_min.max(aabb_max)
		if maxf(0.,maxf(near.x,maxf(near.y,near.z)))>minf(best,minf(far.x,minf(far.y,far.z))):continue
		if first[n]>=0:
			for child in range(first[n],last[n]):stack.append(child)
			continue
		for k in range(~first[n],last[n]):
			tested+=1
			var off=tri[k]
			var a=_posed(idx[off])
			var ab=_posed(idx[off+1])-a
			var ac=_posed(idx[off+2])-a
			# The head contains sub-millimetre triangles. Keep tolerance
			# relative to this triangle's edges, not to a world-sized proxy.
			var v=dir.cross(ac)
			var det=ab.dot(v)
			if absf(det)<1.e-12:continue
			var rel=origin-a
			var u=rel.dot(v)/det
			if u<-.00001 or u>1.00001:continue
			var q=rel.cross(ab)
			var w=dir.dot(q)/det
			if w<-.00001 or u+w>1.00001:continue
			var ray=ac.dot(q)/det
			if ray<0. or ray>=best:continue
			best=ray
			best_face=off
			best_bary=Vector3(1.-u-w,u,w)
	if best_face<0:return {}
	return {"face":best_face,"bary":best_bary}

func _classify(p:Vector3,b:int,n:Vector3)->String:
	if (b>=23 and b<=35) or p.z<-.833:return "tail"
	if b==5 or b==6 or (p.y>1.427 and absf(p.x)>.105):return "ear"
	if b==4 or (p.z>.709 and p.y>1.035):
		if p.y<1.186 and p.z>1.012 and absf(p.x)<.147:return "nose"
		if p.y<1.109 and n.y<-.23:return "neck"
		if (absf(p.x)>.144 or p.y<1.194) and p.y<1.303:return "cheek"
		return "head"
	if b>=7 and b<=22 and p.y<.749:
		var fore=(b-7)%8<4
		if p.y<.177:return "forepaw" if fore else "hindpaw"
		return "foreleg" if fore else "hindleg"
	if p.z>.318 and n.z>.319 and p.y<1.064:return "chest"
	if b==3 or (p.z>.524 and p.y>1.043):return "neck"
	if p.z<-.561 and n.y<.69:return "rump"
	if p.y<.688 and n.y<-.288:return "belly"
	if n.y>.453 and p.y>.885:return "back"
	return "flank"

func _describe(face:int,bary:Vector3,right:Vector3)->Dictionary:
	var p=Vector3.ZERO
	var r=Vector3.ZERO
	var normal=Vector3.ZERO
	var posed_normal=Vector3.ZERO
	var influence={}
	for j in 3:
		var i=idx[face+j]
		p+=_posed(i)*bary[j]
		r+=pts[i]*bary[j]
		normal+=normals[i]*bary[j]
		for k in range(4*i,4*i+4):
			var weight=weights[k]*bary[j]
			if weight<=0.:continue
			var joint=joints[k]
			posed_normal+=poses[joint].basis*normals[i]*weight
			influence[joint]=influence.get(joint,0.)+weight
	var b=0
	var max_w=0.
	for bone in influence:
		if influence[bone]>max_w:
			b=bone
			max_w=influence[bone]
	var n=normal.normalized()
	var zone=_classify(r,b,n)
	var side=-1 if r.x<0. else 1
	var axis=(poses[b].basis.inverse()*right).slide(n)
	if axis.length_squared()<.001:axis=(Vector3.RIGHT if absf(n.x)<.8 else Vector3.UP).slide(n)
	var label=LABELS[zone]
	if zone in ["cheek","ear","foreleg","hindleg","forepaw","hindpaw","flank"]:label=("右" if side<0 else "左")+label
	return {"face":face,"ids":Vector3i(idx[face],idx[face+1],idx[face+2]),"bary":bary,
		"rest":r,"normal":(coat.global_basis*posed_normal).normalized(),"rest_normal":n,
		"right":axis.normalized(),"world":coat.to_global(p),"side":side,"bone":b,
		"zone":zone,"label":label,"mesh":active_key}

func pick(cam:Camera3D,pixel:Vector2)->Dictionary:
	if not ready():return {}
	var origin=coat.to_local(cam.project_ray_origin(pixel))
	var rot=coat.global_basis.inverse()
	var dir=(rot*cam.project_ray_normal(pixel)).normalized()
	var hit=_closest_ray(origin,dir)
	if hit.is_empty():return {}
	return _describe(hit.face,hit.bary,rot*cam.global_basis.x)

func _around(p:Vector3,range_limit:float)->PackedInt32Array:
	var stack=[0]
	var result=PackedInt32Array()
	var centers:PackedVector3Array=tree.centroid
	var radii:PackedFloat32Array=tree.radius
	var first:PackedInt32Array=tree.begin
	var last:PackedInt32Array=tree.end
	var faces:PackedInt32Array=tree.faces
	while not stack.is_empty():
		var n:int=stack.pop_back()
		var reach=radii[n]+range_limit
		if centers[n].distance_squared_to(p)>reach*reach:continue
		if first[n]>=0:
			for child in range(first[n],last[n]):stack.append(child)
		else:
			for i in range(~first[n],last[n]):result.append(faces[i])
	return result

# Switching from the shaped domestic cat to Mint changes connectivity.
# Reproject around the last stable bind-space contact, preserving its side.
func remap(hit:Dictionary)->Dictionary:
	if not ready() or not hit.has("rest"):return {}
	var original:int=hit.get("face",-1)
	if original>=0 and original+2<idx.size() and hit.has("bary"):
		if hit.get("mesh","")==active_key:return hit
		# A body morph (including the broader-cheeked tom) can preserve the
		# exact material point, even if that point moved far in bind space.
		if hit.get("ids",Vector3i(-1,-1,-1))==Vector3i(idx[original],idx[original+1],idx[original+2]):
			return _refit(hit,original,hit.bary)
	var p:Vector3=hit.rest
	var n:Vector3=hit.get("rest_normal",Vector3.ZERO)
	var best=INF
	var face=-1
	var bary=Vector3.ZERO
	for distance in [.076,.19,.37]:
		for f in _around(p,distance):
			var a=pts[idx[f]]
			var b=pts[idx[f+1]]
			var c=pts[idx[f+2]]
			var ab=b-a
			var ac=c-a
			var axis=ab.cross(ac)
			var norm2=axis.length_squared()
			if norm2<1.e-19:continue
			var u=(p-a).cross(ac).dot(axis)/norm2
			var v=ab.cross(p-a).dot(axis)/norm2
			var bc=Vector3(1.-u-v,u,v).max(Vector3.ZERO)
			bc/=bc.x+bc.y+bc.z
			var q=a*bc.x+b*bc.y+c*bc.z
			var penalty=maxf(0.,.62-normals[idx[f]].dot(n))*.004
			var score=p.distance_squared_to(q)+penalty
			if score>=best:continue
			best=score
			face=f
			bary=bc
		if face>=0:break
	if face<0:return {}
	return _refit(hit,face,bary)

func _refit(hit:Dictionary,face:int,bary:Vector3)->Dictionary:
	_refresh_pose()
	var j:int=hit.get("bone",0)
	var out=_describe(face,bary,poses[j].basis*hit.get("right",Vector3.RIGHT))
	for key in ["zone","label","side"]:
		if hit.has(key):out[key]=hit[key]
	return out

func anchor(hit:Dictionary)->Vector3:
	var rig:Skeleton3D=coat.get_parent()
	var p=Vector3.ZERO
	for j in 3:
		var i=idx[hit.face+j]
		for k in range(4*i,4*i+4):
			if weights[k]>0.:p+=(rig.get_bone_global_pose(joints[k])*pts[i])*(weights[k]*hit.bary[j])
	return coat.to_global(p)

func size_for(zone:String)->Vector2:
	if zone in ["ear","nose","tail"]:return Vector2(.084,.074)
	if zone in ["foreleg","hindleg","forepaw","hindpaw"]:return Vector2(.098,.089)
	return Vector2(.138,.119)

func clearance(zone:String)->float:
	if zone in ["ear","nose","forepaw","hindpaw"]:return .008
	if zone in ["head","cheek"]:return .012
	return .017

# Cut the sticker out of the selected skin triangles. Every vertex keeps the
# body's exact four bone influences. The material clips the rounded rectangle.
func patch(hit:Dictionary)->ArrayMesh:
	var p:Vector3=hit.rest
	var n:Vector3=hit.rest_normal
	var u:Vector3=hit.right
	var v=n.cross(u).normalized()
	var size=size_for(hit.zone)
	var depth=clearance(hit.zone)
	var scale=.5*size.length()
	var vertices=PackedVector3Array()
	var normal=PackedVector3Array()
	var uvs=PackedVector2Array()
	var binding=PackedInt32Array()
	var values=PackedFloat32Array()
	var indices=PackedInt32Array()
	var table={}
	for f in _around(p,scale*1.04):
		var i=idx[f]
		var j=idx[f+1]
		var k=idx[f+2]
		var mid=(pts[i]+pts[j]+pts[k])/3.-p
		var extent=maxf(pts[i].distance_to(pts[j]),pts[i].distance_to(pts[k]))
		if mid.length()>scale*1.04+extent:continue
		if absf(mid.dot(n))>scale*.45+extent*.4:continue
		if (normals[i]+normals[j]+normals[k]).dot(n)<.36 and f!=hit.face:continue
		if absf(mid.dot(u))>size.x*.5+extent or absf(mid.dot(v))>size.y*.5+extent:continue
		for id in [i,j,k]:
			if not table.has(id):
				table[id]=vertices.size()
				var off=pts[id]-p
				var uv=Vector2(off.dot(u),-off.dot(v))/size
				var curl=smoothstep(.0,.62,uv.length())
				vertices.append(pts[id]+normals[id]*(depth+.004*curl))
				normal.append(normals[id])
				uvs.append(uv+Vector2(.5,.5))
				for w in range(4*id,4*id+4):
					binding.append(joints[w])
					values.append(weights[w])
			indices.append(table[id])
	if indices.is_empty():return null
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_NORMAL]=normal
	data[Mesh.ARRAY_TEX_UV]=uvs
	data[Mesh.ARRAY_BONES]=binding
	data[Mesh.ARRAY_WEIGHTS]=values
	data[Mesh.ARRAY_INDEX]=indices
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result
