extends Node3D
## Interaction surfaces use the same coordinate space as the paws.
## 4 engine units = 1 m. No collision proxies are needed for visual feedback.

const WATER_SHADER = preload("res://props/water.gdshader")
const GLAZE_SHADER = preload("res://props/stone.gdshader")
const WEAVE = preload("res://art/fabricN.jpg")
const PLACEMENT = {
	"food": Vector3(-2.1,0,.76),
	"water": Vector3(-2.26,0,-.78),
	"ball": Vector3(1.24,.122,.56),
	"litter": Vector3(3.28,0,-.22),
	"bed": Vector3(1.92,0,-1.97),
	"box": Vector3(-1.03,0,-2.62)
}
var items:Dictionary = {}
var _random := RandomNumberGenerator.new()
var _time := 0.
var _water_age := 12.
var _wave := 0.
var _cap:Node3D
var _cap_velocity := Vector3.ZERO
var _surface:ShaderMaterial
var _food:MultiMesh
var _bits:MultiMesh
var _sand:MultiMesh
var _spray:MultiMesh
var _cloud: Array = []
var _paws: Array = []
var _floor_shade:MeshInstance3D
var _last_ball:Vector3 = PLACEMENT.ball
var _batch := SurfaceTool.new()
var _cursor := 0
var _grain_offsets := PackedVector3Array()


func _ready():
	_random.seed = 34217
	for id in PLACEMENT:
		var root := Node3D.new()
		root.name = id.capitalize()
		add_child(root)
		root.position = PLACEMENT[id]
		items[id]=root
	_bowl(items.food, false)
	_bowl(items.water, true)
	_yarn(items.ball)
	_bedding(items.bed)
	items.bed.scale=Vector3(1.15,1.,1.15)
	_box(items.box)
	items.box.scale=Vector3(1.15,1.,1.245)
	_tray(items.litter)
	_particles()
	_contacts()

func _contacts():
	# Local occlusion sits underneath the moving ball and broad support patches.
	var shade=Shader.new()
	shade.code="""
	shader_type spatial;
	render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
	uniform float weight;
	uniform float power;
	void fragment(){
		vec2 p=abs((UV-.5)*2.0);
		float r=pow(pow(p.x,power)+pow(p.y,power),1./power);
		ALBEDO=vec3(.024,.013,.006);
		ALPHA=weight*(1.-smoothstep(.30,1.,r));
	}
	"""
	for def in [["litter",1.65,1.99,.40,6.],["bed",2.28,2.04,.36,3.],["box",2.13,2.03,.39,8.],["water",.84,.84,.51,2.],["food",.84,.84,.51,2.],["ball",.36,.36,.43,2.]]:
		var plane:=PlaneMesh.new()
		plane.size=Vector2(def[1],def[2])
		var m:=ShaderMaterial.new()
		m.shader=shade
		m.set_shader_parameter("weight",def[3])
		m.set_shader_parameter("power",def[4])
		var obj=_emit(self,plane,m,items[def[0]].position,false)
		obj.position.y=.003
		if def[0]=="ball":_floor_shade=obj

