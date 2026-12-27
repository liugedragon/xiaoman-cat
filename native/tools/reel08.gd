extends SceneTree
# Continuous take at 30 Hz. Exercise the live mouse handlers on the
# animated surface. Do not fast-forward the transitions or replace frames.
var h
var c
var cam
var f=0
var last=""
var part=""
var title=""
func _initialize():
	if not "--qa" in OS.get_cmdline_user_args():quit(1);return
	seed(532)
	h=load("res://home.tscn").instantiate()
	root.add_child.call_deferred(h)
func head(p):
	return cam.unproject_position(c.skull.to_global(p))
func button(pos,pressed):
	var e=InputEventMouseButton.new()
	e.pressed=pressed
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=pos
	if pressed:h._unhandled_input(e)
	else:h._input(e)
func move(p):
	var m=InputEventMouseMotion.new()
	m.position=p
	m.button_mask=MOUSE_BUTTON_MASK_LEFT
	h._input(m)
func _process(_dt):
	if not h.is_node_ready():return false
	if f==0:
		h.set_process(false)
		h.hud.day_auto=false
		h.hud.set_coat(8)
		for widget in h.hud.main.get_children():
			if widget!=h.hud.contact:widget.hide()
		c=h.cat
		cam=h.cam
		cam.yaw=.22
		cam.goal_yaw=.22
		cam.goal_elevation=.094
		cam.goal_distance=3.81
		c.next_blink=5.18
		h.life.rng.seed=148
		h.life._switch("sit",22.)
		for i in 40:h._update(1./60.)
	var t=f/30.
	cam.goal_yaw=.22-.38*smoothstep(.56,4.03,t)+.66*smoothstep(4.93,8.72,t)-.37*smoothstep(10.6,13.75,t)
	cam.goal_distance=3.81-1.63*smoothstep(.75,2.31,t)+.44*smoothstep(4.,6.02,t)+1.71*smoothstep(6.72,8.78,t)-1.3*smoothstep(10.36,11.61,t)+1.01*smoothstep(12.37,14.26,t)
	if f==24:button(head(Vector3(.16,-.054,.185)),true)
	if f>24 and f<101:
		move(head(Vector3(.166+.024*sin(7.*t),-.056+.029*cos(t*6.37),.166)))
	if f==101:button(h.cat.touch.pointer,false)
	if f==142:button(head(Vector3(.011,-.234,.154)),true)
	if f==197:button(h.cat.touch.pointer,false)
	if f==260:button(cam.unproject_position(c.to_global(c.front_paws[1]+Vector3(0,.011,.055))),true)
	if f==290:button(h.cat.touch.pointer,false)
	if f==412:h._request("hiss")
	h._update(1./30.)
	h.hud.toast_panel.hide()
	if last!=h.life.action or part!=c.touch.zone or title!=h.life.title:
		last=h.life.action;part=c.touch.zone;title=h.life.title
		print(f," ",last,"  ",title,"  ",part,"  ",c.touch.captured)
	f+=1
	if f==484:print("Journal ",h.life.state.journal)
	return f>=484
