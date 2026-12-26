extends Node3D
## A Eurasian tree sparrow in the garden. The origin tracks the physical
## center of the bird, not a remote goal or a point on the branch.
signal chirp
const PLUMAGE = preload("res://interior/ruff.gdshader")
const LANDING := Vector3(-2.12,2.70,-5.42)
const FROM := Vector3(-7.26,4.87,-6.76)
const TO := Vector3(3.78,5.19,-6.22)
const ARRIVAL_TIME = 1.52
const DEPARTURE_TIME = 1.55
const STAY = 19.0
const CALLED_STAY = 8.84
enum { GONE, APPROACH, PERCHED, DEPART }
var phase=GONE
var phase_time:=0.0
var stay_for:=STAY
var until_next:=13.0
var weather=false
var day_hr=9.5
var visit:=0
var rng:=RandomNumberGenerator.new()
var breast:Node3D
var head:Node3D
var feet:Node3D
var lower_bill:Node3D
var eyes=[]
var feathers=[]
var fan=[]
var feather_shape:ArrayMesh
var shape:SphereMesh
var perching_spot=LANDING
var takeoff_point=LANDING
var elapsed:=0.
var time_to_chirp=0.
var singing:=0.
var recalled:=false

func _ready():
	name="TreeSparrow"
	rng.seed=22143
	position=LANDING
	visible=false
	shape=SphereMesh.new()
	shape.radius=1.
	shape.height=2.
	shape.radial_segments=36
	shape.rings=26
	feather_shape=_feather_surface()
	_make_bird()
	_pose(0.,0.,0.)

func _mat(zone:int,dark:String,light:String):
	var m=ShaderMaterial.new()
	m.shader=PLUMAGE
	m.set_shader_parameter("zone",zone)
	m.set_shader_parameter("base_color",Color(dark))
	m.set_shader_parameter("tips",Color(light))
	return m

func _solid(color:String,rough=.52):
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(color)
	m.roughness=rough
	return m

func _joint(parent:Node3D,label:String,at:=Vector3.ZERO):
	var n=Node3D.new()
	n.name=label
	n.position=at
	parent.add_child(n)
	return n

func _part(parent,geo,m,p,scale_v:=Vector3.ONE,casts:=true):
	var n=MeshInstance3D.new()
	n.position=p
	n.mesh=geo
	n.material_override=m
	n.scale=scale_v
	if not casts:n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n

func _rod(parent,m,a,b,r1,r2):
	var c=CylinderMesh.new()
	c.top_radius=r2
	c.bottom_radius=r1
	c.height=a.distance_to(b)
	c.radial_segments=12
	c.rings=1
	var n=_part(parent,c,m,(a+b)*.5,Vector3.ONE,false)
	n.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	return n

func _feather_surface():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Each vane has a slightly off-center rachis and a curved distal end.
	for i in 12:
		var u=i/11.
		for j in 5:
			var v=j*.25
			var strip=(v-.46)*2.
			var width=pow(maxf(.0001,sin((u*.868+.132)*PI)),.55)
			var cup=(1.-strip*strip)*width*.17-.24*u*u
			st.set_uv(Vector2(u,v))
			st.add_vertex(Vector3(u,width*strip,cup))
			var k=i*5+j
			if i*j>0:
				for idx in [k-6,k-1,k,k-6,k,k-5]:st.add_index(idx)
	st.generate_normals()
	return st.commit()

