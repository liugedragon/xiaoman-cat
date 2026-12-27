extends RefCounted
## Surface-aware foot placement. The root follows the approved route; limb targets
## are re-expressed in the cat's current coordinate system each frame.
const BASE=[.065,.065,.068,.068]
const SPEED_LIMIT=5.45
const PLANTED=.009
var phase_velocity:=0.
var travel:=Vector3.ZERO
var angular:=0.
var phase_scale:=1.
var tuck:=0.
var is_new:=true
var action:=""
var _smooth_velocity:=Vector3.ZERO
var _smooth_angular:=0.0
var _prior_pos:=Vector3.ZERO
var _dt=0.
var _position:=PackedVector3Array()
var _momentum:=PackedVector3Array()
var _dishes:=PackedVector3Array()
var _anchor:=PackedVector3Array()
var _locked:=[false,false,false,false]
var _reset:=[true,true,true,true]
var _flight:=[0.,0.,0.,0.]
var _duration:=[.15,.15,.15,.15]
var _body:Transform3D
var _inverse:Transform3D
var _teleport:=false
var _bed=null
var _box=null
var _table_center:=Vector3.ZERO
var _table_half:=Vector3.ZERO
var _turn_steps:=0.
var _cycle:=0.
var _step_period:=.0
var _weight_leg:=-1
var _fore_axis:=Vector3.FORWARD
var _side_axis:=Vector3.RIGHT
var _near_bed:=false
var _sole_width:=.078
var _sole_length:=.056
var _sole_forward:=Vector2(-.005,-.007)
var _arch:=.007
var _near_box:=false
var _near_tray:=false
var _near_floor:=false
var _tray:=Vector3.ZERO
var _bed_space:=Transform3D.IDENTITY
var _box_space:=Transform3D.IDENTITY
var _launch=PackedVector3Array()
var _preparing:=false
var _prepare_time:=0.
var _load_diagonal:=0
var _transfer:=-1
var _transfer_age:=0.

func _init():
	for i in 4:
		_position.append(Vector3.ZERO)
		_momentum.append(Vector3.ZERO)
		_anchor.append(Vector3.ZERO)

