extends "res://game/chart_view.gd"
## The compass and scale belong to the paper. The estuary follows the chart miles.
const SERIF = preload("res://art/type/NotoSerifCJK-Bold.otf")
const INK := Color("402c20")
const INDIGO := Color("1c4659")
const VERMILION := Color("9a3927")
const GILT := Color("cd974d")
const TEAL := Color("174d4e")
const RUST := Color("ae3020")
const FADED := Color("79502cb5")
const PAPER := Color("ffe8bb")
const LEAF := Color("405941")
const SHADE := Color("6843216a")
const WASH := Color("61793164")
const STOCK := Vector2(1096., 605.)
static var _lint: ImageTexture

# Only this layer is cut to the bound leaves. The wet ink is applied later
# in the chart's single coordinate space, even over loose paper.
var _ruled: Array[Rect2] = [AREA]


func _paper(windows: Dictionary[Vector2i, Rect2]) -> void:
	_ruled = []
	var scraps: Array[Rect2] = []
	for id in windows:
		if known(id):
			_ruled.append(windows[id])
		else:
			scraps.append(windows[id])
	if scraps.is_empty():
		_ruled = [AREA]
		return

	# The rough stock is continuous. Even at a four-way junction there must
	# be no join or change of grain between two pieces of uncharted water.
	if _ruled.is_empty():
		scraps = [AREA]
	if not _lint:
		var noise := FastNoiseLite.new()
		noise.seed = 136
		noise.frequency = .087
		noise.fractal_octaves = 5
		noise.fractal_gain = .78
		_lint = ImageTexture.create_from_image(noise.get_image(548, 605))
	var head := Rect2()
	var foot := Rect2()
	for box in scraps:
		var stock := _to_margin(box)
		draw_rect(stock, Color("aa683445"))
		var uv := Vector2(.5, 1.)
		draw_texture_rect_region(
			_lint, stock, Rect2(stock.position * uv, stock.size * uv), Color("d894522e")
		)
		if stock.position.y == 0.:
			head = stock if not head.has_area() else head.merge(stock)
		if stock.end.y == STOCK.y:
			foot = stock if not foot.has_area() else foot.merge(stock)
	if head.size.x > 220.:
		_label(Vector2(head.get_center().x, 43), " ".join(SCRAP.split("")), 24, INK)
	if foot.size.x > 340.:
		_label(Vector2(foot.get_center().x, 575), "按航向、里程推算 · 笔迹留存", 18, INK, 280)


func _to_margin(box: Rect2) -> Rect2:
	var a := box.position
	var b := box.end
	for axis in 2:
		if is_equal_approx(a[axis], AREA.position[axis]):
			a[axis] = 0.
		if is_equal_approx(b[axis], AREA.end[axis]):
			b[axis] = STOCK[axis]
	return Rect2(a, b - a)


func _loose_frame(zero: Vector2, spacing: float) -> void:
	# The remaining chart still has its own printed edge. A ruler or a
	# coordinate must end at this edge, not continue across the rough paper.
	for box in _ruled:
		var stock := _to_margin(box)
		_plate_trim(stock)
		_graduations(zero, spacing, box)
		var below := stock.position.y > 0.
		var id := Atlas.page(point(box.get_center()))
		if known(id) and box.size.x >= 150.:
			var title := " ".join(Atlas.title(id).split(""))
			_label(Vector2(box.get_center().x, 577 if below else 46), title, 24, INDIGO, box.size.x)
		if stock.end.y == STOCK.y:
			var tick := ceili((box.position.x + 24. - zero.x) / spacing)
			while zero.x + tick * spacing < box.end.x - 24.:
				var x := zero.x + tick * spacing
				if not below or absf(x - box.get_center().x) > 88.:
					_coordinate(Vector2(x, 568), tick * grid_miles(), "W", "E")
				tick += 1
		for x in [58, 1038]:
			if x < stock.position.x or x > stock.end.x:
				continue
			var tick := ceili((box.position.y + 10. - zero.y) / spacing)
			while zero.y + tick * spacing <= box.end.y - 10.:
				_coordinate(Vector2(x, zero.y + tick * spacing), tick * grid_miles(), "N", "S")
				tick += 1
	draw_rect(AREA, Color("67422266"), false, 1.)


func _label(
	at: Vector2, text: String, size: int, tint: Color, width := 200.0, halo := false, edge := PAPER
) -> void:
	var pos := at - Vector2(width / 2, 0)
	if halo:
		draw_string_outline(SERIF, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, 4, edge)
	draw_string(SERIF, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, tint)