func _soften(base_part:MeshInstance3D,material,count:int,head_patch:bool):
	# A short coat of contour feathers on the neck and breast. Scaled in the
	# local coordinates of each part to retain the underlying colour pattern.
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var u=(float(i)+.5)/count*2.-1.
		var a=i*2.399963+rng.randf_range(-.061,.061)
		var radius=sqrt(maxf(0.,1.-u*u))
		var n=Vector3(cos(a)*radius,u,sin(a)*radius)
		if head_patch and n.x<-.34 and n.y>-.19:continue
		var dir=Vector3(1.,-.53,0.) if not head_patch else Vector3(.94,-.34,n.z*.238)
		dir+=Vector3(rng.randf_range(-.15,.15),rng.randf_range(-.09,.09),rng.randf_range(-.09,.09))
		dir=dir.slide(n).normalized()
		var side_vec=dir.cross(n).normalized()*rng.randf_range(.008,.019)
		var mid=n*.993
		var tip=n*(1.+rng.randf_range(.004,.027))+dir*rng.randf_range(.035,.116)
		for point in [mid+side_vec,mid-side_vec,tip]:
			st.set_normal(n)
			st.add_vertex(point)
	_part(base_part,st.commit(),material,Vector3.ZERO,Vector3.ONE,false)

func _make_bird():
	breast=_joint(self,"Shoulders")
	head=_joint(breast,"Crown",Vector3(-.118,.068,0))
	feet=_joint(self,"Tarsi",Vector3(0,-.036,0))
	var mantle=_mat(1,"755239","d1c2ac")
	var crown=_mat(0,"71412a","a98155")
	var chestnut=_mat(2,"734a2e","bf9464")
	var grey=_mat(2,"473429","af946e")
	var dark=_mat(2,"3e3229","936947")
	var light=_mat(2,"4f3924","e8d2ab")
	var bib=_solid("231b12",.46)
	var beak=_solid("32241b",.39)
	var bill_inside=_solid("bb915b",.54)
	var claw=_solid("7d4e34",.58)
	var eye=_solid("150f0a",.14)
	var rim=_solid("98754e",.41)
	var glint=_solid("e9f3ea",.26)
	var torso=_part(breast,shape,mantle,Vector3(-.009,.005,0),Vector3(.173,.108,.098))
	var crown_mesh=_part(head,shape,crown,Vector3.ZERO,Vector3(.093,.091,.088))
	_soften(torso,mantle,6750,false)
	_soften(crown_mesh,crown,3290,true)
	lower_bill=_joint(head,"LowerBill",Vector3(-.079,-.019,0))
	var upper=_rod(head,beak,Vector3(-.072,-.006,0),Vector3(-.155,-.021,0),.027,.002)
	upper.scale=Vector3(.89,1.,.796)
	var lower=_rod(lower_bill,bib,Vector3.ZERO,Vector3(-.074,-.002,0),.023,.001)
	lower.scale=Vector3(.55,1.,.829)
	_rod(lower_bill,bill_inside,Vector3(-.002,.006,0),Vector3(-.068,.004,0),.014,.001).scale.x=.221
	for s in [-1.,1.]:
		var face=_joint(head,"Orbital",Vector3(-.044,.005,s*.076))
		face.rotation.y=-s*.48
		_part(face,shape,rim,Vector3.ZERO,Vector3(.017,.016,.005),false)
		_part(face,shape,eye,Vector3(0,.0005,.003*s),Vector3(.014,.014,.008),false)
		_part(face,shape,glint,Vector3(-.004,.005,.010*s),Vector3(.003,.003,.001),false)
		eyes.append(face)
		# Two sloped segments ending in three bent toes wrapped around the branch.
		var joint=Vector3(.022,-.026,s*.038)
		var toe=Vector3(-.02,-.082,s*.042)
		_rod(feet,claw,Vector3(.035,.019,s*.041),joint,.014,.008)
		_rod(feet,claw,joint,toe,.007,.0051)
		for j in [-1.,0.,1.]:
			var knuckle=toe+Vector3(j*.012,-.012,s*.031)
			var tip=knuckle+Vector3(j*.006,-.028,-s*.001)
			_rod(feet,claw,toe,knuckle,.0048,.0038)
			_rod(feet,claw,knuckle,tip,.0038,.0014)
		_rod(feet,claw,toe,toe+Vector3(.016,-.016,-s*.035),.0044,.002)
		# Primary vanes extend outwards and swing across the wrist on each flap.
		for row in 3:
			var width=[.017,.022,.026][row]
			var count=[11,8,7][row]
			for j in count:
				var u=j/float(count-1)
				var cover=[grey,light,chestnut][row]
				if row==0 and j%3==0:cover=dark
				var f=_part(breast,feather_shape,cover,Vector3.ZERO,Vector3.ONE,false)
				var start=Vector3(-.045-.015*row,.068-.116*u+.015*row,s*(.091+.008*row-.047*pow(2.*u-1.,2.)))
				var tip=Vector3(.246-.074*u-.076*row,.021-.091*u+.018*row,s*(.052+.022*row+.011*sin(PI*u)))
				var middle=Vector3(-.123+.193*u,.039+.011*row,s*(.106-.017*row))
				var extended=Vector3(-.136+.335*u,.021*row,s*(.512-.112*u-.121*row))
				feathers.append([f,start,tip,middle,extended,s,width])
	for j in 9:
		var q=(j-4)*.25
		var rectrix=_part(breast,feather_shape,grey if j%3 else dark,Vector3.ZERO,Vector3.ONE,false)
		fan.append([rectrix,q])

