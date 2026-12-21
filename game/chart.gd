extends "res://game/chart_art.gd"
## This sheet knows only the navigator's drawing and the printed edition.
## Marks, courses and ink are world miles. Only an unfinished draft is in pixels.
const Art = preload("res://game/chart_art.gd")
const Cut = preload("res://game/seal_art.gd")
const Ink = preload("res://game/ink.gd")
const LIGHT := Vector2(6, 0)
# The village, levee, lock and river mouth live on the same sheet as the sea.
# In the 4x detail view the harbour is at (866,257) on the table.
const RIVER := [Vector2(-2.725, .6), Vector2(-1.875, -.125), Vector2(-.95, .425), Vector2.ZERO]

var official := false
var tutorial := -1
var last_target := Vector2.INF
var fix_to := Vector2.INF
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
# Only retain geometry that was drawn on the last frame.
var _ink_cache: Dictionary[PackedVector2Array, Ink] = {}
var _visible_ink: Dictionary[PackedVector2Array, Ink] = {}
var _background: Control
var _island: Art
var _winds: Art


func _ready() -> void:
	# Retain the original vector engraving under a rectangular paper mask.
	# Moving its canvas transform avoids rebuilding hundreds of paths on drag.
	_background = Control.new()
	_background.position = AREA.position
	_background.size = AREA.size
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.clip_contents = true
	_background.show_behind_parent = true
	add_child(_background)
	_winds = Art.new()
	_winds.position = -AREA.position
	_winds.focus_on(view_center, magnification)
	_winds.draw.connect(_winds._rhumbs)
	_background.add_child(_winds)
	_island = Art.new()
	_island.draw.connect(_island._estuary)
	_background.add_child(_island)


# A joined manuscript has one compass. Continue the home plate's rays
# across all the other sheets, below their permanent ink. Both the press
# and the joining table call this after mounting the paper in its viewport.
func spread() -> void:
	if page != Vector2i.ZERO and _winds.draw.is_connected(_winds._rhumbs):
		_winds.draw.disconnect(_winds._rhumbs)
		_winds.draw.connect(_extend_rhumbs.bind(_winds))
		_winds.queue_redraw()


static func _extend_rhumbs(art: Art) -> void:
	var hub := art._rose_box().get_center()
	art._grid(AREA)
	for center in [hub, 2. * ORIGIN - hub]:
		var p: Vector2 = center - Vector2(art.page) * AREA.size
		for i in 16:
			var v := Vector2.from_angle(TAU * i / 16.)
			var line := art._clip(p, p + v * 2700.)
			if not line.is_empty():
				var color := Color(INDIGO, .21) if i % 2 == 0 else Color(VERMILION, .23)
				art.draw_line(line[0], line[1], color, 1.1, true)


func record(_sights: Array[Dictionary]) -> void:
	pass


func snap_waypoint(p: Vector2, grid := true) -> Vector2:
	if not p.is_finite():
		return p
	var candidates: Array[Vector2] = []
	if tutorial >= 0 and known(Vector2i.ZERO):
		candidates.assign(RIVER)
	elif known(Vector2i.ZERO):
		candidates.append(Vector2.ZERO)
		if official:
			for site in Atlas.public_sites(Vector2i.ZERO):
				candidates.append(site.at)
	for pin in pins:
		candidates.append(pin.pos)
	for mark in marks:
		candidates.append(mark.pos)
	var result := p.snapped(Vector2(.05, .05)) if grid and known(Atlas.page(p)) else p
	result = result.clamp(point(AREA.position), point(AREA.end))
	# Keep a usable pickup radius at each scale. A small symbol on a wide
	# chart must not pull the end of a short passage several miles off course.
	var nearest := .43 * MILE / maxf(pixels_per_mile(), MILE * .5)
	for site in candidates:
		if contains(site) and p.distance_to(site) < nearest:
			result = site
			nearest = p.distance_to(site)
	return result


