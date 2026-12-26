extends RefCounted
## The blade glides over the rib cage. It rotates in counterphase with
## the upper arm and bears weight while the other paw swings forward.
const FIRST=36
var swing=[0.,0.]
var bearing=[0.,0.]
var picked=[0.,0.]
var delta=[Vector3.ZERO,Vector3.ZERO]

func solve(cat,j:int,foot:Vector3,base_z:float,reach:float,speed:float,dt:float):
	var s=j*2.-1.
	var distance=clampf((foot.z-base_z)/.221,-1.,1.)
	var loading=(1.-smoothstep(.07,.151,foot.y))*smoothstep(.09,.44,speed)
	if cat.jump.active or cat.lying>.44:loading=0.
	var move=1.-exp(-dt*21.)
	var motion=smoothstep(.015,.33,speed)
	swing[j]=lerpf(swing[j],distance*motion,move)
	bearing[j]=lerpf(bearing[j],loading,1.-exp(-dt*18.))
	picked[j]=lerpf(picked[j],clampf(reach,0,1),1.-exp(-dt*14.))
	var lift=float(bearing[j])-.43*motion
	var flex=float(swing[j])
	var loaded=float(picked[j])
	var slide=Vector3(s*(.012*lift+.014*loaded),.047*lift+.009*flex+.021*loaded,.022*flex+.013*loaded)
	var pivot=cat.rest[FIRST+j][0]
	var turn=Basis.from_euler(Vector3(-.177*flex-.093*loaded,0.,s*.057*lift))
	var change=Transform3D(turn,pivot+slide-turn*pivot)
	cat.rig.set_bone_pose(FIRST+j,cat.rig.get_bone_pose(2)*change)
	delta[j]=slide
	# The socket follows part of that movement. Its distal wrist stays
	# tied to the paw contact, accounting for the rest in the elbow solve.
	return Vector3(slide.x*.46,slide.y*.42,slide.z*.9)
