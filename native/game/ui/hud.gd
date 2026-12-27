extends CanvasLayer
## All controls are native Godot UI. World input is handled by home._unhandled_input.
signal request(action:String)
const INK=Color("253c36")
const MUTED=Color("53685e")
const CREAM=Color("fffaf1f5")
const TINT=Color("dbe8d9")
const IVORY=Color("fffaf1")
const TERRA=Color("a74d27")
const PORTRAITS=preload("res://ui/portraits.png")
const DOCK=["call","pet","play","feed","rest","box","water","sand","head","back"]
const TAGS=["叫它","摸摸","丢球","加餐","小憩","纸箱","捞盖","猫砂","额头贴","背上贴"]
const COATS=["棕狸花","橘虎斑","三花","黑白花","蓝灰","玄猫","金斑短毛","孟加拉","耄耋"]
const GLIMPSES={
	"scratch_chin":["再高一点","手指停在下巴，它顺着手指把头仰起来。"],
	"smooth_coat":["背上的小波浪","沿着背脊慢慢摸，短毛会在掌下伏下，再慢慢回弹。"],
	"wash_fingers":["我自己洗","手从前爪上拿开，它马上低头舔起刚摸过的地方。"],
	"wrong_way":["毛有点乱","沿着背毛往回摸，它回头找了找。"],
	"enough":["今天先到这儿","手动得太快了，它收起耳朵，把脸转开。"],
	"purr":["小小发动机","慢慢摸了一会儿，听见低低的呼噜声。"],
	"light_miss":["手下空空","压住了地上的光斑，抬起爪子却什么也没有。"],
	"hiss":["飞机耳","耳朵往后一贴，嘴一张，露出两颗小尖牙。"],
	"paper_sneeze":["鼻尖的小麻烦","先打一个喷嚏，再想办法蹭掉。"],
	"paper_flick":["耳朵单独行动","一边耳朵抖了两次，脑袋才跟上。"],
	"paper_chase":["怎么还在前面","一转身去追，自己的尾巴也跑了。"],
	"paper_kick":["后脚不听使唤","站稳，抬腿，蹬出去。"],
	"paper_bib":["顺便洗个胸口","纸片还在，先把胸毛舔整齐。"],
	"paper_freeze":["尾根开关","尾巴根一痒，屁股先抬起来了。"],
	"paper_paw":["甩手掌柜","甩了两下，忍不住看看自己的爪。"],
	"paper_turn":["回头够一够","侧腹的纸片让它弯成一只虾。"],
	"land_up":["离地的一瞬","前爪先搭住窗台，后爪跟上。"],
	"chirrup":["隔窗对话","麻雀停到枝头，猫的下巴颤了两下。"],
	"knead":["揉开一场好梦","两只前爪交替按着软垫。"],
	"catch_lure":["抓住羽毛","盯住、潜近，爪尖真的碰到了羽毛。"],
	"lean":["借你的手","它主动把头靠到你的手边。"],
	"groom":["餐后洗脸","一只前爪就能当毛巾。"],
	"pounce":["伏击成功","看准毛线球，再伸爪。"],
	"wet":["今天也是湿爪","刚舔干的爪尖又伸进水里。"],
	"lick":["纸还在呢","手刚抬到嘴边就改去舔爪了。"],
	"remove":["换个角度","擦过额头，纸片掉了。"],
	"crawl":["隐形的隧道","在平地上压低身体走几步。"],
	"box":["有猫出没","纸箱里藏着一双耳朵。"],
	"inspect":["监工上线","刨完砂再闻一闻。"],
	"sleep":["呼吸放慢","找到合适的地方才肯睡。"],
	"stretch":["睡醒啦","伸直前腿，松开肩背。"],
	"watch":["窗外有风","留一点时间给窗外的树影。"]
}
var glyphs=preload("res://ui/symbols.gd").new()
var main:Control
var life
var badge:Button
var face_icon:TextureRect
var name_label:Label
var state_label:Label
var appearances=[]
var contact=preload("res://ui/touch_feedback.gd").new()
var rain:Button
var teaser:Button
var sparkle:Button
var placing=false
var hovered=""
var controls:PanelContainer
var zone_label:Label
var loop_btn:Button
var remove_btn:Button
var sticker_btn:Button
var hiss_btn:Button
var stamp:Button
var pause:Button
var book:Button
var strip:HBoxContainer
var mainbar:PanelContainer
var drawer:PanelContainer
var drawer_content:VBoxContainer
var current=""
var toast_panel:PanelContainer
var toast_text:Label
var toast_age=0.
var minimal=false
var paused=false
var day_auto=true
var journal_cards=[]
var coast=[]
var action_buttons={}
var shots=0
var phase=0
var film_bar:PanelContainer
var last_action=""
var tip=""

