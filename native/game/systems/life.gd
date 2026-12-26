extends Node
## The cat decides on a goal, takes a physical route and responds to contact
## events. "eye candy" is never a positive term in the decision score.

signal message(text: String)
signal cue(sound: String)
signal changed(action: String)

const Memory = preload("res://systems/memory.gd")
const Paths = preload("res://systems/paths.gd")
const LABELS := {
	"sit":"坐在窗边", "idle":"歇一会儿", "alert":"转过来看你", "walk":"慢慢巡视",
	"notice":"听到动静", "watch":"看树影", "lean":"蹭蹭你的手", "hiss":"想静一静",
	"stalk":"盯住毛线球", "pounce":"伸爪扑球", "eat":"小口吃饭", "drink":"喝几口水",
	"smell":"凑近嗅一嗅", "scoop":"试着捞瓶盖", "wet":"舔干湿爪", "dig":"拨弄猫砂",
	"inspect":"检查砂面", "groom":"舔爪洗脸", "lick":"低头舔爪", "reach":"抬爪够纸片",
	"remove":"绕过去摘纸", "crawl":"压低身子走", "stretch":"伸展肩背",
	"sleep":"打个盹", "box":"在纸箱里潜伏",
	"jump_up":"跃上窗台","bird_watch":"盯着枝头的小鸟","perch_turn":"转身看落点",
	"jump_down":"轻轻跳下来","knead":"两只小爪交替踩奶","request_food":"回头等你添饭"
}
const WALK_LABELS := {
	"eat":"去碗边看看", "drink":"去水盘边", "scoop":"去找小盖子", "dig":"去猫砂盆",
	"box":"去箱子那儿", "sleep":"找个安静的地方", "pounce":"悄悄接近", "watch":"去看看窗外",
	"jump_up":"往窗台走","knead":"去找软垫"
}
const DIRECT := ["call","pet","head","back","play","watch","window","hiss"]
const DOCK := {"feed":"eat", "water":"scoop", "sand":"dig", "rest":"sleep", "box":"box", "drink":"drink","knead":"knead"}

var memory := Memory.new()
var paper := preload("res://systems/paper.gd").new()
var lure := preload("res://systems/lure.gd").new()
var lookout := preload("res://systems/lookout.gd").new()
var interrupted: Dictionary = {}
var place_now := -1
var place_start := 0.
var greeter := false
var next_greeting := 0.
var last_familiar := -30.
const PLACE_LABELS := ["软垫","纸箱","窗边"]
var paths
var state: Dictionary = {}
var action: String = "sit"
var age: float = 0.
var title: String = "坐在窗边"
var logbook: Array = []
var cat
var props: Dictionary
var elapsed := 0.
var until := 7.5
var camera_angle := 0.
var facing := 0.
var speed := 0.
var route: Array[Vector2] = []
var destination := ""
var destination_yaw := 0.
var resume_key := ""
var resume_target := Vector3.ZERO
var last_pet := -20.
var consecutive_pet := 0
var last_hiss := -60.
var last_scare := -90.
var protected_activity := ""
var rain_heard := false
var ball_near := false
var bird_heard := -100.
var preen_count := 0
var preen_budget := 0
var head_event := false
var wet_paw := 0
var attempts := 0
var next_contact := 0.
var contact_count := 0
var completed := false
var ball_speed := Vector2.ZERO
var ball_up := 0.
var ball_y := .12
var dragging_ball := false
var paw_contacts := preload("res://systems/paw_ball.gd").new()
var last_sound := -10.
var last_goal := ""
var last_use: Dictionary = {}
var last_save := 0.
var load_ready := false
var last_meal := -50.
var last_sip := -30.
var last_miss := -30.
var next_curiosity := 18.
var last_knead := -90.
var checking_food := false
const LOW_FOOD := .22
const EMPTY_FOOD := .001
const PORTION := .0168
const SATIETY_PER_BOWL := 250.
var rng := RandomNumberGenerator.new()

func setup(actor, objects: Dictionary):
	cat = actor
	props = objects
	cat.room_items=props
	paths = Paths.new(objects)
	lookout.setup(self)
	ball_y = maxf(.05,props.ball.position.y)
	state = memory.read_profile()
	rain_heard=state.get("rain",false)
	state.visits += 1
	greeter=state.visits>1 and state.bond>=34.
	if memory.isolated:
		rng.seed = 42897
	else:
		rng.randomize()
	cat.side = state.preferred_paw
	cat.change_style(state.coat)
	cat.sticker = ""
	facing = cat.rotation.y
	load_ready = true
	_switch("sit",7.6,"在窗边坐好。屋子里很安静。")

func save_game():
	if not load_ready:
		return
	last_save = elapsed
	var result := memory.store(state)
	if result != OK:
		push_warning("存档写入失败 "+error_string(result))
		message.emit("无法保存进度，检查用户目录空间。")

func _exit_tree():
	save_game()

func _here() -> Vector2:
	return Vector2(cat.position.x,cat.position.z)

func _place(p: Vector2):
	var y: float = paths.floor_height(p)
	cat.position = Vector3(p.x,y,p.y)

func _at(key: String) -> Vector2:
	var pos: Vector3 = props[key].position
	return Vector2(pos.x,pos.z)