func _finish(tint:String, rough=.74, variation=false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.roughness = rough
	mat.vertex_color_use_as_albedo = variation
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return mat

func _emit(root:Node3D, geo:Mesh, mat:Material, at:=Vector3.ZERO, shadow:=true) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	root.add_child(o)
	o.position=at
	o.mesh=geo
	o.material_override=mat
	if not shadow:
		o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return o

func _block(root:Node3D, at:Vector3, size:Vector3, mat:Material, shadow:=true) -> MeshInstance3D:
	var geo := BoxMesh.new()
	geo.size=size
	return _emit(root,geo,mat,at,shadow)

func _multi(root:Node3D,geo:Mesh,mat:Material,n:int,shadow:=true) -> MultiMesh:
	var o := MultiMeshInstance3D.new()
	var m := MultiMesh.new()
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.use_colors=true
	m.mesh=geo
	m.instance_count=n
	o.multimesh=m
	o.material_override=mat
	if not shadow:
		o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(o)
	return m

func _tile(x:float,expo:float) -> float:
	return signf(x)*pow(absf(x),expo)

## Rounded turned ceramics, soft superellipse bolsters and a tray with
## a shallow step-through on the side that faces the cat.
func _turned(path:Array,steps:=72,profile:=0) -> ArrayMesh:
	var vtx := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var norm := PackedVector3Array()
	var row := steps+1
	for j in path.size():
		var r:float=path[j][0]
		var h:float=path[j][1]
		for i in row:
			var u:float=float(i)/steps
			var theta=TAU*u
			var expo:float=1. if profile==0 else (.76 if profile==1 else .29)
			var aspect:float=1. if profile==0 else (.889 if profile==1 else 1.2)
			var x:=r*_tile(cos(theta),expo)
			var z:=r*_tile(sin(theta),expo)*aspect
			var y:float=h
			if profile==1:
				var wrinkles=(.004*sin(theta*24.+1.)+.005*cos(theta*15.+r*8.)+.008*sin(theta*7.+r*2.))
				y+=wrinkles*smoothstep(.0,.19,h)*r
				x*=1.+wrinkles*.42
				z*=1.+wrinkles*.26
				if r<.69 and y>.10:
					y+=.007*cos(x*18.+1.4)*sin(z*13.-2.)-.007*cos(z*7.)
			elif profile==2 and x<-.4:
				y-=maxf(0.,y-.077)*.87*(1.-smoothstep(.29,.56,absf(z)))
			vtx.append(Vector3(x,y,z))
			uv.append(Vector2(x,z)*.79 if profile==1 else Vector2(u,h))
			if i<steps and j<path.size()-1:
				var k=j*row+i
				idx.append_array([k,k+1,k+row,k+1,k+row+1,k+row])
	for j in path.size():
		for i in row:
			var k:=j*row+i
			var a:=vtx[j*row+posmod(i+1,steps)]-vtx[j*row+posmod(i-1,steps)]
			var b:=vtx[mini(j+1,path.size()-1)*row+i]-vtx[maxi(j-1,0)*row+i]
			norm.append(b.cross(a).normalized())
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vtx
	data[Mesh.ARRAY_NORMAL]=norm
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_INDEX]=idx
	var geo:=ArrayMesh.new()
	geo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return geo

func _start_lines():
	_batch=SurfaceTool.new()
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cursor=0

func _cord(points:PackedVector3Array,rad:float,c:Color,sides:=5):
	var axis:=Vector3.UP
	for k in points.size():
		var tangent=(points[mini(k+1,points.size()-1)]-points[maxi(0,k-1)]).normalized()
		if absf(tangent.dot(axis))>.995:axis=Vector3.RIGHT
		var side=tangent.cross(axis).normalized()
		axis=side.cross(tangent).normalized()
		for j in sides:
			var normal:Vector3=axis*cos(j*TAU/sides)+side*sin(j*TAU/sides)
			_batch.set_color(c)
			_batch.set_normal(normal)
			_batch.add_vertex(points[k]+normal*rad)
			if k>0:
				var m=_cursor+j
				var n=_cursor+(j+1)%sides
				for index in [m,n,m-sides,n,n-sides,m-sides]:
					_batch.add_index(index)
		_cursor+=sides

