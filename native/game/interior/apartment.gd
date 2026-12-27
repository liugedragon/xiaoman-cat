extends Node3D
## A sunlit garden flat. Model units are 25 cm. Coordinates are relative to the cat's rug.
const FLOOR = preload("res://art/floor.jpg")
const OAK = preload("res://art/oak.jpg")
const PLASTER = preload("res://art/wall.jpg")
const WEAVE = preload("res://art/fabric.jpg")
const WINDOW = preload("res://art/canopy.png")
const GROUND = preload("res://interior/ground.gdshader")
var ground_surfaces=[]
const GLASS = preload("res://interior/rain_glass.gdshader")
var raining:bool=false
const LANDING_PAD = Vector3(-2.93,1.1,-3.14)
const PAD_SIZE = Vector3(1.9,1.1,1.88)
const Sparrow = preload("res://interior/sparrow.gd")
signal bird_chirp
var perch:Node3D
var bird:Node3D
var perch_root:Node3D
var cat_focus:=Vector3.ZERO
var branch_roost:Node3D
var branch_materials=[]
var rain_glass: MeshInstance3D
var clear_glass: MeshInstance3D
var dry_mat := ShaderMaterial.new()
var rain_mat := ShaderMaterial.new()
var frame_fill := OmniLight3D.new()
var nook_fill := OmniLight3D.new()
var drape_materials=[]
var leaf_mesh:ArrayMesh
var leaves=[]
var spine_font:=SystemFont.new()
var grain
var deep_wood
var foyer_parts = []
const HDR = preload("res://art/room.hdr")
const NORMALS = [preload("res://art/floorN.jpg"),preload("res://art/oakN.jpg"),preload("res://art/wallN.jpg"),preload("res://art/fabricN.jpg")]
var warm_sun := DirectionalLight3D.new()
var sky_light := DirectionalLight3D.new()
var lamp := OmniLight3D.new()
var porch := OmniLight3D.new()
var world := Environment.new()
var shade_mat = StandardMaterial3D.new()
var outside=ShaderMaterial.new()
var day_hour=9.5
var wood
var dark
var trim
var walls
var linen
var ivory
var bronze
var earth
var pottery
var grass
var clay
var seedgen = RandomNumberGenerator.new()
var sections = []
var mat_cache = {}
var mesh_cache = {}
var day_fraction=0.
var moonlight=0.
var backdrop
var curtain_l
var dust_mat

func _ready():
	seedgen.seed=41861
	name="CourtyardFlat"
	_build_palette()
	_init_pilea()
	spine_font.font_names=PackedStringArray(["Georgia","Cambria","Times New Roman"])
	_build_contacts()
	_build_envelope()
	_build_window()
	_build_perch()
	_build_library()
	_build_couch()
	_build_entrance()
	_build_lighting()
	_dust()
	set_day(day_hour)

func flat(hex_code:String, rough=.75,metallic=.0):
	var key=hex_code+str(rough)+str(metallic)
	if mat_cache.has(key):return mat_cache[key]
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(hex_code)
	m.roughness=rough
	m.metallic=metallic
	mat_cache[key]=m
	return m

func mapped(tex,index,scale_factor,wash:Color,strength=.45):
	var m=StandardMaterial3D.new()
	m.albedo_color=wash
	m.albedo_texture=tex
	m.uv1_triplanar=true
	m.uv1_world_triplanar=true
	m.uv1_triplanar_sharpness=5.
	m.uv1_scale=scale_factor
	m.normal_enabled=true
	m.normal_texture=NORMALS[index]
	m.normal_scale=strength
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness=.69
	return m

# Close-up furniture uses a fine weave normal and large-scale flecking, projected in
# world space so the density is constant around curved armrests and pillow corners.
func upholstery(tint:Color,strength:float):
	var m=mapped(PLASTER,3,Vector3.ONE*.289,tint*Color(1.29,1.34,1.39),strength)
	m.roughness=.92
	m.uv1_triplanar_sharpness=2.5
	m.rim_enabled=true
	m.rim=.16
	m.rim_tint=.91
	return m

func _build_palette():
	wood=mapped(FLOOR,0,Vector3(.18,.285,.18),Color(1.28,1.30,1.21),.31)
	dark=mapped(OAK,1,Vector3(.114,.154,.163),Color(1.41,2.22,2.53),.16)
	grain=mapped(FLOOR,0,Vector3(.128,.111,.125),Color(.80,.736,.648),.22)
	deep_wood=mapped(FLOOR,0,Vector3(.13,.111,.115),Color(.31,.29,.28),.12)
	trim=mapped(PLASTER,2,Vector3.ONE*.35,Color(1.32,1.36,1.35),.09)
	walls=mapped(PLASTER,2,Vector3.ONE*.23,Color(1.06,1.115,1.22),.16)
	linen=upholstery(Color("78917e"),.46)
	grass=mapped(PLASTER,2,Vector3.ONE*.96,Color("5b8966"),.35)
	ivory=flat("eee4d0",.61)
	pottery=flat("dbd2ba",.23)
	bronze=flat("a2794e",.3,.72)
	earth=flat("604332",.95)
	clay=mapped(PLASTER,2,Vector3.ONE*.64,Color("c8805d"),.38)
	shade_mat.albedo_color=Color("f3e7d2")
	shade_mat.emission_enabled=true
	shade_mat.emission=Color("ffc574")
	shade_mat.cull_mode=BaseMaterial3D.CULL_DISABLED

func group(parent:Node3D,label:String,p=Vector3.ZERO):
	var obj=Node3D.new()
	obj.name=label
	obj.position=p
	parent.add_child(obj)
	return obj

func geometry(parent,geo,material,p,casts=true):
	var item=MeshInstance3D.new()
	item.mesh=geo
	item.material_override=material
	item.position=p
	if not casts:item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

# Round the edges of furniture with the same radius on each axis, independent of dimension.
func block(parent,material,p,size,r=0.,casts=true):
	var key=str(size)+str(r)
	if not mesh_cache.has(key):
		if r<.001:
			var cube=BoxMesh.new()
			cube.size=size
			mesh_cache[key]=cube
		else:
			var ext=size*.5
			r=minf(r,minf(ext.x,minf(ext.y,ext.z))*.998)
			var inner=ext-Vector3.ONE*r
			var st=SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for axis in 3:
				var a=(axis+1)%3
				var b=(axis+2)%3
				for side in [-1.,1.]:
					var start=axis*72+(36 if side>0. else 0)
					for j in 6:
						for i in 6:
							var v=Vector3.ZERO
							v[axis]=ext[axis]*side
							v[a]=[-ext[a],-inner[a]-r*.42,-inner[a],inner[a],inner[a]+r*.42,ext[a]][i]
							v[b]=[-ext[b],-inner[b]-r*.42,-inner[b],inner[b],inner[b]+r*.42,ext[b]][j]
							var q=v.clamp(-inner,inner)
							var n=(v-q).normalized()
							st.set_normal(n)
							st.set_uv(Vector2(v[a],v[b])*Vector2(side,1.))
							st.add_vertex(q+n*r)
							if i*j>0:
								var h=start+j*6+i
								var indices=[h-7,h-1,h,h-7,h,h-6]
								if side<0:indices.reverse()
								for k in indices:st.add_index(k)
			st.generate_tangents()
			mesh_cache[key]=st.commit()
	return geometry(parent,mesh_cache[key],material,p,casts)

func cylinder(parent,m,p,top,bottom,height,casts=true):
	var key=str([top,bottom,height])
	if not mesh_cache.has(key):
		var s=CylinderMesh.new()
		s.top_radius=top
		s.bottom_radius=bottom
		s.radial_segments=36
		s.rings=1
		s.height=height
		mesh_cache[key]=s
	return geometry(parent,mesh_cache[key],m,p,casts)