func _direction(angle: float) -> Vector2:
	return Vector2(sin(angle),cos(angle))

func _angle(v: Vector2) -> float:
	return atan2(v.x,v.y) if v.length_squared()>.00001 else cat.rotation.y

func _log(detail: String):
	if detail.is_empty() or (not logbook.is_empty() and logbook[0]==detail):
		return
	logbook.push_front(detail)
	if logbook.size()>24:
		logbook.pop_back()

func _record(id: String):
	state.moments[id] = int(state.moments.get(id,0))+1

func _period() -> int:
	var hour:float=state.hour
	if hour<5. or hour>=22.:return 3
	if hour<10.5:return 0
	return 1 if hour<16.5 else 2

func _place_score(idx:int) -> float:
	var phase:=_period()
	var learned:float=state.places[phase][idx]
	var generic:float=state.familiarity[idx]
	var natural:Array=[[.26,.34,.85],[.83,.57,.51],[.25,.86,.68],[.94,.59,.21]][phase]
	return float(natural[idx])*.36+generic*.25+learned*.63

func favorite_place() -> String:
	var best:=0
	for i in [1,2]:
		if _place_score(i)>_place_score(best):best=i
	return PLACE_LABELS[best]

func affinity_label() -> String:
	if state.bond>=75.:return "形影不离"
	if state.bond>=54.:return "主动亲近"
	if state.bond>=32.:return "认得你的声音"
	return "慢慢熟悉中"

func _familiar(amount:float):
	if elapsed-last_familiar<2.:return
	last_familiar=elapsed
	var previous:=affinity_label()
	state.bond=minf(100.,state.bond+amount)
	if previous!=affinity_label():_log("跟你相处久了，"+state.name+"现在"+affinity_label()+"。")

func in_perch_sequence() -> bool:
	return lookout.active

func place_sticker(hit:Dictionary) -> bool:
	return load_ready and paper.place(self,hit)

func remove_sticker() -> bool:
	if not load_ready:return false
	if paper.active:
		paper.clear(self,true)
		return true
	if cat.sticker.is_empty():return false
	cat.note.hold=false
	cat.sticker=""
	interrupted.clear()
	route.clear()
	speed=0.
	facing=cat.rotation.y
	cue.emit("peel")
	_switch("alert",1.43,"你帮它摘掉了纸片。")
	return true

func toggle_sticker_loop() -> bool:
	if not load_ready:return false
	if paper.active:return paper.toggle(self)
	if cat.sticker!="face" or not state.fun or action not in ["lick","reach"]:return false
	command("head")
	return true

func lure_at(pos:Vector3):
	if not load_ready:return
	if paper.active:paper.cancel(self)
	if lookout.active:
		lookout.defer_lure(self,pos)
		return
	interrupted.clear()
	lure.observe(self,pos)

func lure_release():
	if lookout.active:
		lookout.release_lure()
		return
	if load_ready:lure.release(self)

func _switch(next: String, duration: float, detail: String="", caption: String=""):
	# A drag can request the ball directly, bypassing command(). A legal
	# landing must still finish before any ground task takes ownership.
	if paper.active and next=="stalk":paper.cancel(self)
	if lookout.active and next not in lookout.MODES:
		if next=="stalk":lookout.defer_command(self,"play",Vector3.ZERO)
		return
	if not lure.LABELS.has(next):
		lure.stop()
	if next!="hiss":protected_activity=""
	checking_food=false
	if next!="alert" and not interrupted.is_empty():
		interrupted.clear()
	place_now=-1
	action = next
	age = 0.
	until = duration
	completed = false
	contact_count = 0
	next_contact = .54
	title = LABELS.get(next,"在观察") if caption.is_empty() else caption
	_log(detail)
	match next:
		"scoop", "dig", "pounce":
			cat.side = 1 if sin(cat.rotation.y-camera_angle)<0. else -1
		"wet":
			cat.side = wet_paw
		"reach", "groom":
			cat.side = state.preferred_paw
	changed.emit(next)

func _travel(job: String, goal: Vector2, yaw: float, reason: String="", last = null):
	var start := _here()
	destination = job
	destination_yaw = yaw
	route.clear()
	if paths.inside_box(start):
		route.append(paths.portal())
		start = paths.portal()
	elif paths.floor_height(start)>.01:
		route.append(paths.bed_portal())
		start = route.back()
	var path: Array[Vector2] = paths.route(start,goal)
	if path.is_empty():
		route.clear()
		_switch("notice",2.1,"前面暂时走不通，换个方向看看。")
		return
	route.append_array(path)
	if last!=null:
		route.append(last)
	_switch("walk",18.,reason,WALK_LABELS.get(job,"慢慢巡视"))