func start(cat,key:String,_t:float,dt:float,speed:float,turn:float):
	_body=cat.global_transform
	_inverse=_body.affine_inverse()
	_dt=maxf(.00001,dt)
	_bed=cat.room_items.get("bed")
	_box=cat.room_items.get("box")
	_table_center=cat.perch_center
	_table_half=cat.perch_size*.5
	_near_floor=not cat.room_items.is_empty()
	_near_bed=is_instance_valid(_bed) and _body.origin.distance_squared_to(_bed.global_position)<5.95
	_near_box=is_instance_valid(_box) and _body.origin.distance_squared_to(_box.global_position)<6.4
	if _near_bed:
		_bed_space=_bed.global_transform.affine_inverse()
		_fore_axis=_bed_space.basis*_body.basis.z
		_side_axis=_bed_space.basis*_body.basis.x
		# Effective sole, measured horizontally at the highest point that
		# can carry the rim. The two spotted meshes have longer digits.
		match cat.active_style:
			6:
				_sole_width=.064
				_sole_length=.068
				_sole_forward=Vector2(.009,.008)
				_arch=.010
			7:
				_sole_width=.047
				_sole_length=.049
				_sole_forward=Vector2(.023,.010)
				_arch=.008
			_:
				_sole_width=.078
				_sole_length=.056
				_sole_forward=Vector2(-.005,-.007)
				_arch=.007
	var fold=0.
	if _near_box:
		_box_space=_box.global_transform.affine_inverse()
		var local=_box_space*_body.origin
		if absf(local.x)<.70 and key=="walk":
			# Fold the haunches inward before rotating inside the carton.
			fold=1.-smoothstep(.396,.682,absf(local.z))
		elif key=="crawl" and absf(local.x)<1.36:
			# A low retreat near the box can sweep the pelvis past the door.
			var rump=_box_space*(_body*Vector3(0.,.68,-.794))
			fold=1.-smoothstep(.035,.167,absf(rump.z-.637))
	tuck=lerpf(tuck,fold,1.-exp(-dt*17.))
	_dishes.clear()
	for key_name in ["food","water"]:
		var dish=cat.room_items.get(key_name)
		if is_instance_valid(dish) and _body.origin.distance_squared_to(dish.global_position)<2.88:
			_dishes.append(_inverse*dish.global_position)
	var tray=cat.room_items.get("litter")
	_near_tray=is_instance_valid(tray) and _body.origin.distance_squared_to(tray.global_position)<4.9
	if _near_tray:_tray=tray.global_position
	var displacement=_body.origin-_prior_pos
	_teleport=is_new or displacement.length()>.44 or dt>.235
	# Remember where the paws actually ended the approach. Starting a leap
	# from the old ideal walk phase can place them centimetres away in one frame.
	var leap=key in ["jump_up","jump_down"]
	if leap and action!=key:
		_launch=_position.duplicate()
		_load_diagonal=0 if _launch[0].y+_launch[3].y<=_launch[1].y+_launch[2].y else 1
	_prepare_time=_t
	_preparing=leap and not _teleport and _t<.315 and _launch.size()==4
	angular=turn if not _teleport else 0.
	travel=(_inverse.basis*displacement).slide(Vector3.UP)/_dt
	# Isolated pose previews drive stride through speed without translating the root.
	if _teleport or (travel.length_squared()<.00001 and speed>.02 and absf(angular)<.005):
		travel=Vector3.BACK*speed
	if key in ["jump_up","jump_down"]:travel=Vector3.ZERO
	var response=1.-exp(-dt*32.)
	if _teleport:
		_smooth_velocity=travel
		_smooth_angular=angular
	else:
		_smooth_velocity=_smooth_velocity.lerp(travel,response)
		_smooth_angular=lerpf(_smooth_angular,angular,response)
	travel=_smooth_velocity
	angular=_smooth_angular
	phase_velocity=maxf(travel.length(),absf(angular)*.56)
	# A pivot needs shorter and slightly wider steps. Long linear strides let
	# the trailing paw stay locked well past the centreline on quarter turns.
	_turn_steps=smoothstep(.39,3.12,absf(angular))
	phase_scale=lerpf(clampf(.53+.382*phase_velocity,.53,1.08),.675,_turn_steps)
	_step_period=TAU*phase_scale/(7.8*maxf(.1,phase_velocity))
	_cycle=cat.walk_cycle/TAU+phase_velocity*dt*7.8/(phase_scale*TAU)
	_weight_leg=-1
	_transfer=-1
	if key in ["walk","crawl","perch_turn"]:
		# The four contacts are staggered by roughly a quarter-cycle.
		# Preserve one weight-bearing foot through a rise from sitting.
		var phase=fposmod(_cycle+.17-lerpf(.173,.091,_turn_steps),1.)
		if phase<.265:_weight_leg=0
		elif phase<.50:_weight_leg=3
		elif phase<.765:_weight_leg=1
		else:_weight_leg=2
		# A stride phase is only a prediction. After leaving a seated wash,
		# the predicted support may still be high at the mouth. Delay the
		# last grounded paw's lift while another paw is on its way down.
		if not _teleport and key=="walk" and (_t<.32 or (_near_bed and absf(angular)>.44)) and _locked.count(true)==1:
			var support=_locked.find(true)
			var last=_inverse*_anchor[support]
			if _transfer_age<.236 and absf(last.x)<.301 and absf(last.z)<.75:
				_transfer=support
				_transfer_age+=dt
		else:_transfer_age=.0
	_prior_pos=_body.origin
	action=key
	is_new=false

func stride_offset(raw:Vector2,x:float,z:float) -> Vector3:
	var vel=travel+Vector3(z,0.,-x)*angular
	var speed=maxf(.0001,phase_velocity)
	var factor=minf(1.,vel.length()/speed)
	var horizontal=vel.limit_length(speed)*raw.x/maxf(speed,.34)
	var rise=raw.y*lerpf(.68,1.,factor)
	if _turn_steps>.001:
		# Rotate the planted foot about the centre of the turn. During the
		# next swing its world-space progress follows an eased arc.
		var side=signf(x)
		var u=fposmod(_cycle+.17+(.5 if side>0. else 0.)+(.2212 if z<0. else 0.),1.)
		var stance=.435
		var q=clampf((u-stance)/(1.-stance),0.,1.)
		var swing=smoothstep(.0,1.,q)
		var advance=(.5*stance-u+swing)*_step_period
		var neutral=Vector3(side*.239,0.,z-signf(z)*.034)
		var goal=neutral.rotated(Vector3.UP,advance*angular)+travel*advance
		goal.x=side*clampf(side*goal.x,.101,.363)
		horizontal=horizontal.lerp(goal-Vector3(x,0.,z),_turn_steps)
		rise=lerpf(rise,.091*pow(maxf(0.,sin(PI*q)),1.61),_turn_steps)
	return horizontal+Vector3.UP*rise