func egg(parent,m,p,radii,casts=true):
	if not mesh_cache.has("round"):
		var b=SphereMesh.new()
		b.radius=1
		b.height=2
		b.radial_segments=24
		b.rings=16
		mesh_cache["round"]=b
	var item=geometry(parent,mesh_cache["round"],m,p,casts)
	item.scale=radii
	return item

func stem(parent,m,a,b,r):
	var axis=b-a
	var rod=cylinder(parent,m,(a+b)/2.,r,r*1.2,axis.length(),r>.05)
	rod.quaternion=Quaternion(Vector3.UP,axis.normalized())
	return rod

func _ground(jute:bool) -> ShaderMaterial:
	var m=ShaderMaterial.new()
	m.shader=GROUND
	m.set_shader_parameter("jute",jute)
	m.set_shader_parameter("diffuse",WEAVE if jute else FLOOR)
	m.set_shader_parameter("relief",NORMALS[3] if jute else NORMALS[0])
	m.set_shader_parameter("gloss",preload("res://art/floorR.jpg"))
	m.set_shader_parameter("canopy",WINDOW)
	ground_surfaces.append(m)
	return m

func _build_envelope():
	var planks=_ground(false)
	block(self,planks,Vector3(0,-.103,1.44),Vector3(17,.177,13.22),0.,false)
	# A hand-bound, woven jute rug with sage double piping.
	var rug=group(self,"WovenJute")
	var fabric=_ground(true)
	block(rug,fabric,Vector3(0,-.008,0),Vector3(4.58,.016,3.15),.009,false)
	var piping=flat("887353",.944)
	for k in [-1,1]:
		for w in [0.,.055]:
			block(rug,piping,Vector3((2.193-w)*k,.001,0),Vector3(.013,.004,2.985-w*2.),0.,false)
			block(rug,piping,Vector3(0,.001,(1.488-w)*k),Vector3(4.39-w*2.,.004,.013),0.,false)
		var col=MultiMeshInstance3D.new()
		var tufts=MultiMesh.new()
		tufts.transform_format=MultiMesh.TRANSFORM_3D
		var tuft=CylinderMesh.new()
		tuft.radial_segments=6
		tuft.rings=1
		tuft.top_radius=.00255
		tuft.bottom_radius=.004
		tuft.height=.095
		tuft.material=flat("dbc5a0",.968)
		tufts.mesh=tuft
		tufts.instance_count=558
		for j in 186:
			var turn=seedgen.randf_range(-.19,.19)
			var span=seedgen.randf_range(.78,1.19)
			for thread in 3:
				var len_factor=span*(.95+.071*sin(25.36*j+thread*2.41))
				var bas=Basis(Vector3.UP,turn+(thread-1)*.082)*Basis(Vector3.BACK,-k*PI*.5)*Basis.from_scale(Vector3(1.,len_factor,1.))
				var offset=Vector3(k*(2.276+.042*len_factor),-.007+.003*cos(5.*thread+3.5*j),(j-92.5)*.0167+.004*(thread-1))
				tufts.set_instance_transform(j*3+thread,Transform3D(bas,offset))
		col.multimesh=tufts
		col.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rug.add_child(col)
	# The rear wall has a real aperture so that mullions cast moving shadows.
	block(self,walls,Vector3(0,.3,-4.83),Vector3(17,.61,.26))
	block(self,walls,Vector3(0,8.6,-4.83),Vector3(17,3.2,.26))
	block(self,walls,Vector3(-7.56,3.8,-4.83),Vector3(1.88,6.4,.26))
	block(self,walls,Vector3(5.04,3.8,-4.83),Vector3(6.92,6.4,.26))
	for s in [-1.,1.]:
		block(self,walls,Vector3(8.58*s,5.,1.3),Vector3(.22,10.2,13.5))
		block(self,trim,Vector3(8.43*s,.166,1.3),Vector3(.114,.33,13.5),.022)
	foyer_parts.append(block(self,walls,Vector3(0,5.,8.1),Vector3(17,10.2,.22)))
	for z in [-4.66,7.93]:
		var plinth=block(self,trim,Vector3(0,.167,z),Vector3(17,.345,.125),.023)
		var beading=block(self,trim,Vector3(0,.347,z),Vector3(17,.034,.14),.015)
		if z>0.:foyer_parts.append_array([plinth,beading])
	block(self,walls,Vector3(0,10.05,1.1),Vector3(17.2,.16,13.8))
	sections.append([rug,"floor"])

func _build_window():
	var win=group(self,"OakBayWindow",Vector3(-2.52,0,-4.74))
	outside.shader=preload("res://interior/garden.gdshader")
	outside.set_shader_parameter("garden",WINDOW)
	var vista=QuadMesh.new()
	vista.size=Vector2(35.,19.7)
	backdrop=geometry(win,vista,outside,Vector3(.5,4.2,-8.),false)
	# Mirrored wings keep the horizon continuous when looking through the glass at a grazing angle.
	for side in [-1.,1.]:
		var wing=geometry(win,vista,outside,Vector3(.5+35.*side,4.2,-8.),false)
		wing.rotation.y=PI
	var pane=QuadMesh.new()
	pane.size=Vector2(8.165,6.303)
	rain_mat.shader=GLASS
	rain_mat.set_shader_parameter("garden",WINDOW)
	rain_glass=geometry(win,pane,rain_mat,Vector3(0,3.79,-.034),false)
	rain_glass.name="RainGlass"
	rain_glass.visible=raining
	dry_mat.shader=preload("res://interior/clear_pane.gdshader")
	clear_glass=geometry(win,pane,dry_mat,Vector3(0,3.79,-.034),false)
	clear_glass.name="ColdGlass"
	clear_glass.visible=not raining
	var seal=flat("4b3e2d",.88)
	var sash=mapped(FLOOR,0,Vector3(.17,.134,.14),Color(.942,.887,.85),.264)
	sash.roughness=.519
	for sx in [-4.08,-1.35,1.42,4.08]:
		block(win,seal,Vector3(sx,3.805,-.032),Vector3(.161,6.46,.057),.01,false)
		block(win,sash,Vector3(sx,3.805,0),Vector3(.139,6.46,.24),.012)
		block(win,trim,Vector3(sx,3.82,.126),Vector3(.081,6.45,.037),.013)
	for y in [.67,2.44,6.92]:
		block(win,seal,Vector3(0,y,-.032),Vector3(8.25,.142,.053),.008,false)
		block(win,sash,Vector3(0,y,.005),Vector3(8.25,.124,.226),.013)
		block(win,trim,Vector3(0,y,.128),Vector3(8.25,.071,.044),.014)
		block(win,ivory,Vector3(0,y-.045,.108),Vector3(8.25,.022,.039),.009,false)
	block(win,wood,Vector3(0,.624,.18),Vector3(8.58,.132,.68),.036)
	block(win,sash,Vector3(0,.561,.446),Vector3(8.48,.042,.12),.016)
	block(win,dark,Vector3(0,.519,.24),Vector3(8.39,.084,.335),.016)
	for i in [-1.,1.]:
		var c=group(win,"Drape",Vector3(3.245 if i>0 else -4.02,0,.994))
		if i>0:c.scale.x=.652
		sections.append([c,"drape"])
		make_drape(c,i)
		if i<0:curtain_l=c
	var latch=Vector3(1.42,1.72,.15)
	block(win,bronze,latch,Vector3(.088,.262,.037),.016)
	for dir in [-1.,1.]:
		var stud=latch+Vector3(0,.089*dir,.019)
		egg(win,bronze,stud,Vector3(.013,.013,.004),false)
		block(win,seal,stud+Vector3(0,0,.004),Vector3(.021,.0024,.0012),0.,false).rotation.z=dir*.51
	cylinder(win,bronze,latch+Vector3(0,.071,.059),.032,.032,.116).rotation.x=PI/2
	block(win,bronze,latch+Vector3(.072,.071,.114),Vector3(.226,.05,.051),.019)
	plant(self,Vector3(-.793,.691,-4.435),.67)
	sections.append([plant(self,Vector3(-5.64,0,-2.82),1.67),"fern"])
	var books=group(self,"Stack",Vector3(.07,.693,-4.39))
	books.rotation.y=.1
	stack(books,3,.92)