func _bowl(root:Node3D,is_water:bool):
	var glaze:=ShaderMaterial.new()
	glaze.shader=GLAZE_SHADER
	glaze.set_shader_parameter("glaze",Color("557b77") if is_water else Color("eee3d0"))
	var vessel:=_turned([[.0001,.012],[.199,.012],[.208,.007],[.22,.002],[.24,.002],
		[.248,.011],[.253,.024],[.276,.035],[.298,.06],[.316,.09],[.327,.135],
		[.328,.148],[.325,.157],[.318,.161],[.309,.161],[.301,.153],[.298,.136],
		[.291,.113],[.279,.093],[.256,.07],[.221,.053],[.173,.05],[.001,.05]],84)
	_emit(root,vessel,glaze)
	var rim:=_turned([[.328,.14],[.3288,.148],[.326,.157],[.319,.162],[.309,.162],[.301,.155],[.298,.141]],84)
	_emit(root,rim,_finish("d6c5a1" if is_water else "95623f",.32),Vector3.ZERO,false)
	if is_water:
		_surface=ShaderMaterial.new()
		_surface.shader=WATER_SHADER
		_emit(root,_turned([[.298,.137],[.291,.135],[.0001,.135]],72),_surface,Vector3.ZERO,false)
		_cap=Node3D.new()
		root.add_child(_cap)
		_cap.position=Vector3(.003,.137,-.024)
		var top:=_turned([[.0001,-.015],[.060,-.015],[.069,-.012],[.071,-.006],[.071,.025],[.068,.029],[.064,.029],[.063,-.003],[.002,-.006]],48)
		_emit(_cap,top,_finish("c66838",.42))
		var ridge:=BoxMesh.new()
		ridge.size=Vector3(.004,.028,.002)
		var grooves=_multi(_cap,ridge,_finish("d7804a",.5),54,false)
		for i in 54:
			var a=i*TAU/54.
			grooves.set_instance_transform(i,Transform3D(Basis(Vector3.UP,a),Vector3(sin(a)*.071,.009,cos(a)*.071)))
	else:
		var chip=_turned([[.0001,-.6],[.76,-.6],[.94,-.44],[1.,-.21],[.97,.35],[.79,.54],[.26,.57],[.001,.48]],8)
		var kernels=[]
		for layer in 3:
			var count=[66,56,37][layer]
			var extent=[.23,.206,.157][layer]
			for j in count:
				var a=j*2.39996+layer*.79
				var r=sqrt((j+.42)/count)*extent
				var off=Vector3(cos(a)*r,.067+.027*layer+_random.randf_range(-.003,.003),sin(a)*r)
				var q=Basis.from_euler(Vector3(_random.randf_range(-.55,.55),a,_random.randf_range(-.35,.35)))
				q=q.scaled(Vector3(.0235,.023,.022)*_random.randf_range(.86,1.08))
				kernels.append(Transform3D(q,off))
		_food=_multi(root,chip,_finish("ffffff",.87,true),kernels.size())
		for i in kernels.size():
			_food.set_instance_transform(i,kernels[i])
			var color=Color("71381d").lerp(Color("bb7b4d"),_random.randf()).srgb_to_linear()
			_food.set_instance_color(i,color)

func _yarn(root:Node3D):
	var heart=SphereMesh.new()
	heart.radius=.113
	heart.height=.226
	_emit(root,heart,_finish("8c3c28",.98))
	_start_lines()
	for j in 13:
		var a:float=j*2.4
		var polar=acos(1.-2.*(j+.5)/13.)
		var axis=Vector3(sin(polar)*cos(a),cos(polar),sin(polar)*sin(a))
		var up=axis.cross(Vector3.RIGHT).normalized()
		var across=axis.cross(up).normalized()
		for k in 11:
			var points:=PackedVector3Array()
			var r=.114+j*.00047+_random.randf_range(-.0007,.0007)
			for i in 45:
				var angle=TAU*i/44.
				var offset=(k-5)*.065+.039*sin(angle*3.+j)
				var p=axis*offset+up*cos(angle)+across*sin(angle)
				points.append(p.normalized()*r)
			var color=Color("9e412e").lerp(Color("d97a59"),_random.randf()).srgb_to_linear()
			_cord(points,.00348,color)
	var yarn=_finish("ffffff",.94,true)
	yarn.rim_enabled=true
	yarn.rim=.16
	yarn.rim_tint=.93
	_emit(root,_batch.commit(),yarn,Vector3.ZERO,false)

func _cloth(tint:String) -> StandardMaterial3D:
	var mat:=_finish(tint,.932)
	mat.normal_enabled=true
	mat.normal_texture=WEAVE
	mat.normal_scale=.56
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.rim_enabled=true
	mat.rim=.11
	mat.rim_tint=.9
	return mat

