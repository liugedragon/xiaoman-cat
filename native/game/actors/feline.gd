extends Node3D
const furshader=preload("res://actors/coat.gdshader")
const eyeshader=preload("res://actors/eye.gdshader")
const port=preload("res://art/mackerel_head.png")
const tom_face=preload("res://art/tom_ref.png")
const tom_hiss=preload("res://art/hiss_ref.png")
var hiss_open=0.
var pinned_ears=0.
var mouth=preload("res://actors/maw.gd").new()
const coat=preload("res://art/mackerel_coat.png")
var bones=[]
var rest=[]
var mats=[]
var eye_materials=[]
var rig:=Skeleton3D.new()
var skull:=Node3D.new()
var note=preload("res://actors/sticker.gd").new()
var paper_motion=preload("res://actors/paper_motion.gd").new()
var touch=preload("res://actors/stroking.gd").new()
var fur:MeshInstance3D
var tongue:MeshInstance3D
var timer=0.0
var walk_cycle=0.0
var next_blink=2.17
var jump_start_global:=Vector3.ZERO
var jump_goal_global:=Vector3.ZERO
var bird_local:=Vector3(0.,2.,3.)
var jaw_open:=0.
var flex_toes:=Vector2.ZERO
var perch_center:=Vector3.ZERO
var perch_size:=Vector3(2.15,1.10,1.85)
var lure_local:=Vector3(0,.15,.95)
var lid_close=0.
var daylight=1.
var balance=0.
var lift=0.0
var stretch=0.0
var dive=0.0
var sit=1.0
var crouch=0.0
var lying=0.0
var gait=0.0
var head_yaw=0.0
var pitch=0.0
var tilt=0.0
var hind_paws=[Vector3.ZERO,Vector3.ZERO]
var front_paws=[Vector3.ZERO,Vector3.ZERO]
var sticker=""
var side=-1
var pads=preload("res://actors/footwork.gd").new()
var spine=preload("res://actors/spine_follow.gd").new()
var shoulders=preload("res://actors/shoulder.gd").new()
var jump=preload("res://actors/perch_motion.gd").new()
var comfort=preload("res://actors/comfort_motion.gd").new()
var _dig_clock=0.
var _last_action=""
var _last_heading:=0.0
var _turn_rate:=0.0
var _turn_step:=0.0
var _stiffness:=0.0
var _seated_warning:=0.0
var _brace_side:=1.0
var _dig_weight:=0.0
var _scoop_proximity:=0.0
var _spring:=0.
var _twitch_phase:=0.
var _tail_dir:=PackedVector3Array()
var _sweep:=0.
var _lure_focus:=0.
var _flick:=0.
var active_style=0
var cruising=0.
var study_coats={}
var gaze=Vector2.ZERO

func P(a)->Vector3:
	return Vector3(a[0],a[1],a[2])

func _ready():
	paper_motion.actor=self
	rig.name="ShorthairSkeleton"
	add_child(rig)
	bones=JSON.parse_string(FileAccess.get_file_as_string("res://actors/bind07.json"))
	var bind=Skin.new()
	for id in bones.size():
		rig.add_bone(bones[id][0])
		rig.set_bone_rest(id,Transform3D.IDENTITY)
		bind.add_bind(id,Transform3D.IDENTITY)
		rest.append([P(bones[id][1]),P(bones[id][2])])
	for key in ["cat","guard"]:
		var item=MeshInstance3D.new()
		rig.add_child(item)
		item.skeleton=".."
		item.name="Coat" if key=="cat" else "GuardHairs"
		item.skin=bind
		item.mesh=load("res://actors/"+key+".res")
		item.extra_cull_margin=3.0
		var m=ShaderMaterial.new()
		m.shader=furshader
		m.set_shader_parameter("face_map",port)
		m.set_shader_parameter("hiss_map",tom_hiss)
		m.set_shader_parameter("coat_map",coat)
		m.set_shader_parameter("strand",key=="guard")
		mats.append(m)
		item.material_override=m
		if key=="guard":
			fur=item
			item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(skull)
	skull.name="Head"
	skull.add_child(mouth)
	for s in [-1.0,1.0]:
		var eye=MeshInstance3D.new()
		var ball=SphereMesh.new()
		ball.radius=1.0
		ball.height=2.0
		eye.mesh=ball
		skull.add_child(eye)
		eye.scale=Vector3(.056,.043,.040)
		eye.position=Vector3(s*.11,.003,.175)
		eye.rotation.y=s*.36
		var em=ShaderMaterial.new()
		em.shader=eyeshader
		em.set_shader_parameter("side",s)
		em.set_shader_parameter("face",port)
		eye.material_override=em
		eye_materials.append(em)
		var whisker_mat=StandardMaterial3D.new()
		whisker_mat.albedo_color=Color("d2c5aa")
		whisker_mat.roughness=.92
		for j in 9:
			var points=PackedVector3Array()
			var radii=[]
			for k in 11:
				var u=k*.1
				var seed_angle=j*5.23+s*.72
				var wx=.066+.009*sin(seed_angle)+u*(.234+.069*sin(seed_angle*.873))
				var wy=-.157+.0048*j+.005*cos(seed_angle)+u*(j-4)*.018-u*u*(.045+.035*cos(seed_angle*.71))
				var wz=.237+.061*sin(u*2.97)-u*u*(.112+.061*cos(seed_angle))
				points.append(Vector3(s*wx,wy,wz))
				radii.append(.00079-.000675*u)
			tube(skull,points,radii,whisker_mat)
		for j in 3:
			var points=PackedVector3Array()
			for k in 6:
				var u=k*.2
				points.append(Vector3(s*(.098+j*.018+.063*u),.066+(.096-.012*j)*u,.188-.058*u*u+.043*u))
			tube(skull,points,[.00066,.00059,.00043,.00031,.00022,.000095],whisker_mat)
	tongue=MeshInstance3D.new()
	tongue.mesh=SphereMesh.new()
	skull.add_child(tongue)
	tongue.position=Vector3(0,-.198,.258)
	tongue.rotation.x=-.5
	var tm=StandardMaterial3D.new()
	tm.albedo_color=Color("ce7c79")
	tm.roughness=.34
	tongue.material_override=tm
	add_child(note)
	note.bind_to(self)
	pose("sit",0,0,0,1.0)