func _plate_trim(stock: Rect2) -> void:
	# The two colours of the neatline cross at the corners of the plate.
	var first := stock.position.max(Vector2(9., 4.))
	var last := stock.end.min(Vector2(1087., 601.))
	for inset in [13, 20]:
		var ink := VERMILION if inset == 13 else INDIGO
		for side in [-1, 1]:
			var x: float = 548 + side * (548 - inset - 9)
			var y: float = 302.5 + side * (302.5 - inset)
			if first.y <= y and y <= last.y:
				draw_line(Vector2(first.x, y), Vector2(last.x, y), ink, 2.3)
			if first.x <= x and x <= last.x:
				draw_line(Vector2(x, first.y), Vector2(x, last.y), ink, 2.3)
	for x in [58, 1038]:
		for y in [40, 569]:
			var p := Vector2(x, y)
			if not stock.has_point(p):
				continue
			draw_circle(p, 12, INDIGO, false, 1.4, true)
			for j in 4:
				var v := Vector2.from_angle(j * PI / 2)
				var side := v.orthogonal() * 4
				draw_colored_polygon([p, p + v * 5 + side, p + v * 15, p + v * 5 - side], VERMILION)
			draw_circle(p, 3, GILT)


func _frame(title: String, edition: String, zero: Vector2, _inset: bool) -> void:
	if _ruled != [AREA]:
		_loose_frame(zero, grid_miles() * pixels_per_mile())
		return
	_plate_trim(Rect2(Vector2.ZERO, STOCK))
	var miles := grid_miles()
	var spacing := miles * pixels_per_mile()
	_graduations(zero, spacing)
	draw_rect(AREA, FADED, false, 1.0)
	_label(Vector2(548, 49), " ".join(title.split("")), 29, INDIGO, 260)
	for side in [-1, 1]:
		var base := Vector2(548 + side * 96, 39)
		var u := Vector2(side, 0)
		draw_line(base, base + u * 175, VERMILION)
		draw_line(base + Vector2(9 * side, 3), base + Vector2(99 * side, 3), INDIGO)
		draw_colored_polygon(
			[base - u * 10, base + Vector2.UP * 4, base + u * 8, base + Vector2.DOWN * 4], RUST
		)
		draw_circle(base + u * 179, 2.6, FADED)
	_label(Vector2(172, 46), "航 海 测 绘", 18, VERMILION, 148)
	_label(Vector2(922, 46), edition, 18, VERMILION, 170)
	# Label only major graduations. Leave space for the bar and legend.
	for x in [58, 1038]:
		var tick := ceili((AREA.position.y - zero.y) / spacing)
		while zero.y + tick * spacing <= AREA.end.y:
			_coordinate(Vector2(x, zero.y + tick * spacing), tick * miles, "N", "S")
			tick += 1
	var tick := ceili((340. - zero.x) / spacing)
	while zero.x + tick * spacing <= 766.:
		_coordinate(Vector2(zero.x + tick * spacing, 568), tick * miles, "W", "E")
		tick += 1
	var count := 2 if spacing < 78. else 1
	var width := count * spacing
	for i in 4:
		draw_rect(Rect2(98 + i * width / 4, 564, width / 4, 8), INDIGO, i % 2 == 0)
	_label(Vector2(142 + width, 574), "%s 海里" % _number(count * miles), 17, INK, 80)
	_label(Vector2(905, 574), "每大格 %s 海里" % _number(miles), 16, INK)


func _graduations(zero: Vector2, spacing: float, box := AREA) -> void:
	# Four divisions to a major tick, registered to the home port even when
	# the window begins a fraction of a mile beyond the previous graduation.
	var quarter := spacing * .25
	for axis in 2:
		var along := Vector2.RIGHT if axis == 0 else Vector2.DOWN
		var across := Vector2.DOWN if axis == 0 else Vector2.RIGHT
		var offset := fposmod(zero[axis] - box.position[axis], spacing)
		var length := box.size[axis]
		for signum: int in [-1, 1]:
			var edge := box.position if signum < 0 else box.end
			var margin := AREA.position if signum < 0 else AREA.end
			if not is_equal_approx(edge[1 - axis], margin[1 - axis]):
				continue
			var start := (
				box.get_center()
				+ across * signum * (box.size[1 - axis] / 2 + 3)
				- along * length / 2
			)
			var end := start + along * length
			var outer := across * signum * 4
			draw_line(start, end, INDIGO, 1.4)
			draw_line(start + outer, end + outer, FADED)
			for i in range(-4, ceili(length / quarter)):
				var dist := offset + i * quarter
				if dist >= length or dist + quarter <= 0:
					continue
				var at := start + along * maxf(dist, 0.)
				var to := start + along * minf(dist + quarter, length)
				if posmod(i, 4) < 2:
					draw_line(at + outer * .5, to + outer * .5, INDIGO, 3.8)
				if dist >= 0.:
					draw_line(at, at + outer * (2.2 if i % 4 == 0 else 1.3), FADED, 1.)


func _number(miles: float) -> String:
	return ("%.2f" % absf(miles)).trim_suffix("0").trim_suffix("0").trim_suffix(".")