func call_bird():
	if is_instance_valid(bird):bird.invite()

func tick(dt:float):
	if is_instance_valid(bird):
		bird.tick(dt,day_hour,raining)
		if branch_roost:
			var flutter=0.
			if bird.phase==Sparrow.PERCHED:
				flutter=-.025*sin(17.*bird.phase_time)*exp(-6.*bird.phase_time)
			branch_roost.position.y=flutter
			if bird.phase==Sparrow.PERCHED:bird.position.y+=flutter

func _build_perch():
	perch=group(self,"WindowSeat",LANDING_PAD)
	perch.set_meta("size",PAD_SIZE)
	var frame=StaticBody3D.new()
	frame.name="Platform"
	perch.add_child(frame)
	var solid=CollisionShape3D.new()
	solid.name="Deck"
	solid.shape=BoxShape3D.new()
	solid.shape.size=PAD_SIZE
	solid.position.y=-.55
	frame.add_child(solid)
	# The rigid seat is at anchor Y exactly; clear the carton lid underneath the lip.
	perch_root=group(perch,"TambourCabinet")
	var base=perch_root
	var pale=mapped(FLOOR,0,Vector3(.16,.12,.139),Color(.97,.96,.87),.31)
	pale.roughness=.53
	var core=mapped(FLOOR,0,Vector3(.198,.156,.126),Color(.644,.562,.532),.224)
	core.roughness=.596
	var deep=mapped(FLOOR,0,Vector3(.211,.17,.137),Color(.27,.21,.162),.166)
	var brass=flat("bb9354",.37,.63)
	var woven=ShaderMaterial.new()
	woven.shader=preload("res://interior/wicker.gdshader")
	block(base,deep,Vector3(0,-1.035,0),Vector3(1.641,.135,1.55),.028)
	block(base,grain,Vector3(0,-.977,0),Vector3(1.731,.08,1.69),.024)
	block(base,core,Vector3(0,-.528,0),Vector3(1.72,.843,1.688),.035)
	block(base,pale,Vector3(0,-.042,0),Vector3(1.9,.084,1.88),.034)
	block(base,deep,Vector3(0,-.095,0),Vector3(1.768,.025,1.725),.012)
	block(base,grain,Vector3(0,-.151,0),Vector3(1.808,.095,1.754),.021)
	for s in [-1.,1.]:
		var panel=group(base,"Inset",Vector3(0,-.56,.85*s))
		if s<0.:panel.rotation.y=PI
		block(panel,deep,Vector3(0,0,.001),Vector3(1.677,.756,.039),.012)
		for side in [-1.,1.]:
			var panel_anchor=group(panel,"Cane",Vector3(side*.409,0,.022))
			block(panel_anchor,woven,Vector3.ZERO,Vector3(.697,.608,.014))
			for signum in [-1.,1.]:
				block(panel_anchor,wood,Vector3(signum*.379,0,.012),Vector3(.058,.728,.05),.011)
				block(panel_anchor,wood,Vector3(0,.333*signum,.012),Vector3(.714,.064,.05),.011)
			var knob_anchor=Vector3(-.372*side,.068,.052)
			cylinder(panel_anchor,brass,knob_anchor,.023,.023,.07).rotation.x=PI/2.
			egg(panel_anchor,brass,knob_anchor+Vector3(0,0,.053),Vector3(.039,.039,.034))
		var edge_panel=group(base,"SidePanel",Vector3(.86*s,-.56,0))
		edge_panel.rotation.y=PI*.5*s
		block(edge_panel,deep,Vector3.ZERO,Vector3(1.56,.71,.018),.008)
		for t in 27:
			block(edge_panel,grain,Vector3((t-13)*.056,0,.013),Vector3(.047,.687,.033),.014)
	soft_patch(base,Vector3(0,-1.107,0),Vector2(3.05,3.07),.844)
	for s in [-1.,1.]:
		for k in [-1.,1.]:
			soft_patch(base,Vector3(s*.655,-1.107,k*.69),Vector2(1.11,1.114),.748)
	var edge=group(self,"WindowFooting",Vector3(-2.93,0,-4.366))
	block(edge,grain,Vector3(0,.613,0),Vector3(1.708,.078,.529),.018)
	branch_roost=group(self,"ElmBranch")
	_build_branch(branch_roost)
	bird=Sparrow.new()
	bird.chirp.connect(func():bird_chirp.emit())
	add_child(bird)

func _build_branch(root_node:Node3D):
	var bark=ShaderMaterial.new()
	bark.shader=preload("res://interior/elm.gdshader")
	bark.set_shader_parameter("bark_dark",Color("2c211b"))
	bark.set_shader_parameter("bark_light",Color("937258"))
	var outer=bark.duplicate()
	outer.set_shader_parameter("moss",.21)
	outer.set_shader_parameter("bark_light",Color("795941"))
	branch_materials.append_array([bark,outer])
	var twigs=flat("68503b",.891)
	var limb=[Vector3(2.04,1.407,-5.818),Vector3(.881,1.953,-5.797),Vector3(-.844,2.211,-5.619),Vector3(-1.646,2.485,-5.484),Vector3(-1.972,2.53,-5.422),Vector3(-2.38,2.53,-5.42),Vector3(-2.993,2.625,-5.461),Vector3(-3.523,2.838,-5.537),Vector3(-4.916,3.064,-5.679)]
	_twist(root_node,limb,[.122,.103,.084,.063,.052,.049,.036,.028,.009],bark)
	_twist(root_node,[limb[0],Vector3(2.41,1.26,-5.85),Vector3(3.98,.82,-6.08),Vector3(5.38,.24,-6.26),Vector3(5.97,-1.49,-6.66)],[.121,.126,.138,.152,.228],bark)
	_twist(root_node,[limb[8],Vector3(-5.33,3.255,-5.611),Vector3(-5.784,3.486,-5.78)],[.009,.006,.0011],twigs)
	for a in [
			[limb[1],Vector3(.31,2.241,-5.93),Vector3(.014,2.701,-6.055),Vector3(-.551,2.95,-6.125)],
			[limb[2],Vector3(-.983,2.709,-5.722),Vector3(-.94,2.922,-5.671),Vector3(-1.11,3.31,-5.709)],
			[limb[6],Vector3(-3.316,2.521,-5.686),Vector3(-3.665,2.464,-5.672),Vector3(-3.887,2.317,-5.619)],
			[limb[7],Vector3(-3.786,3.169,-5.716),Vector3(-4.243,3.36,-5.824),Vector3(-4.596,3.741,-5.811)],
			[limb[3],Vector3(-1.756,2.35,-5.883),Vector3(-2.14,2.188,-6.104),Vector3(-2.357,2.221,-6.456)]
	]:
		_twist(root_node,a,[.027,.019,.012,.003],outer)
		for j in 3:
			var dir=a[j+1]-a[j]
			var sprig=a[j]+.62*dir
			var tip=sprig+Vector3(-.163,.128*cos(j*4.03),sin(j*2.27)*.137)
			_twist(root_node,[sprig,tip],[.008,.003],twigs)
			for i in 4:
				var dy=.1*cos(5.44*j+i*2.49)
				var node=geometry(root_node,leaf_mesh,leaves[(i+j)%leaves.size()],tip+Vector3(cos(i*2.44)*.106,dy,sin(i*2.44)*.11),false)
				node.scale=Vector3(.065,.061,.157)*(.67+.37*absf(sin(i*.874+j*1.99)))
				node.rotation=Vector3(1.04+i*.17,j*.85,.49+i*2.38)