func tube(root,points,radii,material):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		var tangent=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		var n=tangent.cross(Vector3.UP).normalized()
		var m=tangent.cross(n)
		for j in 5:
			var a=j*TAU/5
			var norm=n*cos(a)+m*sin(a)
			st.set_normal(norm)
			st.add_vertex(points[i]+norm*radii[i])
			if i>0:
				var q=i*5+j
				var k=i*5+(j+1)%5
				for idx in [q,k,q-5,k,k-5,q-5]:st.add_index(idx)
	var obj=MeshInstance3D.new()
	obj.mesh=st.commit()
	obj.material_override=material
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(obj)

func change_style(id):
	# All coats share one articulated rig and calibrated paw/eye landmarks.
	if active_style!=id and (id>=6 or active_style>=6):
		var group_id=id if id>=6 else 0
		if not study_coats.has(group_id):
			var variant=["bengal","bengal_guard"] if group_id==6 else ["cat","guard"]
			if group_id==7:variant=["spotted_body","spotted_fur"]
			if group_id==8:variant=["tom","tom_guard"]
			study_coats[group_id]=[load("res://actors/"+variant[0]+".res"),load("res://actors/"+variant[1]+".res")]
		rig.get_node("Coat").mesh=study_coats[group_id][0]
		fur.mesh=study_coats[group_id][1]
		if id==7 or active_style==7:note.swap_surface(id==7)
	active_style=id
	var pigment=8 if id==8 else mini(6,id)
	var atlas=tom_face if id==8 else port
	for mat in eye_materials:
		mat.set_shader_parameter("coat_id",pigment)
		mat.set_shader_parameter("face",atlas)
	for mat in mats:
		mat.set_shader_parameter("style",pigment)
		mat.set_shader_parameter("face_map",atlas)

func place(id:int,r:Basis,loc:Vector3):
	rig.set_bone_pose(id,Transform3D(r,loc-r*rest[id][0]))

func between(id:int,a:Vector3,b:Vector3):
	var p:Vector3=rest[id][0]
	var line:Vector3=rest[id][1]-p
	var new_line=b-a
	var n=line.normalized()
	var r=Basis(Quaternion(n,new_line.normalized()))
	var stretch_factor=clampf(new_line.length()/line.length(),.65,1.22)-1.
	var c=Basis(Vector3.RIGHT+n*n.x*stretch_factor,Vector3.UP+n*n.y*stretch_factor,Vector3.BACK+n*n.z*stretch_factor)
	place(id,r*c,a)

func wind(t:float,start:float,end:float,blend=.22):
	return smoothstep(start,start+blend,t)*(1.-smoothstep(end-blend,end,t))

func elbow(a:Vector3,b:Vector3,length1:float,length2:float,direction:Vector3):
	var vec=b-a
	var dist=maxf(vec.length(),.02)
	var slide=clampf((length1*length1-length2*length2+dist*dist)/(2*dist),-.94*length1,length1)
	var perp=direction.slide(vec.normalized()).normalized()
	return a+vec.normalized()*slide+perp*sqrt(maxf(0,length1*length1-slide*slide))

# Hind touchdown precedes fore touchdown on the same side.
# Retract at travel speed during support. Only accelerate the foot in swing.
func stride(ph:float,low:float)->Vector2:
	var u=fposmod(ph/TAU+.17,1.)
	var stance=.624+.048*low
	var span=TAU*stance/7.8
	if u<stance:
		return Vector2(span*(.5-u/stance),0.)
	var q=(u-stance)/(1.-stance)
	# Keep support velocity continuous at both ends of the flight.
	var travel=TAU/7.8*(smoothstep(0.,1.,q)-q*(1.-stance)-.5*stance)
	return Vector2(travel,(.101-.028*low)*pow(maxf(0.,sin(PI*q)),.92))

# The toes trail the carpus just after take-off. Reverse the flexion before
# contact; a conservative pad-length bound keeps the digit tips off the floor.
func flight_pitch(pos:Vector3,phase:float,leg:int) -> float:
	if gait<.06 or pads._locked[leg] or _last_action!="walk":return 0.
	var stance=.624+.048*crouch
	var swing=(fposmod(phase/TAU+.17,1.)-stance)/(1.-stance)
	if swing<=0.:return 0.
	var clearance=pos.y-pads._floor(pos,leg)-.007
	if clearance<=.001:return 0.
	var capacity=clampf(clearance/.183,0.,.54)
	var rise=smoothstep(.0,.24,swing)*(1.-smoothstep(.43,.745,swing))
	var reach=smoothstep(.55,.799,swing)*(1.-smoothstep(.79,.996,swing))
	var demand=.484*rise-.185*reach
	var magnitude=smoothstep(.05,.55,gait)*(1.-smoothstep(.41,2.6,absf(_turn_rate)))
	return clampf(demand*magnitude*(.74 if leg>=2 else 1.),-capacity,capacity)

