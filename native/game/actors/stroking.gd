extends RefCounted
## A stroke is a sequence of contacts in the bind pose. Moving the camera or
## leaning into a motionless hand must not count as repeated pet commands.
signal discovered(key:String)
const HEAD=["head","ear","nose","cheek","neck","chest"]
const PAW=["forepaw","foreleg"]
const SPINE=["back","flank","rump"]
const RUBS={
	"cheek":"把脸颊蹭过来","neck":"抬起下巴","chest":"把脖子伸长",
	"ear":"耳朵转了一下","head":"低头蹭手","nose":"凑过来闻闻",
	"back":"顺着背毛","flank":"侧身靠过来","rump":"尾根翘起来",
	"tail":"尾巴扫过手心","belly":"肚皮有点痒","forepaw":"缩了缩前爪",
	"foreleg":"把爪子收回来","hindleg":"回头找你的手","hindpaw":"后脚动了一下"
}
var captured=false
var started=false
var pointer=Vector2.ZERO
var first=Vector2.ZERO
var hit={}
var zone=""
var elapsed=0.
var step_time=0.
var absent=0.
var passed=0.
var stroke=0.
var purr=0.
var pressure=0.
var cheek=0.
var chin=0.
var crown=0.
var haunch=0.
var spine=0.
var tail=0.
var ear=0.
var paw=0.
var turn=0.
var tickle=0.
var area=Vector3.ZERO
var previous=Vector3.ZERO
var _depth=0.
var _on_head=false
var _old_mouse=Vector2.ZERO
var _spite=0.
var _settled=0.
var _chirred=false
var _visited={}
var _target=Vector3.ZERO
var _persistent=Vector4.ZERO
var _hair_dir=Vector3.ZERO
var _against=0.
var _press=Vector4.ZERO
var _comb=Vector4.ZERO
var _track=Vector4.ZERO
var _wake=Vector4.ZERO
var _next_mark=0.
var _want=Vector4.ZERO
var _last_zone=""
var _cooldown=-1.
var gaze=Vector2.ZERO
var attention=0.
var _interest=0.
var _hand=Vector2.ZERO
var _weight=0.

# A silent hand moving near the face briefly draws attention. The eyes
# lead the skull and disengage naturally if the player stops moving.
func approach(life,cam,p:Vector2):
	if captured or life.action not in ["sit","idle","alert","notice"] or life.paper.active:return
	var cat=life.cat
	var head:Vector3=cat.skull.global_position
	if cam.is_position_behind(head):return
	var delta=p-cam.unproject_position(head)
	var extent=cam.unproject_position(head+cam.global_basis.x*.63).distance_to(cam.unproject_position(head))
	if extent<10. or delta.length()>extent*1.65:return
	var front=cat.global_basis.z.dot((cam.global_position-head).normalized())
	if front<-.08:return
	_hand=Vector2(delta.x,-delta.y)/maxf(extent,.01)
	_hand=_hand.limit_length(1.)
	_weight=smoothstep(-.08,.39,front)*(1.-smoothstep(.97,1.65,delta.length()/extent))
	_interest=1.04

func _part(info:Dictionary)->String:
	# A hand can distinguish the chin and whisker pads within one broad
	# adhesive patch. Keep the paper classifier independent of this.
	var p:Vector3=info.rest
	if info.zone in ["nose","cheek","neck"]:
		if p.y<1.071 and absf(p.x)<.144:return "neck"
		if absf(p.x)>.058 and p.y>1.071:return "cheek"
	return info.zone

func press(life,cam,p:Vector2)->bool:
	if captured or life.in_perch_sequence() or life.paper.active or life.cat.sticker!="" or life.lure.active:return false
	if life.action in ["jump_up","jump_down","hiss","box"] or life.paths.inside_box(life._here()):return false
	hit=life.cat.note.pick(cam,p)
	if hit.is_empty():return false
	first=p
	pointer=p
	_old_mouse=p
	captured=true
	started=false
	step_time=0.
	elapsed=0.
	passed=0.
	stroke=0.
	_hair_dir=Vector3.ZERO
	absent=0.
	zone=_part(hit)
	_last_zone=""
	_chirred=false
	_settled=0.
	_spite=0.
	_against=0.
	previous=hit.rest
	area=hit.rest
	_target=hit.rest
	_track=Vector4.ZERO
	_wake=Vector4.ZERO
	_next_mark=0.
	_visited.clear()
	return true

