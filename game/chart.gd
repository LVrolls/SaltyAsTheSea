extends "res://game/chart_art.gd"
## This sheet knows only the navigator's drawing and the printed edition.
## Marks, courses and ink are world miles. Only an unfinished draft is in pixels.
const Atlas = preload("res://game/atlas.gd")
const ORIGIN := Vector2(548, 305)
const MILE := 60.0
const LIMIT := Rect2(-7.5, -4, 15, 8)
const LIGHT := Vector2(6, 0)
# The village, levee, lock and river mouth live on the same sheet as the sea.
# In the 4x detail view the harbour is at (866,257) on the table.
const RIVER := [Vector2(-2.725, .6), Vector2(-1.875, -.125), Vector2(-.95, .425), Vector2.ZERO]
const MOUTH := Vector2(866, 257)
const CLOSE := 4.0

var page := Vector2i.ZERO
var official := false
var tutorial := -1
var zoomed := false
var last_target := Vector2.INF
var range_limit := 2.5
var planning := true
var strokes: Array[PackedVector2Array] = []
var marks: Array[Dictionary] = []
var pins: Array[Dictionary] = []
var route: Array[Vector2] = []
var passage: Array[Vector2] = []
var draft := PackedVector2Array()
var drafting_route := false
var marker := Vector2.ZERO
# Compatibility with earlier saves. No automatic sight marks or wake.
var show_tip := false
var landmarks: Dictionary = {}
var wake: Array[Vector2] = []


func record(_sights: Array[Dictionary]) -> void:
	pass


func pixel(world: Vector2) -> Vector2:
	if zoomed:
		return MOUTH + world * MILE * CLOSE
	return (world - Atlas.center(page)) * MILE + ORIGIN


func point(local: Vector2) -> Vector2:
	if zoomed:
		return (local - MOUTH) / (MILE * CLOSE)
	return (local - ORIGIN) / MILE + Atlas.center(page)


func contains(p: Vector2) -> bool:
	if zoomed:
		var px := pixel(p)
		return (
			p.is_finite()
			and px.x >= AREA.position.x
			and px.y >= AREA.position.y
			and px.x <= AREA.end.x
			and px.y <= AREA.end.y
		)
	var local := (p - Atlas.center(page)).abs()
	return p.is_finite() and local.x <= LIMIT.end.x and local.y <= LIMIT.end.y


func snap_waypoint(p: Vector2) -> Vector2:
	var candidates: Array[Vector2] = []
	if tutorial >= 0:
		candidates.assign(RIVER)
	elif page == Vector2i.ZERO:
		candidates.append(Vector2.ZERO)
		if official:
			for site in Atlas.public_sites(page):
				candidates.append(site.at)
	for pin in pins:
		candidates.append(pin.pos)
	for mark in marks:
		candidates.append(mark.pos)
	var result := p.snapped(Vector2(0.05, 0.05))
	var nearest := 0.43 / CLOSE if zoomed else 0.43
	for site in candidates:
		if contains(site) and p.distance_to(site) < nearest:
			result = site
			nearest = p.distance_to(site)
	return result


# Clip each segment against the four borders, including lines which enter and
# leave the sheet without either endpoint on it. Do not join separate strokes.
func _clip(a: Vector2, b: Vector2) -> PackedVector2Array:
	var d := b - a
	var lo := 0.0
	var hi := 1.0
	for axis in 2:
		if is_zero_approx(d[axis]):
			if a[axis] < AREA.position[axis] or a[axis] > AREA.end[axis]:
				return []
			continue
		var first := (AREA.position[axis] - a[axis]) / d[axis]
		var last := (AREA.end[axis] - a[axis]) / d[axis]
		lo = maxf(lo, minf(first, last))
		hi = minf(hi, maxf(first, last))
		if lo >= hi:
			return []
	return [a + d * lo, a + d * hi]


func _stroke(path: PackedVector2Array, tint: Color, width: float, world := false) -> void:
	var run := PackedVector2Array()
	var prev := Vector2.ZERO
	for i in path.size():
		var p := pixel(path[i]) if world else path[i]
		if i > 0:
			var segment := _clip(prev, p)
			if not segment.is_empty():
				if not run.is_empty() and not run[-1].is_equal_approx(segment[0]):
					draw_polyline(run, tint, width, true)
					run.clear()
				if run.is_empty():
					run.append(segment[0])
				run.append(segment[1])
		prev = p
	if run.size() >= 2:
		draw_polyline(run, tint, width, true)