func _ink_run(run: PackedVector2Array, tint: Color, width: float, quill: bool) -> void:
	if not quill:
		draw_polyline(run, tint, width, true)
		return
	var nib: Ink = _ink_cache.get(run)
	if nib == null or nib.size_px != width or nib.color != tint:
		nib = Ink.new(run, tint, width, AREA)
	_visible_ink[run] = nib
	nib.draw_on(get_canvas_item())


func _stroke(
	path: PackedVector2Array, tint: Color, width: float, world := false, quill := false
) -> void:
	var run := PackedVector2Array()
	var prev := Vector2.ZERO
	for i in path.size():
		var p := pixel(path[i]) if world else path[i]
		if i > 0:
			var segment := _clip(prev, p)
			if not segment.is_empty():
				if not run.is_empty() and not run[-1].is_equal_approx(segment[0]):
					_ink_run(run, tint, width, quill)
					run = PackedVector2Array()
				if run.is_empty():
					run.append(segment[0])
				run.append(segment[1])
		prev = p
	if run.size() >= 2:
		_ink_run(run, tint, width, quill)


func fix_line(origin: Vector2, dest: Vector2) -> void:
	var limited := origin.move_toward(dest, range_limit)
	var a := pixel(origin)
	var b := pixel(limited)
	_circle_of_reach(a)
	_stroke([a, b], Color(PAPER, .85), 6.)
	draw_dashed_line(a, b, RUST, 3.5, 9., true, true)
	_target(a, 8., TEAL)
	_target(b, 9., RUST)


func _circle_of_reach(center := pixel(marker)) -> void:
	var radius := range_limit * pixels_per_mile()
	var count := clampi(roundi(TAU * radius / 13.0), 16, 350)
	var lines := PackedVector2Array()
	for i in count:
		var start := center + Vector2.from_angle(TAU * i / count) * radius
		var end := center + Vector2.from_angle(TAU * (i + 0.58) / count) * radius
		lines.append_array(_clip(start, end))
	if lines.size() > 1:
		draw_multiline(lines, Color("215451aa"), 1.8, true)
	# The compass points help read a bearing from the player's estimated marker.
	for i in 16:
		var v := Vector2.from_angle(i * TAU / 16.)
		var tip := center + v * radius
		var len_px := 6. if i % 4 == 0 else 3.
		_stroke([tip - v * len_px, tip + v * len_px], Color("215451bf"), 2.)


func _course() -> void:
	# Measure the dashes along the entire polyline. Restarting them at each
	# mouse sample turned tightly drawn courses into a row of solid blots.
	var prev := pixel(marker)
	var dashes := PackedVector2Array()
	var visible_legs := PackedVector2Array()
	var visible_length := 0.
	var distance := 0.
	const PITCH := 15.
	const DASH := 9.
	for point_on_route in route:
		var dest := pixel(point_on_route)
		var line := _clip(prev, dest)
		if line.size() == 2:
			var v := line[0].direction_to(line[1])
			var length := line[0].distance_to(line[1])
			var start := -fposmod(distance + prev.distance_to(line[0]), PITCH)
			while start < length:
				if start + DASH > 0.:
					dashes.append(line[0] + v * maxf(0., start))
					dashes.append(line[0] + v * minf(start + DASH, length))
				start += PITCH
			visible_legs.append_array(line)
			visible_length += length
		distance += prev.distance_to(dest)
		prev = dest
	if not dashes.is_empty():
		draw_multiline(dashes, Color(PAPER, .84), 6.3, true)
		draw_multiline(dashes, RUST, 3.6, true)
	if visible_length > 55.:
		var at := visible_length * .62
		for i in range(0, visible_legs.size(), 2):
			var a := visible_legs[i]
			var b := visible_legs[i + 1]
			var length := a.distance_to(b)
			if at <= length:
				var mid := a.move_toward(b, at)
				if AREA.grow(-12).has_point(mid):
					var v := a.direction_to(b)
					var back := mid - v * 8
					var side := v.orthogonal() * 6.5
					var arrow := [mid + v * 10, back + side, mid - v * 2, back - side]
					draw_colored_polygon(arrow, RUST)
				break
			at -= length
	if not route.is_empty() and contains(route[-1]):
		var goal := pixel(route[-1])
		for i in 4:
			var v := Vector2.from_angle(i * PI / 2)
			_stroke([goal + v * 9, goal + v * 14], RUST, 1.9)
		_target(goal, 8.5, RUST)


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
		draw_circle(p, 3, tint, true, -1, true)