func move_pointer(p:Vector2):
	pointer=p

func finish(life,allow_tap:bool):
	if not captured:return
	captured=false
	if allow_tap and not started:
		life.command("pet")
	elif started and life.action=="lean":
		life.until=minf(life.until,life.age+1.05)
		if allow_tap and zone in PAW and elapsed>=.30 and life.state.fun:
			var paw_side=hit.get("side",1)
			life.command("groom")
			life.cat.side=paw_side
			_discover(life,"wash_fingers")
		elif allow_tap and _against>.22 and elapsed>.5 and life.state.fun:
			life.command("notice")
			_discover(life,"wrong_way")
	started=false
	hit={}
	_want=Vector4.ZERO
	_persistent=Vector4.ZERO
	_spite=0.
	_against=0.
	_depth=0.
	_on_head=false

func _discover(life,key:String):
	if _visited.has(key):return
	_visited[key]=true
	life._record(key)
	discovered.emit(key)

func _start(life):
	started=true
	life.command("pet")
	if life.action!="lean":
		finish(life,false)
		return
	# Preserve the camera-facing and the target surface, including side views.
	life.facing=life.cat.rotation.y

func _contact(life,info,dt):
	if info.is_empty():
		absent+=dt
		_old_mouse=pointer
		if absent>.19:_depth=0.
		if absent>.53:finish(life,false)
		return
	var r:Vector3=info.rest
	var delta=r-previous
	var cursor=pointer.distance_to(_old_mouse)
	_old_mouse=pointer
	previous=r
	var moved=cursor>.48 and absent<.09 and delta.length()<.29
	absent=0.
	hit=info
	zone=_part(hit)
	var side:float=clampf(r.x/.109,-1.,1.)
	if zone!=_last_zone:
		_last_zone=zone
		life.title=RUBS.get(zone,"蹭蹭你的手")
		_settled=0.
	if moved:
		var dist=minf(delta.length(),dt*3.55)
		passed+=dist
		stroke=minf(dist/maxf(dt,.005)*.62,1.)
		_hair_dir=_hair_dir.lerp(delta.normalized(),.61)
		if zone in SPINE:
			if delta.z>.0:_against+=minf(delta.z,dist)
			else:_against=maxf(0.,_against+.78*delta.z)
		if zone in ["belly","tail","hindleg","hindpaw","nose"]:_spite+=dist*.72
		if cursor/maxf(dt,.008)>1320.:_spite+=dist
		if _against>.25:_spite+=dist*.51
	else:
		stroke*=exp(-dt*6.)
		_hair_dir*=exp(-dt*4.)
	_spite=maxf(0.,_spite-.055*dt)
	var sensitivity=[.95,.73,1.2][life.state.trait]
	if life.cat.active_style==8:sensitivity*=.71
	if _spite>sensitivity and life.elapsed-life.last_hiss>7. and life.state.fun:
		_discover(life,"enough")
		finish(life,false)
		life.command("hiss")
		return
	if _against>.265:_discover(life,"wrong_way")
	_settled+=dt
	if zone in ["neck","chest"] and _settled>.295:_discover(life,"scratch_chin")
	if zone in SPINE and passed>.43 and _against<.1:_discover(life,"smooth_coat")
	_on_head=zone in HEAD
	_target=r
	_depth=clampf(.72+.25*stroke+.075*sin(12.*elapsed),0.,1.)
	var is_chin=zone in ["neck","chest"]
	var face=zone in ["head","nose","cheek","ear"]
	_want=Vector4(side if _on_head else side*.31,1. if is_chin else 0.,1. if face else 0.,1. if zone in ["rump","tail"] else 0.)
	_persistent=Vector4(1. if zone in SPINE else 0.,1. if zone in ["tail","rump","hindleg"] else 0.,side if zone=="ear" else 0.,side if not _on_head else 0.)
	# Scratch in place or rub gently. A single sustained stroke earns one
	# response, no matter how many input events a mouse driver emits.
	if not _chirred and elapsed>.78 and (passed>.095 or _settled>.77) and _spite<.35 and zone not in ["belly","tail","nose"]:
		_chirred=true
		_discover(life,"purr")
		if life.elapsed>_cooldown:
			life._familiar(.6)
			_cooldown=life.elapsed+7.