func _dock(job: String):
	match job:
		"eat","drink","scoop":
			var target := _at("food" if job=="eat" else "water")
			var offset := Vector2(.905,-.29)
			if job=="scoop":offset=Vector2(.961,-.293)
			_travel(job,target+offset,_angle(-offset),"闻到了食物的气味。" if job=="eat" else "水面有一点亮光。")
		"dig":
			var offset := Vector2(-1.042,-.07)
			_travel(job,_at("litter")+offset,_angle(-offset),"去砂盆前找个落脚的位置。")
		"sleep","knead":
			var p := _at("bed")
			var center:=p+Vector2(-.04,-.076)
			if _here().distance_to(center)<.074:
				destination=job
				_arrive()
			else:
				_travel(job,paths.bed_portal(),-.29,"垫子有熟悉的味道。",center)
		"box":
			# Face into the opening before crossing the jambs, then turn in the
			# centre of the carton where the shoulders have the most clearance.
			_travel(job,paths.portal()+Vector2(0.,.275),.13,"先去纸箱入口探一探。",_at("box")+Vector2(0,.425))

func _arrive():
	var job := destination
	route.clear()
	destination = ""
	facing = cat.rotation.y
	speed = 0.
	match job:
		"paper":
			if paper.active:paper.begin(self)
			else:_switch("idle",2.3)
		"jump_up":
			lookout.board(self)
		"knead":
			last_knead=elapsed
			_switch("knead",5.4,"踩两下松软的垫子，换只爪子再试试。")
			_remember(0)
			cue.emit("purr")
		"welcome":
			_switch("lean",2.74,"走到你身边，偏过头蹭一下。","来打招呼")
			cue.emit("purr")
			_record("greet")
		"eat":
			if state.food>EMPTY_FOOD:
				_switch("eat",4.5,"低头闻过，开始小口吃。")
			else:
				_switch("smell",1.52,"闻闻碗底，还有吃的吗？","低头检查饭碗")
				checking_food=true
		"drink":_switch("drink",3.24,"轻点水面，喝几口。")
		"scoop":_switch("scoop",1.6,"盖子一晃，伸爪捞一下。")
		"dig":_switch("dig",4.3,"前爪交替拨动砂粒。")
		"sleep":
			_switch("sleep",rng.randf_range(14.,27.),"把爪子往前搭，准备打个盹。")
			_remember(0)
		"box":
			_switch("box",rng.randf_range(6.5,12.),"缩到箱沿后面，听着外面的动静。")
			_remember(1)
		"pounce":_switch("pounce",1.31,"先压低肩膀，再伸出前爪。")
		"smell":_switch("smell",2.26,"鼻子凑过去，看看地上的东西。")
		"watch":
			_switch("watch",rng.randf_range(4.,9.),"树梢摇动，视线跟了过去。")
			_remember(2)
		"resume":
			var request := resume_key
			resume_key = ""
			command(request,resume_target)
		_:
			_switch("idle",rng.randf_range(2.6,4.8),"停下来听一听。")

func _walk(dt: float):
	if age>until:
		route.clear()
		_switch("notice",1.8,"先停下，重新想想往哪走。")
		return
	var start := _here()
	while route.size()>0 and start.distance_to(route[0])<.024:
		route.pop_front()
	var walking := route.size()>0
	var yaw := _angle(route.front()-start) if walking else destination_yaw
	# The feeding bowls force a bend on the way to the window. Begin to
	# turn the shoulders before the bend without cutting through the rim.
	if destination=="jump_up" and route.size()>1:
		var turn_ahead:=_angle(route[1]-route[0])
		var anticipation:=.53*(1.-smoothstep(.06,.46,start.distance_to(route.front())))
		yaw=lerp_angle(yaw,turn_ahead,anticipation)
	var delta := angle_difference(cat.rotation.y,yaw)
	var turn := 4.15*dt
	cat.rotation.y += clampf(delta,-turn,turn)
	if not walking:
		speed = move_toward(speed,0.,dt*8.)
		if absf(delta)<.06:
			_arrive()
		return
	var dist := start.distance_to(route[0])
	var desired := 1.47 if destination=="pounce" else 1.15
	if destination=="jump_up":
		desired=1.86
		if route.size()>1:
			var turn_amount:=absf(angle_difference(_angle(route[0]-start),_angle(route[1]-route[0])))
			desired*=1.-.48*smoothstep(.31,1.64,turn_amount)*(1.-smoothstep(.05,.5,dist))
	if state.trait==1:desired *= .88
	if route.size()==1:desired = minf(desired,.19+3.8*dist)
	desired *= (1.-smoothstep(.26,1.18,absf(delta)))*smoothstep(.04,.43,age)
	speed = move_toward(speed,desired,dt*(5. if speed<desired else 8.))
	# The actor follows the verified corridor while its shoulders finish turning.
	if absf(delta)<1.08:
		_place(start.move_toward(route.front(),speed*dt))

func _remember(i: int):
	if i==3:
		state.familiarity[i] = minf(1.,state.familiarity[i]+.087)
	else:
		place_now=i
		place_start=elapsed

func _feeder_tick():
	# Each real game day owns two distinct slots. An afternoon->morning
	# adjustment cannot rewind the ledger, even across reloads. Closed or
	# already full dispensers consume their slot without dispensing later.
	var slot:=floori(float(state.days))*2
	if state.hour<7.:slot-=1
	elif state.hour>=18.:slot+=1
	if state.feeder_slot>=slot:return
	var initial:bool=state.feeder_slot==-2
	state.feeder_slot=slot
	if initial or not state.auto_feed or state.food>LOW_FOOD:return
	state.food=1.
	_record("auto_feed")
	var morning:=slot%2==0
	_log("清晨的喂食器补满了饭碗。" if morning else "傍晚的喂食器补满了饭碗。")
	cue.emit("food")
	if action in ["watch","idle","sit","request_food"]:
		message.emit("早饭添好了。" if morning else "晚饭添好了。")
	save_game()