func _vane(node:Node3D,a:Vector3,b:Vector3,normal:Vector3,width:float):
	var shaft=b-a
	var tangent=shaft.normalized()
	var lateral=normal.cross(tangent).normalized()
	var z=tangent.cross(lateral)
	node.transform=Transform3D(Basis(shaft,lateral*width,z*width),a)

func _pose(extent:float,flap:float,landing:float):
	var t=elapsed
	var still=phase==PERCHED
	var s=phase_time
	var preen=0.
	var neck_turn=0.
	var bank=0.
	if still:
		preen=_window(s,6.9,9.42,.48)+_window(s,16.11,17.4,.43)
		neck_turn=.17+.24*_window(s,1.22,2.67,.14)-.82*_window(s,3.07,4.34,.127)
		neck_turn+=.79*_window(s,5.07,6.3,.105)-.46*_window(s,12.75,13.9,.15)+.49*_window(s,14.15,15.32,.13)
		bank=.46*_window(s,1.59,2.73,.18)-.28*_window(s,3.06,3.89,.10)+.26*_window(s,11.1,12.31,.11)
	breast.rotation.z=-.175+.20*extent+.042*sin(3.63*t)-.126*landing+.107*preen
	breast.position.y=.0028*sin(t*5.1)-.019*landing
	breast.position.x=.018*preen
	head.rotation=Vector3(bank-.25*preen,neck_turn+preen*(2.36+.19*sin(19.*s)),.188+.041*sin(t*4.6)+preen*(.52+.122*sin(t*16.)))
	head.position=Vector3(-.12+.035*preen,.082+.002*sin(t*16.2),.087*preen)
	lower_bill.rotation.z=.31*clampf(singing*9.,0.,1.)+.04
	var open_eye=1.-.931*pow(maxf(0.,cos(t*2.31+1.36)),240.)
	for eye in eyes:eye.scale.y=open_eye
	feet.rotation.z=extent*.83
	feet.position.y=-.036+extent*.078
	feet.position.x=extent*.064
	var spread=extent
	if still:spread=maxf(spread,.095*_window(s,9.5,10.26,.293)+.054*preen)
	for feather in feathers:
		var direction=feather[5]
		var angle=flap*-direction
		var rot=Basis(Vector3.RIGHT,angle)
		var shoulder=Vector3(-.052,.046,.068*direction)
		var from:Vector3=feather[1].lerp(shoulder+rot*(feather[3]-shoulder),spread)
		var to:Vector3=feather[2].lerp(shoulder+rot*(feather[4]-shoulder),spread)
		var n=Vector3(0,0,direction).slerp(rot*Vector3.UP,spread)
		_vane(feather[0],from,to,n,feather[6]*(1.+.88*spread))
	for item in fan:
		var k=item[1]
		var start=Vector3(.103,.012,k*.022)
		var tip=Vector3(.392-.027*k*k,.012+.036*sin(3.52*t)+.071*landing+.016*k,k*(.049+spread*.097+.029*landing))
		_vane(item[0],start,tip,Vector3.UP,.016+.017*spread)

