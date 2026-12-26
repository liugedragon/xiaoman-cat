extends SceneTree
# Verify shortcuts, rays and the optional drawer on desktop without a real player save.
var failures=[]
func _initialize():
	run.call_deferred()
func verify(condition,what):
	if not condition:
		failures.append(what)
		printerr(what)
func run():
	if not "--qa" in OS.get_cmdline_user_args():
		quit(2)
		return
	var h=load("res://home.tscn").instantiate()
	root.add_child(h)
	h.auto_test=true
	for i in 3:await process_frame
	h.click_world(h.cam.unproject_position(h.cat.skull.global_position))
	verify(h.life.action=="lean","Cat click missed")
	h.hud.sticker_btn.pressed.emit()
	verify(h.hud.placing and h.hud.controls.visible,"Free placement button failed")
	h.hud.sticker_btn.pressed.emit()
	verify(not h.hud.placing,"Placement did not close")
	var key=InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_9
	h.auto_test=false
	h._unhandled_input(key)
	h.auto_test=true
	verify(h.life.action=="reach","Quick sticker failed")
	h._request("pause")
	var age:float=h.life.age
	h._update(.21)
	verify(h.life.age==age,"Pause changed time")
	h._request("pause")
	h.hud.open_page("profile")
	for i in 9:
		h.hud.set_coat(i)
		verify(h.cat.active_style==i,"Skin not applied")
	for i in 3:h.hud.set_trait(i)
	h.hud.open_page("settings")
	h.hud.close()
	h.hud.action_buttons.play.pressed.emit()
	verify(h.life.action=="stalk","Ball button failed")
	h.hud.cycle_day()
	verify(h.life.state.hour>12.,"Clock button failed")
	h._request("camera")
	verify(h.cam.film and h.hud.film_bar.visible,"Camera UI failed")
	h._request("camera")
	verify(h.hud.mainbar.visible,"Dock missing")
	h.life._switch("pounce",1.)
	h.life.completed=false
	h._cue("ball")
	verify(not h.life.state.journal.has("pounce"),"False catch")
	h.life.completed=true
	h._cue("ball")
	verify(h.life.state.journal.has("pounce"),"Catch missing")
	print("UI review, errors = ",failures.size())
	quit(int(failures.size()>0))