func _twist(parent,p,r,m):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings=19
	var axis=Vector3.UP
	var sub=9
	var count=(p.size()-1)*sub+1
	for j in count:
		var i=mini(j/sub,p.size()-2)
		var u=j/float(sub)-i
		var size=lerpf(r[i],r[i+1],u)
		var tangent:Vector3=(p[i+1]-p[i]).normalized()
		axis=axis.slide(tangent).normalized()
		var bit=tangent.cross(axis)
		var origin:Vector3=p[i].lerp(p[i+1],u)
		for v in rings:
			var a=TAU*v/rings
			var n=axis*cos(a)+bit*sin(a)
			var bulge=1.+.056*sin(5.*a+.198*j)+.059*sin(3.*a-.43*j)
			st.set_normal(n)
			st.set_uv(Vector2(float(j)/sub,float(v)/rings))
			st.add_vertex(origin+n*size*bulge)
			if j>0:
				var h=j*rings+v
				var k=j*rings+(v+1)%rings
				for idx in [h-rings,h,k,k,k-rings,h-rings]:st.add_index(idx)
	st.generate_tangents()
	geometry(parent,st.commit(),m,Vector3.ZERO,false)

func make_drape(parent,signum):
	var cloth=ShaderMaterial.new()
	cloth.shader=preload("res://interior/curtain.gdshader")
	cloth.set_shader_parameter("weave",NORMALS[3])
	drape_materials.append(cloth)
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx=154
	var ny=47
	for j in ny:
		var t=float(j)/(ny-1)
		for i in nx:
			var u=float(i)/(nx-1)
			var k=u*TAU*5.86+.47*sin(u*9.+t*4.)
			var x=(u-.5)*1.84*(1.-.28*t)+signum*(.15+.21*sin(t*PI))
			var y=t*7.5+.032+.029*(1.-t)*sin(k*.67)
			var z=.151*sin(k)+.042*cos(k*2.+t)+.037*cos(u*7.)+.064*sin(t*PI)
			z+=.018*sin(14.*u+t*4.)*sin(t*7.+4.*u)+.009*sin((t+u)*7.63)
			st.set_uv(Vector2(u,t))
			st.add_vertex(Vector3(x,y,z))
			if i>0 and j>0:
				var ix=j*nx+i
				for h in [ix-nx-1,ix-1,ix,ix-nx-1,ix,ix-nx]:st.add_index(h)
	st.generate_normals()
	st.generate_tangents()
	geometry(parent,st.commit(),cloth,Vector3.ZERO)

func stack(parent,count,scale_factor=1.):
	var colors=["955239","685e48","aa8d66","475d5a","c08b57"]
	var y=.0
	soft_patch(parent,Vector3.ZERO+Vector3.UP*.002,Vector2(1.04,.76),.53)
	for i in count:
		var b=group(parent,"Volume",Vector3(.032*cos(i*4.),y,0))
		b.rotation.y=.17*sin(i*7.1)
		var ht=.086+(i%3)*.014
		var w=.75-.039*i
		var cover=flat(colors[i%colors.size()])
		block(b,ivory,Vector3(0,ht*.5,0),Vector3(w-.023,ht-.015,.423))
		for d in [.006,ht-.006]:
			block(b,cover,Vector3(0,d,0),Vector3(w,.012,.448))
		block(b,cover,Vector3(0,ht*.5,.22),Vector3(w,ht,.028),.01)
		for s in [-1.,1.]:block(b,bronze,Vector3(.385*w*s,ht*.5,.236),Vector3(.015,ht,.003),0.,false)
		if i<count-1:soft_patch(b,Vector3(0,ht+.001,0),Vector2(1.07,.755),.521)
		y+=ht
	parent.scale=Vector3.ONE*scale_factor

func _pilea_mesh():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps=28
	for r in 9:
		var rad=float(r)/8.
		for k in steps:
			var theta=TAU*k/steps
			var x=rad*cos(theta)
			var z=rad*sin(theta)
			var y=.164*(1.-cos(rad*2.7))+.11*rad*rad*cos(4.*theta+.48)+.062*sin(2.*theta)*rad
			var scale_r=1.+.036*sin(6.*theta+.5)+.057*cos(theta*3.)
			st.set_uv(Vector2(x,z)*.5+Vector2.ONE*.5)
			st.add_vertex(Vector3(x*scale_r,y,z*scale_r-.094*rad*rad))
			if r==0:continue
			var i=r*steps+k
			var j=r*steps+(k+1)%steps
			for idx in [i-steps,i,j,j,j-steps,i-steps]:st.add_index(idx)
	st.generate_normals()
	return st.commit()

func _init_pilea():
	var shader=preload("res://interior/pilea.gdshader")
	leaf_mesh=_pilea_mesh()
	for color in ["426635","345836","739143","668443","365e43"]:
		var m=ShaderMaterial.new()
		m.shader=shader
		m.set_shader_parameter("tint",Color(color))
		leaves.append(m)

func plant(parent,p,sz):
	var obj=group(parent,"Pilea",p)
	obj.scale=Vector3.ONE*sz
	cylinder(obj,clay,Vector3(0,.247,0),.343,.244,.492)
	cylinder(obj,clay,Vector3(0,.466,0),.367,.361,.078)
	cylinder(obj,earth,Vector3(0,.501,0),.329,.324,.018)
	cylinder(obj,clay,Vector3(0,.025,0),.319,.30,.05)
	soft_patch(obj,Vector3(0,.003,0),Vector2(.902,.87),.67)
	for j in 24:
		var a=j*2.39996
		var radius=.19+.48*(j%7)/6.
		var end=Vector3(cos(a)*radius,.916+seedgen.randf_range(.0,.67)-radius*.46,sin(a)*radius)
		stem(obj,grass,Vector3(.045*cos(a),.49,.045*sin(a)),end,.009)
		var leaf=geometry(obj,leaf_mesh,leaves[j%5],end)
		leaf.scale=Vector3(.146,.088,.165)*(1.+seedgen.randf_range(-.17,.21))
		leaf.rotation=Vector3(seedgen.randf_range(-.4,.75),a+.71,seedgen.randf_range(-.62,.62))

	return obj

func _library_book(root_node,slot:int,w:float,h:float,cover):
	var paper=flat(["d5c39c","dcd0ba","d2bd97","c2b295"][slot%4],.94)
	var lip=.005
	var depth=.304+h*.19
	var thick=w*.232
	var casing=depth*.5
	var ink=flat("dfc59a") if (slot%4)!=2 else flat("4e4432")
	block(root_node,paper,Vector3(0,h*.5,-.017),Vector3(w-.013,h-.018,depth-.031),.004)
	for s in [-1,1]:
		block(root_node,cover,Vector3((w*.5-lip*.5)*s,h*.5,-.004),Vector3(lip,h,depth),.0019)
	block(root_node,cover,Vector3(0,h*.5,casing-.021),Vector3(w,h,.058),minf(.022,thick))
	var face=casing+.009
	for q in [.051,.071,h-.048]:
		block(root_node,ink,Vector3(0,q,face),Vector3(w*.72,.005,.0019),0.,false)
	if slot%3==0:
		for q in [.086,h-.077]:
			block(root_node,cover,Vector3(0,q,face),Vector3(w*.83,.017,.011),.005,false)
	var varnish=flat("896143") if slot%2 else flat("395346")
	block(root_node,varnish,Vector3(0,h*.705,face),Vector3(w*.77,.099,.003),.0014,false)
	var title=Label3D.new()
	title.font=spine_font
	title.text=["I","II","III","IV","V","VI","VII","VIII","IX","X"][slot%10]
	title.font_size=50
	title.pixel_size=minf(.00086,w*.0066)
	title.modulate=Color("f2dfae")
	title.outline_size=0
	title.shaded=true
	title.position=Vector3(0,h*.707,face+.0024)
	root_node.add_child(title)
	if slot%5==1:
		var strip=flat("ae5e3e")
		block(root_node,strip,Vector3(-.012,h+.0007,-.126),Vector3(.014,.003,.224),0.,false)
	# Imprint with a raised diamond and a gilt foil border.
	var emblem=block(root_node,ink,Vector3(0,h*.34,face+.002),Vector3(.018,.018,.002),0.,false)
	emblem.rotation.z=PI/4