func _cross(p: Vector2) -> void:
	# Four uneven quill strokes, with short dry strokes at the ends.
	for sign_x in [-1, 1]:
		var v := Vector2(sign_x, 1)
		_stroke([p - v * 14, p + Vector2(-1, -1), p + v * 13], RUST, 3.3)
		_stroke([p - v * 11 + Vector2(3, 0), p + v * 8, p + v * 17], Color("ab301fc2"), 1.45)


func caption_rect(mark: Dictionary) -> Rect2:
	var p := pixel(mark.pos)
	var w := clampf(SERIF.get_string_size(mark.name, 0, -1, 21).x + 12, 42, 240)
	var x := clampf(p.x, AREA.position.x + w / 2, AREA.end.x - w / 2)
	var y := p.y + 29 if p.y < AREA.end.y - 40 else p.y - 12
	if mark.has("cut"):
		var radius := Cut.diameter(p, AREA, mark.size_id, mark.turn) / 2.
		y = p.y + radius + 18. if p.y + radius < AREA.end.y - 28 else p.y - radius - 4.
	var rect := Rect2(x - w / 2, y - 21, w, 28)
	if marker.is_finite():
		var anchor := pixel(marker)
		var hull := Rect2(anchor.x - 53, anchor.y - 80, 106, 109)
		if hull.intersects(rect):
			var right := maxf(hull.end.x + 6, p.x + 16)
			var left := minf(hull.position.x - w - 6, p.x - w - 16)
			var fits := right + w <= AREA.end.x
			rect.position.x = (
				right if fits and (p.x >= anchor.x or left < AREA.position.x) else left
			)
	return rect


func _annotation(mark: Dictionary) -> void:
	var p := pixel(mark.pos)
	if mark.has("cut"):
		Cut.print_on(self, p, AREA, mark)
		if not mark.caption:
			return
	var caption := caption_rect(mark)
	var x := caption.get_center().x
	var y := caption.position.y + 21
	var w := caption.size.x
	if absf(p.x - x) > w * .5:
		var end := Vector2(x - signf(x - p.x) * w * .44, y + 5)
		draw_line(p, end, Color("174d4ed0"), 1.35, true)
	if not mark.has("cut"):
		if AREA.grow(-7).has_point(p):
			draw_circle(p, 6.4, PAPER, true, -1, true)
			draw_circle(p, 5., TEAL, true, -1, true)
			draw_circle(p + Vector2(.35, -.35), 2.25, PAPER, true, -1, true)
			draw_arc(p, 5.2, .55, 2.95, 12, Color("102929"), 1.35, true)
		else:
			_target(p, 5., TEAL)
	draw_set_transform(Vector2(x, y), -.034)
	_label(Vector2.ZERO, mark.name, 21, Color("192324"), w, true)
	var half := w * .43
	draw_polyline(
		[Vector2(-half, 5), Vector2(0, 6), Vector2(half, 4)], Color("174d4ed0"), 1.2, true
	)
	draw_set_transform(Vector2.ZERO)