# Toe box in world space. Constrain a stance target before solving limb IK.
# Deliberate scooping and digging follow independent lift-and-cross curves.
func safe_foot(p:Vector3)->Vector3:
	if room_items.is_empty() or p.y>.415:return p
	var off=Vector3(0.,-.004,.075)
	var pt=to_global(p+off)
	for kind in ["water","food","litter"]:
		var center:Vector3=room_items[kind].global_position
		var q=pt-center
		if absf(q.x)>1. or absf(q.z)>1.05:continue
		var v=Vector2(q.x,q.z)
		var rad=v.length()
		var tray=kind=="litter"
		if tray:
			rad=pow(pow(absf(q.x),6.9)+pow(absf(q.z/1.2),6.9),1./6.9)
		var margin=.771 if tray else .434
		if rad>=margin+.035:continue
		var amount=margin-rad
		if amount<.035:amount=pow(amount+.035,2.)/.14
		var height=.342 if tray else .251
		amount*=1.-smoothstep(height,height+.056,q.y)
		var dir=v/maxf(.00001,rad)
		if tray:
			dir=Vector2(signf(q.x)*pow(absf(q.x),5.9),signf(q.z)*pow(absf(q.z)/1.2,5.9)/1.2).normalized()
			amount*=1.26
		pt+=Vector3(dir.x,0.,dir.y)*amount
	return to_local(pt)-off

