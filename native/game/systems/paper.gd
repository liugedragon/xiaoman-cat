extends RefCounted
## A hit is expressed in the standing cat's bind space. Keep the same hit
## through landing, turns and changes of pose; never re-pick in screen space.
const ZONES := {
	"head":"额头", "cheek":"脸颊", "nose":"鼻尖", "ear":"耳朵",
	"neck":"下巴", "chest":"胸口", "back":"后背", "flank":"身侧",
	"belly":"肚皮", "rump":"尾根", "foreleg":"前腿", "forepaw":"前爪",
	"hindleg":"后腿", "hindpaw":"后爪", "tail":"尾巴"
}
# All times are seconds. Curves consume normalized time, including rapid mode.
const MOVES := {
	"paper_flick":[.54,"耳朵抖了两下","贴在耳边，越抖越痒。"],
	"paper_shake":[.71,"从头抖到尾","耳朵先动，肩膀、腰背和尾巴接着抖。"],
	"paper_sneeze":[.59,"鼻子发痒","胡须一颤，打了个小喷嚏。"],
	"paper_rub":[.58,"偏头蹭一蹭","换个角度，想把纸片蹭掉。"],
	"paper_bib":[.73,"低头理胸毛","纸片动了一下，先把翘起的毛舔平。"],
	"paper_paw":[.58,"抬爪甩一甩","把粘住的爪子举起来，甩了又甩。"],
	"paper_kick":[.77,"后脚蹬了两下","换脚支撑，抬起那只脚往后蹬。"],
	"paper_turn":[.81,"回头找纸片","往有触感的那一侧扭过身，试着用嘴够。"],
	"paper_tail":[.72,"尾尖突然甩动","尾巴上粘了东西，尾尖越甩越快。"],
	"paper_chase":[.91,"追自己的尾巴","盯紧尾巴上的纸片，转身一追，尾巴也跟着转。"],
	"paper_freeze":[.75,"抬起屁股","尾巴根有动静，后半身先站起来了。"]
}
const FACE := ["head","ear","cheek","nose"]
const FRONT := ["forepaw","foreleg"]
var active:=false
var waiting:=false
var zone:=""
var label:=""
var side:=1
var rapid:=false
var rounds:=0
var stop_after:=false
var sweep:=0.
var distance:=INF
var _early_peel:=false

func _mode(life) -> int:
	if not life.state.fun:return 0
	return 2 if rapid else 1

func place(life, hit:Dictionary) -> bool:
	var region:String=hit.get("zone","")
	var rest:Vector3=hit.get("rest",Vector3.INF)
	if not ZONES.has(region) or not rest.is_finite():return false
	var c=life.cat
	var note=c.note
	if active:cancel(life)
	rapid=life.state.get("rapid",true)
	rounds=0
	stop_after=false
	_early_peel=false
	sweep=0.
	distance=INF
	zone=region
	label=hit.get("label",ZONES[zone])
	side=1 if int(hit.get("side",1))>0 else -1
	if absf(rest.x)<.018 and zone!="tail":side=life.state.preferred_paw
	life.preen_count=0
	var bonus:=int(life.state.trait==0 and life.rng.randf()<.43)
	life.preen_budget=((5 if rapid else 3)+bonus) if zone in FACE else (1+bonus)
	if not life.state.fun:life.preen_budget=0
	note.start(_mode(life),life.preen_budget)
	if note.call("attach",hit)==false:
		zone=""
		label=""
		return false
	active=true
	life.interrupted.clear()
	life.wet_paw=0
	life.attempts=0
	life.head_event=false
	life.resume_key=""
	life.lure.stop()
	life.route.clear()
	life.destination=""
	life.speed=0.
	c.sticker="custom"
	c.paper_motion.region=zone
	c.paper_motion.point=rest-c.rest[4][0]
	life.cue.emit("paper")
	life._record("paper_"+zone+"_hit")
	life._log("纸片贴在了"+label+"。")
	# In flight, leave the arc alone. In confined spaces stand clear of
	# the rim before rolling the shoulders or planting a foot for a turn.
	waiting=true
	if life.lookout.active:
		life.lookout.defer_command(life,"window",Vector3.ZERO)
		life.message.emit("贴在"+label+"，先稳稳落地。")
	elif life.paths.inside_box(life._here()):
		life._travel("paper",life.paths.portal()+Vector2(0,.23),.07,"纸片还在，先从箱口钻出来。")
	elif life.paths.floor_height(life._here())>.02 and zone not in FACE:
		life._travel("paper",life.paths.bed_portal(),-.28,"先走到平地，腾出爪子。")
	else:
		begin(life)
	return true

