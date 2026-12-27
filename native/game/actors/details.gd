extends RefCounted
## Share motion state with the skin, eyes, tongue and whiskers. The actor still
## owns all locomotion and the exact instant of contact with the lifted paw.
const FILAMENT=preload("res://actors/filament.gdshader")
const TONGUE=preload("res://actors/tongue.gdshader")
var whisker:=ShaderMaterial.new()
var cat
var rush=0.0
var brightness=.92
var attention=0.
var gaze=Vector2.ZERO
var destination=Vector2.ZERO
var eyes_offset=Vector2.ZERO
var stop=0.
var clock=0.
var last_yaw=0.
var breath=0.
var phase=0.
var rng=RandomNumberGenerator.new()
## The three envelopes are in the head's anatomical frame. Positive lateral
## effort acts toward the cat's left. Zero gain leaves locomotion, the jaw
## hinge, biting, blinking and the actual eye positions untouched.
var face_gain:=1.
var face_eye:=Vector4.ZERO
var face_nose:=Vector4.ZERO
var face_jowl:=Vector4.ZERO
var face_pin:=Vector4.ZERO
var _activity:=""
var _age:=0.
var _sniff:=0.
var _advance:=0.
var _cheeks:=0.
var _blink:=0.
var _guard:=0.
var _soft:=0.
var _intent:=0.
var _brush:=0.
var _twist:=0.
var _side:=0.
var _flare:=0.
var _lip:=0.
var _swallow:=0.
var _whisker_phase:=0.
var _tip_lag:=0.
var _protect_lid:=0.
var _lid:=0.
var _light_adaptation:=.92
var _aperture_event:=0.
var _contact_side:=0.
var _head_velocity:=Vector2.ZERO
var _pitch_previous:=0.
var _stroke
var _follow_target:=.0
var _fixation:=Vector2.ZERO
var _aperture:=1.209
var _nose_rub:=0.

func setup(actor):
	cat=actor
	_stroke=actor.get("touch")
	whisker.shader=FILAMENT
	rng.seed=102156
	for item in cat.skull.get_children():
		if item is MeshInstance3D and item.mesh is ArrayMesh:
			_bind_filament(item)
			item.material_override=whisker
	var m=ShaderMaterial.new()
	m.shader=TONGUE
	cat.tongue.material_override=m
	sync("sit",.1)

func _bind_filament(item:MeshInstance3D):
	# Store the true root and fractional arc length at every ring of each
	# vibrissa. A bent shaft's x coordinate is not its distance from the skin.
	# The original source meshes are left intact and shared between poses.
	if item.mesh.get_surface_count()!=1:return
	var arrays=item.mesh.surface_get_arrays(0)
	var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	const SEGMENTS=5
	if verts.size()<SEGMENTS*2 or verts.size()%SEGMENTS!=0:return
	var centers:=PackedVector3Array()
	var lengths:=PackedFloat32Array()
	var distance:=0.
	for i in range(0,verts.size(),SEGMENTS):
		var center:=Vector3.ZERO
		for j in SEGMENTS:center+=verts[i+j]
		center/=SEGMENTS
		if not centers.is_empty():distance+=center.distance_to(centers[-1])
		centers.append(center)
		lengths.append(distance)
	var origin:=centers[0]
	var xy:=PackedVector2Array()
	var zt:=PackedVector2Array()
	for length in lengths:
		for j in SEGMENTS:
			xy.append(Vector2(origin.x,origin.y))
			zt.append(Vector2(origin.z,length/maxf(.001,distance)))
	arrays[Mesh.ARRAY_TEX_UV]=xy
	arrays[Mesh.ARRAY_TEX_UV2]=zt
	var bound:=ArrayMesh.new()
	bound.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	item.mesh=bound
	item.extra_cull_margin=.17

func _pulse(t:float,start:float,peak:float,end:float)->float:
	return smoothstep(start,peak,t)*(1.-smoothstep(peak,end,t))

