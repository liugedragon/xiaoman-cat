extends RefCounted
## Horizontal route planner for the living room. Obstacles come from the prop
## anchors. Only the final approach may cross a bed edge or a carton threshold.

const HALF := Vector2(3.45, 2.2)
const CELL := .1
var grid := AStarGrid2D.new()
var locations := {}
var circles := {}
var boxes := {}
const SWEEP := {"litter":.09,"bed":.108,"box":.19,"perch":.621}

func _init(props: Dictionary):
	for key in ["bed", "litter", "box", "food", "water"]:
		var pos: Vector3 = props[key].position
		locations[key] = Vector2(pos.x, pos.z)
	circles = {"food": .33, "water": .33}
	boxes = {"bed": Vector2(1.024, .909), "litter": Vector2(.65,.78), "box": Vector2(.87,.81)}
	# The platform is solid even for a rolling toy. Reaching its upper
	# surface is an explicit off-grid action, never a ground waypoint.
	var perch=props.get("perch")
	if is_instance_valid(perch):
		var size:Vector3=perch.get_meta("size",Vector3(1.90,1.10,1.88))
		var top:Vector3=perch.global_position
		if top.is_finite() and size.is_finite() and top.y>.0:
			locations.perch=Vector2(top.x,top.z)
			boxes.perch=Vector2(size.x,size.z)*.5
	grid.region = Rect2i(0, 0, 70, 45)
	grid.cell_size = Vector2.ONE * CELL
	grid.offset = -HALF
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for y in grid.region.size.y:
		for x in grid.region.size.x:
			var cell = Vector2i(x, y)
			if not is_clear(grid.get_point_position(cell), .29):
				grid.set_point_solid(cell)

func is_clear(p: Vector2, pad := .28) -> bool:
	if absf(p.x) > HALF.x+.0001 or absf(p.y) > HALF.y+.0001:
		return false
	for key in circles:
		# High-clearance routes include a shoulder/toe sweep. Low-clearance
		# tests are the rolling toy or the reach ray, not the whole cat.
		var sweep:=.274 if pad>=.255 else 0.
		if p.distance_to(locations[key]) < circles[key]+pad+sweep:
			return false
	for key in boxes:
		var delta: Vector2 = (p-locations[key]).abs()-boxes[key]
		var sweep:float=SWEEP[key] if pad>=.255 else 0.
		if delta.max(Vector2.ZERO).length() < pad+sweep:
			return false
	return true

func clear_line(a: Vector2, b: Vector2, pad := .27) -> bool:
	var count := maxi(1, ceili(a.distance_to(b)/.067))
	for i in range(1, count+1):
		if not is_clear(a.lerp(b, float(i)/count),pad):
			return false
	return true

func nearest_cell(p: Vector2) -> Vector2i:
	var start := Vector2i(((p.clamp(-HALF,HALF)+HALF)/CELL).round())
	if not grid.is_point_solid(start):
		return start
	for r in range(1,46):
		var winner := Vector2i(-1,-1)
		var score := INF
		for x in range(-r,r+1):
			for z in range(-r,r+1):
				if maxi(absi(x),absi(z))!=r:
					continue
				var q := start + Vector2i(x,z)
				if grid.is_in_boundsv(q) and not grid.is_point_solid(q):
					var d := grid.get_point_position(q).distance_squared_to(p)
					if d < score:
						winner = q
						score = d
		if winner.x>=0:
			return winner
	return Vector2i(34,22)

func floor_target(p: Vector2) -> Vector2:
	p = p.clamp(-HALF,HALF)
	if is_clear(p,.3):
		return p
	return grid.get_point_position(nearest_cell(p))

func route(a: Vector2, b: Vector2) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if clear_line(a,b):
		result.append(b)
		return result
	var points := grid.get_point_path(nearest_cell(a),nearest_cell(b))
	if points.is_empty():
		return result
	if is_clear(b):
		points.append(b)
	# Keep only necessary corners. Do not cut diagonally across a solid prop.
	var first := 0
	while first < points.size():
		var last := points.size()-1
		while last > first and not clear_line(a,points[last]):
			last -= 1
		a = points[last]
		result.append(a)
		first = last+1
	return result

func floor_height(p: Vector2) -> float:
	if inside_box(p):
		return .018*smoothstep(.0,.096,locations.box.y+.84-p.y)
	var local: Vector2 = p-locations.bed
	var edge:float = (local / boxes.bed).length()
	return (.115*(1.-smoothstep(.62,1.18,edge))) if edge < 1.18 else 0.

func inside_box(p: Vector2) -> bool:
	var diff: Vector2 = (p-locations.box).abs()
	return diff.x<.60 and diff.y<1.16

func portal() -> Vector2:
	return locations.box+Vector2(0,1.37)

func bed_portal() -> Vector2:
	return locations.bed+Vector2(-.18,1.34)