func _bedding(root:Node3D):
	var saucer:=_turned([[.001,.002],[.65,.002],[.762,.014],[.835,.045],[.89,.09],
		[.903,.142],[.898,.207],[.88,.241],[.83,.267],[.784,.263],[.722,.223],
		[.671,.178],[.65,.122],[.651,.038],[.001,.035]],112,1)
	_emit(root,saucer,_cloth("637e72"))
	var path=[]
	for i in 49:
		var r=(48-i)/48.*.701+.00001
		path.append([r,.115+.036*pow(r/.7,3.)-.008*cos(r*16.)])
	_emit(root,_turned(path,128,1),_cloth("cfbb99"))
	_start_lines()
	for h in [.082,.241]:
		var points=PackedVector3Array()
		var r=.881
		for i in 145:
			var a=i*TAU/144.
			var wrinkle=(.004*sin(a*24.+1.)+.005*cos(a*15.+r*8.)+.008*sin(a*7.+r*2.))
			var pt=Vector3(r*_tile(cos(a),.76)*(1.+wrinkle*.42),h+wrinkle*smoothstep(.0,.19,h)*r,r*.889*_tile(sin(a),.76)*(1.+wrinkle*.26))
			points.append(pt)
		_cord(points,.009,Color("b9a16b").srgb_to_linear(),7)
	_emit(root,_batch.commit(),_finish("ffffff",.85,true))
	# Doubled woven maker's tab.
	var tag=_block(root,Vector3(.157,.22,.788),Vector3(.142,.096,.009),_cloth("b37d4b"),false)
	tag.rotation.x=-.22
	tag.rotation.y=.054
	for n in 8:
		_block(tag,Vector3(-.056+n*.016,.036,.005),Vector3(.009,.002,.001),_finish("edd2a6"),false)

func _box(root:Node3D):
	var board=_finish("bd8758",.91)
	board.normal_enabled=true
	board.normal_texture=preload("res://art/wallN.jpg")
	board.normal_scale=.28
	var liner=_finish("9d6842",.96)
	var cut=_finish("dfb47e",.9)
	var ink=_finish("493a2c",.94)
	var tape=_finish("a77443",.46)
	_block(root,Vector3(0,.009,0),Vector3(1.515,.018,1.30),liner)
	_block(root,Vector3(0,.394,-.638),Vector3(1.484,.793,.024),board)
	_block(root,Vector3(0,.029,.636),Vector3(1.04,.028,.021),board)
	_block(root,Vector3(0,.031,.704),Vector3(1.04,.016,.15),board).rotation.x=.19
	_block(root,Vector3(-.14,.021,-.024),Vector3(.17,.002,1.246),tape,false)
	for signum in [-1.,1.]:
		_block(root,Vector3(.744*signum,.4,0),Vector3(.025,.8,1.30),board)
		_block(root,Vector3(.632*signum,.4,.637),Vector3(.224,.8,.024),board)
		_block(root,Vector3(.517*signum,.417,.638),Vector3(.005,.766,.027),cut,false)
		_block(root,Vector3(.744*signum,.8,0),Vector3(.026,.008,1.3),cut,false)
		_block(root,Vector3(.632*signum,.8,.637),Vector3(.224,.009,.026),cut,false)
		_block(root,Vector3(.722*signum,.391,.654),Vector3(.018,.768,.002),liner,false)
		_block(root,Vector3(.706*signum,.24,.656),Vector3(.078,.154,.003),tape,false)
		_block(root,Vector3(.228*signum,.518,-.619),Vector3(.426,.021,.003),liner,false)
		# Thin arched flaps, each leaning at a different angle.
		var flap=Node3D.new()
		root.add_child(flap)
		flap.position=Vector3(signum*.744,.799,0)
		flap.rotation.z=-signum*(.67 if signum>0 else .38)
		_block(flap,Vector3(0,.112,0),Vector3(.015,.227,1.265),board)
		_block(flap,Vector3(0,.224,0),Vector3(.017,.005,1.266),cut,false)
		_block(flap,Vector3(0,.112,.633),Vector3(.017,.223,.004),cut,false)
		_block(flap,Vector3(0,.01,0),Vector3(.016,.014,1.266),liner,false)
		# Scored edges and exposed corrugated core.
		var rib=BoxMesh.new()
		rib.size=Vector3(.012,.005,.004)
		var ribs=_multi(flap,rib,liner,81,false)
		for n in 81:ribs.set_instance_transform(n,Transform3D(Basis.IDENTITY,Vector3(0,.226,-.623+n*.01556)))
	# Shipping label with fine code bars and registration marks.
	var label=_block(root,Vector3(.631,.34,.652),Vector3(.207,.137,.003),_finish("e9deca",.9),false)
	label.rotation.z=-.041
	for i in 24:
		_block(label,Vector3(-.086+i*.0075,.011,.002),Vector3(_random.randf_range(.001,.0058),.062,.001),ink,false)
	_block(label,Vector3(-.033,-.034,.002),Vector3(.11,.007,.001),ink,false)
	_block(label,Vector3(.056,-.034,.002),Vector3(.035,.007,.001),ink,false)
	var star=_block(root,Vector3(-.63,.45,.653),Vector3(.198,.009,.002),ink,false)
	for s in [-1.,1.]:
		_block(star,Vector3(.043*s,.072,0),Vector3(.013,.112,.003),ink,false)
		for k in [-1.,1.]:
			_block(star,Vector3(.043*s+k*.013,.114,0),Vector3(.011,.047,.003),ink,false).rotation.z=k*.63