func _window(t,a,b,feather):
	return smoothstep(a,a+feather,t)*(1.-smoothstep(b-feather,b,t))

func invite():
	if phase==GONE:
		_approach()
		stay_for=CALLED_STAY
	elif phase==APPROACH:
		stay_for=CALLED_STAY
	elif phase==PERCHED:
		stay_for=phase_time+CALLED_STAY
		time_to_chirp=.42
	elif phase==DEPART:
		recalled=true

func _approach():
	phase=APPROACH
	phase_time=0.
	visit+=1
	position=FROM
	visible=true
	time_to_chirp=ARRIVAL_TIME+.31
	perching_spot=LANDING
	stay_for=STAY
	recalled=false
	rotation.y=-PI+.12

func tick(dt:float,hour:float,is_raining:bool):
	day_hr=hour
	weather=is_raining
	elapsed+=dt
	if phase==GONE:
		if hour>5.14 and hour<19.45:
			until_next-=dt
			if until_next<=0.:_approach()
		return
	phase_time+=dt
	singing=maxf(0.,singing-dt)
	time_to_chirp-=dt
	var spread=0.
	var flap=0.
	var landing=0.
	match phase:
		APPROACH:
			var u=clampf(phase_time/ARRIVAL_TIME,0.,1.)
			position=FROM.bezier_interpolate(Vector3(-5.4,3.04,-5.68),Vector3(-2.33,2.9,-5.41),LANDING,u)
			spread=1.-smoothstep(.84,1.01,u)
			flap=1.02*sin(phase_time*TAU*8.86)+.137
			rotation.y=lerpf(-PI+.12,.186,smoothstep(.66,.993,u))
			rotation.z=lerpf(-.23,.163,smoothstep(.36,.91,u))*(1.-smoothstep(.91,1.,u))
			if u>=1.:
				phase=PERCHED
				phase_time=0.
				position=LANDING
				rotation.z=0.
		PERCHED:
			var s=phase_time
			landing=1.-smoothstep(0.,.33,s)
			var hop=clampf((s-4.52)/.261,0.,1.)
			var back=clampf((s-11.11)/.284,0.,1.)
			var airborne=4.*(hop*(1.-hop)+back*(1.-back))
			var dx=(hop-back)*.155
			position=LANDING+Vector3(-dx,airborne*.116,0)
			spread=airborne*.34
			flap=.51*airborne
			rotation.y=.186+.076*sin(3.*s)+.213*_window(s,10.65,12.91,.26)
			rotation.z=.02*airborne
			if time_to_chirp<=0.:
				if s<6.65 or (s>9.7 and s<15.95):
					chirp.emit()
					singing=.183
				time_to_chirp=rng.randf_range(2.45,4.22)*(1.71 if weather else 1.)
			if s>stay_for:
				takeoff_point=position
				phase=DEPART
				phase_time=0.
		DEPART:
			var u=clampf(phase_time/DEPARTURE_TIME,0.,1.)
			var travel=smoothstep(.08,1.,u)
			position=takeoff_point.bezier_interpolate(takeoff_point+Vector3(.36,1.04,-.21),Vector3(1.69,3.67,-6.4),TO,travel)
			rotation.y=lerpf(.27,PI-.051,smoothstep(0.,.17,u))
			rotation.z=-.373*smoothstep(.084,.244,u)
			spread=smoothstep(.032,.157,u)
			flap=.954*sin(phase_time*TAU*8.21)+.16
			if u>=1.:
				phase=GONE
				visible=false
				until_next=rng.randf_range(46.,74.)*(1.61 if weather else 1.)
				if recalled:invite()
	_pose(spread,flap,landing)