func _show_coast() -> void:
	var origin := pixel(Vector2.ZERO)
	_island.position = origin - ORIGIN * magnification - AREA.position
	if _island.scale != Vector2.ONE * magnification:
		_island.scale = Vector2.ONE * magnification
		_island.queue_redraw()
	var coast := Rect2(origin - Vector2(223, 67) * magnification, Vector2(236, 167) * magnification)
	_island.visible = known(Vector2i.ZERO) and AREA.intersects(coast)
	if _winds._ruled != _ruled:
		_winds._ruled = _ruled
		_winds.queue_redraw()
	if _winds.view_center != view_center or _winds.magnification != magnification:
		_winds.focus_on(view_center, magnification)
	if _island.visible:
		_shore_labels()
	if (official or magnification < .8) and _home_visible():
		_print_symbols(coast)


func _home_visible() -> bool:
	if not known(Vector2i.ZERO):
		return false
	var half := AREA.size * .5 / pixels_per_mile()
	return Rect2(-Atlas.SIZE * .5, Atlas.SIZE).intersects(Rect2(view_center - half, half * 2.))


func _print_symbols(coast: Rect2) -> void:
	# Reserve symbol footprints first. Priority names can then move to a
	# different side of the icon instead of colliding at atlas scale.
	var occupied: Array[Rect2] = [coast, _rose_box()]
	var captions: Array[Dictionary] = []
	if contains(marker):
		var hull := Vector2(50, 68) * clampf(magnification, .45, 1.)
		occupied.append(Rect2(pixel(marker) - hull, hull * 2.))
	for mark in marks:
		if contains(mark.pos):
			occupied.append(caption_rect(mark))
	for pin in pins:
		if contains(pin.pos):
			occupied.append(Rect2(pixel(pin.pos) - Vector2(13, 24), Vector2(26, 36)))
	var sites: Array[Dictionary] = [{"at": Vector2.ZERO, "type": "port", "name": "白帆港"}]
	if official:
		sites = Atlas.public_sites(Vector2i.ZERO)
	for site in sites:
		if (site.at == Vector2.ZERO and magnification >= .8) or not contains(site.at):
			continue
		var p := pixel(site.at)
		var port: bool = site.type == "port"
		var room := AREA.size * .5 - (p - ORIGIN).abs()
		var radius := 36. if port else 26.
		var factor := minf(clampf(pow(magnification, .66), .38, 1.), minf(room.x, room.y) / radius)
		if factor >= .18:
			_public_site(p, site.name, site.type, factor)
		else:
			_target(p, 4., RUST if port else TEAL)
		var margin := Vector2.ONE * maxf(5., radius * factor)
		occupied.append(Rect2(p - margin, 2. * margin))
		captions.append({"p": p, "name": site.name, "port": port, "r": margin.x})
	for port in [true, false]:
		for entry in captions:
			if entry.port == port:
				_site_caption(entry, occupied)


func _site_caption(entry: Dictionary, occupied: Array[Rect2]) -> void:
	var size := roundi(
		lerpf(14., 21. if entry.port else 19., clampf((magnification - .25) / .75, 0., 1.))
	)
	var dims := Vector2(size * entry.name.length() + 6., size + 6.)
	var gap: Vector2 = dims * .5 + Vector2.ONE * (entry.r + 2.)
	var offsets := [Vector2.DOWN, Vector2.UP, Vector2.RIGHT, Vector2.LEFT]
	# The home port sits on the east tip of a densely printed river island.
	# A northeast caption can clear both the coast and a moored ship.
	if entry.name == "白帆港":
		offsets.append_array([Vector2(.42, -1.45), Vector2(.32, -1.85), Vector2(1.1, 1.)])
	offsets.append_array([Vector2(.65, -1), Vector2(-.65, -1), Vector2(.65, 1), Vector2(-.65, 1)])
	for side in offsets:
		var box := Rect2(entry.p + gap * side - dims * .5, dims)
		if (
			not _ruled.any(func(rect: Rect2): return rect.encloses(box))
			or occupied.any(func(rect: Rect2): return rect.intersects(box))
		):
			continue
		occupied.append(box)
		var tint := RUST if entry.port and entry.name != "白帆港" else TEAL
		if absf(side.y) > 1.:
			var edge: Vector2 = entry.p.clamp(box.position, box.end)
			var line_start: Vector2 = entry.p.move_toward(edge, entry.r)
			draw_line(line_start, edge, FADED, 1.3, true)
		_label(box.get_center() + Vector2(0., size * .37), entry.name, size, tint, dims.x, true)
		break