func _circle_of_reach() -> void:
	var center := pixel(marker)
	var radius := range_limit * MILE * (CLOSE if zoomed else 1.)
	var count := clampi(roundi(TAU * radius / 13.0), 16, 350)
	var lines := PackedVector2Array()
	for i in count:
		var start := center + Vector2.from_angle(TAU * i / count) * radius
		var end := center + Vector2.from_angle(TAU * (i + 0.58) / count) * radius
		lines.append_array(_clip(start, end))
	if lines.size() > 1:
		draw_multiline(lines, Color("2154519b"), 1.65, true)


func _course() -> void:
	var prev := pixel(marker)
	for i in route.size():
		var dest := pixel(route[i])
		var line := _clip(prev, dest)
		if line.size() == 2:
			var direction := line[0].direction_to(line[1])
			var length := line[0].distance_to(line[1])
			draw_dashed_line(line[0], line[1], RUST, 3.0, 7.5, true, true)
			if length > 45:
				var mid := line[0].lerp(line[1], 0.58)
				var back := mid - direction * 7
				var side := direction.orthogonal() * 6
				if AREA.grow(-10).has_point(mid):
					draw_colored_polygon([mid + direction * 9, back + side, mid, back - side], RUST)
				else:
					_stroke([back + side, mid + direction * 9, back - side], RUST, 2)
			var final := i == route.size() - 1
			if contains(route[i]) and (final or length > 36):
				_target(dest, 8 if final else 4, RUST)
		prev = dest


func _target(p: Vector2, radius: float, tint: Color) -> void:
	if not AREA.grow(-radius - 1.2).has_point(p):
		var arc := PackedVector2Array()
		for i in 33:
			arc.append(p + Vector2.from_angle(TAU * i / 32) * radius)
		_stroke(arc, tint, 2.4)
		return
	draw_circle(p, radius, PAPER, true, -1, true)
	draw_circle(p, radius, tint, false, 2.4, true)
	if radius > 5:
		draw_circle(p, 3, tint)


func _cross(p: Vector2) -> void:
	# Four uneven quill strokes, with short dry strokes at the ends.
	for sign_x in [-1, 1]:
		var v := Vector2(sign_x, 1)
		_stroke([p - v * 14, p + Vector2(-1, -1), p + v * 13], RUST, 3.3)
		_stroke([p - v * 11 + Vector2(3, 0), p + v * 8, p + v * 17], Color("ab301fc2"), 1.45)


func _annotation(mark: Dictionary) -> void:
	var p := pixel(mark.pos)
	var w := clampf(SERIF.get_string_size(mark.name, 0, -1, 17).x + 12, 42, 200)
	var x := clampf(p.x, AREA.position.x + w / 2, AREA.end.x - w / 2)
	var y := p.y + 24 if p.y < AREA.end.y - 30 else p.y - 12
	draw_circle(p, 4, INK)
	draw_circle(p, 1.8, PAPER)
	_label(Vector2(x, y), mark.name, 17, INK, w, true)


func _draw() -> void:
	if zoomed:
		_river_land()
	else:
		_rhumbs()
		if page == Vector2i.ZERO:
			_estuary()
			if official:
				for site in Atlas.public_sites(page):
					if site.at != Vector2.ZERO:
						_public_site(pixel(site.at), site.name, site.type)
	if planning and marker.is_finite() and range_limit > 0:
		_circle_of_reach()
	var edition := (
		"河口局部  ×4" if zoomed else ("海图正本" if official and page == Vector2i.ZERO else "船长手绘海图")
	)
	_frame(Atlas.title(page), edition, page, zoomed)
	for stroke in strokes:
		_stroke(stroke, TEAL, 3.5 if zoomed else 2.7, true)
	for mark in marks:
		if contains(mark.pos):
			_annotation(mark)
	if marker.is_finite():
		_course()
	if not passage.is_empty():
		var path := PackedVector2Array([marker])
		path.append_array(PackedVector2Array(passage))
		_stroke(path, Color("f9dfacaa"), 5.0, true)
		_stroke(path, Color("a03c25cd"), 2.1, true)
	if draft.size() > 1:
		_stroke(draft, RUST if drafting_route else TEAL, 2.8)
	if contains(last_target):
		_cross(pixel(last_target))
	if tutorial >= 0 and tutorial < RIVER.size() - 1 and zoomed:
		var goal := pixel(RIVER[tutorial + 1])
		for i in 4:
			draw_arc(goal, 21, PI * i * 0.5 + 0.15, PI * (i + 1) * 0.5 - 0.15, 16, RUST, 2, true)
		_target(goal, 9, RUST)
