extends Node2D
## The player's sheet. Nothing in this script knows the hidden world.
const SERIF = preload("res://art/type/NotoSerifCJK-Bold.otf")
const ORIGIN := Vector2(336, 306)
const LIGHT := Vector2(6, 0)  # A lead from the harbour master.
const MILE := 60.0
const LIMIT := Rect2(-4, -4, 15, 8)
const INK := Color("47321d")
const TEAL := Color("1d5053")
const RUST := Color("ab301f")
const FADED := Color("74532e8a")
const PAPER := Color("ffe8bb")
var strokes: Array[PackedVector2Array] = []
var marks: Array[Dictionary] = []
var landmarks: Dictionary = {}
var route: Array[Vector2] = []
var wake: Array[Vector2] = []
var draft := PackedVector2Array()
var drafting_route := false
var marker := Vector2.ZERO
var show_tip := true


func pixel(point: Vector2) -> Vector2:
	return point * MILE + ORIGIN


func point(pixel_pos: Vector2) -> Vector2:
	return (pixel_pos - ORIGIN) / MILE


func snap_waypoint(p: Vector2) -> Vector2:
	var candidates := [Vector2.ZERO, LIGHT]
	for sight in landmarks.values():
		candidates.append(sight)
	for mark in marks:
		candidates.append(mark.pos)
	for v: Vector2 in candidates:
		if p.distance_to(v) < 0.43:
			return v
	return p.snapped(Vector2(0.05, 0.05))


func record(sights: Array[Dictionary]) -> void:
	for entry in sights:
		if not entry.port and LIMIT.has_point(entry.pos):
			landmarks[entry.name] = entry.pos


func _label(at: Vector2, text: String, size: int, tint: Color, width := 200.0) -> void:
	draw_string(SERIF, at - Vector2(width / 2, 0), text, HORIZONTAL_ALIGNMENT_CENTER, width, size, tint)


func _draw() -> void:
	_frame()
	_rose(Vector2(957, 145))
	for stroke in strokes:
		draw_polyline(stroke, TEAL, 2.8, true)
	for key in landmarks:
		var p := pixel(landmarks[key])
		_islet(p)
		_label(p + Vector2(0, 37), key, 17, TEAL)
	for mark in marks:
		var p := pixel(mark.pos)
		draw_line(p, p - Vector2(0, 24), INK, 2, true)
		draw_colored_polygon([p - Vector2(0, 25), p + Vector2(18, -20), p - Vector2(0, 14)], RUST)
		draw_circle(p, 3.0, INK)
		_label(p + Vector2(0, 23), mark.name, 17, INK)
	var start := pixel(Vector2.ZERO)
	var end := pixel(LIGHT)
	_harbor(start, false)
	_harbor(end, true)
	if show_tip and route.is_empty() and draft.is_empty():
		_label((start + end) * .5 - Vector2(0, 10), "在纸上点选航点", 20, Color("895b30"))
		_label((start + end) * .5 + Vector2(0, 20), "或选「手绘航线」拖动画线", 16, Color("895b30"))
	if wake.size() > 1:
		for i in range(1, wake.size()):
			draw_dashed_line(pixel(wake[i - 1]), pixel(wake[i]), Color("3f564dac"), 2.4, 5.0)
	var prev := pixel(marker)
	for i in route.size():
		var dest := pixel(route[i])
		draw_dashed_line(prev, dest, RUST, 3.2, 8.0, true, true)
		if prev.distance_to(dest) > 60:
			var u := (dest - prev).normalized()
			var mid := (dest + prev) * .5
			draw_colored_polygon(
				[mid + u * 8, mid - u * 6 + u.orthogonal() * 6, mid - u * 6 - u.orthogonal() * 6], RUST
			)
		if i == route.size() - 1 or prev.distance_to(dest) > 40:
			draw_circle(dest, 6, PAPER, true, -1, true)
			draw_circle(dest, 6, RUST, false, 2.7, true)
		prev = dest
	if draft.size() > 1:
		draw_polyline(draft, RUST if drafting_route else TEAL, 2.8, true)


