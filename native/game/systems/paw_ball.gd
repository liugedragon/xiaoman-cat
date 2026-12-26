extends RefCounted
## Passive glances off a planted or swinging paw. The explicit hunting
## action owns its own impact and a mouse-held ball is never displaced.
const PIVOT_TO_PAD:=Vector3(0.,-.004,.075)
const PAW_RADIUS:=.080
const PAW_HALF_HEIGHT:=.056
const MODES:=["walk","crawl","jump_up","jump_down"]
var last_sound:=-10.
var last_sample:=-10.
var previous:=PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO])
var centers:=PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
var contacts:=PackedFloat32Array([0.,0.,0.,0.])
var velocities:=PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])

func _free(point:Vector2)->bool:
	for k in 4:
		if contacts[k]>0. and point.distance_squared_to(centers[k])<contacts[k]*contacts[k]:
			return false
	return true

func _separate(life, focus:int, normal:Vector2, before:Vector2) -> Vector2:
	# Start with the minimum correction. If that direction is obstructed,
	# try both sides, avoiding a ping-pong between two adjacent paws.
	var minimum:=contacts[focus]+.002
	var pos:=centers[focus]+normal*minimum
	if _free(pos) and life.paths.is_clear(pos,.137):return pos
	var best:=INF
	var result:=before
	for k in 24:
		var theta:float=(k/2+1)*(1. if k%2==0 else -1.)*TAU/24.
		var test:=centers[focus]+normal.rotated(theta)*minimum
		if not _free(test) or not life.paths.is_clear(test,.137):continue
		var cost:=before.distance_squared_to(test)
		if cost<best:
			best=cost
			result=test
	return result

func resolve(life,dt:float):
	if life.dragging_ball or life.lure.active or life.action not in MODES or life.destination=="pounce":
		last_sample=-10.
		return
	var ball:Node3D=life.props.ball
	var pos:Vector3=ball.global_position
	if life.cat.global_position.distance_squared_to(pos)>2.02:
		last_sample=-10.
		return
	var before:=Vector2(pos.x,pos.z)
	var has_history:bool=life.elapsed-last_sample<=dt+.0005
	var deepest:=.00001
	var index:=-1
	for i in 4:
		var pivot:Vector3=life.cat.front_paws[i] if i<2 else life.cat.hind_paws[i-2]
		var center:Vector3=life.cat.to_global(pivot+PIVOT_TO_PAD)
		centers[i]=Vector2(center.x,center.z)
		velocities[i]=Vector2.ZERO
		if has_history:
			var step:Vector3=center-previous[i]
			velocities[i]=(Vector2(step.x,step.z)/maxf(dt,.0001)).limit_length(3.2)
		previous[i]=center
		var height:float=(pos.y-center.y)/(life.ball_y+PAW_HALF_HEIGHT)
		contacts[i]=(life.ball_y+PAW_RADIUS)*sqrt(maxf(0.,1.-height*height))
		var overlap:=contacts[i]-before.distance_to(centers[i])
		if overlap>deepest:
			deepest=overlap
			index=i
	last_sample=life.elapsed
	if index<0:return
	var normal:Vector2=(before-centers[index]).normalized()
	if normal.length_squared()<.1:normal=life._direction(life.cat.rotation.y)
	var point:=_separate(life,index,normal,before)
	if point.distance_squared_to(before)<.00000001:return
	var push:=(point-before).normalized()
	ball.global_position=Vector3(point.x,pos.y,point.y)
	var closing:float=(velocities[index]-life.ball_speed).dot(push)
	var impact:=clampf(1.15*closing+.08,.08,2.9)
	if closing>=-.04:
		life.ball_speed=(life.ball_speed+push*impact).limit_length(5.4)
	if life.elapsed-last_sound>.48 and (impact>.32 or deepest>.006):
		last_sound=life.elapsed
		life._record("brush_ball")
		life.cue.emit("ball")
