extends SceneTree
## Rebuild after changing a body mesh. --headless --path game --script
## E:/cat/native/tools/bake_sticker_pick.gd -- --qa [cat bengal spotted_body tom]
const INDEX=preload("res://actors/pick_index.gd")
const ALLOWED=["cat","bengal","spotted_body","tom"]
const BITS=10
const LIMIT=36
var tree
var pts:PackedVector3Array
var bones:PackedInt32Array
var weights:PackedFloat32Array
var idx:PackedInt32Array
var order:PackedInt64Array
var lanes:PackedInt32Array
var leaves=0

func _initialize():
	var kinds=OS.get_cmdline_user_args()
	if not kinds.has("--qa"):
		quit(2)
		return
	kinds.remove_at(kinds.find("--qa"))
	var required=not kinds.is_empty()
	if not required:kinds=PackedStringArray(ALLOWED)
	lanes.resize(1<<BITS)
	for i in lanes.size():
		var value=0
		for k in BITS:value|=((i>>k)&1)<<(3*k)
		lanes[i]=value
	for key in kinds:
		if key not in ALLOWED:
			quit(2)
			return
		var path="res://actors/"+key+".res"
		if not ResourceLoader.exists(path) and not required:continue
		if not bake(key,path):
			quit(1)
			return
	quit()

func bake(key:String,path:String)->bool:
	var start=Time.get_ticks_msec()
	var mesh=load(path)
	if not mesh:return false
	var arrays=mesh.surface_get_arrays(0)
	pts=arrays[Mesh.ARRAY_VERTEX]
	bones=arrays[Mesh.ARRAY_BONES]
	weights=arrays[Mesh.ARRAY_WEIGHTS]
	idx=arrays[Mesh.ARRAY_INDEX]
	if idx.is_empty() or bones.size()!=4*pts.size() or weights.size()!=bones.size():return false
	tree=INDEX.new()
	tree.vertex_count=pts.size()
	tree.source_tag=key
	leaves=0
	order.resize(idx.size()/3)
	for i in order.size():
		var j=i*3
		var p=(pts[idx[j]]+pts[idx[j+1]]+pts[idx[j+2]])*(256./3.)+Vector3(128.,0.,634.)
		var cell=lanes[clampi(int(p.x),0,1023)] | (lanes[clampi(int(p.y),0,1023)]<<1) | (lanes[clampi(int(p.z),0,1023)]<<2)
		order[i]=(cell<<32)|j
	order.sort()
	tree.faces.resize(order.size())
	for i in order.size():tree.faces[i]=order[i]&0xffffffff
	# Child node indices are stored as a single contiguous half-open range.
	_allocate()
	_build(0,0,order.size(),BITS-1)
	tree.support.append(tree.joints.size())
	assert(tree.centroid.size()+1==tree.support.size())
	var dest="res://actors/"+key+"_pick.res"
	var result=ResourceSaver.save(tree,dest,ResourceSaver.FLAG_COMPRESS)
	print("Pick ",key," faces ",tree.faces.size()," octants ",tree.radius.size()," leaf ",leaves," joint refs ",tree.joints.size()," time ",Time.get_ticks_msec()-start," ms result ",result)
	return result==OK

func _allocate():
	tree.centroid.append(Vector3.ZERO)
	tree.radius.append(0.)
	tree.begin.append(0)
	tree.end.append(0)
	tree.support.append(0)

func _build(node:int,first:int,last:int,level:int)->Array:
	var lo=Vector3.INF
	var hi=-lo
	var minima={}
	if level<0 or last-first<=LIMIT:
		leaves+=1
		tree.begin[node]=~first
		tree.end[node]=last
		for k in range(first,last):
			var f=tree.faces[k]
			for corner in range(f,f+3):
				var i=idx[corner]
				var p=pts[i]
				lo=lo.min(p)
				hi=hi.max(p)
				var off=i*4
				if corner!=f or k!=first:
					for b in minima:
						if minima[b]<=0.:continue
						var v=0.
						for r in range(off,off+4):
							if bones[r]==b and weights[r]>0.:
								v=weights[r]
								break
						minima[b]=minf(minima[b],v)
				for r in range(off,off+4):
					if weights[r]>0. and not minima.has(bones[r]):
						minima[bones[r]]=weights[r] if k==first and corner==f else 0.
	else:
		var shift=32+3*level
		var cuts=[first]
		var group=order[first]>>shift
		var cursor=first+1
		while cursor<last:
			var code=order[cursor]>>shift
			if code!=group:
				cuts.append(cursor)
				group=code
			cursor+=1
		if cuts.size()==1:return _build(node,first,last,level-1)
		tree.begin[node]=tree.begin.size()
		for _i in cuts.size():_allocate()
		tree.end[node]=tree.begin.size()
		cuts.append(last)
		for j in range(cuts.size()-1):
			var child=_build(tree.begin[node]+j,cuts[j],cuts[j+1],level-1)
			lo=lo.min(child[0])
			hi=hi.max(child[1])
			if j==0:
				minima=child[2]
			else:
				for b in minima:minima[b]=minf(minima[b],child[2].get(b,0.))
				for b in child[2]:
					if not minima.has(b):minima[b]=0.
	var center=(lo+hi)*.5
	tree.centroid[node]=center
	tree.radius[node]=lo.distance_to(hi)*.5+.00022
	# Node support spans are written in postorder. Store the length beside
	# the start, packed into the low six bits (a body has 36 bones).
	tree.support[node]=(tree.joints.size()<<6)|minima.size()
	for b in minima:
		tree.joints.append(b)
		tree.common.append(minima[b])
	return [lo,hi,minima]