func begin(life):
	if not active:return
	waiting=false
	life.facing=life.cat.rotation.y
	life.route.clear()
	life.destination=""
	life.speed=0.
	life.cat.side=side
	life.message.emit("贴在"+label+"了。")
	_first(life)

func _first(life):
	match zone:
		"head":_move(life,"reach")
		"ear":_move(life,"paper_flick")
		"nose":_move(life,"paper_sneeze")
		"cheek","neck":_move(life,"paper_rub")
		"chest":_move(life,"paper_bib")
		"foreleg","forepaw":_move(life,"paper_paw")
		"hindleg","hindpaw":_move(life,"paper_kick")
		"rump":_move(life,"paper_freeze")
		"tail":_move(life,"paper_tail")
		"back":
			if life.state.fun:
				life.cat.sticker="back"
				life._start_crawl()
			else:_move(life,"paper_turn")
		_:_move(life,"paper_turn")

func _move(life, key:String):
	var c=life.cat
	var note=c.note
	c.sticker="face" if zone in FACE else "custom"
	c.side=side
	life.facing=c.rotation.y
	life.speed=0.
	distance=INF
	if key in ["reach","lick","remove"]:
		life.head_event=false
		var detail:=""
		var caption:=""
		match key:
			"reach":
				detail="抬起靠近纸片的爪子。"
				caption="试着够"+label+"的纸片"
				life.cue.emit("swish")
			"lick":
				detail="爪子送到嘴边，先舔一口。"
				caption="舔爪  × "+str(life.preen_count)
				life.cue.emit("lick")
			"remove":detail="绕过嘴边，这次直接去够纸片。"
		life._switch(key,note.segment(key),detail,caption)
		# The old shortcut uses the preferred paw. A picked cheek dictates
		# which paw to lift even when the preference points the other way.
		c.side=side
		return
	var anim:Array=MOVES[key]
	var span:float=anim[0]*(.80 if rapid and life.state.fun else 1.)
	c.paper_motion.span=span
	life._switch(key,span,anim[2],anim[1])
	if key=="paper_bib":life.cue.emit("lick")
	if key in ["paper_shake","paper_paw","paper_tail","paper_kick","paper_chase","paper_sneeze"]:
		life.cue.emit("swish")
	if key=="paper_chase":
		sweep=0.
		# Pursuit follows the real tail. Only pivot as far as there is space
		# for the shoulders, forefeet and muzzle on this part of the floor.
		for i in 13:
			var a:float=c.rotation.y+side*.17*(i+1)
			var nose:Vector2=life._here()+life._direction(a)*.78
			if not life.paths.is_clear(nose,.245):break
			sweep+=.17

func toggle(life) -> bool:
	if not active or _early_peel or life.action=="remove" or not life.state.fun:return false
	var note=life.cat.note
	note.hold=not note.hold
	stop_after=not note.hold
	life.message.emit("再试一次，直到你叫停。" if note.hold else "最后一下，甩掉纸片。")
	return true

func cancel(life):
	if not active:return
	var c=life.cat
	if not _early_peel:c.note.release_custom()
	c.sticker=""
	c.note.hold=false
	c.note.cycle=0
	c.paper_motion.region=""
	active=false
	waiting=false
	zone=""
	label=""