func _grid(window: Rect2) -> void:
	var spacing := grid_miles() * pixels_per_mile()
	var zero := pixel(Vector2.ZERO)
	var box := window.grow(-3.)
	var x := box.position.x + fposmod(zero.x - box.position.x, spacing)
	while x < box.end.x:
		var y := box.position.y + fposmod(zero.y - box.position.y, spacing)
		while y < box.end.y:
			var p := Vector2(x, y)
			draw_line(p - Vector2(2, 0), p + Vector2(2, 0), SHADE)
			draw_line(p - Vector2(0, 2), p + Vector2(0, 2), SHADE)
			y += spacing
		x += spacing


func _coordinate(at: Vector2, miles: float, negative: String, positive: String) -> void:
	var value := _number(miles)
	if miles != 0.:
		value += negative if miles < 0. else positive
	_label(at + Vector2(0, 5), value, 15, INDIGO, 55)


func _rose_box() -> Rect2:
	# Keep the entire engraving on paper that actually carries a compass.
	for box in _ruled:
		var size := 96. if magnification < .65 or box.size.x < 620. or box.size.y < 350. else 150.
		var gap := 5. if box == AREA else 12.
		if minf(box.size.x, box.size.y) >= size + gap * 2.:
			return Rect2(box.end.x - size - gap, box.position.y + gap, size, size)
	return Rect2()


func _rhumbs() -> void:
	var rose := _rose_box()
	var hub := rose.get_center()
	for box in _ruled:
		_grid(box)
		if not rose.has_area():
			continue
		for p in [hub, 2. * ORIGIN - hub]:
			for i in 16:
				var v := Vector2.from_angle(TAU * i / 16)
				var segment := _clip(p, p + v * 1500., box)
				if not segment.is_empty():
					var tint := Color(INDIGO, .18) if i % 2 == 0 else Color(VERMILION, .21)
					draw_line(segment[0], segment[1], tint, 1.1, true)
	if rose.has_area():
		draw_set_transform(hub, 0., rose.size / 150.)
		_rose(Vector2.ZERO)
		draw_set_transform(Vector2.ZERO)


func _rose(p: Vector2) -> void:
	# A portolan rose with split points for the eight winds and eight half winds.
	draw_circle(p, 45, Color(PAPER, .66), true, -1, true)
	for radius in [34, 40, 44]:
		draw_circle(p, radius, INDIGO if radius != 40 else VERMILION, false, 1.4, true)
	for i in 64:
		var v := Vector2.from_angle(TAU * i / 64)
		draw_line(p + v * 35, p + v * (41 if i % 4 == 0 else 38), INDIGO, 1.25, true)
	for step in [1, 2, 4]:
		for i in range(0 if step == 4 else step, 16, mini(4, step * 2)):
			var v := Vector2.from_angle(PI * i / 8)
			var tip := p + v * (53 if step == 4 else (38 if step == 2 else 30))
			var ink := VERMILION if step == 1 or i == 12 else INDIGO
			for j in [-1, 1]:
				var side: Vector2 = p + v * 11 + v.orthogonal() * j * (5.5 if step == 1 else 7)
				draw_colored_polygon(
					[p, tip, side], ink if j == 1 else (GILT if step == 2 else PAPER)
				)
				draw_polyline([p, tip, side, p], ink, 1.4, true)
			if step > 1:
				draw_circle(p + v * 21, 1.9, GILT)
	draw_circle(p, 7, INDIGO, true, -1, true)
	draw_circle(p, 5, GILT, true, -1, true)
	draw_circle(p, 2.6, VERMILION, true, -1, true)
	for i in 4:
		_label(
			p + Vector2.from_angle(i * PI / 2) * 64 + Vector2(0, 6),
			["E", "S", "W", "N"][i],
			18,
			VERMILION if i == 3 else INDIGO,
			24
		)