func pose(action:String,t:float,speed:float,look:float,dt:float):
	timer+=dt
	var ease=1.-exp(-dt*7.5)
	var eating=action in ["eat","drink","smell","inspect"]
	var wash=action in ["groom","lick","wet"]
	var back=action=="crawl"
	var dig=action=="dig"
	var bat=action=="pounce"
	var scoop=action=="scoop"
	var resting=action=="sleep"
	var active=action in ["walk","stalk","crawl","reach_bowl","stretch","hiss","pounce","dig","scoop","eat","drink","smell","inspect"]
	var pet=action=="lean"
	var hissing=action=="hiss"
	if hissing and _last_action!="hiss":
		_seated_warning=smoothstep(.41,.79,sit)
		_brace_side=1. if head_yaw>=0. else -1.
	var try_paw=action in ["reach","remove"]
	var lure=action in ["track_lure","creep_lure","strike_lure","seek_lure","hold_lure"]
	var strike=action=="strike_lure"
	var grab=action=="hold_lure"
	var stalk=action=="stalk" or action=="creep_lure" or action=="seek_lure"
	jump.update(self,action,t,dt)
	comfort.step(self,action,t,dt)
	paper_motion.step(action,t,side)
	active=active or paper_motion.standing
	var warning=wind(t,.015,1.465,.235) if hissing else 0.
	var open_amount=warning*(.931+.066*sin(t*8.1))
	hiss_open=lerpf(hiss_open,open_amount,1.-exp(-dt*26.))
	# Flat ears in the defensive pose, independent ear turns while listening.
	# Keep the wide, low silhouette of the reference when sitting still.
	var listen=0.
	if active_style==8:
		listen=.732
		if action in ["walk","stalk","crawl","eat","drink","watch","alert","request_food","notice"]:listen=.208
		if action in ["knead","sleep","box","stretch","lean"]:listen=.37
		if lure or jump.active or action=="bird_watch":listen=.121
	pinned_ears=lerpf(pinned_ears,1. if hissing else listen,1.-exp(-dt*(15. if hissing else 6.8)))
	jaw_open=0. if hissing else comfort.jaw
	mouth.animate(hiss_open)
	flex_toes=comfort.press
	active=active or lure or jump.active or action in ["perch_turn","knead"]
	var speed_abs=absf(speed)
	var turn=clampf(angle_difference(_last_heading,rotation.y)/maxf(dt,.001),-4.4,4.4)
	_last_heading=rotation.y
	pads.start(self,action,t,dt,speed,turn)
	if action=="scoop" and _last_action!="scoop":lift=0.
	if dig:_dig_clock=t
	else:_dig_clock+=dt
	_last_action=action
	_turn_rate=lerpf(_turn_rate,turn,1.-exp(-dt*8.4))
	_turn_step=fmod(_turn_step+absf(_turn_rate)*dt*4.8,TAU)
	_stiffness=lerpf(_stiffness,1. if hissing else 0.,ease)
	_dig_weight=lerpf(_dig_weight,1. if dig else 0.,ease)
	_scoop_proximity=1. if scoop or action=="wet" else move_toward(_scoop_proximity,0.,dt*3.)
	_lure_focus=lerpf(_lure_focus,1. if lure else 0.,ease)
	var pivot=clampf(absf(_turn_rate)*.37,0.,1.)*(1.-clampf(speed_abs*1.85,0.,1.))
	var bobbing=wind(t,.04,1.08,.34) if bat or strike else 0.
	_spring=lerpf(_spring,bobbing,1.-exp(-dt*13.))
	_twitch_phase=fmod(_twitch_phase+dt*(2.8+3.9*_lure_focus+2.6*_stiffness),TAU)
	var pupil=1.21+.68*(1.-daylight)+.083*sin(timer*.68)+.12*gait
	# Step length scales with speed. The clock advances by distance divided
	# by that scale so planted paws move backwards at ground speed.
	var pace=pads.phase_velocity
	var span_factor=pads.phase_scale
	walk_cycle=fmod(walk_cycle+pace*dt*7.8/span_factor,TAU)
	gait=lerpf(gait,span_factor*smoothstep(.008,.21,pace),1.-exp(-dt*13.))
	lying=lerpf(lying,1. if resting else 0.,1.-exp(-dt*(3.95 if resting else 6.6)))
	dive=lerpf(dive,1. if eating else 0.,ease)
	var sit_goal=_seated_warning if hissing else (0. if active or resting else 1.)
	sit=lerpf(sit,sit_goal,1.-exp(-dt*(8.5 if active else 5.4)))
	stretch=lerpf(stretch,wind(t,.0,2.84,.76) if action=="stretch" else 0.,ease)
	var low=1. if back else (.91 if stalk or bat or strike or grab else (.47 if lure else 0.))
	crouch=lerpf(crouch,low,ease)
	var f=1. if (try_paw or wash) else 0.
	var flick=try_paw or action=="lick"
	if flick:
		note.sample(action,t)
		f=note.lift
	if scoop:f=wind(t,.08,1.46,.29)
	lift=lerpf(lift,f,1.-exp(-dt*(40. if flick else 10.)))
	var reach=note.extension if flick else 0.
	if action=="groom":reach=pow(.5-.5*cos(t*3.16),4)*.98
	var nod=sin(t*13.6)
	if action=="drink":nod=sin((t-.421)*TAU/.255)
	if flick:nod=note.tongue
	var waves=sin(2.*(walk_cycle-.03))*.016*gait
	var breath=.007*sin(timer*(2.4 if resting else 3.65))
	var hip=Vector3(.022*cos(walk_cycle)*gait,.931-.592*sit-.535*lying-.337*crouch-.169*dive+.028*stretch+waves,-.512+.174*sit+.069*lying)
	balance=lerpf(balance,side*(.055*lift+.042*_spring),ease)
	var chest=Vector3(.028*cos(walk_cycle-1.12)*gait-balance,.961-.067*sit-.566*lying-.409*crouch-.327*dive-.473*stretch+waves+breath,.487-.218*sit-.083*lying+.024*dive+.095*_spring-.021*stretch)
	# Expand the base of support when the spine extends in unconstrained level walking.
	# Back off before contacting a bowl, standing on the sill or lifting a paw.
	cruising=lerpf(cruising,1. if action=="walk" else 0.,1.-exp(-dt*9.2))
	var stride_long=cruising*(1.-maxf(sit,lying))*(1.-maxf(dive,crouch))
	stride_long*=1.-pads.tuck
	hip.z+=.171*pads.tuck
	chest.z-=.104*pads.tuck
	var extend=stride_long*(1.-.8*smoothstep(.52,2.54,absf(_turn_rate)))
	if pads._near_box or pads._near_tray:extend*=.32
	hip.z-=.057*stride_long+.071*extend
	chest.z+=.04*stride_long+.044*extend
	# Transfer the thorax over the planted paw during each kneading press.
	hip.z+=.052*comfort.knead
	hip.y-=.064*comfort.knead
	chest.x-=.062*comfort.weight_side
	chest.y-=.158*comfort.knead+.031*comfort.nod
	chest.z-=.134*comfort.knead
	hip+=paper_motion.hip
	chest+=paper_motion.shoulder
	var rub=touch.pressure if pet else 0.
	if pet:
		hip.y+=.081*touch.haunch
		chest.x+=.038*touch.cheek-.046*touch.paw
		chest.y+=.028*touch.chin-.026*touch.spine
		chest.z+=.023*touch.crown
	# A threat display shifts load onto the folded hind legs. The head
	# draws back between elevated shoulders before the breath comes out.
	var brace=_stiffness*(1.-sit)
	hip.y-=.107*brace
	hip.z-=.054*brace
	chest+=Vector3(-.022*_brace_side*_stiffness,-.094*brace-.028*_stiffness,-.063*brace)
	var mid=hip.lerp(chest,.42-.084*extend)+Vector3(0,.018-.046*stretch+.071*_stiffness+.021*lying,-.09*sit)
	var thorax=hip.lerp(chest,.77-.044*extend)+Vector3(0,.016-.022*dive+.006*lying,-.047*sit)
	var nk=chest+Vector3(0,.102-.104*lying-.198*dive-.084*crouch,.098+.035*dive)
	var head=chest+Vector3(.015*sin(timer*.68)+side*.066*lift+.04*lying,.283+.105*sit-.296*lying-.179*crouch-.416*dive-.242*stretch,.33-.123*sit+.035*lying+.056*dive+.075*crouch+.109*stretch)
	head.y+=breath+.014*nod*dive-.11*lift-.043*_spring+.009*lying*cos(timer*.82)
	head.z+=.077*lift+.024*stretch
	if flick:
		head.y-=.048*note.tongue+.042*note.extension
		head.z+=.025*note.tongue
	head.y-=.053*comfort.knead
	head.x+=.038*comfort.bird*comfort.bird_yaw
	var jaw_depress=.062*comfort.yawn
	head.y+=jaw_depress
	head.y-=stride_long*(.042+.021*cos(walk_cycle))
	head.z+=.036*stride_long
	head.z+=.057*extend
	head.y+=.023*extend
	head+=paper_motion.skull
	if pet:
		head+=Vector3(.066*touch.cheek,.016*touch.chin-.059*touch.crown-.061*absf(touch.paw),.022*touch.chin)
	head+=Vector3(.007*sin(t*15.3),.028,.045)*hiss_open
	head+=Vector3(.019*_brace_side,-.058-.023*brace,-.04)*_stiffness
	if jump.active:
		var p=jump.apply_trunk(hip,chest,head)
		hip=p[0]
		chest=p[1]
		head=p[2]
		mid=hip.lerp(chest,.42)+Vector3(0.,.023+.072*jump.airborne,0.)
		thorax=hip.lerp(chest,.77)+Vector3(0.,.016+.046*jump.airborne,0.)
		nk=chest+Vector3(0.,.092,.104)
	var close=0.
	if timer>next_blink+.155:next_blink=timer+randf_range(2.4,6.4)
	close=maxf(0,1.-abs(timer-next_blink)/.15)
	lid_close=lerpf(lid_close,maxf(lying,.995 if pet else (1.0 if wash else 0.)),ease)
	if flick:lid_close=lerpf(lid_close,maxf(note.tongue,note.extension),1.-exp(-dt*29.))
	close=maxf(comfort.eyelids,maxf(close,lid_close))
	close=maxf(close,paper_motion.eyes)
	if active_style==8:close=maxf(close,.148+.049*sin(timer*2.17))
	close=maxf(close,.682*hiss_open)
	if pet and rub>.0:close=lerpf(close,clampf(.994-.68*touch.tickle-.36*touch.tail-.7*absf(touch.paw),.19,1.),rub)
	var yaw_target=look+.046*sin(timer*.91)
	if wash or try_paw:yaw_target=.19*side
	if resting:yaw_target=-.29+.058*sin(timer*.44)
	if lure:yaw_target=clampf(atan2(lure_local.x,maxf(.075,lure_local.z-.59))*.81,-.83,.83)
	if action=="notice":yaw_target=.82*sin(minf(PI,t*1.57))
	if action in ["sit","idle","alert","notice"] and touch.attention>.001:
		yaw_target=yaw_target*(1.-.48*touch.attention)+.344*touch.gaze.x*touch.attention
	if pet:yaw_target=lerpf(.204*sin(t*3.4),.317*touch.cheek+.565*touch.turn+.037*sin(t*4.16),rub)
	if action=="bird_watch":yaw_target=comfort.bird_yaw
	if action=="knead":yaw_target=-.056*comfort.weight_side
	var turn_limit=.83
	var settle=ease
	if paper_motion.active:
		yaw_target+=paper_motion.yaw
		turn_limit=1.38
		settle=1.-exp(-dt*21.)
	head_yaw=lerpf(head_yaw,clampf(yaw_target+.096*_turn_rate,-turn_limit,turn_limit),settle)
	var target_angle=.705*dive+.132*crouch+.128*lying-.039*sit-.132*stretch
	if lure:target_angle=clampf(atan2(head.y-lure_local.y,maxf(.35,lure_local.z-.48)), -.48,.77)*.72
	if wash:target_angle=.41+.093*nod-.18*reach
	if dig or scoop:target_angle=.47
	if action=="alert":target_angle=-.14
	if action in ["sit","idle","alert","notice"]:target_angle-=.218*touch.gaze.y*touch.attention
	if pet:target_angle=lerpf(-.29,.117*touch.crown-.45*touch.chin-.099*touch.spine-.085+.71*absf(touch.paw),rub)
	if action=="knead":target_angle=.18+.15*comfort.nod
	if action=="bird_watch":target_angle=comfort.bird_pitch
	if jump.active:target_angle=jump.eye_pitch
	target_angle-=.212*comfort.yawn
	if flick:target_angle=.082+.31*note.tongue+.182*note.extension-.104*note.effort
	target_angle-=.354*hiss_open
	pitch=lerpf(pitch,target_angle+.017*sin(timer*1.61)+paper_motion.pitch,1.-exp(-dt*35.) if flick else settle)
	var nuzzle=lerpf(.34*sin(t*2.2),-.347*touch.cheek+.065*sin(t*3.7),rub)
	tilt=lerpf(tilt,(nuzzle if pet else .029*sin(timer*1.34))-.111*reach*side-.048*_turn_rate+paper_motion.roll,settle)
	var rot=Basis.from_euler(Vector3(pitch,head_yaw,tilt))
	spine.sample(self,rot,yaw_target,dt,flick or wash or jump.active)
	mid+=spine.waist
	thorax+=spine.thorax
	chest+=spine.chest
	nk+=spine.nape
	head+=spine.skull
	between(0,hip,mid)
	between(1,mid,thorax)
	between(2,thorax,chest)
	between(3,nk,head+Vector3(0,-.057*crouch,-.046*crouch))
	if lying>.001:
		var nt=rig.get_bone_pose(3)
		var q=nt.basis.scaled(Vector3(1.,1.-.18*lying,1.))
		place(3,q,nk+Vector3(0,-.018*lying,0))
	place(4,rot,head)
	rig.set_bone_pose(3,spine.neck_frame(self,rig))
	skull.transform=Transform3D(rot,head)
	tongue.visible=(wash and nod>.04 and reach<.42) or (action=="drink" and nod>.18)
	tongue.scale=Vector3(.062,.065+.078*maxf(0,nod),.024)
	tongue.position=Vector3(side*.022,-.203,.265+maxf(0.,nod)*.044)
	tongue.rotation.x=-.85
	if action=="drink":
		tongue.visible=nod>.0 and t>.275
		tongue.position=Vector3(.003,-.191,.268+.007*nod)
		tongue.scale=Vector3(.047,.043+.083*maxf(0.,nod),.019)
	if comfort.yawn>.24:
		tongue.visible=true
		tongue.position=Vector3(0.,-.205,.254)
		tongue.scale=Vector3(.087,.055*comfort.yawn,.028)
	if flick:jaw_open=maxf(jaw_open,note.tongue*.238)
	if paper_motion.active:
		jaw_open=maxf(jaw_open,paper_motion.jaw)
		if paper_motion.tongue>.02:
			tongue.visible=true
			tongue.position=Vector3(side*.015,-.196,.257+.041*paper_motion.tongue)
			tongue.scale=Vector3(.057,.058+.063*paper_motion.tongue,.022)
			tongue.rotation.x=-.68
	for m in mats:
		m.set_shader_parameter("eyelid",smoothstep(.09,.85,close))
		m.set_shader_parameter("snarl",hiss_open)
		m.set_shader_parameter("head_frame",rot)
	var follow_cursor=touch.gaze*Vector2(.144,.13) if action in ["sit","idle","alert","notice"] else Vector2.ZERO
	gaze=gaze.lerp(Vector2(.069*sin(timer*.91)+.27*yaw_target,.047-.18*dive-.12*_lure_focus)+follow_cursor,ease)
	if action=="bird_watch":
		gaze+=Vector2(comfort.follow.x-head_yaw,pitch-comfort.follow.y)*.38
		gaze=gaze.clamp(Vector2(-.36,-.275),Vector2(.36,.275))
	for j in 2:
		var s=j*2-1
		var phase_ear=timer*(1.41+.16*j)+.36*sin(timer*.79+j*1.68)
		var angle=.054*sin(timer*1.6+j)+.34*pow(maxf(0,cos(phase_ear+j*2.42)),34)
		angle+=.31*lying+.13*crouch
		angle+=comfort.ears+.061*s*comfort.bird_yaw*comfort.bird+.077*jump.airborne
		angle+=paper_motion.ear if s==side else paper_motion.opposite
		if pet:angle+=maxf(.0,s*touch.ear)*(.214+.171*sin(t*18.))+.19*touch.tickle
		var org=head+rot*(rest[5+j][0]-rest[4][0])
		var fold=pinned_ears
		# Roll back the entire pinna on its cartilage pivot. The tip then
		# disappears behind the crown, without shrinking the visible skull.
		var orient=clampf(gaze.x*1.1,-.26,.26)*(1.05 if gaze.x*s>0. else .36)
		var normal_ear=Basis.from_euler(Vector3(.42*angle,s*(.12+.20*angle)+orient,-s*angle*.67))
		var tucked=Basis.from_euler(Vector3(-1.305+.12*angle,-s*.39,-s*.43))
		org+=rot*(Vector3(-s*(.026+.078*hiss_open),-.016+.046*hiss_open,-.057)*fold)
		place(5+j,rot*normal_ear.slerp(tucked,fold),org)
		eye_materials[j].set_shader_parameter("lid",close)
		eye_materials[j].set_shader_parameter("gaze",gaze)
		eye_materials[j].set_shader_parameter("pupil",pupil)
		var ph=walk_cycle+j*PI
		var step=stride(ph,crouch)*gait
		var root=chest+Vector3(.147*s,-.048+.04*dive,.01+.35*step.x-.043*lift*float(s==side))
		root+=spine.scapula(s)
		root.y-=.054*comfort.press[j]
		root.z+=.035*comfort.press[j]-.013*comfort.up[j]
		var phase=_turn_step+j*PI
		var advance=.058*stride_long+.064*extend
		var ft_pivot=pads.stride_offset(step,.15*s,.523+advance)
		ft_pivot.z+=advance
		var foot=Vector3(s*(.15-.039*sit+.011*lying+.042*dive),.065,.523-.157*sit-.089*lying+.354*stretch-.096*dive)+ft_pivot
		foot+=Vector3(.028*s,0.,.078*_brace_side*s-.012)*brace
		# Stagger the tuck. A forepaw clears the mat while it folds.
		foot.y+=.044*sin(lying*PI)*(.5+.5*s)
		foot.y+=.047*sin(sit*PI)*(.5-.5*s)
		# The toes extend 0.16 past the paw pivot. Plant the off paw
		# outside the bowl and keep the same support through a wet-lick cycle.
		if _scoop_proximity>.0:
			foot.z=lerpf(foot.z,minf(foot.z,.341),_scoop_proximity)
			foot.x+=.019*s*_scoop_proximity
		foot=safe_foot(foot)
		if _dig_weight>.001:
			var d=_dig_clock*6.2+PI*j
			var cross=smoothstep(.23,.82,_dig_weight)
			var rise=lerpf(foot.y,.162+.12*maxf(0,cos(d)),_dig_weight)+.213*sin(PI*_dig_weight)
			foot=foot.lerp(Vector3(.126*s,rise,.729+.12*sin(d)),cross)
			foot.y=rise
		var arm_lift=0.
		if s==side:
			var paw_off=Vector3(side*.073,-.259,.313).lerp(Vector3(.041*side,.108,.275),reach)
			paw_off.x+=side*.064*sin(PI*reach)
			paw_off.z+=.072*sin(PI*reach)+.005*float(action=="groom")
			if flick:paw_off=note.paw_local(s)
			if action=="remove":paw_off=paper_motion.swipe(paw_off,reach)
			var paw=head+rot*paw_off
			if scoop:
				# First clear the glazed rim vertically, then reach into the dish.
				# Reversing the same curve also clears the rim on the return.
				var sweep=smoothstep(.31,.89,lift)
				paw=Vector3(-.02,.173,.851+.036*sin(t*PI))
				var rise=lerpf(foot.y,paw.y,lift)+.182*sin(PI*clampf(lift,0.,1.))
				foot=foot.lerp(paw,sweep)
				foot.y=rise
			else:
				foot=foot.lerp(paw,lift)
				if not flick:
					foot.z+=.102*sin(lift*PI)
					foot.x+=s*.047*sin(lift*PI)
			arm_lift=lift if not scoop else 0.
			if action=="paper_paw":
				foot+=paper_motion.fore
				arm_lift=maxf(arm_lift,paper_motion.wrist)
			if bat or strike or grab:
				var hit=wind(t,.08,1.05,.305) if not grab else 1.
				var goal=Vector3(.035*s,.129,.954)
				if strike or grab:
					goal=Vector3(clampf(lure_local.x,-.205,.205),clampf(lure_local.y,.077,.38),clampf(lure_local.z,.73,1.127))
				foot=foot.lerp(goal,hit)
				foot.y+=.133*sin(hit*PI)
		if not scoop and _dig_weight<=.001 and s==side:foot=safe_foot(foot)
		if comfort.knead>.001:foot=comfort.paw(j,s,foot)
		if jump.active:foot=jump.front(s,foot)
		var tuck_paw=maxf(0.,s*touch.paw) if pet else 0.
		if tuck_paw>.001:
			foot+=Vector3(.013*s,.105,-.068)*tuck_paw
			foot=safe_foot(foot)
		foot=pads.contact(self,j,foot,s==side and (arm_lift>.01 or bat or strike or grab),_dig_weight>.001 or (scoop and s==side))
		# When a raised paw is interrupted it may pass the face while the
		# skull turns away. Use the same local eye/muzzle exclusion volume.
		if not flick and (foot.y>head.y-.46):
			var centre=foot+Vector3(0.,.065*arm_lift,.06-.016*arm_lift)
			var dlocal=rot.inverse()*(centre-head)
			var bounds=Vector3(.344,.321,.371)
			var normalized=dlocal/bounds
			if normalized.length_squared()<1.:
				var deflect=rot*(normalized.normalized()*bounds-dlocal)
				foot+=deflect
				foot.y=maxf(.065,foot.y)
		if not flick and not wash and foot.y>.4:
			# On abort the wrist used to hinge through the muzzle for one
			# frame. Arc over the nose before the toes begin to descend.
			var q=rot.inverse()*(foot-head)
			var span=smoothstep(.28,.106,absf(q.x))*smoothstep(.085,.168,q.z)
			span*=smoothstep(-.35,-.224,q.y)*smoothstep(.136,.002,q.y)
			foot+=rot.z*(maxf(0.,.417-q.z)*span)
		front_paws[j]=foot
		root+=shoulders.solve(self,j,foot,.523+advance,arm_lift,pace,dt)
		var digit_roll=flight_pitch(foot,ph,j)+.205*tuck_paw
		var pad_rotation=Basis(Vector3.RIGHT,digit_roll-.82*arm_lift+.38*comfort.up[j]+.56*jump.front_extension)
		if s==side and flick:
			pad_rotation=Basis.IDENTITY.slerp(rot*Basis.from_euler(Vector3(-1.11-.81*reach,-side*.20,-side*.107)),lift)
		var wrist=foot+Vector3(.008*s,.111,-.028).lerp(Vector3(s*.045,-.087,-.035),arm_lift)
		wrist.z+=.058*digit_roll
		# Protect the skull: rotate the elbow laterally first, then flex the
		# wrist along the outside of the cheek instead of through the eyeball.
		var aim=Vector3(s*(.115+.73*arm_lift),-arm_lift*.77,-1.+arm_lift*.62)
		var el=elbow(root,wrist,.35,.441,aim)
		el.z+=.035*stride_long
		# The resting ulna is nearly upright, with the olecranon just behind
		# the carpus. Keep the outside of the elbow clear of the breast.
		var supported=(1.-smoothstep(.014,.30,arm_lift))*(1.-maxf(stretch,lying))
		if jump.active or dig or scoop or lure or bat:supported=0.
		var rest_arm=clampf(sit+.65*brace,.0,1.)*supported
		el.z=lerpf(el.z,lerpf(root.z,wrist.z,.46)-.049,.82*rest_arm)
		el.x+=s*.019*rest_arm
		el.y=lerpf(el.y,lerpf(root.y,wrist.y,.47),.6*rest_arm)
		el=el.lerp(Vector3(.207*s,.155,.08),lying)
		el=el.lerp(Vector3(.198*s,.133,.446),stretch)
		if arm_lift>.04:
			var local=rot.inverse()*(wrist-head)
			var d=Vector3(local.x/.31,local.y/.278,local.z/.296)
			if d.length_squared()<1.:
				wrist=head+rot*(d.normalized()*Vector3(.31,.278,.296))
			var guard=clampf((wrist.y-head.y+.31)*3.5,0.,1.)*arm_lift
			el.x=lerpf(el.x,s*.314,guard)
			el.z=lerpf(el.z,head.z+.174,guard)
		# Protect the cheek as the hand retreats after an interrupted swipe.
		# The selected forearm can change while its old contact is still easing.
		if not flick and wrist.y>head.y-.48 and foot.y>.38:
			for fraction in [.38,.60,.77,.90,.982]:
				var midpoint=el.lerp(wrist,fraction)
				var pos=rot.inverse()*(midpoint-head)
				var shell=Vector3(.35,.312,.321)
				var diff=(pos-Vector3(0.,-.029,.031))/shell
				if diff.length_squared()<1.:
					var correction=rot*((diff.normalized()-diff)*shell)*1.03
					el+=correction*(1.45-fraction)
					wrist+=correction*(.45+fraction)
				# The whisker pads protrude beyond the cranial ellipsoid.
				# Keep room even when the arm changes side mid-gesture.
				if absf(pos.x)<.196 and pos.z>.116 and pos.y>-.299 and pos.y<.055:
					var offset=clampf(.358-pos.z,0.,.044)*smoothstep(.196,.095,absf(pos.x))
					offset*=smoothstep(-.299,-.169,pos.y)*smoothstep(.055,-.09,pos.y)
					el+=rot.z*offset*(1.08-fraction)
					wrist+=rot.z*offset*fraction
		var idx=7+j*8
		between(idx,root,el)
		between(idx+1,el,wrist)
		between(idx+2,wrist,foot)
		place(idx+3,pad_rotation,foot)
		var thigh=hip+Vector3(.136*s,-.018,0)
		var hindstep=stride(ph+1.39,crouch)*gait
		var retreat=.091*stride_long+.106*extend
		var hpivot=pads.stride_offset(hindstep,.162*s,-.495-retreat)
		hpivot.z-=retreat
		var hind=Vector3(s*(.162+.081*sit+.045*lying),.068,-.495+.575*sit+.247*lying+.076*dive)+hpivot
		hind+=Vector3(.022*s,0.,-.07*_brace_side*s+.014)*brace
		hind.y+=.064*sin(clampf(sit+lying,0.,1.)*PI)*(.5+.5*s)
		hind.z+=.13*comfort.knead
		if s==side:hind+=paper_motion.hind
		if jump.active:hind=jump.hind(s,hind)
		hind=pads.contact(self,j+2,safe_foot(hind),false)
		hind_paws[j]=hind
		var hock=hind+Vector3(.009*s,.238-.156*sit-.132*lying-.063*crouch-.041*dive,-.143-.127*sit-.123*lying-.036*dive)
		var knee=elbow(thigh,hock,.398,.455,Vector3(.13*s,-.2,1))
		# Avoid a full fold under the belly when a trailing paw is at its limit.
		knee.y=maxf(knee.y,.201+.097*crouch)
		knee.z=maxf(knee.z,thigh.z+.117*crouch)
		var tuck_knee=clampf(sit+lying,0,1)
		knee=knee.lerp(hip+Vector3(.224*s,.070-.174*lying,.269),tuck_knee)
		var deep_fold=(1.-smoothstep(.282,.617,thigh.distance_to(hock)))*(1.-tuck_knee)
		knee.x+=.035*deep_fold*s
		knee.z-=.041*deep_fold
		knee.y-=.012*deep_fold
		between(idx+4,thigh,knee)
		between(idx+5,knee,hock)
		between(idx+6,hock,hind)
		var hind_roll=flight_pitch(hind,ph+1.39,j+2)
		place(idx+7,Basis(Vector3.RIGHT,hind_roll+.47*jump.rear_extension),hind)
	_pose_tail(hip,dt)
	note.tick(action,dt)