func _style(bg:Color,r:float=13.,h:float=10.,v:float=8.,shadow=false)->StyleBoxFlat:
	var s=StyleBoxFlat.new()
	s.bg_color=bg
	s.set_corner_radius_all(int(r))
	s.content_margin_left=h
	s.content_margin_right=h
	s.content_margin_top=v
	s.content_margin_bottom=v
	if shadow:
		s.shadow_color=Color("1818112d")
		s.shadow_size=8
		s.shadow_offset=Vector2(0,3)
	return s

func _at(e,px,py,ox=0,oy=0):
	e.set_anchors_preset(Control.PRESET_TOP_LEFT)
	e.anchor_left=px
	e.anchor_top=py
	e.anchor_right=px
	e.anchor_bottom=py
	e.grow_horizontal=Control.GROW_DIRECTION_BOTH if px==.5 else (Control.GROW_DIRECTION_BEGIN if px==1. else Control.GROW_DIRECTION_END)
	e.grow_vertical=Control.GROW_DIRECTION_BOTH if py==.5 else (Control.GROW_DIRECTION_BEGIN if py==1. else Control.GROW_DIRECTION_END)
	e.offset_left=ox
	e.offset_right=ox
	e.offset_top=oy
	e.offset_bottom=oy

func _panel(parent,bg=CREAM,r=20,h=10,v=8):
	var p=PanelContainer.new()
	parent.add_child(p)
	p.add_theme_stylebox_override("panel",_style(bg,r,h,v,true))
	return p

func _row(parent,d=8):
	var e=HBoxContainer.new()
	parent.add_child(e)
	e.add_theme_constant_override("separation",d)
	return e
func _col(parent,d=8):
	var e=VBoxContainer.new()
	parent.add_child(e)
	e.add_theme_constant_override("separation",d)
	return e

func _label(parent,txt,sz=17,c=INK,wrap=false):
	var e=Label.new()
	parent.add_child(e)
	e.add_theme_font_size_override("font_size",sz)
	e.add_theme_color_override("font_color",c)
	e.text=txt
	e.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if wrap:e.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return e
func _space(parent):
	var f=Control.new()
	parent.add_child(f)
	f.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	f.mouse_filter=Control.MOUSE_FILTER_IGNORE
func _line(parent):
	var l=ColorRect.new()
	parent.add_child(l)
	l.custom_minimum_size.y=1
	l.color=Color("33433623")

