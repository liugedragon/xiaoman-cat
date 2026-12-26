extends SceneTree
var game
var life
var errors=[]
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):
		quit(2);return
	test.call_deferred()
func check(b,msg):
	if not b:
		errors.append(msg)
		printerr("FAIL ",msg)
func test():
	game=load("res://home.tscn").instantiate()
	root.add_child(game)
	game.auto_test=true
	life=game.life
	for hz in [15,24,30,60,90,120]:
		for side in [-1,1]:
			life.state.preferred_paw=side
			life.state.rapid=true
			life.command("head")
			var first=0.
			var start=life.elapsed
			for i in hz*6:
				life.tick(1./hz,0.)
				if life.action=="lick" and first==0.:first=life.elapsed-start
				if game.cat.sticker=="":break
			var end=life.elapsed-start
			print("%3d Hz side %d  first %.3f s  count %d  end %.3f s"%[hz,side,first,life.preen_count,end])
			check(first>0. and first<.39 and life.preen_count>=5 and end<3.95,"rapid timing "+str(hz))
			check(not game.cat.note.hold and game.cat.sticker=="","hanging note")
			for i in hz:life.tick(1./hz,0.)
	life.command("head")
	life.tick(.14,0.)
	life.command("head")
	for i in 440:life.tick(.0333,0.)
	check(game.cat.note.hold and life.preen_count>30,"continuous loop")
	print("Continuous ",life.preen_count)
	life.command("head")
	for i in 50:life.tick(.0333,0.)
	check(not game.cat.note.hold and game.cat.sticker=="","release")
	life.command("head")
	life.tick(.19,0.)
	life.command("head")
	life.tick(.50,0.)
	life.command("feed")
	life.tick(.1,0.)
	check(game.cat.sticker=="" and not game.cat.note.hold,"interrupt")
	life.state.rapid=false
	life.command("head")
	for i in 420:life.tick(.016,0.)
	check(life.preen_count>=3 and life.preen_count<=5 and game.cat.sticker=="","slower mode")
	life.state.fun=false
	life.command("head")
	for i in 150:life.tick(.016,0.)
	check(life.preen_count==0 and game.cat.sticker=="","natural mode")
	print("retry errors ",errors.size())
	quit(int(errors.size()>0))