func _frame() -> void:
	for k in [14, 19]:
		draw_rect(Rect2(k, k, 1096 - 2 * k, 605 - 2 * k), FADED, false, 1.5 if k == 14 else .8)
	for x in [25, 1071]:
		for y in [25, 580]:
			draw_circle(Vector2(x, y), 9, FADED, false, 1.7, true)
			draw_circle(Vector2(x, y), 3, FADED)
	for i in 105:
		var x := 28 + i * 10
		var length := 8 if i % 6 == 0 else 3
		for y in [19, 586]:
			draw_line(Vector2(x, y), Vector2(x, y + length * (1 if y == 19 else -1)), FADED)
	# Hairline rhumb lines, printed on otherwise uncharted paper.
	for center in [Vector2(957, 145), Vector2(100, 490)]:
		for i in 16:
			var dir := Vector2.from_angle(TAU * i / 16)
			var edge := 1300.0
			for ax in 2:
				if absf(dir[ax]) > .001:
					var bound := Vector2(1075, 584)[ax] if dir[ax] > 0 else 21.
					edge = minf(edge, (bound - center[ax]) / dir[ax])
			draw_line(center, center + dir * edge, Color("74441c28"), 1, true)
	var scale_from := Vector2(54, 547)
	for i in 4:
		draw_rect(Rect2(scale_from + Vector2(i * 30, 0), Vector2(30, 6)), INK, i % 2 == 0)
	_label(Vector2(213, 555), "2 海里", 16, INK, 70)
	_label(Vector2(924, 556), "船长手绘海图", 18, INK)
	draw_line(Vector2(822, 549), Vector2(852, 549), INK, 1.5)
	draw_line(Vector2(996, 549), Vector2(1026, 549), INK, 1.5)


func _rose(p: Vector2) -> void:
	for r in [38, 45, 49]:
		draw_circle(p, r, FADED, false, 1.5, true)
	for i in 64:
		var v := Vector2.from_angle(TAU * i / 64)
		draw_line(p + v * 39, p + v * (45 if i % 4 == 0 else 42), INK, 1, true)
	for i in [1, 3, 5, 7, 0, 2, 4, 6]:
		var v := Vector2.from_angle(PI * i / 4)
		var tip := p + v * (58 if i % 2 == 0 else 37)
		for j in [-1, 1]:
			var side: Vector2 = p + v * 7 + v.orthogonal() * j * 7
			draw_colored_polygon([p, tip, side], (RUST if i == 6 else INK) if j == 1 else PAPER)
			draw_polyline([p, tip, side, p], INK, 1, true)
	draw_circle(p, 6, INK)
	draw_circle(p, 3, PAPER)
	for i in 4:
		_label(
			p + Vector2.from_angle(i * PI / 2) * 72 + Vector2(0, 6),
			["E", "S", "W", "N"][i],
			17,
			RUST if i == 3 else INK,
			30
		)


func _islet(p: Vector2) -> void:
	for i in 3:
		draw_arc(p + Vector2(0, 4), 13 + i * 5, .15, 2.92, 26, TEAL, 1.25, true)
	draw_colored_polygon(
		[
			p + Vector2(-19, 4),
			p + Vector2(-8, -12),
			p + Vector2(3, -1),
			p + Vector2(10, -6),
			p + Vector2(19, 4)
		],
		TEAL
	)
	draw_polyline([p + Vector2(-14, 1), p + Vector2(-8, -8), p + Vector2(-6, -3)], PAPER, 1.2, true)


func _harbor(p: Vector2, lighthouse: bool) -> void:
	var color := RUST if lighthouse else TEAL
	draw_circle(p, 31, color, false, 1.8, true)
	draw_circle(p, 35, color, false, 1.1, true)
	if lighthouse:
		draw_colored_polygon(
			[p + Vector2(-11, 15), p + Vector2(-6, -9), p + Vector2(6, -9), p + Vector2(11, 15)], RUST
		)
		draw_line(p - Vector2(8, -7), p + Vector2(8, -1), PAPER, 5)
		draw_rect(Rect2(p - Vector2(5, 18), Vector2(10, 9)), RUST, false, 2)
		draw_colored_polygon([p + Vector2(-9, -18), p + Vector2(0, -25), p + Vector2(9, -18)], RUST)
		for y in [-9, 15]:
			draw_line(p + Vector2(-13, y), p + Vector2(13, y), RUST, 3)
	else:
		draw_line(p - Vector2(0, 12), p + Vector2(0, 19), color, 4, true)
		draw_circle(p - Vector2(0, 16), 5, color, false, 3, true)
		draw_arc(p, 18, .1, PI - .1, 30, color, 4, true)
		draw_line(p - Vector2(10, 7), p + Vector2(10, -7), color, 4, true)
	_label(p + Vector2(0, 66), "灯塔港" if lighthouse else "白帆港", 22, color)
	_label(p + Vector2(0, 89), "引水员 · 东行六海里" if lighthouse else "出发港", 15, INK)