func _public_site(at: Vector2, title: String, kind: String, factor: float) -> void:
	var p := Vector2.ZERO
	draw_set_transform(at, 0., Vector2.ONE * factor)
	if kind == "port":
		var tint := TEAL if title == "白帆港" else RUST
		draw_circle(p, 34., Color(PAPER, .94 if title == "白帆港" else .65), true, -1., true)
		for radius in [29, 34]:
			draw_circle(p, radius, tint, false, 1.6, true)
		if title == "白帆港":
			draw_line(p + Vector2(0, -12), p + Vector2(0, 18), tint, 3.5, true)
			draw_circle(p - Vector2(0, 16), 5, tint, false, 2.5, true)
			draw_arc(p, 17, 0.14, PI - 0.14, 32, tint, 3.5, true)
			draw_line(p + Vector2(-10, -6), p + Vector2(10, -6), tint, 3.5, true)
			for side in [-1, 1]:
				draw_colored_polygon(
					[
						p + Vector2(16 * side, -4),
						p + Vector2(21 * side, 7),
						p + Vector2(10 * side, 6)
					],
					tint
				)
		else:
			_tower(p + Vector2(0, 18))
	else:
		for i in range(0, 3, 2 if factor < .6 else 1):
			draw_arc(
				p + Vector2(0, 2), 13 + i * 5, .17, 2.91, 24, TEAL, maxf(1., .9 / factor), true
			)
		match kind:
			"ruin":
				draw_line(Vector2(-21, 7), Vector2(21, 7), TEAL, 3)
				for i in 4:
					var x := -15 + i * 10
					var y := -17 if i < 2 else (0 if i == 2 else -9)
					draw_line(Vector2(x, 6), Vector2(x, y), TEAL, 5)
					draw_line(Vector2(x - 4, y), Vector2(x + 4, y), TEAL, 3)
				draw_line(Vector2(-20, -21), Vector2(0, -21), TEAL, 3)
			"beast":
				for side in [-1, 1]:
					draw_set_transform(at, 0., Vector2(side, 1) * factor)
					draw_colored_polygon(
						[
							Vector2(0, 6),
							Vector2(0, -9),
							Vector2(10, -15),
							Vector2(23, -17),
							Vector2(15, -7),
							Vector2(7, -3),
							Vector2(5, 6)
						],
						TEAL
					)
					draw_line(Vector2(6, -7), Vector2(15, -12), PAPER, 1.3, true)
			_:
				draw_colored_polygon(
					[
						Vector2(-22, -2),
						Vector2(-13, -9),
						Vector2(-2, -10),
						Vector2(13, -3),
						Vector2(22, -11),
						Vector2(21, 7),
						Vector2(13, -1),
						Vector2(-2, 6),
						Vector2(-13, 5)
					],
					TEAL
				)
				draw_circle(Vector2(-14, -4), 1.7, PAPER)
				draw_arc(Vector2(-16, -2), 8, -0.8, 0.85, 12, PAPER, 1.2, true)
	draw_set_transform(Vector2.ZERO)


func _tower(p: Vector2) -> void:
	draw_colored_polygon(
		[p + Vector2(-9, 0), p + Vector2(-5, -25), p + Vector2(5, -25), p + Vector2(9, 0)], RUST
	)
	draw_line(p + Vector2(-6, -12), p + Vector2(6, -6), PAPER, 5, true)
	draw_rect(Rect2(p + Vector2(-4, -33), Vector2(8, 8)), INK, false, 2)
	draw_colored_polygon([p + Vector2(-8, -33), p + Vector2(0, -40), p + Vector2(8, -33)], RUST)
	for y in [-25, 0]:
		draw_line(p + Vector2(-11, y), p + Vector2(11, y), INK, 2)


func _river_land() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7735
	var knots := [
		Vector2(98, 382),
		Vector2(212, 401),
		Vector2(416, 227),
		Vector2(638, 359),
		Vector2(866, 257),
		Vector2(998, 291)
	]
	var banks := [PackedVector2Array(), PackedVector2Array()]
	var leg := 0
	for x in range(98, 999, 4):
		if x > knots[leg + 1].x:
			leg += 1
		var a: Vector2 = knots[leg]
		var b: Vector2 = knots[leg + 1]
		var y := lerpf(a.y, b.y, smoothstep(a.x, b.x, x)) + 4 * sin(x * 0.073)
		var breadth := 51 + 8 * cos(x * 0.032) + 4 * sin(x * 0.071)
		breadth += maxf(0.0, (x - 925.0) * 1.02)
		for j in 2:
			var noise := rng.randf_range(-2, 2) + sin(x * 0.12 + j * 3) * 2
			banks[j].append(Vector2(x, y + (2 * j - 1) * breadth + noise))
	var river: PackedVector2Array = banks[0].duplicate()
	var south: PackedVector2Array = banks[1].duplicate()
	south.reverse()
	river.append_array(south)
	draw_colored_polygon(river, Color("549f9f89"))
	for j in 2:
		for depth in [-11, -6, 0, 4, 9]:
			var contour := PackedVector2Array()
			for p: Vector2 in banks[j]:
				contour.append(p + Vector2(0, (1 - 2 * j) * depth + rng.randf_range(-1, 1)))
			var tint := TEAL if depth == 0 else (SHADE if depth < 0 else Color("20626089"))
			draw_polyline(contour, tint, 2 if depth == 0 else 1, true)
	for i in 280:
		var k := rng.randi_range(3, 222)
		var p: Vector2 = banks[0][k].lerp(banks[1][k], rng.randf_range(0.12, 0.88))
		var v: Vector2 = (banks[0][k + 2] - banks[0][k - 2]).normalized() * rng.randf_range(2, 9)
		draw_line(p - v, p + v, Color("f6ebc277") if i % 2 else Color("16464660"), 1.2, true)
	for a: Vector2 in [Vector2(316, 313), Vector2(521, 289), Vector2(756, 310)]:
		var u := Vector2(1, 0.75 if a.x == 521 else -0.72).normalized()
		var tip := a + u * 17
		draw_line(a - u * 17, tip, TEAL, 1.8, true)
		for signum: int in [-1, 1]:
			draw_line(tip, tip - u * 10 + u.orthogonal() * signum * 5, TEAL, 1.8, true)
	_highlands(rng)
	for k in [9, 41, 64, 107, 124, 159, 174, 212]:
		for side in 2:
			var bank: Vector2 = banks[side][k]
			for blade in 11:
				var v := Vector2((blade - 5) * 1.3, 0)
				var tip := bank + v * 1.6 - Vector2(0, rng.randf_range(4, 13))
				draw_line(bank + v, tip, LEAF, 1.15, true)
				if blade % 3 == 0:
					draw_line(tip, tip - Vector2(0, 3), INK, 2, true)
	_settlements()
	# The third lesson mentions a rag tied to a post beside the shoal.
	draw_set_transform(Vector2(705, 370), -0.32)
	draw_colored_polygon(
		[
			Vector2(-26, 2),
			Vector2(-18, -4),
			Vector2(2, -7),
			Vector2(23, -3),
			Vector2(14, 3),
			Vector2(-12, 5)
		],
		Color("dec180")
	)
	for i in 15:
		draw_circle(Vector2(rng.randf_range(-16, 14), rng.randf_range(-4, 3)), 0.9, FADED)
	draw_arc(Vector2(0, 26), 37, -2.27, -0.88, 20, TEAL, 1.1, true)
	draw_set_transform(Vector2.ZERO)
	draw_line(Vector2(705, 374), Vector2(705, 343), INK, 2.5, true)
	draw_colored_polygon(
		[
			Vector2(705, 344),
			Vector2(718, 342),
			Vector2(726, 345),
			Vector2(720, 352),
			Vector2(705, 354)
		],
		RUST
	)
	_label(Vector2(704, 407), "浅滩", 16, RUST, 66, true)
	draw_set_transform(Vector2(916, 136), 0, Vector2(0.86, 0.86))
	_rose(Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)


