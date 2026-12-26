extends SceneTree
# An isolated, wall-clock play session. No shared user files are read or written.
var h
var path:String
var elapsed=0.
var start=0
var last=0
var total=1200.
var frames=0
var transitions=0
var last_action=""
var changed_at=0.
var count={}
var events=[]
var issues=[]
var prev=Vector3.ZERO
var longest=0.
var distance=0.
var peak_step=0.
var samples=[]
var low=1e12
var high=0.
var start_objects=0
var peak_nodes=0
var launch=""
var next_test=0.
var active_time=0.
var keys=["call","head","back","water","sand","rest","box","pet","play","feed","watch","point"]
var epoch=0
var history=[]
func _initialize():
	var options=OS.get_cmdline_user_args()
	if not "--qa" in options:
		quit(2)
		return
	for arg in options:
		if arg.begins_with("--duration="):total=float(arg.trim_prefix("--duration="))
	epoch=Time.get_ticks_msec()
	var pre="0.3" if ProjectSettings.get_setting("application/config/version","").begins_with("0.3") else "0.4"
	if pre=="0.4":keys.append_array(["window","knead","window","head"])
	path="E:/cat/native/checks/v04/"+pre+"-"+str(int(total))+"s.json"
	launch=Time.get_datetime_string_from_system(true)
	boot.call_deferred()
func boot():
	h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.set_process(false)
	h.auto_test=true
	Engine.max_fps=30
	h.life.changed.connect(func(k):
		if k!=last_action:
			if not last_action.is_empty(): longest=maxf(longest,elapsed-changed_at)
			transitions+=1
			last_action=k
			changed_at=elapsed
			count[k]=count.get(k,0)+1
			history.append([snappedf(elapsed,.01),k])
	)
	h.life.cue.connect(func(k):events.append(k))
	start=Time.get_ticks_msec()
	next_test=total*.67
	last=start-30000
	start_objects=Performance.get_monitor(Performance.OBJECT_COUNT)
func _process(_dt):
	if start==0:return false
	var dt=clampf(Time.get_ticks_msec()*.001-start*.001-elapsed,.0001,.125)
	elapsed=(Time.get_ticks_msec()-start)*.001
	active_time+=dt
	h._update(dt)
	frames+=1
	var loc=h.cat.global_position
	var step=loc.distance_to(prev)
	distance+=step
	prev=loc
	peak_step=maxf(peak_step,step)
	var problem=""
	if not loc.is_finite() or not h.cam.global_transform.is_finite():problem="nonfinite transform"
	elif step>(maxf(.54,dt*13.3+.013) if h.life.action in ["jump_up","jump_down"] else maxf(.54,dt*8.)):problem="teleport"
	elif loc.y<-.04 or loc.y>3.75:problem="height"
	elif elapsed-changed_at>45. and elapsed>54.:problem="unchanged action"
	elif h.life.action=="walk" and h.life.age>16.:problem="stall"
	if not problem.is_empty() and issues.size()<30:
		if issues.is_empty() or elapsed-issues.back()[0]>1.:issues.append([elapsed,problem,h.life.action,step])
	if elapsed>=next_test:
		var i=int((elapsed-total*.67)/6.0)
		var key=keys[i%keys.size()]
		if key=="point":h.life.command("point",Vector3(sin(i*.8)*2.7,0,cos(i*1.3)*1.95))
		else:h._request(key)
		if i%7==0:h._request("rain")
		next_test+=6.
	if Time.get_ticks_msec()-last>=30000 or elapsed>=total:
		var mem=Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.
		var objs=Performance.get_monitor(Performance.OBJECT_COUNT)
		var nodes=Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
		low=minf(low,mem)
		high=maxf(high,mem)
		peak_nodes=maxi(peak_nodes,int(nodes))
		samples.append([int(elapsed),frames,h.life.action,transitions,events.size(),snappedf(mem,.01),int(nodes),int(objs),issues.size()])
		var out=FileAccess.open(path,FileAccess.WRITE)
		out.store_string(JSON.stringify({"start_utc":launch,"updated_utc":Time.get_datetime_string_from_system(true),"seconds":elapsed,"simulation_seconds":active_time,"frames":frames,"transitions":transitions,"distance":distance,"peak_step":peak_step,"longest_action":longest,"actions":count,"issues":issues,"start_objects":start_objects,"peak_nodes":peak_nodes,"memory_min_max_MiB":[low,high],"moments":h.life.state.moments,"samples":samples,"history":history},"  "))
		out.close()
		last=Time.get_ticks_msec()
		print(samples.back())
	return elapsed>=total