# Heights along the inside roll of the bed in local coordinates.
# A continuous slope keeps a planted heel from riding the entire outer lip.
func _inner_roll(d:float) -> float:
	if d<=.606:return .145
	if d<.645:return lerpf(.145,.157,(d-.606)/.039)
	if d<.695:return lerpf(.157,.200,(d-.645)/.050)
	if d<.752:return lerpf(.200,.245,(d-.695)/.057)
	return lerpf(.245,.262,clampf((d-.752)/.038,0.,1.))

func _height(p:Vector3,idx:int=0) -> float:
	var edge=maxf(absf(p.x)-2.29,absf(p.z)-1.575)
	var height=-.0145*smoothstep(.062,.165,edge) if _near_floor else 0.
	if _near_bed:
		var h=_bed_space*p
		if absf(h.x)<1.13 and absf(h.z)<1.06:
			# The pad is 4–5 cm across. Account for the leading edge and
			# heel when climbing the bolster, not just its centre sample.
			var r=pow(pow(absf(h.x),2.63)+pow(absf(h.z/.889),2.63),1./2.63)
			var cushion=.123+.036*pow(minf(1.,(r+.039)/.70),3.)-.004*cos(16.*r)
			if r<.46:
				height=cushion
			else:
				var grad=Vector3(signf(h.x)*pow(absf(h.x)/r,1.63),0.,signf(h.z)*pow(absf(h.z/.889)/r,1.63)/.889)
				var lateral=grad.dot(_side_axis)
				var lengthwise=grad.dot(_fore_axis)
				var span=Vector2(.088*lateral,.115*lengthwise).length()
				var rim=lerpf(cushion,.265,smoothstep(.613,.793,r+span))
				if r<.772:
					var contact=r+Vector2(_sole_width*lateral,_sole_length*lengthwise).length()
					contact+=lengthwise*(_sole_forward.x if idx<2 else _sole_forward.y)
					var inner=maxf(cushion,minf(.266,_inner_roll(contact)+_arch))
					var load=smoothstep(.514,.556,r)*(1.-smoothstep(.738,.772,r))
					rim=lerpf(rim,minf(inner,rim),load)
					if action=="knead" and idx<2:
						# The flexed toes spread just beyond the pad during a press.
						rim+=.009*smoothstep(.454,.511,r)*(1.-smoothstep(.54,.59,r))
				height=lerpf(rim,height,smoothstep(.876,.944,r-span))
				# An outward-pointing heel can roll off the bolster before
				# the toe box clears it. Sample the rear support edge and
				# retain the full span for toes pointing back into the bed.
				if r>.886 and lengthwise>.12:
					var roll=smoothstep(.886,.957,r)*(1.-smoothstep(.997,1.048,r))
					height-=roll*smoothstep(.12,.71,lengthwise)*minf(.030,maxf(.0,height-.026))
	if _near_box:
		var h=_box_space*p
		if absf(h.x)<.81 and absf(h.z)<.853:
			# Bottom panel, its central tape, and the inclined entrance
			# flap have separate surfaces. The flap falls at tan(0.19).
			var lift=.018+.004*(1.-smoothstep(.136,.185,absf(h.x+.14)))
			if h.z>.511 and absf(h.x)<.58:
				var ramp=clampf(.03915-.19232*(h.z-.745),.026,.053)
				lift=lerpf(lift,ramp,smoothstep(.513,.577,h.z))
				lift=lerpf(lift,height,smoothstep(.823,.853,h.z))
			height=maxf(height,lift)
	if _table_center.y>.1:
		var rel=(p-_table_center).abs()
		if rel.x<_table_half.x and rel.z<_table_half.z and p.y>_table_center.y-.31:
			height=maxf(height,_table_center.y)
	return height

func _floor(local:Vector3,idx:int):
	var toe=_body*(local+Vector3(0.,0.,.048))
	var floor_y=_height(toe,idx)-_body.origin.y
	# Match the sole in bind space. 0.4 mm of the old plant was inside the rug.
	return floor_y+BASE[idx]+.0021

func reset():
	for n in 4:
		_locked[n]=false
		_reset[n]=true
		_flight[n]=0.