func _settle(dt:float):
	if place_now<0 or elapsed-place_start<1.:return
	var prior:=favorite_place()
	var k:=place_now
	var phase:=_period()
	state.familiarity[k]=lerpf(state.familiarity[k],1.,1.-exp(-.019*dt))
	var old:float=state.places[phase][k]
	state.places[phase][k]=lerpf(old,1.,1.-exp(-.041*dt))
	if prior!=favorite_place() or (old<.44 and state.places[phase][k]>=.44):
		_log("这个时段，"+state.name+"越来越喜欢待在"+PLACE_LABELS[k]+"。")

func _pause_for_call() -> bool:
	if action not in ["groom","wet","lick"]:return false
	interrupted={"action":action,"time":age,"until":until,"side":cat.side,"pos":_here(),
		"expires":elapsed+3.8,"heading":cat.rotation.y}
	facing=cat.rotation.y
	_switch("alert",1.35,"听到自己的名字，先停一下。","抬头回应")
	_familiar(.5)
	return true

func _resume_task() -> bool:
	if interrupted.is_empty():return false
	var task:=interrupted
	interrupted={}
	if elapsed>task.expires or _here().distance_to(task.pos)>.07:return false
	if task.action=="lick" and cat.sticker!="face":return false
	if task.action=="wet" and wet_paw==0:return false
	cat.side=task.side
	facing=task.heading
	_switch(task.action,maxf(task.until,task.time+(.15 if task.action=="lick" else .55)),"声音停了，接着舔刚才那只爪。")
	age=task.time
	_record("resume_groom")
	return true

func _seek_person():
	var away:=_direction(camera_angle)
	var origin:=_here()
	var target:Vector2=paths.floor_target(away*1.32)
	facing=camera_angle
	if state.bond>=36. and target.distance_to(origin)>.59 and elapsed>=next_greeting:
		next_greeting=elapsed+23.
		_travel("welcome",target,camera_angle,"认出了熟悉的声音，慢慢朝你走过来。")
		title="靠近你"
	else:
		_switch("alert",rng.randf_range(3.,6.),"抬头确认你还在。")

func _start_crawl():
	var origin := _here()
	var best := 0.
	for shift in [-1.31,1.31,-1.82,1.82,-.76,.76,-2.65,2.65,0.,PI]:
		var dir := _direction(camera_angle+shift)
		var length := 0.
		for j in range(1,24):
			if not paths.is_clear(origin+dir*(j*.11),.33):break
			length+=.11
		# Leave space for the nose beyond the root position.
		length=maxf(length-.51,0.)
		if length>best:
			facing=camera_angle+shift
			best=length
		if best>=1.73:break
	if best<.34:
		_switch("notice",2.16,"前方没有空位，停下来确认。")
		return
	route=[origin+_direction(facing)*best]
	_switch("crawl",3.8,"背部有触感，整活模式借用了钻矮洞的动作。")
	message.emit("房间没变矮，猫先变矮了。")

func _toss():
	# A new throw starts close to the cat. Choose a free line across the rug.
	var origin := _here()
	var side_angle := camera_angle+1.05*(1. if origin.x<0. else -1.)
	for shift in [0.,-2.1,2.1,-1.15,1.15,PI,-.65,.65]:
		var dir := _direction(side_angle+shift)
		var point := origin+dir*.77
		if not paths.is_clear(point,.16) or not paths.clear_line(point,point+dir*.96,.18):
			continue
		props.ball.position = Vector3(point.x,.36,point.y)
		ball_speed = dir*2.95
		ball_up = 1.93
		break
	_switch("stalk",1.36,"看着球滚，先不急着扑。")
	cue.emit("ball")

func _chase():
	var ball := _at("ball")
	var base := _angle(_here()-ball)
	var score := INF
	var choice := Vector2.ZERO
	for j in 16:
		var delta := _direction(base+j*TAU/16.)*.968
		var p := ball+delta
		if not paths.is_clear(p,.32) or not paths.clear_line(p,ball,.11):continue
		var cost := p.distance_to(_here())+.24*absf(cos(camera_angle-_angle(-delta)))
		if cost<score:
			score=cost
			choice=p
	if is_inf(score):
		_switch("watch",2.42,"球滚到边上了，只看一会儿。")
		return
	_travel("pounce",choice,_angle(ball-choice),"选个能碰到球的位置。")

