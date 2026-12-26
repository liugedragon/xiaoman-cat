extends RefCounted
## One moving target. Only reaches within the actual paw's contact volume
## result in capture, even when the feather moves after the strike starts.
const LABELS := {
	"track_lure":"盯着羽毛", "creep_lure":"伏低，慢慢接近", "strike_lure":"伸爪截住",
	"seek_lure":"往刚才的地方找", "hold_lure":"按住羽毛",
	"light_groom":"没抓住，舔一舔爪"
}
const LIGHT_LABELS := {
	"track_lure":"盯着地上的光", "creep_lure":"悄悄靠近光斑", "strike_lure":"伸爪扑光",
	"seek_lure":"光跑哪儿去了？", "light_groom":"没抓住，舔一舔爪"
}
var light=null
var active := false
var visible := false
var last_seen := Vector3.ZERO
var last_sample := Vector3.ZERO
var velocity := Vector2.ZERO
var locked := Vector2.ZERO
var held_at := Vector2.ZERO
var strike_anchor := Vector3.ZERO
var contact_anchor := Vector3.ZERO
var planned_for := Vector2.ZERO
var next_repath := 0.
var next_attempt := 0.
var first_seen := 0.
var blocked := false

func _change(life, key:String, text:String):
	var caption:String=LABELS[key]
	if light:
		caption=LIGHT_LABELS.get(key,caption)
		text=text.replace("羽毛","光斑")
	life._switch(key, 99., text, caption)

func observe(life, point:Vector3):
	if not point.is_finite():return
	last_seen = point
	if visible and active:return
	first_seen = life.elapsed
	active=true
	visible=true
	blocked=false
	last_sample=point
	next_repath=life.elapsed
	next_attempt=life.elapsed+.31+(.15 if life.state.trait==1 else 0.)
	velocity=Vector2.ZERO
	life.route.clear()
	life.resume_key=""
	life.destination=""
	life.cat.sticker=""
	life.wet_paw=0
	life.speed=0.
	_change(life,"track_lure","耳朵转向羽毛，眼睛追着它走。")

func release(life):
	if light:
		life.speed=0.
		life.route.clear()
		life._switch("idle",1.65,"地板上只剩下自己的影子。")
		return
	if not visible:return
	visible=false
	life.speed=0.
	life.route.clear()
	if life.action=="strike_lure" and life.completed:
		_change(life,"hold_lure","爪子扑到了，先按住一下。")
	elif life.action!="hold_lure":
		if life.action=="strike_lure":life._record("miss_lure")
		_change(life,"seek_lure","羽毛不见了，先在它消失的地方找找。")

func stop():
	if is_instance_valid(light):light.abandon()
	light=null
	active=false
	visible=false

func _aim(life, yaw:float, dt:float, rate:=4.25):
	var d := angle_difference(life.cat.rotation.y,yaw)
	life.cat.rotation.y += clampf(d,-rate*dt,rate*dt)

func _plan(life, here:Vector2, target:Vector2):
	planned_for=target
	next_repath=life.elapsed+.235
	life.route.clear()
	var entry:=here
	if life.paths.inside_box(here):
		entry=life.paths.portal()
		life.route.append(entry)
	elif life.paths.floor_height(here)>.01:
		entry=life.paths.bed_portal()
		life.route.append(entry)
	var angle:float=life._angle(entry-target)
	var shortest:=INF
	var dest:=entry
	for i in range(20):
		var p:Vector2=target+life._direction(angle+i*PI*.1)*.95
		var d:=entry.distance_to(p)
		if d>=shortest or not life.paths.is_clear(p,.305):continue
		if not life.paths.clear_line(p,target,.125):continue
		if not life.paths.clear_line(entry,p,.275): d+=.58
		if d<shortest:
			shortest=d
			dest=p
	blocked=is_inf(shortest)
	if not blocked:
		var route:Array[Vector2]=life.paths.route(entry,dest)
		life.route.append_array(route)
		blocked=route.is_empty()
	if blocked:
		life.route.clear()
		next_repath=life.elapsed+.46
		if life.action!="track_lure":_change(life,"track_lure","前方有东西挡着，先看它会不会绕出来。")
	elif life.action!="creep_lure":
		_change(life,"creep_lure","贴着地面，悄悄挪到羽毛旁边。")

func _advance(life,here:Vector2,target:Vector2,yaw:float,dt:float):
	var d:=here.distance_to(target)
	if last_seen.y>.405 and d<1.36:
		life.speed=move_toward(life.speed,0.,dt*10.)
		_aim(life,yaw,dt)
		if life.action!="track_lure":_change(life,"track_lure","抬头，等羽毛再低一点。")
		life.route.clear()
		return
	var ready:bool=last_seen.y<=.405 and life.paths.is_clear(here,.27) and d>=.87 and d<=1.035 and life.paths.clear_line(here,target,.125)
	if life.elapsed<next_attempt or ready:
		life.speed=move_toward(life.speed,0.,dt*9.)
		_aim(life,yaw,dt,1.6 if life.elapsed-first_seen<.15 else 4.25)
		if ready and life.elapsed>=next_attempt:
			if absf(angle_difference(life.cat.rotation.y,yaw))<.119 and life.speed<.16:
				life.route.clear()
				locked=target+velocity.limit_length(1.5)*.068
				strike_anchor=Vector3(locked.x,last_seen.y,locked.y)
				life.facing=life._angle(locked-here)
				var local:Vector3=life.cat.to_local(last_seen)
				life.cat.side=(1 if local.x>0. else -1) if absf(local.x)>.028 else life.state.preferred_paw
				_change(life,"strike_lure","瞄准刚才的方向，伸爪拦截。")
		return
	if life.elapsed>=next_repath and (life.route.is_empty() or planned_for.distance_to(target)>.205):
		_plan(life,here,target)
	while not life.route.is_empty() and life.route.front().distance_to(here)<.024:
		life.route.pop_front()
	if life.route.is_empty():
		life.speed=0.
		_aim(life,yaw,dt)
		return
	var path_yaw:float=life._angle(life.route.front()-here)
	var err:=absf(angle_difference(life.cat.rotation.y,path_yaw))
	_aim(life,path_yaw,dt)
	var pace:=lerpf(.68,1.83,smoothstep(1.21,3.1,d))
	if life.state.trait==1:pace*=.85
	if life.route.size()==1:pace=minf(pace,.29+3.8*here.distance_to(life.route[0]))
	life.speed=move_toward(life.speed,pace*(1.-smoothstep(.36,1.,err)),dt*5.4)
	if err<1.:
		life._place(here.move_toward(life.route[0],life.speed*dt))

