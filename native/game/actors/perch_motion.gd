extends RefCounted
## The life controller owns ballistic displacement and elapsed time.
## Here the spine and limbs articulate around that moving reference frame.
## The front paws reach first; the haunches absorb the remaining weight.
const UP_PREP=.32
const DOWN_PREP=.23
const FLIGHT=.51
var active:=false
var ascending:=false
var front_locked:=false
var rear_locked:=false
var airborne:=0.
var crouch:=0.
var land:=0.
var lead:=0.
var force:=0.
var eye_pitch:=0.
var front_extension:=0.
var rear_extension:=0.
var tail_pitch:=0.
var hip=Vector3.ZERO
var shoulders=Vector3.ZERO
var head=Vector3.ZERO
var _v=0.
var _pre=0.
var _blend=0.
var _behind=0.
var _recovery=0.
var _frame=0.
var _elapsed=0.
var _contact=0.
var _touch=0.
var _start_foot=Vector3.ZERO
var _target_foot=Vector3.ZERO
var _gap=0.
var _height=0.

func _pulse(v:float,a:float,b:float,c:float)->float:
	return smoothstep(a,b,v)*(1.-smoothstep(b,c,v))

func update(cat,act:String,t:float,dt:float):
	active=act in ["jump_up","jump_down"]
	if not active:
		land=0.
		front_extension=0.
		rear_extension=0.
		tail_pitch=move_toward(tail_pitch,0.,dt*3.)
		airborne=0.
		return
	ascending=act=="jump_up"
	var prep=UP_PREP if ascending else DOWN_PREP
	_contact=prep+FLIGHT
	_touch=_contact-(.032 if ascending else .021)
	_elapsed=t
	_pre=clampf(t/prep,0.,1.)
	_v=clampf((t-prep)/FLIGHT,0.,1.)
	_frame=_v*PI
	_blend=smoothstep(.0,.11,t)
	_behind=1.-smoothstep(.0,.13,t-prep)
	_recovery=smoothstep(.12,.327,t-_contact)
	airborne=sin(_frame)
	crouch=_pulse(_pre,0.,.53,1.)
	lead=smoothstep(.50,1.,_pre)*(1.-smoothstep(.0,.44,_v))
	var lift_hind=sin(PI*smoothstep(.03,.79,_v))
	var arch=_pulse(_v,.31,.72,1.)
	var landing_transfer=smoothstep(.43,.94,_v)*(1.-smoothstep(.01,.186,t-_contact))
	var fore_spring=_pulse(t-_contact,-.043,.063,.286)
	var rear_spring=_pulse(t-_contact,.013,.121,.337)
	land=fore_spring
	force=rear_spring
	var leap=1. if ascending else .45
	front_locked=t>=_touch
	rear_locked=t>=_contact+.09
	_start_foot=cat.to_local(cat.jump_start_global)
	_target_foot=cat.to_local(cat.jump_goal_global)
	_height=cat.jump_goal_global.y-cat.jump_start_global.y
	_gap=(cat.jump_goal_global-cat.jump_start_global).slide(Vector3.UP).length()
	var hip_y=.931-.281*crouch+.054*lead-.075*lift_hind+.106*arch+.084*landing_transfer-.236*rear_spring
	var hip_z=-.512-.118*crouch+.062*lead+.067*lift_hind-.039*arch+.053*landing_transfer
	var front_y=.961-.358*crouch+.328*leap*lead+.116*airborne-.079*arch-.276*landing_transfer-.177*fore_spring
	var front_z=.487-.129*crouch-.019*lead+.073*airborne+.067*landing_transfer+.015*fore_spring
	if not ascending:
		front_y-=.151*lead
		front_z+=.10*lead
		hip_y+=.032*lead
	hip=Vector3(0.,hip_y,hip_z)
	shoulders=Vector3(0.,front_y,front_z)
	head=shoulders+Vector3(0.,.283-.106*crouch+.039*lead-.036*landing_transfer,.33+.044*crouch+.045*landing_transfer)
	eye_pitch=(-.245 if ascending else .33)*(1.-smoothstep(.23,.64,_v))
	eye_pitch+=(.14+.16*float(not ascending))*landing_transfer+.093*airborne
	eye_pitch*=smoothstep(.0,.163,t)
	tail_pitch=-.22*crouch-.16*lead+.34*airborne+.14*landing_transfer-.09*rear_spring
	front_extension=smoothstep(.59,.99,_pre)*(1.-smoothstep(.63,.91,_v))
	rear_extension=_pulse(_v,.0,.17,.62)