func _tray(root:Node3D):
	var pan=_turned([[.0001,.006],[.52,.006],[.57,.016],[.598,.032],[.632,.164],
		[.638,.212],[.647,.221],[.649,.234],[.641,.243],[.607,.245],[.598,.216],
		[.587,.168],[.549,.065],[.49,.047],[.0001,.047]],144,2)
	var edge=_turned([[.641,.216],[.651,.224],[.654,.231],[.647,.243],[.631,.248],[.608,.246],[.597,.231]],144,2)
	_emit(root,pan,_finish("77877d",.41))
	_emit(root,edge,_finish("e4dac3",.42))
	var filler=_turned([[.569,.062],[.561,.081],[.502,.085],[.002,.084]],108,2)
	_emit(root,filler,_finish("cca978",.96))
	var granule=SphereMesh.new()
	granule.radius=1
	granule.height=2
	granule.radial_segments=5
	granule.rings=2
	_sand=_multi(root,granule,_finish("ffffff",.84,true),2900,false)
	for n in _sand.instance_count:
		var x=_random.randf_range(-.546,.546)
		var z=_random.randf_range(-.663,.663)
		if pow(abs(x)/.558,6.)+pow(abs(z)/.674,6.)>1.:
			x*=.85
		var pos=Vector3(x,_random.randf_range(.081,.093)+.005*sin(z*13.)*cos(x*21.),z)
		var scale_v=Vector3(.013,.009,.014)*_random.randf_range(.75,1.23)
		var rot=Basis.from_euler(Vector3(0.,_random.randf()*TAU,.16))
		_sand.set_instance_transform(n,Transform3D(rot.scaled(scale_v),pos))
		_grain_offsets.append(pos)
		_sand.set_instance_color(n,Color("ae8967").lerp(Color("e2d3b9"),_random.randf()).srgb_to_linear())

func _particles():
	var geo=SphereMesh.new()
	geo.radius=.01
	geo.height=.018
	geo.radial_segments=6
	geo.rings=3
	_bits=_multi(self,geo,_finish("d3b58e"),44,false)
	var drop=SphereMesh.new()
	drop.radius=.007
	drop.height=.021
	drop.radial_segments=8
	drop.rings=4
	_spray=_multi(self,drop,_finish("b9e6e7",.12),16,false)
	_bits.visible_instance_count=0
	_spray.visible_instance_count=0

func _splash(center:Vector3):
	_water_age=0.
	_wave=1.
	var rel=center-items.water.position
	_surface.set_shader_parameter("origin",Vector2(rel.x,rel.z).limit_length(.23))
	_cap_velocity=(items.water.position-center).normalized()*.49+Vector3(.24,0,-.14)
	_cap_velocity.y=0.
	for i in 11:
		var v=Vector3(_random.randf_range(-.48,.48),_random.randf_range(.3,1.22),_random.randf_range(-.52,.52))
		_cloud.append([center,v,true])

