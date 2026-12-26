extends RefCounted
## A visit to one solid perch. The flight owns root motion until all paws
## can support the next pose. Commands change intent, never the arc in flight.

const MODES := ["jump_up", "bird_watch", "perch_turn", "jump_down"]
const UP_PREP := .32
const UP_CONTACT := .83
const UP_END := 1.20
const DOWN_PREP := .23
const DOWN_CONTACT := .74
const DOWN_END := 1.12
const GRAVITY := 39.24 # 4 game units per metre
const TURN_DURATION := 1.19

var active := false
var available := false
var floor_point := Vector3.ZERO
var shelf_point := Vector3.ZERO
var center := Vector3.ZERO
var dimensions := Vector3.ZERO
var heading_up := 0.
var heading_down := 0.
var arc_start := Vector3.ZERO
var arc_end := Vector3.ZERO
var turn_origin := 0.
var turn_angle := 0.
var grounded := true
var pending := ""
var pending_at := Vector3.ZERO
var last_seen := -100.
var last_chatter := -100.
var lost_sight := false
var last_visit := -180.
var visit_clock := 0.
var heard_at := -100.
var sight := Vector3.ZERO
var last_sight := Vector3.ZERO
var has_seen_bird := false
var search_until := -1.

func setup(life):
	var post = life.props.get("perch")
	if not is_instance_valid(post):
		return
	center = post.global_position
	dimensions = post.get_meta("size",Vector3(1.90,1.10,1.88))
	if not center.is_finite() or not dimensions.is_finite():return
	if center.y<.42 or center.y>1.42 or minf(dimensions.x,dimensions.z)<1.55:return
	# Keep all four feet inside the top during the pivot. The open side is +Z.
	shelf_point=center+Vector3(-.09,0,.12)
	var primary:=Vector2(center.x-.29,center.z+dimensions.z*.5+1.54)
	for shift in [0.,-.07,-.14,.07,-.21,.14]:
		var spot:=primary+Vector2(shift,0)
		if not life.paths.is_clear(spot,.326):continue
		if not life.paths.clear_line(spot,spot+Vector2(0,.58),.31):continue
		floor_point=Vector3(spot.x,0.,spot.y)
		available=true
		break
	if not available:return
	heading_up = _bearing(shelf_point-floor_point)
	heading_down = _bearing(floor_point-shelf_point)
	life.cat.perch_center=center
	life.cat.perch_size=dimensions
	var bird=life.props.get("bird")
	if is_instance_valid(bird) and bird.has_signal("chirp") and not bird.is_connected("chirp",_heard):
		bird.connect("chirp",_heard)

func _heard():
	heard_at=visit_clock

func notice(life) -> float:
	# A bird behind the cat is only noticed if it was actually heard.
	var heard:=1.-smoothstep(2.,13.,life.elapsed-heard_at)
	var bird=life.props.get("bird")
	if is_instance_valid(bird) and bird.is_visible_in_tree():
		var delta:Vector3=bird.global_position-life.cat.skull.global_position
		var front:Vector3=life.cat.skull.global_basis.z
		if delta.length_squared()<84. and front.dot(delta.normalized())>.05:
			return 1.
	return heard*.81

func _bearing(v:Vector3) -> float:
	return atan2(v.x,v.z)

func _daylight(hour:float) -> float:
	return smoothstep(5.56,7.95,hour)*(1.-smoothstep(16.3,19.06,hour))

func appeal(life) -> float:
	if not available:return -1.
	var state:Dictionary=life.state
	var daylight:=_daylight(state.hour)
	var rest:float=life.elapsed-last_visit
	if daylight<.035 or rest<105.:return -1.
	var interest:float=[.137,-.068,.019][state.trait]
	var confidence:float=life._place_score(2)
	var rain:=.191 if state.get("rain",false) else 0.
	var energy:=clampf(1.-float(state.sleep)*.0075,.25,1.)
	var score:=.13+(.29*daylight+interest+.18*confidence-rain+.32*notice(life))*energy
	return score*smoothstep(105.,164.,rest)

func approach(life):
	if not available:
		# Old standalone rooms have no perch and keep their original window stop.
		life.command("watch")
		return
	pending=""
	life._travel("jump_up",Vector2(floor_point.x,floor_point.z),heading_up,"抬头看看窗边，找好起跳的位置。")

func board(life):
	if not available or life.cat.global_position.distance_to(floor_point)>.052:
		life._switch("notice",1.91,"还没找到稳当的落脚点。")
		return
	active=true
	last_visit=life.elapsed
	has_seen_bird=false
	lost_sight=false
	last_seen=-100.
	last_chatter=-100.
	sight=center+Vector3(.44,1.30,-2.2)
	last_sight=sight
	_start_jump(life,true)
	life.cue.emit("invite_bird")

func _start_jump(life,up:bool):
	arc_start=life.cat.global_position
	arc_end=shelf_point if up else floor_point
	life.cat.jump_start_global=arc_start
	life.cat.jump_goal_global=arc_end
	life.facing=_bearing(arc_end-arc_start)
	life.speed=0.
	grounded=true
	life._switch("jump_up" if up else "jump_down",UP_END if up else DOWN_END,
		"后腿收紧，前爪向窗台伸去。" if up else "探身看好落点，前爪先去接地。")

