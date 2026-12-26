extends RefCounted
## Pose offsets in bind coordinates. The shoulder, skull and skin all use the
## same transform as the eyes and note, even at the peak of a shake.
var actor
var region:=""
var point:=Vector3.ZERO
var span:=1.
var standing:=false
var amount:=0.
var yaw:=0.
var pitch:=0.
var roll:=0.
var eyes:=0.
var jaw:=0.
var tongue:=0.
var hip:=Vector3.ZERO
var shoulder:=Vector3.ZERO
var skull:=Vector3.ZERO
var fore:=Vector3.ZERO
var hind:=Vector3.ZERO
var ear:=0.
var opposite:=0.
var tail_side:=0.
var tail_lift:=0.
var phase:=0.
var wrist:=0.
var direction:=1.
var active:=false

func _arc(t:float,a:float,b:float,c:float) -> float:
	return smoothstep(a,b,t)*(1.-smoothstep(b,c,t))

func step(action:String,t:float,side:int):
	if not active and not action.begins_with("paper_"):return
	active=action.begins_with("paper_")
	standing=action in ["paper_tail","paper_chase","paper_freeze","paper_turn","paper_kick","paper_shake"]
	var u:=clampf(t/maxf(span,.001),0.,1.)
	direction=side
	amount=smoothstep(0.,.24,u)*(1.-smoothstep(.79,1.,u))
	var s:=direction
	var sway:=amount*sin(u*PI*6.)
	yaw=0.
	pitch=0.
	roll=0.
	eyes=0.
	jaw=0.
	tongue=0.
	hip=Vector3.ZERO
	shoulder=Vector3.ZERO
	skull=Vector3.ZERO
	fore=Vector3.ZERO
	hind=Vector3.ZERO
	wrist=0.
	ear=0.
	opposite=0.
	tail_side=0.
	tail_lift=0.
	phase=0.
	match action:
		"paper_flick":
			var pulse:=_arc(u,.06,.23,.41)+.89*_arc(u,.43,.60,.86)
			ear=.21*amount+.93*pulse
			opposite=.145*pulse
			roll=s*(.24*amount-.32*pulse)
			yaw=s*.34*amount
			eyes=.71*pulse
			skull.x=s*.032*sway
		"paper_sneeze":
			var recoil:=_arc(u,.27,.41,.77)+.51*_arc(u,.71,.82,.99)
			var draw:=_arc(u,0.,.19,.36)
			pitch=.71*recoil-.27*draw
			jaw=.64*recoil
			eyes=clampf(2.*recoil,0.,1.)
			skull.y=-.103*recoil+.032*draw
			skull.z=.036*recoil-.046*draw
			shoulder.y=-.038*recoil
			ear=.57*recoil
			opposite=ear
		"paper_shake":
			# Roll moves caudally from the head. Different phase lags
			# prevent the animal rotating as a single rigid cut-out.
			var wave:=u*TAU*3.45
			eyes=.95*amount
			roll=.42*amount*sin(wave)
			yaw=.38*amount*sin(wave-.68)
			ear=.43*amount+.28*sway
			opposite=.43*amount-.28*sway
			shoulder.x=.046*amount*sin(wave-1.24)
			hip.x=.036*amount*sin(wave-2.77)
			tail_side=.61*amount
			tail_lift=.49*amount
			phase=wave-3.61
		"paper_rub":
			yaw=.58*s*amount
			pitch=(-.27 if region=="neck" else .15)*amount+.16*sway
			roll=s*(.51*amount+.088*sway)
			eyes=.93*amount
			skull+=Vector3(.073*s,.036,-.03)*amount
			shoulder.x=.032*s*amount
			ear=.26*amount
		"paper_bib":
			var pulse:=_arc(u,.19,.35,.57)+.91*_arc(u,.55,.71,.89)
			tongue=pulse
			yaw=.28*s*amount
			pitch=1.14*amount+.19*pulse
			roll=.16*s*amount
			eyes=.93*amount
			jaw=.24*pulse
			skull+=Vector3(.052*s,-.078,-.045)*amount
			skull.y-=.023*pulse
			skull.z-=.024*pulse
			shoulder.y=-.041*amount
		"paper_paw":
			# The paw is travelling freely, so its carpus is driven by the
			# gesture instead of the planted-foot constraint.
			yaw=s*.42*amount
			pitch=.51*amount
			ear=.19*amount
			shoulder.x=-s*.055*amount
			wrist=.33*amount
			fore=Vector3(s*(.065*amount+.075*sway),.29*amount+.071*sway,.29*amount+.10*sway)
		"paper_kick":
			# Transfer weight to the contralateral hindlimb before kicking.
			var swing:=_arc(u,.22,.39,.58)+.89*_arc(u,.58,.72,.95)
			var fold:=_arc(u,.12,.23,.40)+.86*_arc(u,.44,.57,.73)
			yaw=.8*s*amount
			pitch=.41*amount
			hip.x=-s*.062*amount
			hip.y=-.044*amount
			shoulder.z=.035*amount
			hind=Vector3(s*(.082*swing+.052*fold),.137*swing+.134*fold+.034*amount,-.31*swing+.084*fold)
			tail_lift=.55*amount
		"paper_turn":
			# Reach with a bend distributed across shoulders, nape and skull.
			# A click behind the shoulder requires more yaw than a bib.
			var turn:=1.-smoothstep(-1.41,-.41,point.z)
			var nibble:=_arc(u,.39,.56,.72)+.75*_arc(u,.66,.79,.93)
			yaw=s*amount*(.97+.36*turn)
			pitch=.57*amount+.11*nibble
			roll=s*.22*amount
			ear=.21*amount
			jaw=.32*nibble
			eyes=.55*nibble
			skull+=Vector3(.081*s,-.082,-.094)*amount
			shoulder+=Vector3(.056*s,-.015,-.032)*amount
			hip.x=-.029*s*amount
		"paper_freeze":
			shoulder.y=-.196*amount
			hip.y=.067*amount
			pitch=-.28*amount
			eyes=.59*amount
			tail_side=.37*amount
			tail_lift=1.49*amount
			phase=TAU*1.9*u
		"paper_tail","paper_chase":
			var chase:=1. if action=="paper_chase" else 0.
			tail_side=(1.61-.61*chase)*amount
			tail_lift=.96*amount
			phase=TAU*u*(1.55-.97*chase)
			yaw=s*amount*(.73+.41*chase)
			pitch=.39*amount
			shoulder.y=-.056*amount
			skull.x=s*.051*amount
			ear=.24*amount