func _ball_tick(dt: float):
	if ball_speed.length_squared()<.00006 and ball_up==0.:
		return
	var toy: Node3D = props.ball
	var pos := _at("ball")
	for axis in 2:
		var candidate := pos
		candidate[axis]+=ball_speed[axis]*dt
		if paths.is_clear(candidate,.145):
			pos=candidate
		else:
			ball_speed[axis]*=-.46
	var y := toy.position.y
	if y>ball_y or ball_up>0.:
		ball_up-=10.6*dt
		y+=ball_up*dt
		if y<=ball_y:
			y=ball_y
			if ball_up<-.77:
				ball_up*=-.36
				cue.emit("ball")
			else:
				ball_up=0.
	ball_speed*=exp(-dt*2.23)
	toy.position=Vector3(pos.x,y,pos.y)
	if ball_speed.length_squared()>.0001:
		toy.rotate(Vector3(ball_speed.y,0,-ball_speed.x).normalized(),ball_speed.length()*dt/ball_y)

func _hiss(detail:String,resume:="",caption:="飞机耳，哈气！"):
	last_hiss=elapsed
	protected_activity=resume
	_switch("hiss",1.85,detail,caption)
	cue.emit("hiss")

func _ambient_startle():
	# Consume rising edges even if the cat is busy. A noise heard in mid-air
	# must never interrupt a landing, nor produce a delayed hiss afterwards.
	var rain:bool=state.get("rain",false)
	var shower:=rain and not rain_heard
	rain_heard=rain
	var chirp:=lookout.heard_at>bird_heard and elapsed-lookout.heard_at<.15
	bird_heard=lookout.heard_at
	var rolling:=ball_speed.length_squared()>.52 and _here().distance_squared_to(_at("ball"))<.61
	var surprise:=rolling and not ball_near
	ball_near=rolling
	if not (surprise or shower or chirp):return
	if cat.active_style!=8 or action not in ["sit","idle","watch"]:return
	if age<.65 or elapsed-last_scare<36. or elapsed-last_hiss<10.:return
	if dragging_ball or lookout.active or lure.active or paper.active or not cat.sticker.is_empty():return
	var direction:=_at("ball")-_here() if surprise else Vector2(0.,-3.78)-_here()
	if not surprise and not shower:
		# A bird in plain view is interesting. A call from behind can startle.
		if _direction(cat.rotation.y).dot(direction.normalized())>-.18 or rng.randf()>.28:return
	last_scare=elapsed
	facing=_angle(direction)
	_record("startle")
	var reason:="毛线球突然滚到脚边。" if surprise else ("窗上忽然响起雨点声。" if shower else "身后突然传来一声鸟叫。")
	_hiss(reason+"耳朵一下贴平了。","","吓了一跳，哈！")

func command(key: String, target: Vector3=Vector3.ZERO):
	if not load_ready:return
	if key not in DIRECT and not DOCK.has(key) and key not in ["point","groom","sleep","eat","sand","notice"]:
		return
	if paper.active:
		if key=="head" and cat.sticker=="face" and paper.toggle(self):return
		paper.cancel(self)
	if lookout.active:
		lookout.defer_command(self,key,target)
		return
	lure.stop()
	if key=="call" and cat.sticker=="face" and cat.note.hold:
		cat.note.hold=false
		cat.sticker=""
		interrupted.clear()
	elif key=="call" and _pause_for_call():return
	if key=="head" and cat.sticker=="face" and state.fun and action in ["reach","lick"]:
		cat.note.hold=not cat.note.hold
		if not cat.note.hold:preen_budget=preen_count
		message.emit("循环中  ·  再点额头贴收尾" if cat.note.hold else "换个角度，试着摘下来。")
		return
	interrupted.clear()
	var in_box: bool = paths.inside_box(_here())
	var on_bed: bool = paths.floor_height(_here())>.02
	if (in_box and key in ["head","back","play","call","pet","groom","hiss"]) or (on_bed and key in ["back","play"]):
		resume_key=key
		resume_target=target
		cat.sticker=""
		if in_box:
			_travel("resume",paths.portal()+Vector2(0,.2),camera_angle,"转身从纸箱里钻出来。")
		else:
			_travel("resume",Vector2(1.22,-.51),camera_angle,"先从垫子上走下来。")
		return
	var previous := action
	cat.sticker=""
	route.clear()
	destination=""
	wet_paw=0
	attempts=0
	facing=cat.rotation.y
	if key=="feed":
		state.food=1.
		cue.emit("food")
		message.emit("饭碗添满了。")
	if DOCK.has(key):
		_dock(DOCK[key])
		return
	match key:
		"hiss":
			facing=camera_angle
			_hiss("耳朵贴平，朝你哈了一声。")
		"window":
			lookout.approach(self)
		"head":
			preen_count=0
			var boost=state.get("rapid",true)
			preen_budget=0
			if state.fun:
				var span=5 if boost else 3
				preen_budget=span+int(rng.randf()<.55)+int(state.trait==0 and rng.randf()<.48)
			cat.note.start((2 if boost else 1) if state.fun else 0,preen_budget)
			head_event=false
			cat.sticker="face"
			facing=camera_angle
			_switch("reach",cat.note.segment("reach"),"额头有异物，先抬起一只爪。")
			cue.emit("paper")
			message.emit("再点额头贴，循环洗脸。" if state.fun else "额头上，多了点东西。")
		"back":
			cat.sticker="back"
			if state.fun:_start_crawl()
			else:_switch("notice",2.23,"背上有轻微触感，转头看一眼。")
		"play":_toss()
		"point":
			var p: Vector2=paths.floor_target(Vector2(target.x,target.z))
			_travel("smell",p,_angle(p-_here()),"听见地上有动静。")
		"call":
			if cat.active_style==8 and previous in ["sleep","eat"] and elapsed-last_hiss>=8. and rng.randf()<.51:
				_hiss("正忙着呢，听到叫声，回了一声哈。",previous)
				return
			_familiar(.55)
			if previous=="sleep" or (state.trait==1 and rng.randf()<.30-.0026*state.bond):
				_switch("notice",2.62,"耳朵动了动，暂时不想过来。")
				message.emit("听到了。只回你一只耳朵。")
			elif state.bond>=36. and elapsed>=next_greeting:
				_seek_person()
			else:
				facing=camera_angle
				_switch("alert",3.65,"听见熟悉的呼唤，回头看看你。")
				if elapsed-last_sound>2.:
					cue.emit("meow")
					last_sound=elapsed
		"pet":
			consecutive_pet=consecutive_pet+1 if elapsed-last_pet<1.17 else 1
			last_pet=elapsed
			if cat.active_style==8 and previous in ["sleep","eat"] and elapsed-last_hiss>=8.:
				var why:="睡到一半被摸醒，先哈一声。" if previous=="sleep" else "饭还没吃完呢，别摸了。"
				_hiss(why,previous)
				return
			facing=camera_angle
			var limit: int = 2 if cat.active_style==8 else [3,3,4][state.trait]
			if consecutive_pet>=limit or previous=="hiss":
				if previous!="hiss" and (cat.active_style!=8 or elapsed-last_hiss>=6.):
					_hiss("摸得太快了，先给它留一点空间。")
					message.emit("摸摸先停一下。")
				return
			if consecutive_pet==1:
				state.likes+=1
				state.trust=minf(100.,state.trust+.76)
				_familiar(1.85)
			_switch("lean",3.15,"伸过脸颊蹭你的手。")
			if previous!="lean":cue.emit("purr")
		"watch":
			_travel("watch",Vector2(.41,-1.24),-2.23,"窗外传来窸窸窣窣的声音。")
		"sleep":_dock("sleep")
		"eat":_dock("eat")
		"groom":_switch("groom",4.83,"找个舒服的坐姿洗脸。")
		"notice":_switch("notice",2.23,"耳朵转向声音传来的方向。")