func _highlands(rng: RandomNumberGenerator) -> void:
	# Broken hachures and pale facets make the ridges read like relief prints.
	for top: Vector2 in [
		Vector2(164, 157),
		Vector2(197, 128),
		Vector2(236, 174),
		Vector2(268, 145),
		Vector2(529, 129),
		Vector2(562, 157),
		Vector2(702, 151),
		Vector2(736, 128),
		Vector2(767, 153),
		Vector2(339, 490),
		Vector2(375, 473),
		Vector2(409, 497),
		Vector2(875, 495),
		Vector2(914, 462),
		Vector2(944, 503)
	]:
		var h := rng.randf_range(29, 51)
		var outline := PackedVector2Array()
		for j in 19:
			var x := (j - 9.0) / 9
			outline.append(top + Vector2(x * h, (absf(x) - 1) * h * 0.85 + rng.randf_range(-3, 3)))
		draw_colored_polygon([outline[0], outline[9], top], WASH)
		draw_polyline(outline, FADED, 1.65, true)
		for i in range(2, 10):
			var end := top + Vector2((i - 9) * h / 9 - 8, -rng.randf_range(1, 9))
			draw_line(outline[i], end, SHADE, 1.2, true)
		for j in 6:
			var p := top + Vector2(rng.randf_range(-h, h), rng.randf_range(1, 9))
			draw_line(p, p + Vector2(5, 0), SHADE, 1, true)
	for center in [
		Vector2(160, 230),
		Vector2(236, 205),
		Vector2(321, 140),
		Vector2(465, 127),
		Vector2(591, 199),
		Vector2(672, 186),
		Vector2(781, 177),
		Vector2(382, 401),
		Vector2(459, 436),
		Vector2(528, 480),
		Vector2(152, 504),
		Vector2(686, 488),
		Vector2(782, 444),
		Vector2(914, 432)
	]:
		for i in 16:
			var p: Vector2 = center + Vector2(rng.randf_range(-40, 40), (i - 8) * 2.6)
			_pine(p, rng.randf_range(11, 25))
	for bed in [
		Vector2(329, 409),
		Vector2(500, 389),
		Vector2(758, 382),
		Vector2(124, 272),
		Vector2(693, 447)
	]:
		for i in 10:
			var p: Vector2 = bed + Vector2(i * 5, i * 0.8)
			draw_line(p, p + Vector2(-16, 23), SHADE, 2.5, true)


func _pine(p: Vector2, h: float) -> void:
	draw_line(p + Vector2(-5, 1), p + Vector2(5, -1), SHADE, 1, true)
	draw_line(p, p - Vector2(0, h), INK, 1.3, true)
	for i in 3:
		var base := p - Vector2(0, h * (0.18 + i * 0.20))
		var w := h * (0.32 - i * 0.065)
		var top := base - Vector2(0, h * 0.44)
		draw_colored_polygon([base - Vector2(w, 0), top, base + Vector2(w, 0)], LEAF)
		draw_line(top + Vector2(0, 2), base - Vector2(w * 0.6, 1), Color("ffe1aab7"), 0.9, true)


