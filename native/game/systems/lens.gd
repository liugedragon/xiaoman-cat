extends Camera3D
var yaw=.29
var goal_yaw=.29
var elevation=.173
var goal_elevation=.173
var distance=4.9
var goal_distance=4.9
var focus=Vector3(0,.80,.105)
var slide=Vector2.ZERO
var shift=0.
var portrait=0.
var reaction_close=0.
var film=false
var assist=true
var framing=0.
var jump_follow=0.
var target_cam=Vector3.ZERO
var aperture_bias=1.
var aperture=true
var dof=CameraAttributesPractical.new()
func _ready():
	fov=31.2
	near=.042
	far=75.
	current=true
	attributes=dof
	dof.dof_blur_far_enabled=true
	dof.dof_blur_far_transition=3.8
	dof.dof_blur_amount=.112
	dof.dof_blur_near_enabled=false

func reset_cam():
	assist=true
	goal_yaw=.29
	goal_elevation=.173
	goal_distance=4.9
	slide=Vector2.ZERO
# Normal gameplay always tracks the cat. Automatic framing is allowed to
# change the angle and zoom only up to the first direct camera gesture.
const DEFAULT_FOV=31.2
const SAFE_X=7.82
const REAR=-4.13
const FRONT=7.29
var transition_width=0.
var knead_follow=0.
var wall_lens=0.
var manual_offset=Vector3.ZERO
var last_subject=Vector3(0,.8,.105)
var eased_lift=0.

func _take_control():
	if not assist:return
	goal_yaw=yaw
	goal_elevation=elevation
	goal_distance=distance
	# Carry the outgoing composition instead of snapping to the cat's center.
	manual_offset=(focus-last_subject).limit_length(1.52)
	assist=false
	framing=0.
	jump_follow=0.
	portrait=0.
	knead_follow=0.
	transition_width=0.

func drag(delta:Vector2,right:bool):
	_take_control()
	if right:
		slide.x=clampf(slide.x-delta.x*.00103*distance,-1.48,1.48)
		slide.y=clampf(slide.y+delta.y*.00103*distance,-1.05,1.05)
	else:
		goal_yaw-=delta.x*.0063
		goal_elevation=clampf(goal_elevation+.00431*delta.y,-.067,1.295)

func zoom(d):
	_take_control()
	goal_distance=clampf(goal_distance*exp(.105*d),1.55,6.8)

func _orbit_limit(target:Vector3,view:Vector3) -> float:
	var d=distance
	if absf(view.x)>.00001:
		d=minf(d,(SAFE_X-signf(view.x)*target.x)/absf(view.x))
	if view.z>.00001:
		d=minf(d,(FRONT-target.z)/view.z)
	elif view.z<-.00001:
		d=minf(d,(REAR-target.z)/view.z)
	if view.y<-.00001:d=minf(d,(.151-target.y)/view.y)
	elif view.y>.00001:d=minf(d,(9.723-target.y)/view.y)
	return maxf(.095,d)

func _arc_target(life)->Vector3:
	var l=life.lookout
	var floor_point:Vector3=l.floor_point
	var top_point:Vector3=l.shelf_point
	var age:float=life.age
	if life.action=="bird_watch":
		# The two subjects share a diagonal. Keep both the ear tips and the
		# close edge of the platform in frame while the sparrow moves.
		return top_point+Vector3(.36,.845,-.744)
	if life.action=="perch_turn":
		var u=smoothstep(.0,.98,age)
		return (top_point+Vector3(.36,.845,-.744)).lerp(top_point+Vector3(.055,.774,.55),u)
	var up=life.action=="jump_up"
	var prep=l.UP_PREP if up else l.DOWN_PREP
	var t=age-prep
	# Lead the rising shoulder by about one camera-filter time constant.
	# The peak is computed from the same gravity and ledge height as the jump.
	var flight=l.UP_CONTACT-l.UP_PREP if up else l.DOWN_CONTACT-l.DOWN_PREP
	var vertical=top_point.y-floor_point.y
	var apex=clampf(.5+(vertical if up else -vertical)/(l.GRAVITY*flight*flight),.12,.88)
	var peak=lerpf(floor_point.y,top_point.y,apex if up else 1.-apex)+.5*l.GRAVITY*flight*flight*apex*(1.-apex)
	var launch=floor_point+Vector3(0.,.653,-.196)
	var landing=top_point+Vector3(.055,.774,.55)
	var center=launch.lerp(landing,smoothstep(-.155,flight+.125,t) if up else 1.-smoothstep(-.12,flight+.1,t))
	var summit=flight*apex-.028
	var first=launch.y if up else landing.y
	var last=landing.y if up else launch.y
	var anticipation=smoothstep(-.182,summit,t)
	var settling=smoothstep(summit-.004,flight+.081,t)
	center.y=lerpf(lerpf(first,peak+.36,anticipation),last,settling)
	return center