func _contact(dt:float):
	# A sticker is attached to the skinned triangles, not to the cornea.
	# Guard the eyes if its edge touches either lid. Leave the usual centred
	# forehead action alone, and gradually reopen once the paper has flown off.
	face_pin=Vector4.ZERO
	var note=cat.note
	var guard:=.0
	if not cat.sticker.is_empty() and not note.launched:
		if not note.custom_hit.is_empty():
			var p:Vector3=note.custom_hit.rest-cat.rest[4][0]
			if p.z>-.10 and p.y>-.38:
				var radius:=.068 if note.custom_hit.zone in ["nose","ear"] else .097
				face_pin=Vector4(p.x,p.y,p.z,radius)
				var dist:=(Vector3(absf(p.x),p.y,p.z)-Vector3(.11,.003,.187))/Vector3(.116,.104,.095)
				guard=1.-smoothstep(.817,1.145,dist.length())
		elif cat.sticker=="face":face_pin=Vector4(.0,.126,.169,.102)
	_protect_lid=move_toward(_protect_lid,guard,dt*(18.4 if guard>_protect_lid else 5.6))

func _facial_motion(act:String,dt:float):
	if _activity!=act:
		_activity=act
		_age=0.
	_age+=dt
	# A sniff comes in a short group followed by a pause. The nose rises
	# first, then the pads swell and the distal whiskers sweep forward.
	var smell:=act in ["smell","inspect","eat","drink","paper_sneeze"]
	var hunting:=act in ["stalk","creep_lure","pounce","strike_lure","track_lure","bird_watch","jump_up","jump_down","paper_chase","seek_lure"]
	var attentive:=hunting or act in ["notice","alert","request_food","watch","paper_turn"]
	var relaxed:=act in ["sleep","knead","lean","light_groom"]
	var t:=fposmod(_age,1.46)
	var pair:=_pulse(t,.0,.102,.226)+.84*_pulse(t,.245,.337,.487)+.63*_pulse(t,.564,.687,.862)
	var intake:=pair if smell else .0
	if _nose_rub>0.:intake=maxf(intake,pair*_nose_rub)
	if act in ["eat","drink"]:intake*=.47
	if act in ["notice","alert","track_lure"]:intake=.53*_pulse(_age,.03,.193,.46)
	if act=="paper_sneeze":intake=1.-smoothstep(.16,.38,_age)
	var relax_rate:=1.-exp(-dt*7.6)
	var onset_rate:=1.-exp(-dt*14.7)
	phase=fmod(phase+dt*(2.4 if act=="sleep" else (4.4 if hunting else 3.65)),TAU)
	breath=.5+.5*sin(phase+.19)
	_soft=lerpf(_soft,1. if relaxed else .0,relax_rate)
	_intent=lerpf(_intent,1. if attentive else .0,onset_rate if attentive else relax_rate)
	_guard=lerpf(_guard,cat.hiss_open,1.-exp(-dt*20.))
	_sniff=lerpf(_sniff,intake,1.-exp(-dt*27.))
	_flare=lerpf(_flare,_sniff,1.-exp(-dt*17.2))
	_contact(dt)
	var close=cat.eye_materials[0].get_shader_parameter("lid")
	_lid=float(close) if close!=null else float(cat.lid_close)
	# The lower lid travels a shorter distance. Keep both lids fully met
	# for a brief beat rather than reversing direction at a single frame.
	var blink_phase:float=cat.timer-cat.next_blink
	if absf(blink_phase)<.151:
		var natural:=smoothstep(-.147,-.041,blink_phase)*(1.-smoothstep(.013,.147,blink_phase))
		_lid=maxf(_lid,natural)
	_lid=maxf(_lid,_protect_lid)
	if act=="hiss" and _protect_lid<=.01:_lid=maxf(.0,_lid-.068*cat.hiss_open*(1.-smoothstep(.74,.946,_lid)))
	_blink=lerpf(_blink,smoothstep(.10,.985,_lid),1.-exp(-dt*(44. if _lid>_blink else 22.)))
	# The ingestive and grooming pulses come from the displayed tongue and
	# jaw, so a changed lick speed needs no matching animation timer.
	var lick:=.0
	if cat.tongue.visible and act not in ["stretch","hiss"]:
		lick=clampf((cat.tongue.scale.y-.043)/.097,.0,1.)
	var chewing:=clampf(cat.jaw_open*5.8,0.,1.) if act in ["eat","drink"] else 0.
	_lip=lerpf(_lip,maxf(lick,chewing*.56),1.-exp(-dt*32.))
	_swallow=lerpf(_swallow,_lip,1.-exp(-dt*10.7))
	var paw:=.0
	if act=="groom" or act=="light_groom":paw=pow(.5-.5*cos(_age*3.16),4.)
	elif act in ["reach","lick","remove"]:paw=maxf(cat.note.extension,cat.note.effort*.35)
	elif act=="paper_rub":paw=cat.paper_motion.amount
	elif act=="lean":paw=clampf(.53+absf(cat.tilt)*1.21,0.,1.)
	var cheek:=lerpf(paw*cat.side,_contact_side,clampf(absf(_contact_side)*1.45,.0,1.))
	_brush=lerpf(_brush,cheek,1.-exp(-dt*19.))
	_side=lerpf(_side,clampf(.37*cat.head_yaw+.55*gaze.x+.18*rush,-.66,.66),onset_rate)
	_twist=lerpf(_twist,cat.side*_lip,1.-exp(-dt*19.))
	_advance=lerpf(_advance,.84*_intent+.54*_flare-.25*_soft-.77*_guard,onset_rate)
	_cheeks=lerpf(_cheeks,.53*_blink+.23*_soft+.41*_guard+.32*_swallow,1.-exp(-dt*10.5))
	var gain:=clampf(face_gain,.0,1.)
	face_eye=Vector4(_intent,_blink,_soft,_side)*gain
	face_nose=Vector4(_sniff+.092*breath+.29*_guard,_advance,_lip,_guard)*gain
	face_jowl=Vector4(_cheeks,_brush,_twist,_swallow)*gain
	_whisker_phase=fmod(_whisker_phase+dt*(2.54+1.46*_intent),TAU)
	_tip_lag=lerpf(_tip_lag,_advance-.56*_lip,1.-exp(-dt*9.7))