func _build_library():
	var cabinet=group(self,"ListeningNook",Vector3(3.71,0,-3.73))
	soft_patch(cabinet,Vector3(0.,-.011,.18),Vector2(5.29,2.32),.49)
	soft_patch(cabinet,Vector3(0.,-.011,-.17),Vector2(5.12,1.544),.65)
	soft_patch(cabinet,Vector3(-.77,1.113,-.05),Vector2(3.53,1.61),.711)
	soft_patch(cabinet,Vector3(-.87,1.114,.326),Vector2(2.97,.738),.72)
	soft_patch(cabinet,Vector3(1.,1.113,.15),Vector2(2.43,1.88),.72)
	soft_patch(cabinet,Vector3(1.09,.422,.186),Vector2(2.61,1.78),.639)
	soft_patch(cabinet,Vector3(-1.066,1.8656,.084),Vector2(1.302,1.),.54)
	soft_patch(cabinet,Vector3(0.,1.8656,.087),Vector2(1.724,1.04),.62)
	soft_patch(cabinet,Vector3(1.26,1.8656,.074),Vector2(1.14,1.),.54)
	sections.append([cabinet,"back"])
	for sx in [-1.73,1.73]:
		for z in [-.48,.48]:
			var foot=cylinder(cabinet,deep_wood,Vector3(sx,.162,z),.087,.056,.345)
			foot.rotation.z=-sx*.055
			cylinder(cabinet,bronze,Vector3(sx*1.010,.038,z),.060,.061,.077)
			soft_patch(cabinet,Vector3(sx*1.010,-.006,z),Vector2(.248,.244),.86)
		block(cabinet,grain,Vector3(sx+.14*signf(sx),1.068,0),Vector3(.109,1.47,1.348),.026)
	block(cabinet,deep_wood,Vector3(0,1.09,-.62),Vector3(3.67,1.53,.064))
	for y in [.363,1.056,1.811]:
		block(cabinet,grain,Vector3(0,y,0),Vector3(3.84,.11,1.37),.019)
	block(cabinet,grain,Vector3(.286,1.107,0),Vector3(.084,1.45,1.312),.012)
	block(cabinet,deep_wood,Vector3(-.77,.697,.397),Vector3(2.119,.59,.25),.013)
	for x in [-1.29,-.264]:
		block(cabinet,wood,Vector3(x,.707,.556),Vector3(.992,.534,.176),.021)
		for j in [-1,1]:
			block(cabinet,grain,Vector3(x,.707+.227*j,.65),Vector3(.929,.022,.016),.006)
			block(cabinet,grain,Vector3(x+.455*j,.707,.65),Vector3(.023,.463,.016),.006)
			var pin=cylinder(cabinet,bronze,Vector3(x+.125*j,.801,.686),.023,.023,.088)
			pin.rotation.x=PI/2
		block(cabinet,bronze,Vector3(x,.801,.736),Vector3(.329,.031,.038),.014)
	var covers=["bd7d58","5d6659","bf9e71","635745","e1d8bf","885442","383d38","d3bb8e","496966","ad9b7a"]
	var x=-1.756
	for i in 13:
		var w=seedgen.randf_range(.097,.15)
		var h=seedgen.randf_range(.394,.633)
		var b=group(cabinet,"Book",Vector3(x+w*.5,1.112,.32+seedgen.randf_range(-.08,.055)))
		if i==12:b.rotation.z=-.204
		elif i==9:b.rotation.z=.027
		b.rotation.y=.042*sin(i*1.22)
		var cover=flat(covers[i%covers.size()])
		soft_patch(b,Vector3(0,.002,.077),Vector2(w*1.8,.652),.71)
		_library_book(b,i,w,h,cover)
		x+=w+.011
	var more=group(cabinet,"Stack",Vector3(1.076,.42,.293))
	stack(more,4,1.16)
	for i in 2:
		soft_patch(cabinet,Vector3(.74+.66*i,1.117,.28),Vector2(.69,.66),.65)
		var o=group(cabinet,"Speckle",Vector3(.74+.66*i,1.112,.28))
		var c=pottery if i==0 else clay
		egg(o,c,Vector3(0,.173,0),Vector3(.235,.179,.235))
		cylinder(o,c,Vector3(0,.321,0),.099,.18,.135)
		cylinder(o,c,Vector3(0,.396,0),.101,.097,.058)
		cylinder(o,earth,Vector3(0,.426,0),.087,.084,.003)
		if i==1:o.scale=Vector3.ONE*1.245
	var base=group(cabinet,"TableLamp",Vector3(-1.066,1.864,.084))
	cylinder(base,bronze,Vector3(0,.041,0),.25,.28,.082)
	egg(base,pottery,Vector3(0,.338,0),Vector3(.306,.336,.306))
	cylinder(base,bronze,Vector3(0,.722,0),.041,.041,.37)
	cylinder(base,shade_mat,Vector3(0,1.021,0),.345,.578,.58,false)
	lamp.position=Vector3(0,.873,.166)
	lamp.light_color=Color("ffb365")
	lamp.omni_range=5.46
	base.add_child(lamp)
	stack(group(cabinet,"Stack",Vector3(.07,1.87,.08)),2,1.32)
	plant(cabinet,Vector3(1.26,1.87,.074),.89)
	var photo=group(self,"Print",Vector3(6.54,3.35,-4.54))
	block(photo,dark,Vector3.ZERO,Vector3(1.95,2.62,.102),.034)
	block(photo,ivory,Vector3(0,0,.06),Vector3(1.825,2.5,.032))
	block(photo,flat("c28b53"),Vector3(0,.052,.08),Vector3(1.364,1.971,.02))
	egg(photo,flat("f1d5b3"),Vector3(-.188,.482,.096),Vector3(.238,.238,.012))

func _soft_cushion(parent,m):
	# Shared edge seam, two smoothly inflated fabric panels and a few shallow corner creases.
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n=27
	for signum in [1.,-1.]:
		var offset=n*n if signum<0. else 0
		for j in n:
			for i in n:
				var u=float(i)/(n-1)
				var v=float(j)/(n-1)
				var x=2.*u-1.
				var y=2.*v-1.
				var w=maxf(0.,(1.-x*x)*(1.-y*y))
				var z=.298*pow(w,.36)
				z+=.014*sin(22.*(x+y))*pow(absf(y*x),3.)*smoothstep(.0,.04,w)
				var q=Vector3(x*.598*(1.-.041*y*y),y*.626*(1.-.047*x*x),z*signum)
				st.set_uv(Vector2(u,v))
				st.add_vertex(q)
				if i>0 and j>0:
					var k=j*n+i+offset
					var idx=[k-n-1,k-1,k,k-n-1,k,k-n]
					if signum<0.:idx.reverse()
					for vtx in idx:st.add_index(vtx)
	st.generate_normals()
	st.generate_tangents()
	geometry(parent,st.commit(),m,Vector3.ZERO)