func _autonomy():
	# Different time scales share one set of action implementations.
	var activity := .5+.5*cos((float(state.hour)-6.55)*TAU/12.)
	var vigor := 1.-clampf(float(state.sleep)*.007,0.,.86)
	var fun_bias := .15 if state.trait==0 else 0.
	var score := {
		"rest":float(state.sleep)*.0104+.09*(1.-activity)+.22*_place_score(0),
		"eat":float(state.hunger)*.0115 if state.food>EMPTY_FOOD and elapsed-last_meal>21. else -1.,
		"drink":float(state.thirst)*.011 if elapsed-last_sip>15. else -1.,
		"sand":float(state.toilet)*.0113-.08,
		"play":float(state.play)*.009*vigor+fun_bias+.09*activity,
		"watch":.201+activity*.082+.29*_place_score(2),
		"box":.173+.29*_place_score(1)+(.13 if state.trait==1 else 0.),
		"seek":.052+float(state.trust)*.002+.0026*state.bond+(.18 if state.trait==2 else 0.),
		"water":.085+fun_bias+.14*vigor if state.fun and elapsed-last_miss>45. else -1.,
		"groom":.292,
		"patrol":.256+activity*.13,
		"sit":.24
	}
	if lookout.available:
		score.window=lookout.appeal(self)
	if state.food<=EMPTY_FOOD and state.hunger>67. and state.play_seconds>=state.ask_after:
		score.eat=float(state.hunger)*.011
	var best := -INF
	var choice := "sit"
	# Interest in the room recovers while the cat is busy with other goals.
	# Urgent needs still outweigh investigating a quiet corner.
	var curious := elapsed>next_curiosity
	for key in score:
		var since := elapsed-float(last_use.get(key,-60.))
		var utility := float(score[key])+rng.randf_range(-.055,.182)
		if curious and key in ["watch","window","box","seek","water","patrol","groom","sit"]:
			utility+=.24*smoothstep(12.,48.,since)
		utility -= .19*(1.-smoothstep(0.,38.,since))
		if key==last_goal:utility-=.26
		if utility>best:
			best=utility
			choice=key
	last_goal=choice
	last_use[choice]=elapsed
	if choice in ["watch","window","box","seek","water","patrol","groom","sit"]:
		next_curiosity=elapsed+rng.randf_range(28.,47.)
	match choice:
		"rest":
			var probability:=.26+float(state.familiarity[0])*.21
			if state.get("rain",false):probability+=.18
			if state.trait==2:probability+=.10
			# Very tired cats settle at once. A repeat takes a fresh rest cycle.
			var knead_first:bool=elapsed-last_knead>76. and state.sleep<87. and rng.randf()<probability
			command("knead" if knead_first else "rest")
		"play":
			facing=_angle(_at("ball")-_here())
			_switch("stalk",1.42,"那颗球还在，先盯着它。")
		"seek":_seek_person()
		"patrol":
			var point := Vector2(rng.randf_range(-1.41,1.83),rng.randf_range(-.81,1.28))
			_travel("idle",paths.floor_target(point),camera_angle,"换个位置，沿着熟悉的路线慢慢走。")
		"sit":
			facing=cat.rotation.y
			_switch("sit",rng.randf_range(3.,7.),"停下来，听了会儿动静。")
		_:command(choice)