func tail(u:float)->Vector3:
	if not active:return Vector3.ZERO
	return Vector3(direction*tail_side*sin(phase-1.42*u)*(.27+.77*u),tail_lift*(.73+.27*cos(u*3.3)),0.)

func swipe(paw:Vector3,extension:float)->Vector3:
	if region.is_empty() or extension<.02:return paw
	# Route the wrist around the nearer whisker pad. The toe still leads the
	# contact by about 0.11 along the inclined pad's local Z axis.
	var target:=paw
	var influence:=smoothstep(.14,.94,extension)
	var s:=signf(paw.x)
	var p:=point
	var world:Vector3=actor.note.anchor_world()
	if world.is_finite():p=actor.skull.to_local(world)
	match region:
		"nose":
			target=Vector3(s*clampf(absf(p.x),.044,.123),clampf(p.y-.101,-.241,-.159),.375)
		"cheek":
			target=Vector3(s*clampf(absf(p.x)+.047,.193,.311),
				clampf(p.y-.117,-.236,.012),clampf(p.z+.082,.061,.342))
		"ear":
			# Folded ears point backwards; projecting the standing ear's
			# coordinates here would leave the paw in front of the eye.
			var folded:bool=actor.active_style==8
			target=Vector3(s*clampf(absf(p.x)+.042,.249,.325),
				clampf(p.y-.115,-.012,.183),clampf(p.z+.052,-.133 if folded else -.033,.166))
		"head":
			target.x=clampf(p.x,-.161,.161)
			target.y=clampf(p.y-.123,-.053,.118)
			target.z=clampf(p.z+.104,.263,.332)
		_:return paw
	var q:=paw.lerp(target,influence)
	# Project the entire arc outside both guard volumes. In particular, the
	# straight chord between a raised and a tucked ear crosses the orbit.
	var shell:=Vector3(.303,.279,.294)
	var local:=q/shell
	if local.length_squared()<1.:q=local.normalized()*shell
	var eye:=Vector3(s*.11,.003,.175)
	var off:=q-eye
	if off.length_squared()<.152*.152:q=eye+off.normalized()*.152
	return q