func _button(parent,txt:String,cb:Callable,ic="",w=0,h=43,sz=16,vertical=false):
	var b=Button.new()
	parent.add_child(b)
	b.text=txt
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.custom_minimum_size=Vector2(w,h)
	b.add_theme_font_size_override("font_size",sz)
	b.add_theme_constant_override("icon_max_width",26 if vertical else 22)
	b.add_theme_constant_override("h_separation",7)
	b.add_theme_constant_override("v_separation",5)
	if not ic.is_empty():
		b.icon=glyphs.get_texture(ic)
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER if vertical or (txt=="" and ic not in ["sun","cat","book"]) else HORIZONTAL_ALIGNMENT_LEFT
		b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP if vertical else VERTICAL_ALIGNMENT_CENTER
	b.add_theme_stylebox_override("normal",_style(Color.TRANSPARENT,12,10,6))
	b.add_theme_stylebox_override("hover",_style(Color("dedfce"),12,10,6))
	b.add_theme_stylebox_override("pressed",_style(INK,12,10,6))
	for mode in ["font_color","icon_normal_color","font_hover_color","icon_hover_color","font_focus_color"]:b.add_theme_color_override(mode,INK)
	for mode in ["font_pressed_color","icon_pressed_color"]:b.add_theme_color_override(mode,IVORY)
	b.pressed.connect(cb)
	return b

func _portrait(parent,coat_id,sz):
	var im=TextureRect.new()
	im.texture=appearances[coat_id]
	im.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	im.custom_minimum_size=Vector2(sz,sz)
	im.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(im)
	return im