func _contact_events():
	var paw: Vector3=cat.global_transform*cat.front_paws[0 if cat.side<0 else 1]
	match action:
		"reach":
			var near: Vector3=cat.skull.global_transform.affine_inverse()*paw
			# The interrupt may fire once per pass through the mouth region.
			if age>=until*.46 and near.distance_to(Vector3(0,-.196,.276))<.171:
				head_event=true
		"scoop":
			var center: Vector3=props.water.global_position
			var dist := Vector2(paw.x-center.x,paw.z-center.z).length()
			if not completed and age>.32 and paw.y<.224 and dist<.278:
				completed=true
				wet_paw=cat.side
				cue.emit("splash")
				_record("wet_paw")
		"pounce":
			if not completed and age>.19 and paw.distance_to(props.ball.global_position)<.226:
				completed=true
				ball_speed=_direction(cat.rotation.y+rng.randf_range(-.36,.36))*rng.randf_range(2.66,3.33)
				ball_up=1.22
				state.play=maxf(0.,state.play-31.)
				state.sleep=minf(100.,state.sleep+5.)
				cue.emit("ball")
				_record("catch")
		"eat","drink":
			if age>=next_contact:
				next_contact+=.51
				var eating := action=="eat"
				if _here().distance_to(_at("food" if eating else "water"))>1.15:return
				if eating:
					var bite := minf(PORTION,state.food)
					if bite<=EMPTY_FOOD:return
					state.food=maxf(0.,state.food-bite)
					state.hunger=maxf(0.,state.hunger-SATIETY_PER_BOWL*bite)
					last_meal=elapsed
					cue.emit("nibble")
				else:
					state.thirst=maxf(0.,state.thirst-6.8)
					last_sip=elapsed
					cue.emit("drink")
				contact_count+=1
		"dig":
			if age>next_contact:
				next_contact+=PI/6.2
				for pos in cat.front_paws:
					var toe: Vector3=cat.global_transform*pos
					var near: Vector3=props.litter.global_transform.affine_inverse()*toe
					if absf(near.x)<.6 and absf(near.z)<.735 and toe.y<.213:
						cue.emit("sand")
						contact_count+=1
						break

func _finish():
	if action!="request_food":_record(action)
	if paper.active:
		paper.finish(self)
		return
	if action=="alert" and _resume_task():return
	if greeter:
		greeter=false
		if action=="sit":
			_seek_person()
			return
	match action:
		"smell":
			if checking_food and _here().distance_to(_at("food"))<1.12:
				if state.food>EMPTY_FOOD:
					_switch("eat",4.5,"听到落粮声，闻了闻新添的饭。")
				elif state.hunger>67. and state.play_seconds>=state.ask_after:
					state.ask_after=state.play_seconds+176.
					facing=camera_angle
					_record("request_food")
					_switch("request_food",3.2,"碗里空了，回头朝你叫了一声。")
					cue.emit("meow")
					message.emit("饭碗空了，点一下饭碗就能加餐。")
				else:
					_switch("notice",1.86,"碗里没有吃的，先去别处看看。")
			else:
				_switch("idle",rng.randf_range(1.92,3.22),"抬起头，看看周围。")
		"request_food":
			if state.food>EMPTY_FOOD:_dock("eat")
			else:_switch("idle",3.12,"先去忙自己的事，过一会儿再来。")
		"knead":
			_switch("sleep",rng.randf_range(14.,27.),"把爪子放松，就在刚踩过的地方睡下。")
			_remember(0)
		"reach":
			if cat.sticker=="face" and state.fun and head_event and (preen_count<preen_budget or cat.note.hold):
				preen_count+=1
				cat.note.cycle=preen_count
				_switch("lick",cat.note.segment("lick"),"爪子到嘴边，先舔一下。","舔爪  × "+str(preen_count))
				cue.emit("lick")
				if preen_count==2 and not cat.note.hold:message.emit("等一下，刚才要干嘛？")
			else:
				_switch("remove",cat.note.segment("remove"),"换个角度，爪尖去够纸片。")
		"lick":
			if cat.sticker=="face":
				head_event=false
				_switch("reach",cat.note.segment("reach"),"纸片还在，再试一次。","再试  × "+str(preen_count+1))
				cue.emit("swish")
			else:_switch("idle",2.36)
		"remove":
			cat.sticker=""
			cue.emit("peel")
			state.clears+=1
			state.preferred_paw=cat.side
			_switch("alert",2.4,"纸片掉了，抬头看看你。")
			message.emit("纸片摘掉了，脸也洗好了。" if preen_count>0 else "这回，直接摘到了。")
		"crawl","notice":
			cat.sticker=""
			facing=camera_angle
			_switch("idle",2.4,"周围很安静，又放松了。")
		"scoop":
			if wet_paw!=0:
				attempts+=1
				last_miss=elapsed
				_switch("wet",2.17,"爪尖碰到了水，先把它舔干。")
				message.emit("小盖子没捞到，爪子湿了。" if attempts==1 else "刚舔干，又湿了。")
			else:_switch("idle",2.73,"这次没碰到水，收回爪子。")
		"wet":
			wet_paw=0
			if attempts<2 and state.fun and _here().distance_to(_at("water"))<1.12:
				_switch("scoop",1.59,"爪子干了，水里的盖子还在晃。")
			else:
				state.play=maxf(0.,state.play-14.)
				_switch("notice",2.16,"看了一眼水盘，决定让它继续漂着。")
		"eat","drink":
			if contact_count>0:
				if action=="eat":_familiar(.62)
				_remember(3)
				_switch("groom",4.17,"吃喝结束，坐下来洗把脸。")
			else:_switch("notice",1.95,"没有吃到东西，看看四周。")
		"dig":
			if contact_count>0:state.toilet=4.
			_switch("inspect",1.5,"转头闻一闻刚整理好的砂面。")
		"stalk":_chase()
		"pounce":
			_switch("notice",1.99,"看着球滚远。" if completed else "扑空了，再找找。")
		"hiss":
			if protected_activity=="eat" and state.food>EMPTY_FOOD and _here().distance_to(_at("food"))<1.12:
				_switch("eat",3.68,"低头继续吃刚才那一碗。")
			elif protected_activity=="sleep" and paths.floor_height(_here())>.02:
				_switch("sleep",8.4,"把头埋回垫子，继续睡。")
				_remember(0)
			else:_switch("notice",2.67,"往旁边看看，耳朵慢慢转回来。")
		"sleep":
			state.sleep=6.
			_switch("stretch",2.84,"睡醒了，伸长前爪舒展一下。")
		"box","stretch":
			_travel("idle",Vector2(.1,-.19),camera_angle,"出来转转。")
		"lean","inspect","groom":
			facing=camera_angle
			_switch("idle",rng.randf_range(1.92,3.22),"抬头放松一会儿。")
		_:
			_autonomy()