func _scatter(center:Vector3):
	for i in 13:
		var v=Vector3(_random.randf_range(-.83,-.12),_random.randf_range(.29,1.2),_random.randf_range(-.4,.4))
		_cloud.append([center,v,false])
	# Displace nearby grains on impact and retain the disturbed bed.
	var local=center-items.litter.position
	var pos:=Vector2(local.x,local.z)
	for i in _grain_offsets.size():
		var off=_grain_offsets[i]
		var planar=Vector2(off.x,off.z)
		var dist=planar.distance_to(pos)
		if dist>.276:continue
		var tr=_sand.get_instance_transform(i)
		tr.origin.y=off.y+.024*exp(-pow((dist-.185)*25.,2.))-.008*exp(-pow(dist*10.,2.))
		_sand.set_instance_transform(i,tr)

func _nearest_paw(anchor:Vector3) -> Vector3:
	var result=anchor
	var best=1.
	for p in _paws:
		var d=p.distance_squared_to(anchor)
		if d<best:
			best=d
			result=p
	return result

func react(sound:String):
	if sound=="splash":
		var p=_nearest_paw(items.water.position+Vector3.UP*.135)
		p.y=.145
		_splash(p)
	elif sound=="sand":
		var p=_nearest_paw(items.litter.position+Vector3.UP*.10)
		p.y=.108
		_scatter(p)

func tick(dt:float,life,cat):
	_time+=dt
	_water_age+=dt
	_paws.clear()
	for p in cat.front_paws:
		_paws.append(to_local(cat.to_global(p+Vector3(0,-.047,.081))))
	var ratio=clampf(float(life.state.get("food",1.)),0.,1.)
	_food.visible_instance_count=roundi(ratio*_food.instance_count)
	var ball:Node3D=items.ball
	var delta=(ball.position-_last_ball).slide(Vector3.UP)
	if delta.length()>.00002 and delta.length()<.65:
		ball.global_rotate(Vector3.UP.cross(delta).normalized(),delta.length()/.122)
	_last_ball=ball.position
	_floor_shade.position=Vector3(ball.position.x,.004,ball.position.z)
	_floor_shade.scale=Vector3.ONE*(1.+.22*ball.position.y)
	_floor_shade.material_override.set_shader_parameter("weight",.42*clampf(1.21-ball.position.y*1.83,0.,1.))
	if life.action=="drink" and _water_age>.57:
		_water_age=0.
		_wave=.29
		_surface.set_shader_parameter("origin",Vector2(.063,.012))
	_surface.set_shader_parameter("elapsed",minf(_water_age,3.))
	_surface.set_shader_parameter("splash",_wave*exp(-_water_age*2.7))
	var force=(Vector3(.033,.136,-.015)-_cap.position)*2.5
	_cap_velocity=(_cap_velocity+force*dt)*exp(-dt*2.1)
	_cap.position+=_cap_velocity*dt
	if life.action=="scoop" or life.action=="drink":
		for p in _paws:
			var local:Vector3=p-items.water.position
			if local.y>.194:continue
			var away=(_cap.position-local).slide(Vector3.UP)
			if away.length()<.151:
				var axis=away.normalized() if away.length()>.005 else Vector3.FORWARD
				_cap.position+=axis*(.151-away.length())
				_cap_velocity+=axis*.004
	var planar=_cap.position.slide(Vector3.UP)
	if planar.length()>.209:
		_cap.position=planar.normalized()*.209
		_cap_velocity=_cap_velocity.bounce(planar.normalized())*.35
	var mag=exp(-_water_age*3.)*_wave
	_cap.position.y=.136+.003*sin(_time*2.67)+.026*mag*sin(_water_age*15.)
	_cap.rotation=Vector3(.026*sin(_time*2.1),.3*_time,.037*cos(_time*2.)+.58*mag*sin(_water_age*13.))
	var sand_count=0
	var water_count=0
	for k in range(_cloud.size()-1,-1,-1):
		var part=_cloud[k]
		part[1].y-=8.6*dt
		part[0]+=part[1]*dt
		if part[0].y<(.137 if part[2] else .092):
			_cloud.remove_at(k)
			continue
		if part[2]:
			if water_count<_spray.instance_count:
				_spray.set_instance_transform(water_count,Transform3D(Basis.IDENTITY,part[0]))
				water_count+=1
		elif sand_count<_bits.instance_count:
			_bits.set_instance_transform(sand_count,Transform3D(Basis.IDENTITY,part[0]))
			sand_count+=1
	_bits.visible_instance_count=sand_count
	_spray.visible_instance_count=water_count