func clear(life,manual:=false):
	if not active:return
	var defer_exit:=waiting
	var face:=zone in FACE
	var kind:=zone
	cancel(life)
	if not manual:
		life.state.clears+=1
		if face or kind in FRONT:life.state.preferred_paw=side
	if not _early_peel and life.action!="remove":life.cue.emit("peel")
	if life.lookout.active:
		if life.lookout.pending=="leave":life.lookout.pending=""
		return
	if defer_exit and life.action=="walk" and life.destination=="paper":
		life.destination="idle"
		life.title="找个地方坐下"
		return
	life.route.clear()
	life.destination=""
	life.speed=0.
	life.facing=life.cat.rotation.y
	life._switch("alert",1.43,"你帮它摘掉了纸片。" if manual else "纸片掉了，停下来确认一下。")

func _repeat(life) -> bool:
	if stop_after or not life.state.fun:return false
	return life.cat.note.hold or rounds<life.preen_budget

func _count(life):
	rounds+=1
	life.preen_count=rounds
	life.cat.note.cycle=rounds

func finish(life):
	if waiting:
		begin(life)
		return
	var key:String=life.action
	var playful:bool=life.state.fun and not stop_after
	if zone in FACE:
		match key:
			"remove":clear(life)
			"reach":
				if _repeat(life) and life.head_event:
					_count(life)
					_move(life,"lick")
				else:_move(life,"remove")
			"lick":_move(life,"reach")
			_:_move(life,"reach")
		return
	if key=="paper_shake":
		if life.cat.note.hold and playful:_first(life)
		else:clear(life)
		return
	if key in ["notice","crawl"]:
		life.route.clear()
		_move(life,"paper_shake")
		return
	if not playful:
		clear(life)
		return
	if zone in FRONT:
		if key=="paper_paw" and _repeat(life):
			_count(life)
			_move(life,"lick")
		elif key=="lick":_move(life,"paper_paw")
		else:clear(life)
		return
	if key in ["paper_tail","paper_freeze","paper_kick","paper_bib","paper_rub"]:
		if _repeat(life):
			_count(life)
			if zone=="tail":_move(life,"paper_chase")
			elif zone=="neck":_move(life,"paper_flick")
			elif zone=="chest":_move(life,"paper_rub" if key=="paper_bib" else "paper_bib")
			else:_move(life,"paper_turn")
		else:_move(life,"paper_shake")
		return
	if key=="paper_chase" and _repeat(life):
		_move(life,"paper_tail")
		return
	if key=="paper_turn":
		if zone in ["belly","flank"] and _repeat(life):
			_count(life)
			# A paper just under the neck can be investigated with a lick;
			# a distant flank sends a ripple through the coat instead.
			_move(life,"paper_bib" if distance<.59 else "paper_shake")
			return
		if zone in ["rump","hindleg","hindpaw"] and _repeat(life):
			_first(life)
			return
	_move(life,"paper_shake")

func tick(life,dt:float):
	if not active:return
	if waiting:
		if life.action!="walk":begin(life)
		return
	var c=life.cat
	var key:String=life.action
	if not life.state.fun:c.note.hold=false
	var u:float=life.age/maxf(life.until,.0001)
	if key=="paper_chase" and sweep>0.:
		var delta:=minf(sweep,dt*4.04*smoothstep(0.,.19,u)*(1.-smoothstep(.76,1.,u)))
		c.rotation.y+=side*delta
		sweep-=delta
	if key in ["paper_tail","paper_chase","paper_turn"]:
		var target:Vector3=c.note.anchor_world()
		if target.is_finite():
			var delta:Vector3=c.to_local(target)-c.skull.position
			distance=minf(distance,delta.length())
			if key=="paper_tail" and u>.22 and absf(delta.x)>.08:
				side=1 if delta.x>0. else -1
	# Release at peak acceleration. This last whip is visible even when a
	# different action is selected a few frames later.
	if key=="paper_shake" and u>.54 and not _early_peel and not c.note.hold:
		_early_peel=true
		c.note.release_custom()
		life.cue.emit("peel")
