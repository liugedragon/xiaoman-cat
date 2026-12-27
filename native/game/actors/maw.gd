extends Node3D
## A single indexed mesh inside the upper and lower lip folds. All distances
## are local to Head, so a turn of the muzzle is also a turn of the jaw.
const WET=preload("res://actors/soft_mouth.gdshader")
const HISS=preload("res://art/hiss_ref.png")
var material:=ShaderMaterial.new()
var interior:=MeshInstance3D.new()
const GUM=.16
const TOOTH=.41
const TONGUE=.65
const LIP=.91
var _surface:SurfaceTool
var _base:=0

func _ready():
	_surface=SurfaceTool.new()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_shell(GUM,56,16)
	_shell(TOOTH,24,20,-1.)
	_shell(TOOTH,24,20,1.)
	_shell(TONGUE,64,32)
	_shell(LIP,52,16)
	interior.mesh=_surface.commit()
	_surface=null
	interior.name="GingivaAndTongue"
	interior.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material.shader=WET
	material.set_shader_parameter("palate_map",HISS)
	interior.material_override=material
	interior.extra_cull_margin=.2
	add_child(interior)
	hide()

func animate(amount:float):
	visible=amount>.075
	if visible:material.set_shader_parameter("opening",clampf(amount,0.,1.))

func _gaussian(v:float)->float:
	return exp(-v*v)

func _point(kind:float,u:float,a:float,side:float)->Vector3:
	var s:=u*2.-1.
	var v:=absf(s)
	var edge:=sqrt(maxf(.000001,1.-s*s))
	var sy:=sin(a)
	var cz:=cos(a)
	if kind==TOOTH:
		# A broad neck narrows quickly, then sweeps back toward the throat.
		# The last ring closes underneath the blunted enamel tip.
		var taper:=pow(maxf(.000001,1.-u),.63)
		var r:=.0081*taper*(1.+.15*sin(PI*u))+.00029
		var x:=side*(.055+.0015*sin(PI*u)-.0023*u*u)
		var z:=.239+.0051*sin(PI*u)-.0096*u*u
		return Vector3(x+r*cz,-.135-(.0558+.00067*side)*u,z-.93*r*sy)
	if kind==GUM:
		var x:=s*.095
		var socket:=_gaussian((absf(x)-.056)/.011)
		var crest:=_gaussian(x/.018)
		var radius:=(.007+.008*socket)*edge
		var y:=-.141+.003*_gaussian((absf(x)-.048)/.035)-.012*pow(v,4.)+.001*crest
		var z:=.208+.027*smoothstep(0.,.058,absf(x))-.015*pow(v,4.)
		return Vector3(x,y+radius*sy,z+radius*.877*cz)
	if kind==TONGUE:
		# Rounded muscular tongue, slightly cupped and divided along the
		# midline. The apex turns up toward the light above the lower lip.
		var x:=s*(.055-.006*sy)
		var cleft:=_gaussian((x+.0011+.0025*sy+.001*cz)/.0051)
		var lobe:=_gaussian((absf(x)-.018)/.017)
		var y:=-.261-.006*s*s+.0007*cleft+.061*sy*edge+.002*s*edge
		var z:=.188+(.022*cz-.022*sy)*edge
		z+=edge*(.0047*lobe-.006*cleft)*(.5+.5*cz)
		z+=.0017*(1.-smoothstep(-.311,-.237,y))
		return Vector3(x,y,z)
	# A rolled edge follows the crease running from the chin into each corner.
	var x:=.077*s
	var y:=-.325+.012*v+.032*pow(v,2.31)
	var z:=.203+.009*pow(v,1.41)-.012*pow(v,6.)
	var r:=(.008+.004*_gaussian(x/.046))*edge
	return Vector3(x,y+sy*r,z+cz*r)

func _shade(kind:float,u:float,a:float,p:Vector3)->Color:
	var x:=absf(p.x)
	var tint:Vector3
	if kind==TOOTH:
		var amount:=smoothstep(.095,.468,u)
		tint=Vector3(.185,.098,.077).lerp(Vector3(.777,.697,.578),amount)
		tint*=.85+.13*cos(a*2.-.17)+.032*cos(5.*a)
	elif kind==GUM:
		var sock:=_gaussian((x-.056)/.015)
		var front:=smoothstep(-.66,.93,cos(a))
		tint=Vector3(.074,.012,.016).lerp(Vector3(.172,.036,.029),front*(.46+.54*sock))
		tint*=1.-.44*smoothstep(.064,.089,x)
	elif kind==TONGUE:
		var cleft:=_gaussian((p.x+.001)/.0053)
		var tip:=pow(smoothstep(.234,.334,-p.y),1.38)
		var edge:=smoothstep(.028,.059,x)
		tint=Vector3(.059,.009,.014).lerp(Vector3(.413,.083,.094),tip)
		tint*=(1.-cleft*(.38-.14*tip))*(1.-.29*edge)
	else:
		var center:=1.-smoothstep(.012,.083,x)
		tint=Vector3(.156,.038,.036).lerp(Vector3(.362,.124,.104),center)
		tint*=.69+.31*smoothstep(-.28,.89,cos(a))
	return Color(tint.x,tint.y,tint.z,kind)

func _shell(kind:float,segments:int,rings:int,side:=1.):
	for i in segments+1:
		var u:=float(i)/segments
		for j in rings:
			var a:=TAU*float(j)/rings
			var p:=_point(kind,u,a,side)
			var du:=_point(kind,minf(1.,u+.001),a,side)-_point(kind,maxf(0.,u-.001),a,side)
			var da:=_point(kind,u,a+.006,side)-_point(kind,u,a-.006,side)
			var normal:=du.cross(da).normalized()
			var crease:=-.196+.163*absf(p.x)+.006*smoothstep(0.,.061,absf(p.x))
			var base_z:=minf(.221,p.z-.009)
			var closed_y:=crease+(.003 if kind==GUM else -.003)
			if kind==TOOTH:closed_y=-.181
			_surface.set_normal(normal)
			_surface.set_uv(Vector2(u,clampf((-.224-p.y)*10.72,0.,1.)))
			_surface.set_uv2(Vector2(closed_y,base_z))
			_surface.set_color(_shade(kind,u,a,p))
			_surface.add_vertex(p)
			if i==0:continue
			var left:=_base+i*rings+j
			var right:=_base+i*rings+(j+1)%rings
			for k in [left-rings,right-rings,right,left-rings,right,left]:
				_surface.add_index(k)
	_base+=(segments+1)*rings