func _guide_frame(cat,anchor:Vector3,view:Vector3,side:Vector3,room_to_eye:float,smallest_fov:float) -> Vector2:
	# Fit the actual animated skull and four paws to a safe rectangle. The
	# toolbar is taller than the top chrome, so the bottom margin is larger.
	var top=view.cross(side).normalized()
	var ear=cat.skull.global_transform
	var body=cat.global_transform
	var points=[ear*Vector3(-.264,.357,-.051),ear*Vector3(.264,.357,-.051),ear*Vector3(0.,-.06,.329)]
	for i in 2:
		points.append(body*(cat.front_paws[i]+Vector3(0,-.07,.15)))
		points.append(body*(cat.hind_paws[i]+Vector3(0,-.07,.132)))
	var lower=-.622 if not film else -.865
	var upper=.824 if not film else .881
	if portrait>.0:
		lower=lerpf(lower,-.673,portrait)
		upper=lerpf(upper,.852,portrait)
	var tall=-99.
	var bottom=99.
	var tall_d=1.
	var bottom_d=1.
	for pt in points:
		var delta:Vector3=pt-anchor
		var y=delta.dot(top)
		var depth=maxf(.3,room_to_eye-view.dot(delta))
		if y>tall:
			tall=y
			tall_d=depth
		if y<bottom:
			bottom=y
			bottom_d=depth
	var optical=maxf(tan(deg_to_rad(smallest_fov*.5)),(tall-bottom)/(upper*tall_d-lower*bottom_d))
	var ymin=tall-upper*tall_d*optical
	var ymax=bottom-lower*bottom_d*optical
	var shift_guide=clampf(0.,minf(ymin,ymax),maxf(ymin,ymax))
	return Vector2(clampf(shift_guide,-1.2,1.2),minf(51.,rad_to_deg(atan(optical))*2.))