func tick(dt: float, camera_yaw: float):
	if not load_ready or dt<=0:return
	camera_angle=camera_yaw
	# Keep contact markers valid after a frame spike or accelerated simulation.
	var left := minf(dt,1.)
	while left>.00001:
		var step := minf(left,.012 if lookout.active else (.0166 if cat.sticker=="face" or paper.active else .035))
		left-=step
		_step(step)

func _step(dt: float):
	elapsed+=dt
	lookout.visit_clock=elapsed
	age+=dt
	state.play_seconds+=dt
	state.play=clampf(state.play+dt*(.89 if state.trait==0 else .67),0.,100.)
	state.hunger=clampf(state.hunger+dt*(.185 if action=="sleep" else .307),0.,100.)
	_feeder_tick()
	state.sleep=clampf(state.sleep+dt*(-3.8 if action=="sleep" else .384),0.,100.)
	state.toilet=clampf(state.toilet+dt*.307,0.,100.)
	state.thirst=clampf(state.thirst+dt*.33,0.,100.)
	for i in state.familiarity.size():
		state.familiarity[i]*=exp(-dt*.00021)
	_settle(dt)
	if not dragging_ball:_ball_tick(dt)
	if cat.active_style!=state.coat:cat.change_style(state.coat)
	_ambient_startle()
	if elapsed-last_save>22.:save_game()
	if lookout.active:
		lookout.tick(self,dt)
		paw_contacts.resolve(self,dt)
		return
	if lure.active:
		lure.tick(self,dt)
		return
	if paper.active:paper.tick(self,dt)
	if action=="walk":
		_walk(dt)
	else:
		if age>=until:_finish()
		if action=="crawl" and route.size()>0:
			var angle := angle_difference(cat.rotation.y,facing)
			cat.rotation.y+=clampf(angle,-dt*3.72,dt*3.72)
			var step := 0.
			var pos := _here()
			if absf(angle)<.12 and age>.29:
				var end: Vector2=route[0]
				step=minf(.898*dt,pos.distance_to(end))
				_place(pos.move_toward(end,step))
				if pos.distance_to(end)<.02:until=minf(until,age+.46)
			speed=step/dt
		elif action!="walk":
			speed=0.
			if action in ["alert","request_food","reach","lick","remove","lean","stalk","hiss"]:
				cat.rotation.y+=clampf(angle_difference(cat.rotation.y,facing),-dt*3.15,dt*3.15)
	var look := 0.
	if action in ["watch","idle","box"]:
		look=.27*sin(.98*elapsed)+.21*cos(.66*age)
	elif action=="alert" and not interrupted.is_empty():
		look=clampf(angle_difference(cat.rotation.y,camera_angle),-.81,.81)
	elif action in ["alert","sit","request_food"]:
		look=clampf(angle_difference(cat.rotation.y,camera_angle),-.42,.42)
	elif action=="stalk":
		look=clampf(angle_difference(cat.rotation.y,_angle(_at("ball")-_here())),-.71,.71)
	cat.pose("alert" if action=="request_food" else action,age,speed,look,dt)
	_contact_events()
	paw_contacts.resolve(self,dt)
