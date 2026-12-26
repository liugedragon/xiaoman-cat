extends RefCounted
## Cervical follow-through. The eyes can acquire a target before the head moves;
## sustained turns bring both scapulae, the ribcage and the nape into play.
var chest:=Vector3.ZERO
var thorax:=Vector3.ZERO
var waist:=Vector3.ZERO
var nape:=Vector3.ZERO
var skull:=Vector3.ZERO
var _load=0.
var _rotation=0.
var _incline=0.
var _set=0.
var side=0.

func sample(cat,rot:Basis,yaw_goal:float,dt:float,exact:bool):
	var magnitude=absf(yaw_goal)
	var priority=maxf(cat.dive,cat.lying)
	if exact:priority=1.
	var strength=1.-.93*priority
	# Let the shoulder anticipate strong turns but keep the feet in place.
	var lead=clampf(.82*yaw_goal+.18*cat.head_yaw,-.94,.94)
	var weight=lerpf(.19,1.,smoothstep(.099,.6,magnitude))
	_rotation=lerpf(_rotation,lead*weight,1.-exp(-dt*5.35))
	_incline=lerpf(_incline,clampf(cat.pitch,-.5,.62),1.-exp(-dt*6.9))
	_load=lerpf(_load,strength,1.-exp(-dt*13.))
	_set=lerpf(_set,body_drive(cat),1.-exp(-dt*5.1))
	side=_rotation*_load
	var engage=absf(side)
	var roll=_incline*_load
	var anchor=Vector3(0.,-.086,-.123)
	var pivot=anchor-rot*anchor
	# The chin retracts a little during a large yaw. The visible upper neck
	# follows that shift, with smaller displacement closer to the chest.
	skull=(pivot*Vector3(.84,.59,.66)+Vector3(0.,-.024*engage,-.028*engage))*strength
	skull.x+=side*.044
	nape=Vector3(side*.097,-.016*engage-.027*roll,-.021*engage)
	chest=Vector3(side*.054,-.013*engage-.014*roll,-.008*engage)
	thorax=Vector3(side*.028,-.006*engage,-.004*engage)
	waist=Vector3(side*.009,0.,0.)
	# Inhale lifts the withers ahead of the belly, not the entire face.
	var amp=.004*cat.lying+.003*_load
	thorax.y+=amp*sin(cat.timer*2.5-.48)
	waist.y+=.6*amp*sin(cat.timer*2.5-.91)

func body_drive(cat)->float:
	return 1.-maxf(cat.lying,cat.lift*.58)

# A head turn is shared with the upper neck. The deformed throat follows
# the actual halfway orientation rather than purely aiming one rigid neck
# rod; this keeps the skin at the nape from creasing during deep yaw.
func neck_frame(cat,rig:Skeleton3D) -> Transform3D:
	var c=rig.get_bone_pose(2)
	var n=rig.get_bone_pose(3)
	var h=rig.get_bone_pose(4)
	var pivot=Vector3(0.,1.13,.695)
	var compressed=maxf(cat.dive,cat.lying)
	var folded=maxf(cat.lying,cat.stretch)
	var weight=.17+.47*(1.-cat.sit)
	var follow=.53+.34*compressed+.16*cat.lift
	var aim=.19+.145*cat.sit+.21*cat.dive
	# Align the anchor by interpolating the two end frames of the neck.
	var pos=(c*pivot).lerp(h*pivot,weight).lerp(n*pivot,aim)
	var rot=c.basis.orthonormalized().slerp(h.basis.orthonormalized(),clampf(follow,.18,.91))
	rot=rot.slerp(n.basis.orthonormalized(),.06+.5*folded)
	var stretch=Vector3(1.,1.-.21*folded,.993)
	var r=rot.scaled(stretch)
	var target=Transform3D(r,pos-r*pivot)
	# The clavicle and the skull do not compress at identical rates. Keep
	# the line of fur over the withers continuous as the chin drops below
	# the shoulder, rather than leaving a notch at the cervical joint.
	var low_hunt=cat.crouch
	var puff=.369*cat.lying+.406*cat.stretch+.27*low_hunt+.084*cat.dive
	var crest=Vector3(0.,1.02,.685)
	var neutral=target*crest
	r.y*=1.+puff
	var pulse=Vector3(0.,.127*cat.lying+.176*cat.stretch+.033*low_hunt,.054*cat.lying)
	return Transform3D(r,neutral+pulse-r*crest)

func scapula(s:float) -> Vector3:
	return Vector3(-.006*absf(side)*s, -.017*side*s, -.039*side*s)*_set