# Keep the heel, toes and hock outside the lowered entrance of the tray.
# The taller leg extends backwards relative to the wrist during turns.
func _clear_tray(p:Vector3,idx:int)->Vector3:
	if not _near_tray or p.y>.338:return p
	var q=_body*p-_tray
	if q.x<-.99 or absf(q.z)>1.11:return p
	var axis=_body.basis.z.x
	var radius=.75+maxf(.116*axis,(-.135 if idx>=2 else -.048)*axis)
	var depth=maxf(.0,radius+q.x)*(1.-smoothstep(.293,.338,p.y))
	depth*=1.-smoothstep(.94,1.108,absf(q.z))
	if depth<=.0:return p
	var side=-1. if idx%2==0 else 1.
	var dx=_body.basis.x.x*depth
	var x1=side*maxf(.105,side*(p.x-dx))
	var excess=depth-(p.x-x1)*_body.basis.x.x
	p.x=x1
	if absf(axis)>.08:p.z-=excess/axis
	return p

func _clear_dishes(p:Vector3,side:float)->Vector3:
	# Rejecting overlap in X alone can put a fixed-width toe back through
	# the rim at an oblique angle. Solve circle and stance limits together.
	if p.y>.277:return p
	for dish in _dishes:
		var dx=p.x-dish.x
		var dz=p.z+.071-dish.z
		var rad=.443
		var d=dx*dx+dz*dz
		if d>=rad*rad:continue
		var scale=rad/sqrt(maxf(d,.00001))
		var x=side*maxf(.102,side*(dish.x+dx*scale))
		var left=sqrt(maxf(.0,rad*rad-(x-dish.x)*(x-dish.x)))
		p.x=x
		p.z=dish.z-.071+left*(1. if dz>.0 else -1.)
	return p

func _separate(p:Vector3,idx:int)->Vector3:
	var side=-1. if idx%2==0 else 1.
	p.x=side*maxf(side*p.x,.102)
	p=_clear_tray(p,idx)
	if not _dishes.is_empty():p=_clear_dishes(p,side)
	if idx>=2:
		var leading=_inverse*_position[idx-2]
		var clearance=1.-pow((leading.x-p.x)/.191,2)-pow((leading.y-p.y)/.136,2)
		if clearance>.0 and leading.z>-.055:
			p.z=minf(p.z,leading.z-.238*sqrt(clearance))
	return p