var room_items:Dictionary={}
var tail_contact=preload("res://actors/tail_contact.gd").new()
func _pose_tail(hip:Vector3,dt:float):
	var last=hip+Vector3(0,.036,-.202)
	tail_contact.begin(self,last)
	var coil=clampf(sit+lying,0.,1.)
	var moving=gait*(1.-crouch*.77)
	if _tail_dir.size()<13:_tail_dir.resize(13)
	_sweep=lerpf(_sweep,clampf(_turn_rate*.39,-1.4,1.4),1.-exp(-dt*6.))
	_flick=lerpf(_flick,.4*_lure_focus+.23*_stiffness,1.-exp(-dt*8.))
	var frame=Basis.IDENTITY
	var previous_axis=Vector3.FORWARD
	for k in 13:
		var u=k/12.
		var fan=sin(timer*1.63-.67*u)
		var curl=Vector3(.91*cos(u*1.91),-1.9*pow(1.-u,5.),sin(u*2.54)).normalized()
		var raised=Vector3(.18*sin(4.1*u+timer*.8),sin(u*2.12+.02),-.95*cos(u*1.65)).normalized()
		var trail=Vector3(.138+.287*sin(u*4.2+timer*.82),-1.047+.68*smoothstep(.65,.95,u),-.607).normalized()
		var target=trail.lerp(curl,coil).lerp(raised,moving*.86)
		target.x+=.18*fan*u*u+.22*_sweep*u
		target.z+=.099*_flick*sin(_twitch_phase)*u*u
		target.y+=_flick*sin(_twitch_phase-.79*u)*u*u
		target.z-=jump.airborne*.67
		target.y+=jump.tail_pitch*(.89+.28*u)
		target.x+=comfort.tail(timer)*u*u*u
		if paper_motion.active:target+=paper_motion.tail(u)
		if _last_action=="lean":
			target.y+=touch.haunch*(1.18-.48*u)
			target.x+=(touch.tail*.52+touch.tickle)*sin(timer*12.-2.9*u)*u*u
		var previous=_tail_dir[k] if _tail_dir[k].length_squared()>.05 else target
		var progress=1.-exp(-dt*lerpf(19.,5.,u))
		var tangent=previous.lerp(target,progress).normalized()
		var floor_h=.079-.023*u
		if last.y<floor_h+.045:
			tangent.y=maxf(tangent.y,-(last.y-floor_h)/.101)
			if tangent.length_squared()<.055:tangent.z=-.69
			tangent=tangent.normalized()
		var to=last+tangent*.101
		if to.y<floor_h:
			to.y=floor_h
			var flat=(to-last).slide(Vector3.UP).normalized()
			var dz=sqrt(maxf(.000001,.010201-pow(last.y-floor_h,2.)))
			to=last+flat*dz+Vector3.UP*(floor_h-last.y)
		if coil>.6 and to.z>.032 and to.x>.125:
			var spread=clampf((.45-to.x)*4.,0.,1.)
			to.x=maxf(.378 if to.z<.281 else .293,to.x)
			to.z+=.012*spread
		to=tail_contact.resolve(last,to,u)
		# Carry the cross-section along the chain. Constructing thirteen
		# separate rotations from -Z collapses the fur at a tight 180° curl.
		var segment=to-last
		var axis=segment.normalized()
		if segment.length_squared()>.000001:
			frame=(Basis(Quaternion(previous_axis,axis))*frame).orthonormalized()
			previous_axis=axis
		var axial=clampf(segment.length()/.101,.72,1.28)
		place(23+k,frame*Basis.from_scale(Vector3(1.,1.,axial)),last)
		_tail_dir[k]=(to-last).normalized()
		last=to