func tick(delta:float,life,cat,room,open:bool):
	var k=1.-exp(-delta*13.)
	var act=life.action
	var lookout=life.in_perch_sequence()
	var arriving=act=="walk" and life.destination=="jump_up"
	var assisted=assist and life.state.get("assist",true)
	var lead=1. if lookout else 0.
	if arriving:
		lead=1.-smoothstep(1.52,3.92,cat.position.distance_to(life.lookout.floor_point))
	var jump=act in ["jump_up","jump_down"]
	var widen=lead
	if act=="bird_watch":widen=0.
	if act=="perch_turn":widen=smoothstep(.0,.62,life.age)
	framing=lerpf(framing,lead if assisted else 0.,1.-exp(-delta*3.85))
	transition_width=lerpf(transition_width,widen if assisted else 0.,1.-exp(-delta*(5.25 if jump else 3.38)))
	var knead=1. if act=="knead" else 0.
	if act=="walk" and life.destination=="knead":
		knead=1.-smoothstep(.76,2.35,cat.position.distance_to(life.props.bed.global_position))
	knead_follow=lerpf(knead_follow,knead if assisted else 0.,1.-exp(-delta*4.43))
	var yaw_to=lerp_angle(lerp_angle(goal_yaw,.104,knead_follow),-.906,framing)
	yaw=lerp_angle(yaw,yaw_to,k)
	var target_el=lerpf(lerpf(goal_elevation,.417,knead_follow),.229,framing)
	elevation=lerpf(elevation,target_el,k)
	jump_follow=lerpf(jump_follow,1. if lookout and assisted else 0.,1.-exp(-delta*7.6))
	var close=cat.sticker=="face" and not film and assisted and not open and absf(goal_distance-4.9)<.05 and slide==Vector2.ZERO
	portrait=lerpf(portrait,1. if close else 0.,1.-exp(-delta*(6.9 if close else 3.55)))
	var can_close=assisted and not open and not film and absf(goal_distance-4.9)<.05 and slide==Vector2.ZERO
	var expressive=can_close and act=="hiss" and not lookout
	reaction_close=lerpf(reaction_close,1. if expressive else 0.,1.-exp(-delta*(6.25 if expressive else 3.27)))
	if not assist:reaction_close=0.
	var desired=lerpf(goal_distance-.99*portrait,4.49,knead_follow)
	desired=lerpf(desired,2.58,reaction_close)
	desired=lerpf(desired,5.256,framing)+.795*transition_width
	distance=lerpf(distance,desired,k)
	var from=Vector3(sin(yaw)*cos(elevation),sin(elevation),cos(yaw)*cos(elevation))
	var right=Vector3(cos(yaw),0,-sin(yaw))
	var head:Vector3=cat.skull.global_position
	var hand=clampf((3.95-distance)/2.,0.,1.)
	var middle=cat.global_position+Vector3(0,.719-.27*cat.crouch-.39*cat.lying-.14*cat.dive-.13*cat.stretch,.175)
	if life.action in ["dig","scoop","pounce"]:middle.y-=.13
	middle.y+=.031*cat.sit+.035*portrait
	if life.action=="box":middle.y+=.055
	if act=="knead":middle.y-=.059
	if act in ["track_lure","hold_lure","strike_lure","creep_lure"]:
		var poi=life.lure.last_seen
		var aim=(poi-cat.global_position).limit_length(1.76)
		middle+=aim*.24
	last_subject=middle.lerp(head+Vector3(0,.018,.05),hand*.91*(1.-portrait))
	last_subject=last_subject.lerp(head+Vector3(0.,-.076,.073),reaction_close*.91)
	var anchor:Vector3=last_subject
	if lookout and assisted:anchor=anchor.lerp(_arc_target(life),framing)
	if not assist:
		manual_offset*=exp(-delta*3.71)
		anchor+=manual_offset
	else:
		manual_offset=Vector3.ZERO
	focus=focus.lerp(anchor,1.-exp(-delta*(11.5 if jump else lerpf(6.7,5.11,jump_follow))))
	shift=lerpf(shift,.146 if open else .0,k)
	var target=focus+right*(slide.x+shift*distance)+Vector3.UP*slide.y
	target=target.clamp(Vector3(-7.,.18,-3.843),Vector3(7.,7.96,6.8))
	# On a low angle slide the eye up, rather than pulling it into the subject.
	if from.y<0.:
		target.y=maxf(.152-from.y*distance,target.y)
	var d=_orbit_limit(target,from)
	var angle=DEFAULT_FOV+transition_width*2.31
	var guided=assisted and (lookout or act in ["walk","knead"] or portrait>.01 or transition_width>.18)
	var correction=Vector2(0.,angle)
	if guided:
		correction=_guide_frame(cat,target,from,right,d,angle)
	eased_lift=lerpf(eased_lift,correction.x,1.-exp(-delta*19.))
	if absf(correction.x)>absf(eased_lift) and guided:eased_lift=correction.x
	target+=from.cross(right)*eased_lift
	target=target.clamp(Vector3(-7.,.16,-3.86),Vector3(7.,8.,6.8))
	d=_orbit_limit(target,from)
	# A wall may prevent the requested orbit radius. Widen the projection to
	# keep subjects framed while never placing the camera through a wall.
	var adjusted=rad_to_deg(atan(tan(deg_to_rad(correction.y*.5))*distance/maxf(d,.16)))*2.
	var extra=minf(87.,adjusted)-angle
	wall_lens=lerpf(wall_lens,extra,1.-exp(-delta*14.))
	if extra>wall_lens:wall_lens=extra
	fov=clampf(angle+wall_lens,DEFAULT_FOV,87.)
	target_cam=target
	global_position=target+d*from
	global_position.y=maxf(.152,global_position.y)
	if life.lookout.available:
		var diff=(global_position-life.lookout.center).abs()
		var half=life.lookout.dimensions*.5
		if diff.x<half.x+.17 and diff.z<half.z+.17:
			global_position.y=maxf(life.lookout.center.y+.116,global_position.y)
	look_at(target)
	room.apply_camera(self)
	dof.dof_blur_far_enabled=aperture and life.state.quality>0
	dof.dof_blur_far_distance=maxf(1.,(global_position-cat.global_position).length()+.42)
	dof.dof_blur_amount=((.125 if film else .058)+hand*.066)*aperture_bias*(1.-.82*framing)
	dof.dof_blur_far_distance+=.98*framing