func apply_trunk(pelvis:Vector3,chest:Vector3,nose:Vector3) -> Array:
	return [pelvis.lerp(hip,_blend),chest.lerp(shoulders,_blend),nose.lerp(head,_blend)]

func front(s:int,normal:Vector3)->Vector3:
	if not active:return normal
	var start=Vector3(s*.15,.065,.523)+_start_foot
	var finish=Vector3(s*.154,.065,.546)+_target_foot
	var reach=_pulse(_v,.0,.25,.71)
	var tuck=_pulse(_v,.28,.59,.89)
	var unlock=smoothstep(.53 if ascending else .36,.986,_pre)
	var lift=.497 if ascending else .209
	var t=Vector3(.138*s,lift+.126*reach+.043*tuck,.874+.177*reach-.071*tuck)
	if not ascending:
		t.z+=.11
		t.y+=.099*reach
	t.y-=.168*smoothstep(.49,.86,_v)
	t.z-=.135*smoothstep(.49,.90,_v)
	var foot=start.lerp(t,unlock)
	# Avoid dragging through the ledge. The support point below is fixed in
	# world space, even during the final centimetres of the approach.
	var time=_touch+.008*float(s==1)
	if _elapsed>=time:
		foot=finish
	elif _elapsed>time-.159:
		# Cubic Hermite in local space. The endpoint derivative cancels the
		# root's ballistic velocity; the toe is stationary when weight lands.
		var duration=.159
		var a=(_elapsed-time+duration)/duration
		var u=1.-(_contact-time)/FLIGHT
		var h=_height*(u-1.)+.5*39.24*FLIGHT*FLIGHT*u*(1.-u)
		var goal=Vector3(s*.154,.065-h,.546+_gap*(1.-u))
		var end_speed=Vector3(0.,-(_height/FLIGHT+.5*39.24*FLIGHT*(1.-2.*u)),-_gap/FLIGHT)
		foot=foot.lerp(goal,smoothstep(0.,1.,a))+end_speed*(a*a*(a-1.)*duration)
	if _elapsed>=_contact:foot.z=lerpf(foot.z,.523,_recovery)
	return normal.lerp(foot,_blend)

func hind(s:int,normal:Vector3)->Vector3:
	if not active:return normal
	var extend=_pulse(_v,.0,.153,.51)
	var tuck=_pulse(_v,.165,.568,.955)
	var move=Vector3(s*.155,.068-.085*extend+.284*tuck+.253*smoothstep(.5,.85,_v),-.495-.357*extend+.162*tuck)
	var start=Vector3(s*.162,.068,-.495)+_start_foot
	var unlock=smoothstep(.0,.175,_v)
	var leg=start.lerp(move,unlock)
	# Do not let the low root during take-off drag the toe below its platform.
	if _v<.25 or ascending:leg.y=maxf(leg.y,_start_foot.y+.068)
	# Keep the hind paw moving in world space while the torso stops at
	# front contact. Its own landing happens almost a tenth of a second
	# later. The cubic starts on the free-flight curve with matched velocity.
	var lead_time=.112
	var after=.091+.015*float(s==1)
	if _elapsed>_contact-lead_time:
		var duration=lead_time+after
		var ratio=clampf((_elapsed-_contact+lead_time)/duration,0.,1.)
		var u=1.-lead_time/FLIGHT
		var h=_height*(u-1.)+.5*39.24*FLIGHT*FLIGHT*u*(1.-u)
		var phase=clampf((u-.568)/(.955-.568),0.,1.)
		var flex=1.-smoothstep(.0,1.,phase)
		var rate=-6.*phase*(1.-phase)/((.955-.568)*FLIGHT)
		var fall=6.*(u-.5)*(.85-u)/(.35*.35*.35*FLIGHT)
		var first=Vector3(.155*s,.068+.284*flex+.253*smoothstep(.5,.85,u)+h,-.495+.162*flex-_gap*(1.-u))
		var velocity=Vector3(.0,_height/FLIGHT+.5*39.24*FLIGHT*(1.-2.*u)+.284*rate+.253*fall,_gap/FLIGHT+.162*rate)
		var offset=first.lerp(Vector3(s*.167,.068,-.479),smoothstep(.0,1.,ratio))
		leg=_target_foot+offset+velocity*(duration*ratio*pow(1.-ratio,2.))
	if _elapsed>=_contact:leg.z=lerpf(leg.z,-.495,_recovery)
	return normal.lerp(leg,_blend)