# Stop at the end of each bound edge. A line across a whole junction
# would give away the layout of neighbouring sheets still out of sight.
func _joins(windows: Dictionary[Vector2i, Rect2]) -> void:
	for id in windows:
		if not known(id):
			continue
		var box := windows[id]
		for step in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var other: Vector2i = id + step
			if not windows.has(other):
				continue
			var normal := Vector2(step)
			var edge := box.get_center() + normal * box.size * .5
			var span := normal.orthogonal() * box.size * .5
			if not known(other):
				_deckle(_to_margin(box), normal)
			elif step == Vector2i.RIGHT or step == Vector2i.DOWN:
				_binding(edge - span, edge + span, normal)


func _deckle(box: Rect2, normal: Vector2) -> void:
	# A ragged raised lip casts a narrow, uneven shadow on the loose paper.
	var along := normal.orthogonal().abs()
	var span := box.size.dot(along)
	var base := box.get_center() + (normal - along) * box.size * .5
	var edge := PackedVector2Array()
	var shade := PackedVector2Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 261
	for i in range(ceili(span / 3.) + 1):
		var dist := minf(i * 3., span)
		var offset := sin(dist * .045) * 1.7 + sin(dist * .29) + rng.randf_range(-1.5, 1.5)
		var p := base + along * dist + normal * offset
		edge.append(p)
		shade.append(p + normal * 3.4)
	draw_polyline(shade, Color("4522141c"), 14., true)
	draw_polyline(shade, Color("532e2043"), 6., true)
	draw_polyline(edge, Color("75441ed7"), 4., true)
	draw_polyline(edge, Color("fce9bb"), 2., true)


func _binding(a: Vector2, b: Vector2, normal: Vector2) -> void:
	draw_line(a - normal * 2., b - normal * 2., Color("5e341a38"), 3., true)
	draw_line(a + normal * 2., b + normal * 2., Color("fff4cd99"), 2., true)
	draw_line(a, b, Color("663019ad"), 1.6, true)
	var along := a.direction_to(b)
	for i in range(10, int(a.distance_to(b)) - 6, 22):
		var p := a + along * i
		var stitch := normal * 4.8 + along * 1.8
		for hole in [p + stitch, p - stitch]:
			draw_circle(hole, 2.2, Color("663614cb"), true, -1., true)
		draw_line(p - stitch, p + stitch, Color("966039"), 3., true)
		draw_line(p - stitch - along, p + stitch - along, Color("ffda8d"), 1.5, true)


func _draw() -> void:
	var windows := _windows()
	_paper(windows)
	_background.visible = not zoomed
	if zoomed and known(Vector2i.ZERO):
		_river_land()
	elif not zoomed:
		_show_coast()
		_joins(windows)
	if planning and marker.is_finite() and range_limit > 0:
		_circle_of_reach()
	var edition := "河口局部  ×4" if zoomed else ("海图正本" if official and _home_visible() else "船长手绘海图")
	_frame(page_title(), edition, pixel(Vector2.ZERO), zoomed)
	for stroke in strokes:
		_stroke(stroke, TEAL, 3.7 if zoomed else 2.9, true, true)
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
		if drafting_route:
			_stroke(draft, RUST, 3.5)
		else:
			_stroke(draft, TEAL, 3.7 if zoomed else 2.9, false, true)
	_ink_cache = _visible_ink
	_visible_ink = {}
	if contains(last_target):
		_cross(pixel(last_target))