# Woven lap throw. The longitudinal curve follows the seat and its rounded
# front before falling down the timber fascia. Side edges sag independently.
func _throw_over(sofa):
	var cloth=ShaderMaterial.new()
	cloth.shader=preload("res://interior/coverlet.gdshader")
	cloth.set_shader_parameter("weave",NORMALS[3])
	cloth.set_shader_parameter("dye",PLASTER)
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols=80
	for i in 85:
		var v=i/84.
		var lean=clampf((v-.435)/.217,0.,1.)*PI*.5
		var fall=maxf(.0,(v-.652)/.348)
		var z=.195+minf(v,.435)*2.62+.26*sin(lean)+.082*fall
		var y=1.584-.245*(1.-cos(lean))-.951*fall
		for j in cols:
			var t=float(j)/(cols-1)
			var fold=sin(t*18.+.72*cos(v*5.))+.41*cos(t*39.+v*6.1)+.23*sin(t*53.-v*4.)
			var height=.012+.021*fold+.009*sin(t*9.+v*3.)+.004*sin(t*123.-v*16.)
			var x=.64+t*1.36-.27*v+.053*sin(4.6*v)+.046*fall*(t-.5)
			# Apply the wrinkles along the rolled edge's normal. The minimum
			# radius stays clear of the cushion even at a deep fold.
			var p=Vector3(x,y+height*cos(lean)+.098*fall*(t-.44)+.038*fall*sin(5.*t),z+height*sin(lean)*1.09)
			st.set_uv(Vector2(t,v))
			st.add_vertex(p)
			if i>0 and j>0:
				var a=i*cols+j
				for index in [a-cols-1,a-1,a,a-cols-1,a,a-cols]:st.add_index(index)
	st.generate_normals()
	st.generate_tangents()
	geometry(sofa,st.commit(),cloth,Vector3.ZERO)

func _build_couch():
	var sofa=group(self,"LinenSettee",Vector3(5.99,0,1.54))
	sofa.rotation.y=-PI/2
	sections.append([sofa,"right"])
	for x in [-3.12,3.12]:
		for z in [-1.08,1.08]:cylinder(sofa,dark,Vector3(x,.204,z),.135,.102,.406)
	block(sofa,wood,Vector3(0,.429,0),Vector3(6.83,.216,2.89),.075)
	block(sofa,linen,Vector3(0,.78,0),Vector3(6.92,.63,2.99),.163)
	block(sofa,linen,Vector3(0,1.75,-1.196),Vector3(6.9,2.685,.776),.276)
	var seam=mapped(PLASTER,3,Vector3.ONE*.36,Color("a2b49e"),.36)
	_throw_over(sofa)
	for s in [-1.,1.]:
		block(sofa,linen,Vector3(3.19*s,1.308,.18),Vector3(.579,1.4,2.651),.22)
		block(sofa,linen,Vector3(1.44*s,1.262,.413),Vector3(2.88,.555,2.248),.198)
		block(sofa,linen,Vector3(1.44*s,2.18,-.596),Vector3(2.874,1.684,.667),.245).rotation.x=-.18
		block(sofa,seam,Vector3(1.44*s,1.361,1.522),Vector3(2.48,.029,.032),.012,false)
		var stitch=group(sofa,"UpholsteryBack",Vector3(1.44*s,2.18,-.596))
		stitch.rotation.x=-.18
		block(stitch,seam,Vector3(0,.737,.291),Vector3(2.473,.037,.038),.016,false)
		for x in [-.667,.0,.667]:
			egg(stitch,seam,Vector3(x,.107,.326),Vector3(.059,.059,.029),false)
		var pillow=group(sofa,"Pillow",Vector3(2.1*s,2.026,.14))
		pillow.rotation=Vector3(-.35,.28*-s,.28*-s)
		var fabric=upholstery(Color("ba764d") if s<0 else Color("efe5cf"),.62)
		_soft_cushion(pillow,fabric)
	for sx in [-1.,1.]:
		for sz in [-1.,1.]:
			soft_patch(sofa,Vector3(3.12*sx,-.009,1.08*sz),Vector2(.779,.817),.749)
	var table=group(self,"TeaTable",Vector3(-5.97,0,1.16))
	sections.append([table,"left"])
	cylinder(table,wood,Vector3(0,1.459,0),1.265,1.242,.154)
	for j in 3:
		var a=TAU*j/3.
		soft_patch(table,Vector3(cos(a),-.009,sin(a)),Vector2(.513,.493),.81)
		stem(table,dark,Vector3(cos(a),0,sin(a)),Vector3(.665*cos(a),1.4,.665*sin(a)),.077)
	soft_patch(table,Vector3(.228,1.541,.157),Vector2(1.61,1.61),.69)
	cylinder(table,dark,Vector3(.228,1.582,.157),.625,.589,.1)
	for i in 2:
		var x=.439*i
		soft_patch(table,Vector3(x,1.636,.194),Vector2(.444,.444),.82)
		cylinder(table,pottery,Vector3(x,1.763,.194),.159,.11,.266)
		cylinder(table,earth,Vector3(x,1.879,.194),.14,.14,.006)
	stack(group(table,"Stack",Vector3(-.539,1.54,-.44)),3,1.07)

func _build_entrance():
	var ent=group(self,"Passage",Vector3(-.25,0,7.73))
	sections.append([ent,"front"])
	for i in [-1.,1.]:
		block(ent,wood,Vector3(i*1.86,3.66,0),Vector3(.23,7.32,.22),.011)
		block(ent,wood,Vector3(i*.885,3.52,.0),Vector3(1.731,7.02,.132),.015)
		for x in [i*.195,i*1.576]:
			block(ent,dark,Vector3(x,3.56,-.087),Vector3(.044,6.611,.039),.01)
		block(ent,bronze,Vector3(i*.33,3.147,-.156),Vector3(.373,.067,.145),.026)
	block(ent,wood,Vector3(0,7.217,0),Vector3(3.963,.234,.21))
	var chest=group(self,"Sideboard",Vector3(4.097,0,6.936))
	sections.append([chest,"front"])
	block(chest,wood,Vector3(0,.605,0),Vector3(3.157,1.21,1.407),.045)
	block(chest,dark,Vector3(0,1.26,0),Vector3(3.31,.141,1.519),.05)
	for j in 6:
		var p=Vector3((j%3-1)*.996,.36+.535*floorf(j*.33334),-.723)
		block(chest,wood,p,Vector3(.977,.498,.093),.021)
		egg(chest,bronze,p+Vector3(0,0,-.071),Vector3(.063,.063,.062))
	plant(chest,Vector3(.585,1.334,.02),1.19)
	stack(group(chest,"Stack",Vector3(-.62,1.334,-.243)),3,1.42)
	sections.append([plant(self,Vector3(-3.75,0,6.14),2.3),"entry_plant"])