func _house(p: Vector2, h: float) -> void:
	var roof := p - Vector2(0, h)
	draw_rect(Rect2(roof - Vector2(8, 0), Vector2(16, h)), PAPER)
	draw_rect(Rect2(roof - Vector2(8, 0), Vector2(16, h)), INK, false, 1.4)
	draw_rect(Rect2(roof - Vector2(7, 0), Vector2(5, h)), FADED)
	draw_colored_polygon(
		[roof - Vector2(11, 0), roof - Vector2(5, 8), roof + Vector2(5, -8), roof + Vector2(11, 0)],
		RUST
	)
	draw_polyline(
		[roof - Vector2(11, 0), roof - Vector2(5, 8), roof + Vector2(5, -8), roof + Vector2(11, 0)],
		INK,
		1.3,
		true
	)
	draw_rect(Rect2(p + Vector2(0, -7), Vector2(4, 7)), INK)
	if h > 14:
		draw_rect(Rect2(roof + Vector2(0, 3), Vector2(4, 4)), TEAL)


func _settlements() -> void:
	# Stilt houses at the head of the channel. A timber pier runs downstream.
	for i in 12:
		draw_line(Vector2(171 + 6 * i, 332), Vector2(174 + 6 * i, 346), INK, 2, true)
	for y in [332, 338]:
		draw_line(Vector2(163, y), Vector2(246, y - 3), INK, 2, true)
	for i in 4:
		_house(Vector2(181 + i * 17, 332 - i % 2 * 2), 14 + (i % 3) * 4)
	_pine(Vector2(168, 332), 29)
	_pine(Vector2(251, 330), 23)
	# Weeping willows and stonework on the inner bend.
	for i in 3:
		var tree := Vector2(386 + i * 30, 314)
		draw_polyline([tree, tree + Vector2(-2, -16), tree + Vector2(5, -38)], INK, 3, true)
		for j in 9:
			var top := tree + Vector2((j - 4) * 3, -42 + absf(j - 4) * 2)
			draw_line(tree - Vector2(1, 19), top, LEAF, 1.6, true)
			draw_polyline(
				[top + Vector2(4, 0), top, top + Vector2(-3, 7), top + Vector2(-4, 23 - j % 3 * 3)],
				LEAF,
				1.9,
				true
			)
	for y in 2:
		for i in 8:
			draw_rect(Rect2(360 + i * 13 + y * 5, 314 + y * 5, 13, 5), INK, false, 1.1)
	# Locks under a timber lintel.
	draw_rect(Rect2(608, 288, 60, 20), INK)
	for i in 11:
		draw_line(Vector2(611 + i * 5, 291), Vector2(611 + i * 5, 306), PAPER, 1.5)
	for x in [606, 634, 662]:
		draw_rect(Rect2(x, 270, 9, 42), INK)
		draw_rect(Rect2(x + 2, 273, 3, 35), PAPER)
		draw_colored_polygon([Vector2(x - 4, 270), Vector2(x + 4, 262), Vector2(x + 13, 270)], RUST)
	draw_line(Vector2(600, 280), Vector2(677, 280), INK, 4)
	# The seaward end of the river opens into the lighthouse town.
	for i in 5:
		_house(Vector2(826 + i * 20, 347), 14 + 5 * (i % 3))
	_tower(Vector2(865, 347))
	draw_line(Vector2(811, 350), Vector2(921, 350), INK, 2.4, true)
	for i in 4:
		var at: Vector2 = [
			Vector2(212, 284), Vector2(416, 350), Vector2(638, 249), Vector2(866, 382)
		][i]
		var title: String = ["芦灯渔村", "柳堤", "旧水闸", "白帆港"][i]
		_label(at, title, 21, INK, 130, true)
		var p: Vector2 = [
			Vector2(212, 401), Vector2(416, 227), Vector2(638, 359), Vector2(866, 257)
		][i]
		draw_circle(p, 6, PAPER)
		draw_circle(p, 6, TEAL, false, 1.7, true)
		draw_circle(p, 2.4, TEAL)


