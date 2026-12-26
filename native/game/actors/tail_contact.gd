extends RefCounted
## Kinematic fixed-length tail chain in world space. Cache nearby prop frames once.
## Shapes match the actual lathed bowl, bolstered mat, open entry and folded carton.
const LINK:=.101
const TRAY:=1
const DISH:=2
const MAT:=3
const CARTON:=4
const PERCH:=5
var perch_half:=Vector3.ZERO
var transforms:Array[Transform3D]=[]
var frames:Array[Transform3D]=[]
var kinds:Array[int]=[]
var joints:=PackedVector3Array()
var body:Transform3D
var inverse:Transform3D
var previous:=Vector3.ZERO
var _cone:=PackedVector3Array()
var _narrow_slot:=false
var _slot_corner:=Vector3.ZERO

func _init():
	# Fixed directions offer a deterministic escape if a link would go straight
	# through both sides of a thin wall, or is pinned against the ground.
	for i in 112:
		var y=1.-(i+.5)/56.
		var xz=sqrt(1.-y*y)
		_cone.append(Vector3(cos(2.39996*i)*xz,y,sin(2.39996*i)*xz))

func begin(cat,root:Vector3):
	body=cat.global_transform
	inverse=body.affine_inverse()
	var base=body*root
	joints.clear()
	joints.append(base)
	previous=Vector3.ZERO
	transforms.clear()
	frames.clear()
	kinds.clear()
	_narrow_slot=false
	if cat.perch_center.y>.0 and base.distance_squared_to(cat.perch_center)<9.:
		perch_half=cat.perch_size*.5
		var perch=Transform3D(Basis.IDENTITY,cat.perch_center-Vector3.UP*perch_half.y)
		transforms.append(perch)
		frames.append(perch.affine_inverse())
		kinds.append(PERCH)
	for name in ["food","water","litter","bed","box"]:
		var obj=cat.room_items.get(name)
		if not is_instance_valid(obj):continue
		var t:Transform3D=obj.global_transform
		var dist=base.distance_squared_to(t.origin)
		var kind=DISH
		if name=="litter":kind=TRAY
		if name=="bed":kind=MAT
		if name=="box":kind=CARTON
		if dist>(4.1 if kind==DISH else 7.7):continue
		if kind==CARTON and PERCH in kinds:
			# The joint cannot fit through the narrow slot between the
			# carton side and window seat. Treat it as one front surface.
			_slot_corner=cat.perch_center+Vector3(perch_half.x,0.,perch_half.z)
			var panel=t*Vector3(-.757,.4,.637)
			var gap=panel.x-_slot_corner.x
			_narrow_slot=gap>.0 and gap<.119 and panel.z>_slot_corner.z
		transforms.append(t)
		frames.append(t.affine_inverse())
		kinds.append(kind)

func _slab(q:Vector3,half:Vector3,r:float)->Vector3:
	var edge=q.clamp(-half,half)
	var sep=q-edge
	var ds=sep.length_squared()
	if ds>r*r:return Vector3.ZERO
	if ds>.000001:return sep*(r/sqrt(ds)-1.)
	var gap=half-q.abs()
	var axis=gap.min_axis_index()
	var push=Vector3.ZERO
	push[axis]=(gap[axis]+r)*(1. if q[axis]>=0 else -1.)
	return push

func _carton(p:Vector3,r:float)->Vector3:
	if p.y>1.09 or absf(p.x)>1. or absf(p.z)>.89:return Vector3.ZERO
	var sx=1. if p.x>=0. else -1.
	var v=p
	if absf(p.x)<.875 and absf(p.z)<.756:v.y=maxf(v.y,.022+r)
	if absf(p.x)<.702 and p.z>.392 and p.z<.89:
		var step=smoothstep(.392,.56,p.z)*(1.-smoothstep(.78,.89,p.z))
		v.y=maxf(v.y,.024+.03*step+r)
	# Round the inner base of the rear panel so the tail can slide along it.
	if p.z<-.386 and p.z>-.624 and absf(p.x)<.73:
		v.y=maxf(v.y,.022+r+.032*smoothstep(.386,.542,-p.z))
	# The panel has a 1.04-wide cut-out and outward-sloping upper flaps.
	v+=_slab(v-Vector3(0,.397,-.638),Vector3(.752,.4,.015),r)
	v+=_slab(v-Vector3(.632*sx,.4,.638),Vector3(.12,.405,.018),r)
	v+=_slab(v-Vector3(.744*sx,.4,0),Vector3(.014,.406,.652),r)
	if v.y>.704 and absf(v.x)>.634:
		var rot=Basis(Vector3.BACK,-sx*(.67 if sx>0 else .38))
		var local=rot.transposed()*(v-Vector3(sx*.744,.799,0))
		v+=rot*_slab(local-Vector3(0,.112,0),Vector3(.009,.115,.634),r)
	return v-p