func _build_lighting():
	var env=WorldEnvironment.new()
	env.environment=world
	add_child(env)
	var sky=Sky.new()
	var m=PanoramaSkyMaterial.new()
	m.panorama=HDR
	sky.sky_material=m
	world.sky=sky
	world.background_mode=Environment.BG_SKY
	world.background_energy_multiplier=.26
	world.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	world.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	world.tonemap_exposure=1.023
	world.tonemap_white=5.3
	world.ssao_enabled=true
	world.ssao_radius=.419
	world.ssao_intensity=3.52
	world.ssao_light_affect=.66
	world.ssao_detail=1.22
	world.ssao_sharpness=.71
	world.glow_enabled=true
	world.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	world.glow_intensity=.39
	world.glow_hdr_threshold=1.65
	world.adjustment_enabled=true
	world.adjustment_contrast=1.056
	world.adjustment_saturation=.962
	warm_sun.name="Sunlight"
	add_child(warm_sun)
	warm_sun.shadow_enabled=true
	warm_sun.directional_shadow_max_distance=23.
	warm_sun.directional_shadow_blend_splits=true
	warm_sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	warm_sun.shadow_bias=.018
	warm_sun.shadow_normal_bias=.53
	warm_sun.light_angular_distance=1.48
	sky_light.name="Bounce"
	add_child(sky_light)
	sky_light.rotation_degrees=Vector3(-29.,39.,0.)
	porch.position=Vector3(-2.34,3.09,3.267)
	porch.light_color=Color("ffe1b9")
	porch.omni_range=7.8
	add_child(porch)
	frame_fill.position=Vector3(-2.26,3.84,-4.105)
	frame_fill.omni_range=8.04
	frame_fill.light_color=Color("c8def7")
	frame_fill.omni_attenuation=1.34
	add_child(frame_fill)
	nook_fill.position=Vector3(-5.75,3.6,-1.18)
	nook_fill.omni_range=6.65
	nook_fill.omni_attenuation=1.17
	nook_fill.light_color=Color("b4c9ef")
	add_child(nook_fill)

func set_rain(enabled:bool):
	raining=enabled
	if rain_glass:
		for m in branch_materials:m.set_shader_parameter("damp",1. if enabled else 0.)
		rain_glass.visible=enabled
		clear_glass.visible=not enabled
		set_day(day_hour)

func set_day(hour:float):
	day_hour=fposmod(hour,24.)
	var sun_rise=smoothstep(5.56,7.95,day_hour)
	var sun_set=1.-smoothstep(16.3,19.06,day_hour)
	var day=sun_rise*sun_set
	var hue=smoothstep(7.,11.7,day_hour)*(1.-smoothstep(14.,18.2,day_hour))
	day_fraction=day*(.58 if raining else 1.)
	if dust_mat:dust_mat.set_shader_parameter("light_energy",day*(.065 if raining else .65))
	moonlight=(1.-smoothstep(.0,.46,day))*(.38 if raining else 1.)
	var azimuth=lerpf(-38.,5.,clampf((day_hour-6.0)/12.,0.,1.))
	var dir=Vector3(tan(deg_to_rad(azimuth)),.49+hue*.48,-1.).normalized()
	# Reuse the directional shadow map after dark. Its cool light reaches
	# through the panes and dapples the rug without a second shadow pass.
	dir=dir.slerp(Vector3(.35,.81,-1.).normalized(),1.-smoothstep(.02,.39,day))
	warm_sun.basis=Basis.looking_at(-dir,Vector3.UP)
	var sun_tint=Color("ffb974").lerp(Color("fff2df"),minf(1.,hue*1.24))
	warm_sun.light_color=Color("9abcf6").lerp(sun_tint,smoothstep(.015,.50,day))
	for m in ground_surfaces:
		m.set_shader_parameter("beam",Vector3(-dir.x/dir.y,-dir.z/dir.y,0. if raining else day))
	warm_sun.light_energy=day*1.48+moonlight*.46
	world.ambient_light_color=Color("a3b3db").lerp(Color("e2ecfc"),day)
	world.ambient_light_energy=lerpf(.252,.404,day)
	sky_light.light_color=Color("ddd9e4").lerp(Color("fffbf2"),day)
	sky_light.light_energy=.212+day*.218
	lamp.light_energy=.164+2.47*(1.-day)
	porch.light_energy=.104+1.19*(1.-day)
	shade_mat.emission_energy_multiplier=.32+2.1*(1.-day)
	outside.set_shader_parameter("daylight",day)
	outside.set_shader_parameter("gold",(1.-hue)*day)
	dry_mat.set_shader_parameter("day",day)
	dry_mat.set_shader_parameter("lamp_at",lamp.global_position)
	dry_mat.set_shader_parameter("fill_at",porch.global_position)
	frame_fill.light_energy=.66*day+.861*(1.-day)
	nook_fill.light_energy=.203*day+1.22*(1.-day)
	rain_mat.set_shader_parameter("daylight",day)
	if raining:
		# Diffuse overcast sky, cool bounce from the dark garden, a warm interior pool.
		warm_sun.light_energy=day*.183+.055*(1.-day)
		warm_sun.light_angular_distance=4.08
		warm_sun.light_color=Color("b7cced")
		world.ambient_light_color=Color("8da5cd").lerp(Color("c9def7"),day)
		world.ambient_light_energy=lerpf(.233,.51,day)
		sky_light.light_color=Color("f9eee7")
		sky_light.light_energy=.235+day*.171
		frame_fill.light_energy=day*1.371+.192
		lamp.light_energy=1.30+(1.-day)*.91
		porch.light_energy=.59+(1.-day)*1.25
		shade_mat.emission_energy_multiplier=.972+.938*(1.-day)
	else:
		warm_sun.light_angular_distance=lerpf(2.21,1.48,day)
	for fabric in drape_materials:
		fabric.set_shader_parameter("transmitted",Color("a2b7cb") if raining else Color("f3dfbd"))

func apply_camera(cam:Camera3D):
	if cam==null:return
	var p=to_local(cam.global_position)
	var fw=-cam.global_basis.z
	if perch_root:
		var overlap=AABB(LANDING_PAD-Vector3(.974,1.107,.984),Vector3(1.948,1.19,1.968))
		var obstructs=overlap.intersects_segment(p,cat_focus+Vector3.UP*.67)!=null
		perch_root.visible=not (obstructs and cat_focus.y<.66)
	for piece in foyer_parts:
		piece.visible=p.z<7.71 or fw.z>0.
	for entry in sections:
		var part=entry[0]
		match entry[1]:
			"right":part.visible=not (p.x>4.04 and fw.x<-.015)
			"left":part.visible=not (p.x< -4.36 and fw.x>.015)
			"back":part.visible=not (p.z< -2.78 and fw.z>.015)
			"drape":part.visible=not (p.z< -3.29 and fw.z>.015)
			"fern":part.visible=not (p.x< -3.6 and p.z< -1.47 and (fw.x>.1 or fw.z>.1))
			"entry_plant":
				# The tall plant overhangs the entrance. Hide it before the
				# orbiting camera moves into its leaves on the way to the sill.
				var radius=2.44 if part.visible else 2.68
				var crown=part.position+Vector3.UP*1.95
				var close=Vector2(p.x-crown.x,p.z-crown.z).length()<radius and p.y<4.42
				var crosses=Geometry3D.get_closest_point_to_segment(crown,p,cat_focus+Vector3.UP*.72).distance_to(crown)<1.96
				part.visible=not (close or crosses)
			"front":part.visible=not (p.z>5.56 and fw.z<-.015)