## Keep the weight-bearing paw still. When a turn is too tight or a new
## stance is out of reach, release one foot, follow a lift arc, then plant it.
func contact(_cat,idx:int,desired:Vector3,free:bool,curved:bool=false) -> Vector3:
	var base:float=BASE[idx]
	var p=desired
	var manual=curved or action in ["jump_up","jump_down"]
	var rigid=not free and not manual
	var support_due=rigid and (idx==_transfer or (idx==_weight_leg and desired.y<base+.072))
	if support_due:p.y=base
	var side=-1. if idx%2==0 else 1.
	if rigid:
		if _near_box and action=="walk":
			p.z*=1.-.205*tuck
			p.x*=1.-.14*tuck
		p=_separate(p,idx)
		p.y+=_floor(p,idx)-base
	var raw=_body*p
	var prev=_position[idx]
	if _preparing:
		# The previously loaded diagonal waits until the first pair is
		# touching down. Downward jumps have less time to square up.
		var front=idx<2
		var loaded=(idx if front else idx^1)%2==_load_diagonal
		var width=.099 if action=="jump_up" else .069
		var delay=(.057 if action=="jump_up" else .032) if loaded else .0
		var u=clampf((_prepare_time-delay)/width,.0,1.)
		var seed=_launch[idx]
		var stride=(raw-seed).slide(Vector3.UP).length()
		# The wooden floor by the cabinet is below the rug. Keep the
		# support heel on that surface while the back is rounding.
		if action=="jump_up":
			raw.y-=.0124*(1.-smoothstep(.167 if front else .26,.315,_prepare_time))
		raw=seed.lerp(raw,smoothstep(0.,1.,u))
		if stride>.064:raw.y+=.041*sin(PI*u)*smoothstep(.064,.178,stride)
		p=_inverse*raw
	if _teleport or _reset[idx]:
		_locked[idx]=false
		_flight[idx]=0.
		_position[idx]=raw
		_momentum[idx]=Vector3.ZERO
		_reset[idx]=false
		return p
	var was_support=_locked[idx]
	var planted=rigid and (desired.y<=base+PLANTED or support_due)
	var gap=(raw-_anchor[idx]).slide(Vector3.UP).length()
	var crossed=false
	if not planted:
		if rigid and _locked[idx]:
			var release=smoothstep(base+.004,base+.079,desired.y)
			raw.x=lerpf(prev.x,raw.x,release)
			raw.z=lerpf(prev.z,raw.z,release)
		_flight[idx]=0.
		_locked[idx]=false
	elif _locked[idx]:
		var tolerance=.146 if phase_velocity>.14 else .064
		var other=idx^1
		var other_contact=(_flight[other]<=0. and _locked[other])
		var anchored=action in ["sit","idle","stretch","sleep","lean","alert","reach","lick","remove","groom","wet","scoop","crawl","knead","bird_watch"]
		var can_move=(other_contact or gap>.23 or (not anchored and _flight[other]<=0.)) and (not support_due or gap>.263)
		var support=_inverse*_anchor[idx]
		var inward=maxf(.0,side*(travel.x+support.z*angular))
		var must_lift=side*support.x < .103+inward*.013
		if must_lift or (can_move and idx!=_transfer and (gap>tolerance or absf(raw.y-_anchor[idx].y)>.066)):
			_locked[idx]=false
			_duration[idx]=lerpf(clampf(.093+gap*.125,.10,.153),.082,_turn_steps)
			_flight[idx]=_duration[idx]
			_anchor[idx]=prev
		else:
			raw=_anchor[idx]
	if planted and not _locked[idx] and _flight[idx]>0.:
		var u=clampf(1.-_flight[idx]/_duration[idx],0.,1.)
		var start=_anchor[idx]
		raw=start.lerp(raw,smoothstep(0.,1.,u))
		raw.y+=.055*sin(u*PI)
		_flight[idx]=maxf(0.,_flight[idx]-_dt)
		crossed=true
	if planted and not _locked[idx] and _flight[idx]<=0. and not crossed:
		_locked[idx]=true
		raw.y=_body.origin.y+_floor(p,idx)
		_anchor[idx]=raw
	# Abrupt command switches must not move a paw all the way across the cat
	# in one simulation tick. Priority events still get the short swipe timing.
	var lim=9.4 if action in ["reach","lick","remove"] else SPEED_LIMIT
	if action in ["jump_up","jump_down"]:lim=20.
	if rigid:lim=lerpf(clampf(phase_velocity*3.90,4.68,7.24),6.12,_turn_steps)
	var step=(raw-prev)/_dt
	if step.length_squared()>lim*lim:
		step=step.limit_length(lim)
		_locked[idx]=false
	if rigid and not (was_support and _locked[idx]):
		# Absorb sudden reversals in the ankle while it is unloaded. Project
		# back to the floor before establishing the next fixed support point.
		var blend=1.-exp(-_dt*41.)
		var vel=_momentum[idx].lerp(step,blend)
		if _locked[idx]:
			vel.y=step.y
		elif vel.y<.0 and step.y>.0:
			vel.y=step.y*blend
		if action=="walk" and vel.y<-.01 and _flight[idx]<=.0 and not support_due:
			# Brake the airborne carpus before load, instead of cancelling
			# horizontal velocity on the first frame of the next stance.
			var approach=lerpf(.44,1.,smoothstep(.001,.053,desired.y-base))
			vel.x*=approach
			vel.z*=approach
		step=vel
	p=_inverse*(prev+step*_dt)
	if idx<2 and ((curved and action!="scoop") or action in ["drink","jump_up","jump_down"]):
		# In the first lift after a sharp approach, keep the digging toes
		# on their own side even while the scripted arc clears the lip.
		p.x=side*maxf(side*p.x,.096)
	if rigid:
		var safe=_separate(p,idx)
		if (safe-p).length_squared()>.000004:_locked[idx]=false
		p=safe
		var min_y=_floor(p,idx)
		if _locked[idx] or support_due:
			p.y=maxf(min_y,prev.y-_body.origin.y-.067)
		else:
			p.y=maxf(p.y,min_y)
		var next_world=_body*p
		# An abrupt rise at the edge of a pillow warrants lifting before
		# continuing horizontally. Limit translational snapping on steps.
		var rise=minf(.106,4.25*_dt)
		if next_world.y>prev.y+rise:
			var max_y=prev.y-_body.origin.y+rise
			var prior=_inverse*prev
			var end=1.
			var start=.0
			for _i in 5:
				var u=(start+end)*.5
				if _floor(prior.lerp(p,u),idx)>max_y:end=u
				else:start=u
			p=prior.lerp(p,start)
			p.y=maxf(_floor(p,idx),max_y)
	_position[idx]=_body*p
	if _locked[idx]:
		_anchor[idx]=_position[idx]
		_momentum[idx]=Vector3.ZERO
	else:
		_momentum[idx]=((_position[idx]-prev)/_dt).limit_length(lim)
	return p