func _prop(p:Vector3,index:int,r:float)->Vector3:
	var local=frames[index]*p
	var delta=Vector3.ZERO
	match kinds[index]:
		DISH:
			if local.y>.17+r:return p
			var dist=sqrt(local.x*local.x+local.z*local.z)
			var across=.329+r-dist
			var up=.164+r-local.y
			if across<=0.:return p
			delta=Vector3.UP*up if up<across else Vector3(local.x,0,local.z).normalized()*across
		TRAY:
			if local.y>.26+r:return p
			# The step-through is also handled as a solid ball-safe lip.
			delta=_slab(local-Vector3(0,.125,0),Vector3(.652,.125,.786),r)
		MAT:
			if local.y>.287+r:return p
			var rho=pow(pow(absf(local.x),2.63)+pow(absf(local.z/.889),2.63),1./2.63)
			if rho>.905+r:return p
			var height=.148+.132*smoothstep(.628-r,.77-r,rho)
			var up=height+r-local.y
			if up<=0.:return p
			var across=.91+r-rho
			if across<up and rho>.84:
				delta=Vector3(local.x,0.,local.z)*across/maxf(rho,.001)
			else:delta.y=up
		CARTON:delta=_carton(local,r)
		PERCH:
			# The floor closes the underside of the cabinet. A tail cannot
			# escape a lateral collision by passing underneath the plinth.
			delta=_slab(local+Vector3.UP,perch_half+Vector3.UP,r+.006)
	return p+transforms[index].basis*delta

func _free(pt:Vector3,r:float)->Vector3:
	pt.y=maxf(r,pt.y)
	if _narrow_slot:
		var rel=pt-_slot_corner
		if rel.y<-.14 and rel.z>-.39 and rel.x>-.32 and rel.x<.102:
			pt.z=maxf(pt.z,_slot_corner.z+r+.069)
	for j in kinds.size():pt=_prop(pt,j,r)
	pt.y=maxf(r,pt.y)
	pt.z=maxf(-4.57+r,pt.z)
	return pt

func _limit(tangent:Vector3,base:Vector3,limit:float)->Vector3:
	var dot=tangent.dot(base)
	if base==Vector3.ZERO or dot>cos(limit):return tangent
	var axis=tangent.slide(base)
	if axis.length_squared()<.0001:axis=Vector3.RIGHT.slide(base)
	if axis.length_squared()<.0001:axis=Vector3.UP.slide(base)
	return base*cos(limit)+axis.normalized()*sin(limit)

func resolve(local:Vector3,target:Vector3,u:float)->Vector3:
	var start=body*local
	var dir=body.basis*(target-local).normalized()
	dir=_limit(dir.normalized(),previous,.68)
	var r=.091-.032*u
	# Probe ahead before reaching the prop. Avoid hard 180-degree flips
	# when the unconstrained tail would have crossed both faces of a wall.
	var forecast=start+dir*.153
	var dodge=_free(forecast,r+.014)-forecast
	if dodge.length_squared()>.000001 and dodge.dot(dir)<0.:
		var slide=dir+dodge*5.6
		if slide.length_squared()>.001:dir=_limit(slide.normalized(),previous,.82)
	var endpoint=start+dir*LINK
	for pass_id in 4:
		var correction=_free(endpoint,r)-endpoint
		if correction.length_squared()<.0000006:break
		var normal=correction.normalized()
		var travel=clampf(dir.dot(normal)+correction.length()/LINK,-.998,.998)
		var side=dir.slide(normal)
		if side.length_squared()<.001:side=previous.slide(normal)
		if side.length_squared()<.001:side=Vector3.UP.slide(normal)
		if side.length_squared()<.001:side=Vector3.RIGHT.slide(normal)
		dir=normal*travel+side.normalized()*sqrt(1.-travel*travel)
		dir=_limit(dir,previous,1.04)
		endpoint=start+dir*LINK
	if endpoint.y<r:
		var sy=clampf((r-start.y)/LINK,-.999,.999)
		var flat=dir.slide(Vector3.UP)
		if flat.length_squared()<.001:flat=Vector3.RIGHT
		dir=flat.normalized()*sqrt(1.-sy*sy)+Vector3.UP*sy
		endpoint=start+dir*LINK
	# Verify the whole capsule, not just the end joint. Corners sometimes
	# require a different contact plane than the one at the tip.
	var clear=r-.003
	if _free(endpoint,clear).distance_squared_to(endpoint)>.000002 or _free(start.lerp(endpoint,.5),clear).distance_squared_to(start.lerp(endpoint,.5))>.000002 or previous.dot(dir)<.38 and previous!=Vector3.ZERO:
		var best=-100.
		var best_dir=dir
		for ray in _cone:
			var dp=previous.dot(ray)
			if previous!=Vector3.ZERO and dp<.40:continue
			var score=ray.dot(dir)+.89*dp
			if score<=best:continue
			var dest=start+ray*LINK
			var mid=start.lerp(dest,.5)
			score-=76.*(_free(dest,r).distance_to(dest)+_free(mid,clear).distance_to(mid))
			if score>best:
				best=score
				best_dir=ray
		dir=best_dir
		endpoint=start+dir*LINK
	previous=dir
	joints.append(endpoint)
	return inverse*endpoint