var contact_patches = []
var shadow_shader:Shader
var shadow_mesh:QuadMesh
var bed_anchor=Vector4(0.,0.,0.,0.)
func _build_contacts():
	shadow_shader=Shader.new()
	shadow_shader.code="""
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float density;
uniform vec4 cushion=vec4(0.);
uniform float contact=0.;
varying vec3 absolute_position;
varying float weight_on_cloth;
void vertex(){
	absolute_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	weight_on_cloth=1.;
	if(cushion.z>0.) {
		vec2 p=(absolute_position.xz-cushion.xy)/cushion.zw;
		vec2 q=p/vec2(1.,.889);
		vec2 wall=sign(q)*pow(abs(q),vec2(1./.76));
		float r=length(wall);
		float t=atan(wall.y,wall.x+.00001);
		float h=.115+.036*pow(r/.7,3.)-.008*cos(r*16.);
		float crease=.004*sin(t*24.+1.)+.005*cos(t*15.+r*8.)+.008*sin(t*7.+r*2.);
		h+=crease*smoothstep(.0,.19,h)*r+.007*cos(p.x*18.+1.4)*sin(p.y*13.-2.)-.007*cos(p.y*7.);
		VERTEX.z+=min(h,.179)+.016-absolute_position.y;
		weight_on_cloth=1.-smoothstep(.551,.67,r);
	}
}
void fragment(){
	if(absolute_position.y>1.102 && absolute_position.y<1.110 && (abs(absolute_position.x+2.93)>.948 || abs(absolute_position.z+3.14)>.938))discard;
	vec2 p=(UV-0.5)*2.;
	float weight=max(0.,1.-dot(p,p));
	ALBEDO=vec3(.013,.007,.002);
	float paw=mix(weight*weight,pow(weight,1.46),contact);
	ALPHA=clamp(density*paw*weight_on_cloth,0.,.98);
}
"""
	shadow_mesh=QuadMesh.new()
	shadow_mesh.size=Vector2.ONE
	var moving_surface=shadow_mesh.duplicate()
	moving_surface.subdivide_width=32
	moving_surface.subdivide_depth=32
	for i in 13:
		var blot=soft_patch(self,Vector3.ZERO,Vector2.ONE,0.)
		blot.mesh=moving_surface
		blot.extra_cull_margin=.2
		if i>=2:blot.material_override.set_shader_parameter("contact",1.)
		contact_patches.append(blot)
	for spot in [[-5.64,-2.82,2.4,2.4,.57],[3.71,-3.73,5.62,2.51,.52],[5.99,1.54,4.72,9.5,.65],[-5.97,1.16,3.56,3.4,.38],[-3.75,6.14,3.34,3.34,.51],[4.1,6.95,5.6,3.3,.55],[.84,-3.78,1.98,1.25,.41],[-6.31,-4.06,2.56,1.45,.34]]:
		soft_patch(self,Vector3(spot[0],-.011,spot[1]),Vector2(spot[2],spot[3]),spot[4])
	for i in [-1.,1.]:
		for j in [-1.,1.]:
			soft_patch(self,Vector3(3.71+1.746*i,-.01,-3.73+.48*j),Vector2(.47,.47),.65)
	soft_patch(self,Vector3(-.793,.693,-4.435),Vector2(.57,.53),.45)

func soft_patch(parent,p,sizes,density):
	var m=ShaderMaterial.new()
	m.shader=shadow_shader
	m.set_shader_parameter("density",density)
	var node=geometry(parent,shadow_mesh,m,p,false)
	node.rotation.x=-PI*.5
	node.scale=Vector3(sizes.x,sizes.y,1.)
	return node

func _patch(i:int,cat,local_p:Vector3,w:float,l:float,d:float):
	var sh=contact_patches[i]
	if d<.008:
		sh.hide()
		return
	var p=to_local(cat.to_global(local_p))
	var deck=absf(p.x-LANDING_PAD.x)<.95 and absf(p.z-LANDING_PAD.z)<.94
	var bed=bed_anchor.z>0. and absf(p.x-bed_anchor.x)<bed_anchor.z*.78 and absf(p.z-bed_anchor.y)<bed_anchor.w*.683
	var rug_distance=maxf(absf(p.x)-2.29,absf(p.z)-1.575)
	var base=-.0145*smoothstep(.06,.15,rug_distance)
	var surface=1.1 if deck else (.115 if bed else base)
	sh.material_override.set_shader_parameter("cushion",bed_anchor if bed else Vector4.ZERO)
	if bed:
		d*=.42 if i in [0,1,6] else .78
	var relative=p.y-surface
	d*=clampf(1.-maxf(0.,relative)*2.41,0.,1.)
	if relative<-.17:d=0.
	if d<.008:
		sh.hide()
		return
	sh.show()
	if deck:
		w=minf(w,maxf(.007,2.53*(.95-absf(p.x-LANDING_PAD.x))))
		l=minf(l,maxf(.007,2.53*(.94-absf(p.z-LANDING_PAD.z))))
	p.y=surface+.004+i*.0002
	sh.position=p
	sh.rotation.y=cat.global_rotation.y
	sh.scale=Vector3(w,l,1.)
	sh.material_override.set_shader_parameter("density",d)

func set_contact(cat:Node3D):
	if not is_instance_valid(cat) or contact_patches.is_empty():return
	cat_focus=to_local(cat.global_position)
	var ball=cat.room_items.get("ball")
	var ball_shadow=Vector4.ZERO
	if is_instance_valid(ball):
		var p=to_local(ball.global_position)
		ball_shadow=Vector4(p.x,p.z,1.-smoothstep(.127,.301,p.y),0.)
	for m in ground_surfaces:m.set_shader_parameter("ball_contact",ball_shadow)
	var bed=cat.room_items.get("bed")
	if is_instance_valid(bed):
		var mid=to_local(bed.global_position)
		bed_anchor=Vector4(mid.x,mid.z,bed.scale.x,bed.scale.z)
	else:bed_anchor=Vector4.ZERO
	var sit=cat.sit
	var nap=cat.lying
	var low=cat.crouch
	var opacity=1.
	_patch(0,cat,Vector3(0.,0.,-.072),1.31,2.42-.58*sit,opacity*(.416+.082*low+.21*nap))
	_patch(1,cat,Vector3(0.,0.,-.418+sit*.191),.986,1.16,opacity*(.16+.579*sit+.51*nap))
	for i in 2:
		var foot=cat.front_paws[i]
		# Place the centre of the contact shadow under the loaded paw,
		# clear the wood when lifting, and include the four short toes.
		var heel=cat.hind_paws[i]
		_patch(2+i,cat,Vector3(foot.x,0,foot.z+.052),.387,.407,opacity*.996*(1.-smoothstep(.072,.185,foot.y)))
		_patch(4+i,cat,Vector3(heel.x,0,heel.z+.047),.355,.395,opacity*.966*(1.-smoothstep(.075,.181,heel.y)))
	# Trace the live tail from the 13 actual deform bones. Its shadow
	# disappears with height even if the cat is sitting on the window seat.
	for i in 7:
		var index=23+2*i
		var p=cat.rig.get_bone_pose(index)*cat.rest[index][0]
		var hover=.072-.018*i/6.
		var falloff=1.-smoothstep(.0,.183,p.y-hover)
		var diameter=.356-.055*i/6.
		_patch(6+i,cat,p,diameter,diameter,falloff*.68)

func _dust():
	var m=ShaderMaterial.new()
	var shader=Shader.new()
	shader.code="""
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float light_energy=0.85;
varying float intensity;
void vertex() {
	float i = float(INSTANCE_ID);
	vec3 d=vec3(.104*sin(TIME*.45+i), .154*cos(TIME*.32+i*9.), .060*sin(TIME*.34+i));
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz,0.),vec4(INV_VIEW_MATRIX[1].xyz,0.),vec4(INV_VIEW_MATRIX[2].xyz,0.),MODEL_MATRIX[3]+vec4(d,0.));
	intensity=.075+.10*pow(.5+.5*cos(TIME*1.14+i*2.1),4.);
}
void fragment(){
	vec2 p=(UV-.5)*2.;
	ALBEDO=vec3(1.,.87,.65);
	ALPHA=max(0.,1.-dot(p,p))*intensity*light_energy;
}
"""
	m.shader=shader
	dust_mat=m
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	var q=QuadMesh.new()
	q.size=Vector2(.017,.017)
	q.material=m
	batch.mesh=q
	batch.instance_count=160
	for j in batch.instance_count:
		var p=Vector3(seedgen.randf_range(-3.7,1.34),seedgen.randf_range(.16,3.38),seedgen.randf_range(-3.65,1.2))
		batch.set_instance_transform(j,Transform3D(Basis.IDENTITY,p))
	var holder=MultiMeshInstance3D.new()
	holder.multimesh=batch
	holder.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(holder)