func _sync_face(mat:ShaderMaterial):
	mat.set_shader_parameter("face_eye",face_eye)
	mat.set_shader_parameter("face_nose",face_nose)
	mat.set_shader_parameter("face_jowl",face_jowl)
	mat.set_shader_parameter("face_pin",face_pin)

func _look_at(act:String,dt:float,chase:bool,touch:bool):
	# Transform a moving point into the skull's local frame. Eye motion
	# accounts for the small angular error left after the larger neck turn.
	var guided:=act in ["creep_lure","track_lure","strike_lure","hold_lure","bird_watch"]
	var speed:=1.-exp(-dt*23.)
	_follow_target=lerpf(_follow_target,float(guided),1.-exp(-dt*(33. if guided else 9.)))
	if guided:
		var prey:Vector3=cat.bird_local if act=="bird_watch" else cat.lure_local
		var p:Vector3=cat.skull.transform.affine_inverse()*prey-Vector3(0.,.003,.175)
		var distance:=maxf(.116,p.length())
		var heading=Vector2(atan2(p.x,maxf(.10,p.z)),asin(clampf(p.y/distance,-1.,1.)))
		_fixation=(heading*Vector2(.438,.347)).clamp(Vector2(-.276,-.237),Vector2(.276,.226))
	if clock>stop:
		destination=Vector2(rng.randf_range(-.14,.14),rng.randf_range(-.062,.053))
		stop=clock+rng.randf_range(.91,3.24)
	var move:Vector2=destination if not chase and not touch else Vector2.ZERO
	eyes_offset=eyes_offset.lerp(move,1.-exp(-dt*36.))
	var desired:Vector2=cat.gaze+eyes_offset
	var velocity=Vector2((last_yaw-cat.head_yaw)/maxf(.001,dt),(cat.pitch-_pitch_previous)/maxf(.001,dt))
	_head_velocity=_head_velocity.lerp(velocity.limit_length(3.18),1.-exp(-dt*15.3))
	if not touch:desired+=_head_velocity*Vector2(.043,.026)
	desired=desired.lerp(_fixation,_follow_target)
	gaze=gaze.lerp(desired,speed)
	gaze=gaze.clamp(Vector2(-.263,-.24),Vector2(.263,.206))
	_pitch_previous=cat.pitch
	# A touch on one cheek displaces the whisker pad and compresses
	# only the ipsilateral lower lid. The opposite cheek relaxes.
	var contact:=0.
	var nose:=0.
	if _stroke!=null and act=="lean":
		contact=_stroke.cheek
		if _stroke.zone=="nose":nose=_stroke.pressure
	_contact_side=lerpf(_contact_side,contact,1.-exp(-dt*15.))
	_nose_rub=lerpf(_nose_rub,nose,1.-exp(-dt*18.))
	var stimulus:=.0
	if _activity!=act and act in ["alert","notice","track_lure","strike_lure","hiss","jump_down","bird_watch"]:
		stimulus=.14 if act=="alert" else .217
	_aperture_event=maxf(stimulus,_aperture_event*exp(-dt*1.64))
	_light_adaptation=lerpf(_light_adaptation,brightness,1.-exp(-dt*(3.8 if brightness>_light_adaptation else 1.82)))
	var aim:float=1.184+.608*(1.-_light_adaptation)+.036*sin(clock*1.61)+_aperture_event+.039*attention
	_aperture=lerpf(_aperture,aim,1.-exp(-dt*7.7))