func tick(life,dt:float):
	if not LABELS.has(life.action):
		stop()
		return
	var here:Vector2=life._here()
	var target:=Vector2(last_seen.x,last_seen.z)
	var delta:=target-Vector2(last_sample.x,last_sample.z)
	velocity=velocity.lerp(delta/maxf(.001,dt),1.-exp(-dt*13.))
	last_sample=last_seen
	var yaw:float=life._angle(target-here)
	var look:=0.
	match life.action:
		"track_lure","creep_lure":
			_advance(life,here,target,yaw,dt)
		"strike_lure":
			life.speed=0.
			if life.age<.17:_aim(life,life.facing,dt,2.6)
			# If the paw touched the feather, retain the contact pose rather
			# than retracting the paw and snapping it out again on frame 42.
			if light and light.gone:
				if life.age>=.66:_change(life,"seek_lure","挪开爪子，低头找刚才的光斑。")
			elif life.completed and life.age>=.66:
				_change(life,"hold_lure","抓到了，暂时不想松爪。")
			elif life.age>=1.05:
				if not light:life._record("miss_lure")
				_change(life,"seek_lure","光从爪边跑了，再找找。" if light else "扑空了，左右找找那根羽毛。")
		"seek_lure":
			life.speed=0.
			_aim(life,yaw,dt,2.69)
			look=.28*sin(life.age*6.5)
			if light and light.gone:
				var delay:float=[.64,.52,.81][light.repeats%3]
				if life.age>delay:
					if light.repeats%3==1 and not light.moved:
						_change(life,"light_groom","爪缝里也没有。顺便舔一口。")
						life.cue.emit("lick")
					else:light.return_light(life)
			elif life.age>(.81 if visible else 1.61):
				if visible:
					next_attempt=life.elapsed+.21
					_change(life,"track_lure","又看见了，换个角度试试。")
				else:
					stop()
					life._switch("idle",1.96,"没有新的动静，慢慢抬起头。")
		"light_groom":
			life.speed=0.
			if life.age>(.57 if light.moved else .91):light.return_light(life)
		"hold_lure":
			life.speed=0.
			if not visible and life.age>.64:
				stop()
				life._switch("groom",3.89,"羽毛收起来了，舔舔刚才用的爪子。")
			elif visible and life.age>.53 and target.distance_to(held_at)>.234:
				next_attempt=life.elapsed+.26
				next_repath=life.elapsed
				_change(life,"track_lure","羽毛又动了，从爪子旁边溜走了。")
	if not active:return
	look+=angle_difference(life.cat.rotation.y,yaw)
	var aim:=last_seen
	if life.action=="strike_lure" and not life.completed:
		# Once committed, the paw can make small corrections only.
		aim=strike_anchor+(last_seen-strike_anchor).limit_length(.105)
	elif life.action=="hold_lure" or (life.action=="strike_lure" and life.completed):
		aim=contact_anchor+(last_seen-contact_anchor).limit_length(.075)
	life.cat.lure_local=life.cat.to_local(aim)
	if life.action=="seek_lure":
		life.cat.lure_local.x+=.31*sin(life.age*6.3)*smoothstep(.0,.36,life.age)
	life.cat.pose("groom" if life.action=="light_groom" else life.action,life.age,life.speed,clampf(look,-.916,.916),dt)
	if life.action=="strike_lure" and not life.completed and visible and life.age>.20 and life.age<.72:
		var p:Vector3=life.cat.to_global(life.cat.front_paws[0 if life.cat.side<0 else 1])
		if p.distance_to(last_seen)<.161 and life.paths.clear_line(here,target,.125):
			if light:
				# The paw covered light, not a physical toy. Keep the strike
				# until retraction, then look under the same paw.
				visible=false
				life.title="按住了？"
				life.state.play=maxf(0.,life.state.play-6.)
				life.state.sleep=minf(100.,life.state.sleep+1.2)
				light.vanish(life)
				return
			life.completed=true
			held_at=target
			contact_anchor=last_seen
			life.state.preferred_paw=life.cat.side
			life._record("catch_lure")
			life.state.play=maxf(0.,life.state.play-16.)
			life.state.sleep=minf(100.,life.state.sleep+3.6)
			life._familiar(1.1)
			life.cue.emit("catch_lure")
			life.message.emit("逮到了。")
