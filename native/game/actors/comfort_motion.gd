extends RefCounted
## The small actions can be evaluated during transitions without interrupting
## locomotion. Kneading unloads one shoulder before the opposite wrist lifts.
var knead=0.
var press=Vector2.ZERO
var up=Vector2.ZERO
var weight_side=0.
var bird=0.
var bird_pitch=0.
var bird_yaw=0.
var chirp=0.
var yawn=0.
var jaw=0.
var ears=0.
var eyelids=0.
var nod=0.
var follow=Vector2.ZERO
var _last_bird=Vector3.ZERO
var _twitch=0.
var _turn=0.
var _previous_action=""
var _was_sleeping=false
var _relaxed=0.
var _jaw_goal=0.
var _chirping=0.

func _arc(t,a,b,c):
	return smoothstep(a,b,t)*(1.-smoothstep(b,c,t))

func _waves(t:float):
	var phi=(t-.41)*8.16+.21*sin(3.34*t)
	return .5+.5*cos(phi)

func step(cat,action:String,t:float,dt:float):
	var amount=1.-exp(-dt*10.)
	if _previous_action!=action:
		_was_sleeping=_previous_action=="sleep"
		_previous_action=action
	var m=(smoothstep(.24,.62,t)*(1.-smoothstep(4.76,5.32,t))) if action=="knead" else 0.
	knead=lerpf(knead,m,1.-exp(-dt*16.))
	var p=_waves(t) if action=="knead" else .5
	for i in 2:
		var value=p if i==0 else (1.-p)
		press[i]=smoothstep(.305,.935,value)*knead
		up[i]=(1.-smoothstep(.0,.526,value))*knead
	weight_side=lerpf(weight_side,(p*2.-1.)*knead,1.-exp(-dt*17.))
	bird=lerpf(bird,1. if action=="bird_watch" else 0.,amount)
	if action=="bird_watch":
		var delta:Vector3=cat.bird_local-Vector3(0.,1.32,.44)
		var azimuth=atan2(delta.x,maxf(.042,delta.z))
		var angle=atan2(-delta.y,maxf(.2,delta.slide(Vector3.UP).length()))
		var glance=clampf(azimuth,-.944,.944)
		var slope=clampf(angle,-.692,.45)
		follow=follow.lerp(Vector2(glance,slope),1.-exp(-dt*26.))
		bird_yaw=lerpf(bird_yaw,glance,amount)
		bird_pitch=lerpf(bird_pitch,slope,amount)
		var speed=(delta-_last_bird).length()/maxf(dt,.000001)
		_last_bird=delta
		_twitch=lerpf(_twitch,clampf(speed*.156,.0,1.),1.-exp(-dt*6.))
		var local=fposmod(t-.938,6.28)
		var signal_window=smoothstep(.0,.091,local)*(1.-smoothstep(.44,.79,local))
		_chirping=signal_window*(.5+.5*sin(48.*t))
	else:
		_twitch=lerpf(_twitch,0.,amount)
		_chirping=0.
	chirp=lerpf(chirp,_chirping,1.-exp(-dt*35.))
	ears=lerpf(ears,-.16*bird+.35*_twitch,amount)
	_turn=lerpf(_turn,.28*_twitch,amount)
	yawn=lerpf(yawn,_arc(t,.45,1.06,2.27) if action=="stretch" else 0.,amount)
	nod=(.34*cos(t*5.2)+.60)*knead-.24*yawn+.37*chirp
	if action=="hiss":_jaw_goal=.75*_arc(t,0.,.19,.88)
	elif action=="alert":_jaw_goal=.51*_arc(t,.021,.137,.423)
	elif action=="eat":_jaw_goal=.13*(.5-.5*cos(t*12.32))*smoothstep(.28,.64,t)
	elif action=="drink":_jaw_goal=.14*smoothstep(.24,.53,t)
	elif action=="lick":_jaw_goal=.255
	elif action=="wet" or action=="groom":_jaw_goal=.175*(.5+.5*sin(t*13.6))
	else:_jaw_goal=.91*yawn+.264*chirp
	jaw=lerpf(jaw,_jaw_goal,1.-exp(-dt*31.))
	eyelids=clampf(.46*knead+.96*yawn,0.,1.)

func paw(idx:int,s:int,p:Vector3)->Vector3:
	var height=.068+.089*up[idx]
	var push=.012*press[idx]-.026*up[idx]
	var target=Vector3(s*(.141+.017*press[idx]),height,.453+push)
	return p.lerp(target,knead)

func tail(t:float):
	var quiet=.13+.15*_twitch
	return bird*quiet*sin(12.8*t)*(.5+.5*sin(t*3.35))+.052*knead*sin(5.6*t)