func setup(manager):
	life=manager
	layer=3
	main=Control.new()
	add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var font=SystemFont.new()
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC"])
	var th=Theme.new()
	th.default_font=font
	th.default_font_size=17
	main.theme=th
	main.add_child(contact)
	for i in COATS.size():
		var sprite=AtlasTexture.new()
		sprite.atlas=PORTRAITS
		sprite.region=Rect2((i%3)*160,(i/3)*160,160,160)
		sprite.filter_clip=true
		appearances.append(sprite)
	var plaque=_panel(main,CREAM,31,7,5)
	_at(plaque,0.,0.,27,24)
	var row=_row(plaque,4)
	badge=_button(row,"",open_page.bind("profile"),"",157,54,18)
	var identity=_row(badge,10)
	identity.mouse_filter=Control.MOUSE_FILTER_IGNORE
	identity.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	identity.offset_left=2
	face_icon=_portrait(identity,life.state.coat,50)
	var lines=_col(identity,0)
	lines.mouse_filter=Control.MOUSE_FILTER_IGNORE
	lines.alignment=BoxContainer.ALIGNMENT_CENTER
	name_label=_label(lines,life.state.name,18)
	state_label=_label(lines,life.title,14,MUTED)
	for mode in ["normal","hover","pressed"]:
		badge.add_theme_stylebox_override(mode,_style(Color.TRANSPARENT if mode=="normal" else TINT,24,4,3))
	badge.tooltip_text="猫咪档案  ·  Tab"
	var divider=VSeparator.new()
	row.add_child(divider)
	divider.custom_minimum_size=Vector2(7,25)
	divider.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	stamp=_button(row,"",cycle_day,"sun",92,42,16)
	stamp.tooltip_text="切换时段"
	rain=_button(row,"",request.emit.bind("rain"),"rain",42)
	rain.tooltip_text="晴雨切换   ·   Y"
	rain.toggle_mode=true
	rain.button_pressed=life.state.get("rain",false)
	var top=_panel(main,CREAM,25,6,5)
	_at(top,1.,0.,-30,27)
	var nav=_row(top,2)
	book=_button(nav,"",open_page.bind("book"),"book",92)
	book.tooltip_text="观察手册  ·  J"
	for data in [["camera","摄影模式  ·  F"],["lens","镜头归位  ·  R"],["pause","暂停  ·  空格"],["settings","设置  ·  Esc"]]:
		var btn=_button(nav,"",request.emit.bind(data[0]),data[0],45)
		btn.tooltip_text=data[1]
		if data[0]=="pause":pause=btn
	mainbar=_panel(main,CREAM,24,9,7)
	_at(mainbar,.5,1.,0,-24)
	strip=_row(mainbar,2)
	for j in DOCK.size():
		if j==3:
			teaser=_button(strip,"逗猫棒",request.emit.bind("teaser"),"feather",70,69,15,true)
			teaser.tooltip_text="移动鼠标逗猫，再点收起。也可按住 T"
			sparkle=_button(strip,"追光",do_action.bind("light"),"sparkle",70,69,15,true)
			sparkle.tooltip_text="移动地面的光斑，停下让猫扑过去   ·   Q"
		if j==5:
			action_buttons["knead"]=_button(strip,"踩奶",do_action.bind("knead"),"knead",70,69,15,true)
			action_buttons.knead.tooltip_text="到软垫上踩一会儿   ·  K"
		if j==6:
			action_buttons["window"]=_button(strip,"看鸟",do_action.bind("window"),"window",70,69,15,true)
			action_buttons.window.tooltip_text="跳上窗台，再按一次跳下来   ·  W"
		if j in [2,4,8]:
			var gap=VSeparator.new()
			gap.add_theme_color_override("color",MUTED)
			gap.custom_minimum_size=Vector2(9,34)
			gap.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			strip.add_child(gap)
		if j>=8:continue
		var b=_button(strip,TAGS[j],do_action.bind(DOCK[j]),DOCK[j],70,69,15,true)
		b.tooltip_text=TAGS[j]+"  ·  "+str((j+1)%10)
		action_buttons[DOCK[j]]=b
	sticker_btn=_button(strip,"贴纸",do_action.bind("sticker"),"head",70,69,15,true)
	sticker_btn.tooltip_text="选中后点猫身上的任意位置  ·  B"
	hiss_btn=_button(strip,"哈气",do_action.bind("hiss"),"cat",70,69,15,true)
	hiss_btn.tooltip_text="收起耳朵，露出小尖牙  ·  G"
	action_buttons.pet.tooltip_text="轻点摸一下，按住猫咪拖动可顺毛   ·   2"
	for item in strip.get_children():
		if item is Button:
			item.custom_minimum_size=Vector2(64,65)
			item.add_theme_constant_override("icon_max_width",24)
			item.add_theme_constant_override("v_separation",4)
	controls=_panel(main,CREAM,22,12,6)
	_at(controls,.5,1.,0,-135)
	var tools=_row(controls,7)
	zone_label=_label(tools,"选一个位置",16,INK)
	loop_btn=_button(tools,"循环  L",request.emit.bind("loop_paper"),"",88,35,15)
	remove_btn=_button(tools,"揭掉  X",request.emit.bind("peel"),"",87,35,15)
	_button(tools,"",request.emit.bind("end_paper"),"close",36,35).tooltip_text="退出贴纸模式"
	controls.hide()
	film_bar=_panel(main,CREAM,23,7,6)
	_at(film_bar,.5,1.,0,-26)
	var f=_row(film_bar)
	for info in [["lens","归位","lens"],["pause","定格","pause"],["aperture","景深","hide"],["shot","快门   P","camera"],["camera","返回","close"]]:
		_button(f,info[1],request.emit.bind(info[0]),info[2])
	film_bar.hide()
	toast_panel=_panel(main,Color("162d27da"),24,21,7)
	_at(toast_panel,.5,1.,0,-134)
	toast_text=_label(toast_panel,"",17,IVORY)
	toast_panel.hide()
	drawer=_panel(main,Color("fffaf1fa"),23,23,18)
	_at(drawer,1.,0.,-29,94)
	drawer_content=_col(drawer,13)
	drawer_content.custom_minimum_size.x=379
	drawer.hide()
	life.changed.connect(on_action)
	life.message.connect(toast)
	day_auto=life.state.get("auto_time",true)
	refresh()
	if life.state.visits<=1:toast("按住猫咪拖动顺毛    ·    B 贴纸    ·    按住 T 逗猫    ·    Tab 换猫",6.)

func placement(on:bool):
	placing=on
	hovered=""
	sticker_btn.add_theme_stylebox_override("normal",_style(TINT if on else Color.TRANSPARENT,12,10,6))
	sticker_btn.text="贴纸中" if on else "贴纸"
	update_paper("")