func tick(life,cam,dt:float):
	_interest=maxf(0.,_interest-dt)
	if captured or life.action not in ["sit","idle","alert","notice"]:_interest=0.
	var curiosity=_weight*smoothstep(.0,.58,_interest)
	attention=lerpf(attention,curiosity,1.-exp(-dt*7.3))
	gaze=gaze.lerp(_hand*curiosity,1.-exp(-dt*22.))
	if captured:
		elapsed+=dt
		if not started and (elapsed>=.145 or pointer.distance_to(first)>4.):_start(life)
		if started:
			if life.action!="lean":
				finish(life,false)
			else:
				step_time+=dt
				if step_time>=.0155:
					# Keep following the same material point under a still
					# hand even as the raised muzzle moves across its ray.
					var contact=hit if absent<=0. and pointer.distance_squared_to(_old_mouse)<.24 else life.cat.note.pick(cam,pointer)
					_contact(life,contact,step_time)
					step_time=0.
				if captured and absent<.22:life.until=life.age+1.18
	var k=1.-exp(-dt*(17. if started else 8.))
	var force=_depth if started else 0.
	pressure=lerpf(pressure,force,k)
	cheek=lerpf(cheek,_want.x*force,k)
	chin=lerpf(chin,_want.y*force,k)
	crown=lerpf(crown,_want.z*force,k)
	haunch=lerpf(haunch,_want.w*force,k)
	spine=lerpf(spine,_persistent.x*force,k)
	tail=lerpf(tail,_persistent.y*force,k)
	ear=lerpf(ear,_persistent.z*force,k)
	var tuck=0.
	if started and zone in PAW:
		var flinch=1.-smoothstep(.19,.62,_settled)
		tuck=hit.get("side",1)*force*(.43+.57*flinch)
	paw=lerpf(paw,tuck,k)
	turn=lerpf(turn,_persistent.w*force,k)
	tickle=lerpf(tickle,minf(.91,_spite)*force,k)
	var gain=0.
	if _chirred and started and absent<.23 and _spite<.46:
		gain=clampf(.64+.26*stroke+.16*pressure-.21*_spite,0.,1.)
	purr=lerpf(purr,gain,1.-exp(-dt*(3.8 if gain>0. else 5.7)))
	if pressure<.0001 and not captured and _press.w<=.0001 and _track.w<=0. and _wake.w<=0.:return
	area=area.lerp(_target,1.-exp(-dt*40.))
	var strength=pressure if pressure>.0001 else 0.
	_press=Vector4(area.x,area.y,area.z,strength)
	_comb=Vector4(_hair_dir.x,_hair_dir.y,_hair_dir.z,clampf(_against*2.4,0.,1.))
	_track.w=maxf(0.,_track.w-dt*1.88)
	_wake.w=maxf(0.,_wake.w-dt*1.88)
	_next_mark-=dt
	if started and stroke>.065 and _next_mark<=0. and pressure>.17:
		_wake=_track
		_track=_press
		_next_mark=.102
	for m in life.cat.mats:
		m.set_shader_parameter("brush",_press)
		m.set_shader_parameter("comb",_comb)
		m.set_shader_parameter("trail_a",_track)
		m.set_shader_parameter("trail_b",_wake)