func sync(act:String,dt:float):
	clock+=dt
	var chase=act in ["stalk","creep_lure","pounce","strike_lure","track_lure","bird_watch","hiss","jump_up","jump_down"]
	var touch=act in ["lean","knead","sleep","groom","wet","lick","scoop","eat","drink","smell","inspect","remove","reach"]
	var target=1. if chase else (-.75 if touch else .0)
	attention=lerpf(attention,target,1.-exp(-dt*7.))
	brightness=lerpf(brightness,cat.daylight,1.-exp(-dt*1.42))
	rush=lerpf(rush,clampf((last_yaw-cat.head_yaw)/maxf(.001,dt),-3.,3.)*.33,1.-exp(-dt*12.))
	_look_at(act,dt,chase,touch)
	last_yaw=cat.head_yaw
	_facial_motion(act,dt)
	for mat in cat.eye_materials:
		mat.set_shader_parameter("lid",_lid)
		mat.set_shader_parameter("snarl",cat.hiss_open)
		mat.set_shader_parameter("pupil",_aperture)
		mat.set_shader_parameter("iris_light",brightness)
		mat.set_shader_parameter("iris_activity",maxf(.0,attention))
		mat.set_shader_parameter("gaze",gaze)
	for mat in cat.mats:
		_sync_face(mat)
		mat.set_shader_parameter("eyelid",smoothstep(.09,.85,_lid))
		mat.set_shader_parameter("jaw",cat.jaw_open)
		mat.set_shader_parameter("flex_toes",cat.flex_toes)
		mat.set_shader_parameter("head_frame",cat.skull.basis)
		mat.set_shader_parameter("wake",maxf(.0,attention))
	_sync_face(whisker)
	whisker.set_shader_parameter("protract",lerpf(attention,_tip_lag,clampf(face_gain,0.,1.)))
	whisker.set_shader_parameter("follow",rush)
	whisker.set_shader_parameter("life",_whisker_phase)
	whisker.set_shader_parameter("snarl",cat.hiss_open)