func update_paper(label:String):
	hovered=label
	var attached=life.paper.active or life.cat.sticker!=""
	var show_tools=(placing or attached) and current.is_empty() and mainbar.visible
	if controls.visible!=show_tools:
		controls.visible=show_tools
		_at(toast_panel,.5,1.,0,-196 if show_tools else -134)
	if not show_tools:return
	loop_btn.visible=attached and life.state.fun and (life.paper.active or life.cat.sticker=="face")
	loop_btn.text="停循环  L" if life.cat.note.hold else "循环  L"
	remove_btn.visible=attached
	var area=life.paper.label if life.paper.active else ("额头" if life.cat.sticker=="face" else "背部")
	if attached:zone_label.text="贴在"+area+("    ·    点击换位置" if placing else "")
	elif label!="":zone_label.text="贴在"+label+"    ·    单击贴上"
	else:zone_label.text="点击猫身贴纸    ·    拖动转镜    ·    右键退出"

func do_action(key):
	close()
	request.emit(key)

func on_action(action:String):
	if action=="pounce":return
	note_event(action)

func note_event(action:String):
	if action in GLIMPSES and not life.state.journal.has(action):
		life.state.journal.append(action)
		toast("观察手册   +   "+GLIMPSES[action][0],2.4)
	refresh()

func toast(s:String,span=2.66):
	toast_age=span
	toast_text.text=s
	toast_panel.show()
	toast_panel.modulate.a=1.

func _process(dt):
	if toast_age>0.:
		toast_age-=dt
		toast_panel.modulate.a=clampf(toast_age*3.5,0.,1.)
		if toast_age<=0.:toast_panel.hide()
	phase+=1
	if phase%12==0:refresh()

func refresh():
	if not life:return
	var s=life.state
	update_paper(hovered)
	action_buttons.window.text="下来" if life.in_perch_sequence() else "看鸟"
	face_icon.texture=appearances[s.coat]
	name_label.text=s.name
	state_label.text=life.title
	badge.custom_minimum_size.x=maxf(156.,74.+maxf(name_label.get_minimum_size().x,state_label.get_minimum_size().x))
	rain.button_pressed=life.state.get("rain",false)
	hiss_btn.add_theme_color_override("icon_normal_color",TERRA if life.action=="hiss" else INK)
	stamp.text="%02d:%02d"%[int(s.hour),int(s.hour*60.)%60]
	stamp.icon=glyphs.get_texture("sun" if (s.hour>6. and s.hour<18.5) else "rest")
	book.text=str(s.journal.size())+" / "+str(GLIMPSES.size())
	pause.icon=glyphs.get_texture("run" if paused else "pause")
	for i in action_buttons:
		var action_key={"pet":"lean","play":"pounce","feed":"eat","rest":"sleep","water":"scoop","sand":"dig","head":"reach","back":"crawl","call":"alert"}.get(i,i)
		var chosen=(i=="window" and life.in_perch_sequence()) or life.action==action_key or (i=="head" and life.action in ["lick","remove"]) or (i=="water" and life.action=="wet")
		if action_buttons[i].get_meta("selected",false)!=chosen:
			var b=action_buttons[i]
			b.set_meta("selected",chosen)
			b.add_theme_stylebox_override("normal",_style(TINT if chosen else Color.TRANSPARENT,12,10,6))

func cycle_day():
	var h=life.state.hour
	life.state.hour=15.5 if h>=6. and h<12. else (18.15 if h>=12. and h<17. else (21. if h>=17. and h<19. else 9.5))
	refresh()
	request.emit("time")
	toast("窗下时光    "+stamp.text)

func close():
	if current.is_empty():return
	drawer.hide()
	current=""
	life.save_game()
	request.emit("closed")