func defer_command(life,key:String,at:Vector3):
	# The newest intent wins. Repeating "window" asks to come back down.
	pending="leave" if key=="window" else key
	pending_at=at
	if life.action=="bird_watch":
		_begin_turn(life)

func defer_lure(life,at:Vector3):
	if not at.is_finite():return
	pending="lure"
	pending_at=at
	if life.action=="bird_watch":
		_begin_turn(life)

func release_lure():
	if pending=="lure":
		pending=""

func _begin_turn(life):
	if life.action=="perch_turn" or life.action=="jump_down":return
	if life.action=="bird_watch":life._record("bird_watch")
	turn_origin=life.cat.rotation.y
	# The turn towards the interior of the room stays clear of the curtain.
	turn_angle=fposmod(heading_down-turn_origin,TAU)-TAU
	life._switch("perch_turn",TURN_DURATION,"收回目光，挪动爪子转向房间。")

func _after_landing(life):
	active=false
	grounded=true
	life.facing=life.cat.rotation.y
	var key:=pending
	var target:=pending_at
	pending=""
	life._switch("idle",2.35,"四只脚都站稳了。")
	if key=="lure":
		life.lure_at(target)
	elif not key.is_empty() and key!="leave":
		life.command(key,target)

func _flight(life,up:bool):
	var prep:=UP_PREP if up else DOWN_PREP
	var contact:=UP_CONTACT if up else DOWN_CONTACT
	var time:float=life.age
	var duration:=contact-prep
	var u:=clampf((time-prep)/duration,0.,1.)
	var p:=arc_start.lerp(arc_end,u)
	p.y+=.5*GRAVITY*duration*duration*u*(1.-u)
	life.cat.global_position=p
	life.cat.rotation.y=lerp_angle(life.cat.rotation.y,life.facing,smoothstep(0.,prep,time))
	grounded=time<=prep or time>=contact
	if time>=contact and not life.completed:
		life.completed=true
		life.cue.emit("land")
		life.state.sleep=minf(100.,life.state.sleep+(2.8 if up else 1.4))
		life._record("jump_up" if up else "jump_down")
	if time<(UP_END if up else DOWN_END):return
	life.cat.global_position=arc_end
	if not up:
		_after_landing(life)
	elif not pending.is_empty():
		_begin_turn(life)
	else:
		var day:=_daylight(float(life.state.hour))
		var seconds:=lerpf(6.,13.,day)+(1.9 if life.state.trait==0 else 0.)
		var caption:="听雨看窗外" if life.state.get("rain",false) else "望向窗外"
		life._switch("bird_watch",seconds,"窗台上视野很好，远处有树影晃动。",caption)
		life._remember(2)

func _track(life,dt:float) -> float:
	var bird=life.props.get("bird")
	var seen:=false
	var now:float=life.elapsed
	# Do not track the invisible bird through the wall after it leaves.
	if is_instance_valid(bird) and bird.is_visible_in_tree():
		var point:Vector3=bird.global_position
		if point.is_finite() and point.z<center.z-.42 and point.distance_to(center)<8.6:
			seen=true
			lost_sight=false
			if not has_seen_bird:
				has_seen_bird=true
				life._log("窗外有只小鸟，耳朵和眼睛都跟了过去。")
			last_seen=now
			last_sight=point
			search_until=now+1.35
			life.title="盯着枝头的小鸟"
			if life.age>.91 and now-last_chatter>6.2 and sight.distance_to(point)<.29:
				last_chatter=now
				life.cue.emit("chirrup")
				life._record("chirrup")
	var goal:=last_sight
	if not seen:
		if has_seen_bird and now<search_until:
			life.title="追着消失的方向"
			goal.x+=.19*sin((now-last_seen)*4.6)
		else:
			goal=center+Vector3(.31+1.04*sin(life.age*.85),1.46+.23*cos(life.age*.68),-2.14)
			life.title="听窗外的雨" if life.state.get("rain",false) else "看树影摇晃"
			if has_seen_bird and not lost_sight:
				lost_sight=true
				life._log("树枝上空了，还是多看了一会儿。")
	sight=sight.lerp(goal,1.-exp(-dt*(9.4 if seen else 4.1)))
	var v:Vector3=life.cat.to_local(sight)
	life.cat.bird_local=v
	return clampf(atan2(v.x,maxf(.28,v.z)),-.79,.79)

func tick(life,dt:float):
	life.speed=0.
	var look:=0.
	match life.action:
		"jump_up":_flight(life,true)
		"jump_down":_flight(life,false)
		"bird_watch":
			look=_track(life,dt)
			if life.age>=life.until:_begin_turn(life)
		"perch_turn":
			life.cat.rotation.y=turn_origin+turn_angle*smoothstep(.035,TURN_DURATION-.065,life.age)
			if life.age>=TURN_DURATION:_start_jump(life,false)
	if active:
		life.cat.pose(life.action,life.age,0.,look,dt)