# One small island on the home sheet. The river knots and shoal keep exactly
# the same positions as in the inset; symbols and lettering stay legible.
func _estuary() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 459
	var outline := PackedVector2Array(
		[
			Vector2(364, 337),
			Vector2(343, 328),
			Vector2(347, 325),
			Vector2(334, 318),
			Vector2(353, 304),
			Vector2(351, 292),
			Vector2(367, 288),
			Vector2(373, 270),
			Vector2(389, 268),
			Vector2(400, 258),
			Vector2(412, 266),
			Vector2(431, 262),
			Vector2(443, 269),
			Vector2(462, 262),
			Vector2(468, 251),
			Vector2(482, 254),
			Vector2(499, 247),
			Vector2(503, 260),
			Vector2(521, 265),
			Vector2(518, 274),
			Vector2(540, 281),
			Vector2(532, 291),
			Vector2(548, 305),
			Vector2(544, 327),
			Vector2(532, 337),
			Vector2(540, 346),
			Vector2(520, 361),
			Vector2(517, 375),
			Vector2(501, 376),
			Vector2(479, 388),
			Vector2(460, 379),
			Vector2(449, 384),
			Vector2(435, 374),
			Vector2(421, 380),
			Vector2(410, 394),
			Vector2(400, 388),
			Vector2(384, 390),
			Vector2(378, 376),
			Vector2(367, 379),
			Vector2(362, 366),
			Vector2(347, 369),
			Vector2(350, 358),
			Vector2(339, 350),
			Vector2(364, 337)
		]
	)
	var coast := PackedVector2Array([outline[0]])
	for i in range(1, outline.size()):
		var start := outline[i - 1]
		var end := outline[i]
		var side := start.direction_to(end).orthogonal()
		for j in range(1, 5):
			coast.append(start.lerp(end, j * 0.2) + side * rng.randf_range(-1.45, 1.45))
		coast.append(end)
	# Godot scales antialias fringes with the canvas transform. At close range
	# rely on the paper's supersampling and use a finer pen for contour lines.
	var pen := 1. / sqrt(maxf(1., scale.x))
	var smooth := scale.x < 1.5
	draw_polyline(coast, Color("28606841"), 13. * pen, smooth)
	draw_polyline(coast, Color("35837a80"), 8. * pen, smooth)
	draw_polyline(coast, PAPER, 5.5 * pen, smooth)
	draw_colored_polygon(coast.slice(0, -1), Color("e0d597"))
	draw_polyline(coast, Color("788043a6"), 4. * pen, smooth)
	draw_polyline(coast, INK, 1.5 * pen, smooth)
	for i in range(2, coast.size() - 2, 2):
		var p := coast[i]
		var inside := (coast[i + 1] - coast[i - 1]).orthogonal().normalized()
		draw_line(p, p - inside * rng.randf_range(2, 5), SHADE, .9 * pen, smooth)
	# A broken stippled line around the outer edge of the coastal wash.
	for j in range(3, coast.size() - 3, 2):
		var normal := (coast[j + 3] - coast[j - 3]).orthogonal().normalized()
		var p := coast[j] + normal * pen * (10. + 2. * sin(j * .5))
		draw_circle(p, pen, Color("2c645c87"), true, -1., smooth)
		if j % 3 != 0:
			draw_circle(p + normal * 4. * pen, .8 * pen, Color("2c645c66"), true, -1., smooth)
	var knots := [
		Vector2(356, 336.25),
		Vector2(384.5, 341),
		Vector2(435.5, 297.5),
		Vector2(491, 330.5),
		Vector2(548, 305)
	]
	var north := PackedVector2Array()
	var south := PackedVector2Array()
	var leg := 0
	for x in range(355, 550, 2):
		if x > knots[leg + 1].x and leg < 3:
			leg += 1
		var a: Vector2 = knots[leg]
		var b: Vector2 = knots[leg + 1]
		var center := lerpf(a.y, b.y, smoothstep(a.x, b.x, x))
		var width := 6.5 + 1.0 * sin(x * .31) + maxf(0., x - 533.) * .52 + maxf(0., 365. - x) * .25
		north.append(Vector2(x, center - width + rng.randf_range(-.9, .9)))
		south.append(Vector2(x, center + width + rng.randf_range(-.9, .9)))
	var river := north.duplicate()
	var wash := Color("89b9aa")
	draw_polygon(
		[north[0], south[0], Vector2(345, 341), Vector2(345, 333)],
		[wash, wash, Color(wash, 0), Color(wash, 0)]
	)
	draw_polygon(
		[north[-1], south[-1], Vector2(561, 324), Vector2(561, 286)],
		[wash, wash, Color(wash, 0), Color(wash, 0)]
	)
	south.reverse()
	river.append_array(south)
	draw_colored_polygon(river, wash)
	for bank in [north, south]:
		draw_polyline(bank, Color("ddd89c"), 3.1 * pen, smooth)
		draw_polyline(bank, TEAL, 1.15 * pen, smooth)
	for i in range(4, 95, 4):
		var p := north[i].lerp(south[-i - 1], rng.randf_range(.25, .75))
		var v := north[i - 1].direction_to(north[i + 1]) * 2
		draw_line(p - v, p + v, PAPER, pen, smooth)
	_island_engraving(rng, pen, smooth)
	for i in range(1, 4):
		draw_circle(knots[i], 3.8 * pen, TEAL, true, -1, smooth)
		draw_circle(knots[i], 2.1 * pen, PAPER, true, -1, smooth)
	draw_set_transform(knots[-1], 0., Vector2.ONE * pen)
	var port := Vector2.ZERO
	draw_circle(port, 12, PAPER, true, -1, true)
	draw_circle(port, 12, TEAL, false, 1.7, true)
	draw_arc(port, 7, .14, PI - .14, 16, TEAL, 2, true)
	draw_line(port + Vector2(0, -5), port + Vector2(0, 7), TEAL, 2, true)
	draw_line(port + Vector2(-5, -2), port + Vector2(5, -2), TEAL, 2, true)
	draw_circle(port - Vector2(0, 7), 2.2, TEAL, false, 1.5, true)
	draw_set_transform(Vector2.ZERO)