func open_page(page):
	if current==page:
		close()
		return
	current=page
	request.emit("opened")
	drawer.show()
	toast_panel.hide()
	for c in drawer_content.get_children():
		drawer_content.remove_child(c)
		c.queue_free()
	var tabs=_row(drawer_content,6)
	for entry in [["profile","小猫"],["book","手册"],["settings","设置"]]:
		var b=_button(tabs,entry[1],open_page.bind(entry[0]),"",88,41,17)
		if entry[0]==page:b.add_theme_stylebox_override("normal",_style(TINT,11,10,6))
	_space(tabs)
	_button(tabs,"",close,"close",40)
	_line(drawer_content)
	var sc=ScrollContainer.new()
	drawer_content.add_child(sc)
	sc.custom_minimum_size=Vector2(382,555)
	sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var col=_col(sc,12)
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if page=="profile":_profile(col)
	if page=="book":_journal(col)
	if page=="settings":_settings(col)
	drawer.reset_size()
	_at(drawer,1.,0.,-29,94)
	
func _profile(col):
	var s=life.state
	var r=_row(col)
	var field=LineEdit.new()
	field.placeholder_text="给它取个名字"
	r.add_child(field)
	field.max_length=7
	field.custom_minimum_size=Vector2(156,43)
	field.text=s.name
	field.add_theme_stylebox_override("normal",_style(Color("eee9dc"),11,14,6))
	field.add_theme_color_override("font_color",INK)
	field.add_theme_color_override("caret_color",INK)
	field.text_changed.connect(func(value):s.name=value.strip_edges() if not value.strip_edges().is_empty() else "小满")
	field.text_submitted.connect(func(_v):field.release_focus())
	_space(r)
	_label(r,"亲近度   "+str(int(s.trust))+"   /   100",16,TERRA)
	_label(col,"体型与花色",17,MUTED)
	var grid=GridContainer.new()
	grid.columns=3
	col.add_child(grid)
	grid.add_theme_constant_override("h_separation",7)
	grid.add_theme_constant_override("v_separation",6)
	var choices=ButtonGroup.new()
	for j in COATS.size():
		var b=_button(grid,COATS[j],set_coat.bind(j),"",116,86,15,true)
		b.icon=appearances[j]
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("icon_max_width",50)
		b.add_theme_constant_override("v_separation",1)
		for m in ["icon_normal_color","icon_hover_color","icon_pressed_color","icon_hover_pressed_color"]:
			b.add_theme_color_override(m,Color.WHITE)
		if j==6:b.tooltip_text="以孟加拉猫的轮廓和斑纹调整小满的体型"
		if j==7:b.tooltip_text="Mint 孟加拉猫全身网格，已重绑骨骼"
		if j==8:b.tooltip_text="浅金虎斑，圆脸飞机耳，爱哈气  ·  G"
		b.add_theme_stylebox_override("normal",_style(Color("f1ebde"),12,10,6))
		b.toggle_mode=true
		b.button_group=choices
		b.button_pressed=s.coat==j
	_label(col,"性格",17,MUTED)
	var traits=_row(col,7)
	var tg=ButtonGroup.new()
	for j in 3:
		var b=_button(traits,["好奇","慢热","亲人"][j],set_trait.bind(j),"",116,42)
		b.add_theme_stylebox_override("normal",_style(Color("f1ebde"),12,10,6))
		b.toggle_mode=true
		b.button_group=tg
		b.button_pressed=s.trait==j
	_line(col)
	var condition=_row(col,10)
	for setting in [["play","玩兴"],["hunger","饥饿"],["sleep","困意"],["thirst","口渴"]]:
		var v=_col(condition,6)
		v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_label(v,setting[1],14,MUTED)
		var bar=ProgressBar.new()
		bar.value=clampf(s.get(setting[0],0.),0.,100.)
		bar.show_percentage=false
		bar.custom_minimum_size.y=6.
		bar.add_theme_stylebox_override("background",_style(Color("dedfd2"),3,0,0))
		bar.add_theme_stylebox_override("fill",_style(TERRA if bar.value>80. else MUTED,3,0,0))
		v.add_child(bar)
	_label(col,life.affinity_label()+"   ·   这个时段偏爱"+life.favorite_place(),15,MUTED,true)
	_label(col,"刚才发生了什么",19)
	for msg in life.logbook.slice(0,4):_label(col,"·  "+str(msg),15,MUTED,true)
	_label(col,"在家时间    %d 分钟     ·     第 %d 次见面"%[int(s.play_seconds/60.),int(s.visits)],15,TERRA)
	
