extends Control
## A small, non-interactive pressure trace. Motion follows the touched
## triangle, even while the chin or a forepaw moves away from the mouse.
var center=Vector2.ZERO
var volume=0.
var pressure=0.
var t=0.
var edges=PackedVector2Array()
func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()
func update_contact(cat,cam,dt:float,enabled:bool):
	var hand=cat.touch
	if not enabled or not hand.captured or not hand.started or hand.absent>.1 or hand.hit.is_empty():
		if visible:hide()
		edges.clear()
		return
	var p=cat.note.picker.anchor(hand.hit)
	if cam.is_position_behind(p):hide();return
	center=cam.unproject_position(p)
	t+=dt
	volume=hand.purr
	pressure=hand.pressure
	if edges.size()>0 and edges[-1].distance_squared_to(center)>3900.:edges.clear()
	if edges.is_empty() or edges[-1].distance_squared_to(center)>6.:
		edges.append(center)
		if edges.size()>10:edges.remove_at(0)
	elif edges.size()>1:edges.remove_at(0)
	show()
	queue_redraw()
func _draw():
	var light=Color(1.,.969,.872,.90*pressure)
	var dark=Color(.16,.118,.066,.4*pressure)
	for i in range(1,edges.size()):
		var factor=i/float(edges.size())
		var color=light
		color.a*=factor*.55
		draw_line(edges[i-1],edges[i],color,2.8*factor,true)
	var r=12.+2.4*pressure+volume*.81*sin(t*17.2)
	draw_arc(center,r,.0,TAU,48,dark,3.3,true)
	draw_arc(center,r,.0,TAU,48,light,1.65,true)
	if volume>.06:
		for j in [-1,1]:
			var a=.38+.072*sin(t*15.)
			var base=PI if j<0 else 0.
			var color=light
			color.a*=volume
			draw_arc(center,r+5.+sin(t*15.),base-a,base+a,12,color,1.51,true)