func _shore_labels() -> void:
	# Follow the island at full legibility. At atlas scale, give the home
	# harbour the same treatment as the other small port symbols.
	var origin := pixel(Vector2.ZERO)
	if magnification < .8:
		return
	var labels := [
		[Vector2(285, 385), "芦灯渔村", 22],
		[Vector2(437, 331), "柳堤", 21],
		[Vector2(490, 297), "旧水闸", 20],
		[Vector2(580, 367), "白帆港", 22]
	]
	for item in labels:
		var p: Vector2 = origin + (item[0] - ORIGIN) * magnification
		var size := int(item[2]) + roundi(clampf((magnification - 1.) * 1.7, 0., 5.))
		var width: float = item[1].length() * size + 6
		if item[1] == "芦灯渔村" and magnification > 1.25:
			var village := origin + (Vector2(369, 351) - ORIGIN) * magnification
			p = village + Vector2(-30. * magnification - width * .5, 39)
			if AREA.has_point(village):
				p.x = maxf(p.x, AREA.position.x + width * .5 + 2.)
		if item[1] == "白帆港" and AREA.has_point(origin):
			p.x = clampf(origin.x + 32., AREA.position.x + width * .5, AREA.end.x - width * .5)
			p.y = minf(origin.y + 36. * magnification + 26., AREA.end.y - 9.)
			if p.y - origin.y < 15. * magnification + 24.:
				p.y = origin.y - 15. * magnification - 8.
		var box := Rect2(p - Vector2(width * .5, size + 4), Vector2(width, size + 10))
		if AREA.encloses(box):
			if item[1] == "芦灯渔村":
				var a := origin + (Vector2(369, 351) - ORIGIN) * magnification
				if AREA.has_point(a):
					draw_line(a, p + Vector2(23, -18), FADED, 1.25, true)
			var ink := TEAL if item[1] == "白帆港" else Color("374337")
			_label(p, item[1], size, ink, width, true, Color("fff4d6"))


func _island_engraving(rng: RandomNumberGenerator, pen: float, smooth: bool) -> void:
	for p: Vector2 in [
		Vector2(387, 289),
		Vector2(405, 285),
		Vector2(475, 275),
		Vector2(490, 272),
		Vector2(408, 374),
		Vector2(446, 363),
		Vector2(467, 367)
	]:
		var peak := p + Vector2(-1, -rng.randf_range(11, 17))
		draw_colored_polygon([p + Vector2(-13, 0), peak, p + Vector2(2, 1)], WASH)
		draw_polyline(
			[
				p + Vector2(-13, 0),
				peak,
				peak + Vector2(4, 7),
				peak + Vector2(7, 5),
				p + Vector2(15, 0)
			],
			INK,
			1.1 * pen,
			smooth
		)
		for i in 4:
			draw_line(
				peak + Vector2(-i, i * 1.8), p + Vector2(-3 - i * 2, 0), FADED, .8 * pen, smooth
			)
	for p: Vector2 in [
		Vector2(364, 321),
		Vector2(421, 285),
		Vector2(455, 282),
		Vector2(509, 282),
		Vector2(395, 363),
		Vector2(433, 345),
		Vector2(472, 358),
		Vector2(506, 361)
	]:
		for i in 6:
			_pine(p + Vector2(rng.randf_range(-9, 9), i * 1.6), rng.randf_range(7, 13))
	for base: Vector2 in [Vector2(383, 330), Vector2(527, 339)]:
		draw_set_transform(base, 0, Vector2(.5, .5))
		for i in 4:
			_house(Vector2((i - 1.5) * 17, -i % 2 * 4), 15 + 5 * (i % 3))
		draw_line(Vector2(-39, 3), Vector2(39, 3), INK, 3, true)
		if base.x > 500:
			_tower(Vector2(8, 1))
		draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(481, 310, 20, 10), INK)
	for i in 4:
		draw_rect(Rect2(482 + i * 5, 311, 2, 8), PAPER)
	draw_line(Vector2(478, 309), Vector2(504, 309), RUST, 2, true)
	draw_line(Vector2(507.75, 333.25), Vector2(507.75, 320), INK, 1.2, true)
	draw_colored_polygon([Vector2(508, 320), Vector2(517, 317), Vector2(508, 315)], RUST)