func set_coat(j):
	life.state.coat=j
	life.cat.change_style(j)
	refresh()
	life.save_game()
func set_trait(j):
	life.state.trait=j
	life.save_game()

func _journal(col):
	var s=life.state
	_label(col,"窗边观察手册",24)
	_label(col,"陪它走过一天，记下第一次遇见的动作。",15,MUTED,true)
	var i=0
	for k in GLIMPSES:
		i+=1
		var done=k in s.journal
		var row=_row(col,10)
		_label(row,"%02d"%i,15,TERRA if done else MUTED)
		var v=_col(row,1)
		v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_label(v,GLIMPSES[k][0],17,INK)
		_label(v,GLIMPSES[k][1] if done else "待观察",14,MUTED,true)
		_label(row,"已记录" if done else "…",14,TERRA if done else MUTED)
		_line(col)

func _setting(col,title,active,cb):
	var row=_row(col)
	_label(row,title,17)
	_space(row)
	var b=_button(row,"开" if active else "关",func():pass,"",66,36)
	b.add_theme_stylebox_override("normal",_style(Color("eee8dc"),12,10,5))
	b.toggle_mode=true
	b.button_pressed=active
	b.toggled.connect(func(v):
		b.text="开" if v else "关"
		cb.call(v)
	)

func _settings(col):
	var s=life.state
	_setting(col,"整活模式",s.fun,func(v):s.fun=v)
	_setting(col,"鬼畜加速",s.get("rapid",true),func(v):s.rapid=v)
	_label(col,"B 自由贴纸，点猫身选择位置。L 切换循环，X 揭掉，右键退出。9 和 0 可快速贴额头或背。",14,MUTED,true)
	_setting(col,"环境与互动音效",s.music,func(v):s.music=v;request.emit("volume"))
	_setting(col,"早晚自动添粮",s.auto_feed,func(v):s.auto_feed=v)
	_setting(col,"窗台镜头跟随",s.get("assist",true),func(v):s.assist=v)
	_setting(col,"昼夜流动",day_auto,func(v):day_auto=v;s.auto_time=v)
	_setting(col,"精细毛发",s.quality>0,func(v):s.quality=int(v);request.emit("quality"))
	_setting(col,"全屏显示",DisplayServer.window_get_mode() in [3,4],func(_v):request.emit("fullscreen"))
	_line(col)
	_label(col,"G 哈气，W 看鸟或下台，K 踩奶，T 逗猫，Q 追光。\nY 切换晴雨，拖球后松手抛出。\n拖动转镜，滚轮缩放，右键拖动平移。\n空格暂停    H 隐藏    F 摄影    P 拍照\nR 归位    J 手册    Tab 档案    F11 全屏",15,MUTED,true)
	var row=_row(col)
	_button(row,"照片目录",request.emit.bind("album"),"camera",154)
	_button(row,"保存并退出",request.emit.bind("exit"),"save",172)
	_label(col,"按住猫咪拖动顺毛，拖动空白处转动镜头。按住 Shift 可从猫身上拖动转镜。",14,MUTED,true)
	_label(col,"窗下   /   0.8     ·     进度会自动保存",14,TERRA)

func set_film(on):
	close()
	minimal=on
	for c in main.get_children():
		if c!=toast_panel:c.visible=false if on else (c!=film_bar and c!=drawer and c!=contact)
	film_bar.visible=on
	if on:toast("拖动转镜  ·  右键平移  ·  滚轮缩放  ·  H 纯净画面",3.)
