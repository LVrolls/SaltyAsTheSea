extends "res://game/chart_art.gd"
## One ten-stage strip from the inland pilot's folding book. This exists only
## on the paper viewport, never in the open-sea coordinate system.
const PALETTES := [
	["397764", "a7bf7b"],
	["346873", "dda261"],
	["365e68", "b09b65"],
	["345953", "8ca573"],
	["365675", "aaa8ac"],
	["27786f", "7d9f86"],
	["3c6275", "b9754d"],
	["245c71", "d9ae6a"]
]
var leaf := 0
var stop := 0
var names: Array[String] = []
var chapter := ""
var route := PackedVector2Array()
var nodes := PackedVector2Array()
var next := -1


func build(places: Array[String], step: int, heading: String) -> void:
	leaf = mini(step / 10, 7)
	stop = step - leaf * 10
	names = places
	chapter = heading
	next = stop + 1 if step < 80 else -1
	var rng := RandomNumberGenerator.new()
	rng.seed = 774 + leaf
	nodes.clear()
	route.clear()
	for i in 11:
		var x := 122. + 166. * i if i < 6 else 843. - 177. * (i - 6)
		var y := 183. if i < 6 else 393.
		nodes.append(Vector2(x, y + rng.randf_range(-35., 35.)))
	for i in 10:
		var a := nodes[i]
		var b := nodes[i + 1]
		var side := a.direction_to(b).orthogonal()
		var bend := rng.randf_range(-42., 42.) if i != 5 else 76.
		for j in 24:
			var t := j / 24.
			route.append(a.lerp(b, t) + side * sin(PI * t) * (bend + 13. * sin(t * TAU)))
	route.append(nodes[10])
	queue_redraw()


func along(leg: int, blend: float) -> Vector2:
	var t := clampf(blend, 0., 1.) * 24.
	var f := leg * 24 + floori(t)
	return route[f].lerp(route[mini(f + 1, 240)], fposmod(t, 1.))


# The engravings use a local baseline. Keep the scene between the two
# channels and behind all the measuring marks used by the pilot jobs.
func _woodcut(points: PackedVector2Array, color: Color, stroke := INK) -> void:
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, stroke, 1.75, true)


func _water(x: float, y: float, span: float) -> void:
	for i in 3:
		for j in 7:
			var p := Vector2(x + span * ((j + .5) / 7. - .5) + sin(i * 17. + j) * 8., y + i * 4.)
			draw_line(
				p - Vector2(span * .048, 0),
				p + Vector2(span * .048, 0),
				Color(TEAL, .60),
				1.4,
				true
			)


func _boat(x: float, y: float, size: float, sail: Color, stage := false) -> void:
	draw_set_transform(Vector2(x, y), 0, Vector2.ONE * size)
	_water(0, 2, 185)
	_woodcut(
		[
			Vector2(-81, -21),
			Vector2(-33, -13),
			Vector2(53, -13),
			Vector2(84, -24),
			Vector2(65, -2),
			Vector2(-58, 0)
		],
		Color("995137")
	)
	draw_line(Vector2(-61, -11), Vector2(64, -9), GILT, 3, true)
	if stage:
		_pavilion(Vector2(0, -14), RUST, true)
		for s in [-1, 1]:
			draw_line(Vector2(s * 51, -16), Vector2(s * 51, -60), INK, 2.6, true)
			draw_line(Vector2(s * 51, -56), Vector2(s * 67, -56), INK, 1.8, true)
			draw_line(Vector2(s * 63, -56), Vector2(s * 63, -31), GILT, 1.9, true)
			draw_circle(Vector2(s * 63, -43), 7, RUST, true, -1, true)
			draw_circle(Vector2(s * 63, -43), 7, INK, false, 1.7, true)
	else:
		draw_line(Vector2(6, -14), Vector2(6, -83), INK, 3, true)
		draw_line(Vector2(-66, -17), Vector2(6, -76), FADED, 1.6, true)
		draw_line(Vector2(64, -17), Vector2(6, -76), FADED, 1.6, true)
		_woodcut(
			[
				Vector2(-23, -64),
				Vector2(27, -77),
				Vector2(38, -49),
				Vector2(40, -22),
				Vector2(-23, -22)
			],
			sail
		)
		for i in 4:
			draw_line(Vector2(-23, -30 - i * 10), Vector2(40 - i * 3, -31 - i * 13), INK, 1.4, true)
		draw_line(Vector2(6, -74), Vector2(6, -20), FADED, 2., true)
		draw_colored_polygon([Vector2(6, -84), Vector2(-25, -82), Vector2(6, -75)], RUST)
		_woodcut([Vector2(-57, -16), Vector2(-50, -30), Vector2(-34, -30), Vector2(-28, -14)], GILT)
	draw_set_transform(Vector2.ZERO)


func _pavilion(p: Vector2, roof: Color, stage := false) -> void:
	var base := Rect2(p + Vector2(-38, -31), Vector2(76, 31))
	draw_rect(base, PAPER)
	draw_rect(base, INK, false, 2)
	for j in range(-2, 3):
		draw_line(p + Vector2(j * 18, 0), p + Vector2(j * 18, -33), VERMILION, 4, true)
	for j in 4:
		draw_rect(Rect2(p + Vector2(-32 + j * 18, -27), Vector2(10, 14)), TEAL)
	_woodcut(
		[
			p + Vector2(-55, -40),
			p + Vector2(-36, -41),
			p + Vector2(-23, -54),
			p + Vector2(23, -54),
			p + Vector2(36, -41),
			p + Vector2(55, -40),
			p + Vector2(41, -31),
			p + Vector2(-41, -31)
		],
		roof
	)
	for j in range(-4, 5):
		draw_line(p + Vector2(5 * j, -52), p + Vector2(8 * j, -35), Color(PAPER, .45), 1.3, true)
	draw_line(p + Vector2(-31, -55), p + Vector2(31, -55), INK, 3, true)
	if stage:
		draw_circle(p + Vector2(0, -15), 14, GILT, true, -1, true)
		draw_circle(p + Vector2(0, -15), 12, INK, false, 2, true)
		draw_circle(p + Vector2(0, -15), 5, VERMILION, true, -1, true)


func _ridge(rng: RandomNumberGenerator, p: Vector2, height: float, tea: bool) -> void:
	# Taper the rough edge to zero at both feet. Otherwise the closing
	# segment can cut back through the first or last stroke of the hill.
	var outline := PackedVector2Array()
	for i in 31:
		var t := i / 30.
		outline.append(
			p + Vector2((t - .5) * height * 3., -sin(PI * t) * (height + rng.randf_range(-2, 2)))
		)
	draw_colored_polygon(outline, Color("8d9b63") if tea else Color("a8a77f"))
	draw_polyline(outline, Color(LEAF, .8), 1.65, true)
	if tea:
		for i in 5:
			var row := outline.duplicate()
			for j in row.size():
				row[j] = p + (row[j] - p) * Vector2(1, (i + 1) / 6.)
			draw_polyline(row, LEAF, 2.8, true)
	else:
		for i in range(4, 16):
			var top := outline[i]
			draw_line(top, Vector2(top.x - 13, p.y), SHADE, 1.35, true)


func _dye(p: Vector2) -> void:
	for s in [-1, 1]:
		draw_line(p + Vector2(s * 88, 0), p + Vector2(s * 88, -67), INK, 3.5, true)
	draw_line(p + Vector2(-98, -61), p + Vector2(98, -61), INK, 3, true)
	for i in 6:
		var x := -76 + i * 26
		var tip := p + Vector2(x, -60)
		var hem := tip + Vector2(-9, 47 + sin(i * 4.) * 8.)
		_woodcut(
			[tip, tip + Vector2(20, 0), hem + Vector2(19, 0), hem],
			[INDIGO, Color("537f97"), PAPER][i % 3]
		)
		draw_line(hem + Vector2(1, -6), hem + Vector2(19, -6), GILT, 2, true)
		draw_line(tip + Vector2(6, 2), hem + Vector2(5, -4), Color(PAPER, .52), 1.8, true)


func _wheel(p: Vector2) -> void:
	_water(p.x, p.y + 4, 210)
	p.y -= 34
	for radius in [33, 39]:
		draw_circle(p, radius, INK, false, 3, true)
	for i in 14:
		var v := Vector2.from_angle(i * TAU / 14.)
		draw_line(p, p + v * 36, INK, 2, true)
		draw_line(p + v * 36, p + v * 45, VERMILION, 5, true)
	for s in [-1, 1]:
		draw_line(p, p + Vector2(s * 20, 36), INK, 6, true)
	draw_circle(p, 7, GILT, true, -1, true)
	draw_circle(p, 4, INK, true, -1, true)


func _landscape(rng: RandomNumberGenerator, wash: Color) -> void:
	for j in 130:
		var p := Vector2(rng.randf_range(50., 1035.), rng.randf_range(112., 505.))
		draw_line(p, p + Vector2(8, 1), SHADE, 1., true)
		draw_line(p + Vector2(4, 3), p + Vector2(12, 3), SHADE, .8, true)
	# Small groves and broken ridges frame the chapter's own landmark.
	var y: float = [301., 300., 291., 303., 290., 286., 303., 294.][leaf]
	var sun := Vector2([598., 492., 333., 640., 590., 711., 403., 330.][leaf], y - 36)
	draw_circle(sun, 21, Color(RUST.lerp(wash, .16), .75), true, -1, true)
	for i in 6:
		var p := Vector2(200 + i * 100, y + 12 + sin(i * 4.) * 6)
		var h := rng.randf_range(23., 46.)
		_ridge(rng, p, h, leaf == 3)
	for i in 7:
		var bird := Vector2(
			235 + i * 71 + rng.randf_range(-20., 20.), y - rng.randf_range(39., 61.)
		)
		draw_polyline(
			[
				bird + Vector2(-8, -3),
				bird + Vector2(-3, -2),
				bird + Vector2(0, 2),
				bird + Vector2(4, -3),
				bird + Vector2(9, -5)
			],
			INK,
			1.45,
			true
		)
	for i in 9:
		var p := Vector2(91 + i * 93, y + rng.randf_range(18., 36.))
		for j in 7:
			_pine(p + Vector2(j * 9., rng.randf_range(-4., 7.)), rng.randf_range(10., 29.))
	var base := Vector2(473, y + 19)
	match leaf:
		0:
			_pavilion(Vector2(282, 319), VERMILION)
			_boat(474, 321, 1.05, PAPER)
			_boat(701, 314, .70, GILT)
		1:
			_pavilion(Vector2(585, 317), TEAL)
			for i in 3:
				var p := Vector2(391 + i * 21, 325)
				draw_rect(Rect2(p - Vector2(6, 59 + i * 4), Vector2(12, 59 + i * 4)), VERMILION)
				draw_line(p - Vector2(8, 59 + i * 4), p + Vector2(8, -59 - i * 4), INK, 4, true)
				for k in 3:
					draw_arc(p + Vector2(k * 7, -69 - i * 4), 7, -PI, .7, 12, FADED, 1.6, true)
			for i in 5:
				var p := Vector2(200 + i * 4, 310 + i * 5)
				draw_line(p, p + Vector2(156, -7), INK, 6, true)
				draw_line(p, p + Vector2(156, -7), GILT, 4, true)
			for x in [234, 313]:
				draw_line(Vector2(x, 304), Vector2(x + 19, 333), INK, 3, true)
		2:
			_dye(base)
			_dye(Vector2(716, 319))
			_pavilion(Vector2(260, 304), INDIGO)
		3:
			_ridge(rng, Vector2(256, 317), 78, true)
			_ridge(rng, Vector2(413, 321), 54, true)
			_pavilion(Vector2(557, 315), TEAL)
			_ridge(rng, Vector2(700, 322), 63, true)
		4:
			_pavilion(Vector2(188, 314), INDIGO)
			_boat(433, 307, 1.27, GILT, true)
			_boat(692, 318, .67, PAPER)
		5:
			_pavilion(Vector2(213, 304), VERMILION)
			_wheel(Vector2(305, 307))
			_wheel(Vector2(615, 300))
			for i in 5:
				var p := Vector2(402 + i * 24, 303 - i % 2 * 6)
				_woodcut(
					[p + Vector2(-20, 0), p + Vector2(0, -29), p + Vector2(20, 0)], PAPER, INDIGO
				)
		6:
			_boat(296, 325, .77, INDIGO)
			_boat(478, 311, .93, Color("6492ae"))
			_boat(666, 316, .76, PAPER)
		7:
			_boat(191, 338, .77, GILT)
			_boat(451, 315, .71, PAPER)
			_boat(586, 311, 1.19, PAPER)
			draw_set_transform(Vector2(798, 297), 0, Vector2.ONE * 2.)
			_tower(Vector2.ZERO)
			draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if nodes.is_empty():
		return
	var river := Color(PALETTES[leaf][0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 1971 + leaf
	for inset in [18., 25.]:
		draw_rect(
			Rect2(inset, inset, 1096 - 2 * inset, 605 - 2 * inset),
			INDIGO if inset == 18. else VERMILION,
			false,
			1.7
		)
	for s in [-1, 1]:
		var side := Vector2(s, 0)
		var a := Vector2(548, 51) + side * (chapter.length() * 16 + 28)
		var b := Vector2(548 + s * 278, 51)
		draw_line(a, b, VERMILION, 1.6, true)
		draw_line(a + Vector2(0, 4), a.lerp(b, .82) + Vector2(0, 4), FADED, 1.2, true)
		draw_colored_polygon(
			[a - side * 8, a + Vector2(0, -4), a + side * 8, a + Vector2(0, 4)], RUST
		)
		draw_circle(b, 3, INDIGO, true, -1, true)
	_label(Vector2(548, 63), chapter, 32, INDIGO, 534)
	_label(Vector2(157, 59), "逢 五 船  ·  漕 路", 22, VERMILION, 224)
	_label(Vector2(949, 59), "第 %d 折   /   八 折" % (leaf + 1), 22, VERMILION, 220)
	_landscape(rng, Color(PALETTES[leaf][1]))
	for line in [[51., INK], [47., PAPER], [42., river], [33., river.lightened(.21)], [24., river]]:
		draw_polyline(route, line[1], line[0], true)
	for i in route.size() - 1:
		if i % 3 == 2:
			var d := route[i].direction_to(route[i + 1])
			var p := route[i] + d.orthogonal() * rng.randf_range(-15, 15)
			draw_line(p, p + d * rng.randf_range(4, 13), Color(PAPER, .54), 1., true)
	for i in 10:
		var a := route[i * 24 + 11]
		var v := a.direction_to(route[i * 24 + 13])
		var cross := v.orthogonal()
		var fg := GILT if i < stop else PAPER
		if i < stop:
			draw_polyline(route.slice(i * 24, (i + 1) * 24 + 1), GILT, 2.7, true)
		draw_colored_polygon([a + cross * 6, a + v * 16, a - cross * 6, a + v * 4], fg)
		if (leaf + i) % 3 == 0:
			for j in range(-3, 4):
				var c := a + v * j * 3
				draw_line(c - cross * 29, c + cross * 29, INK, 3.3, true)
				draw_line(
					c - cross * 27,
					c + cross * 27,
					GILT if j in [-3, 3] else Color("9d6337"),
					2.3,
					true
				)
	for i in nodes.size():
		var point := nodes[i]
		var top := i < 6
		var edge := point.y
		# Sample the bank under the text, including both neighbouring bends.
		for k in range(maxi(0, i * 24 - 9), mini(route.size(), i * 24 + 10)):
			if absf(route[k].x - point.x) < 44:
				edge = minf(edge, route[k].y) if top else maxf(edge, route[k].y)
		var caption := maxf(91., minf(point.y - 69., edge - 44.)) if top else minf(511., edge + 87.)
		if (not top and caption - edge >= 82.) or (top and edge - caption > 59. and i != stop):
			var quay := Vector2(point.x, edge - 30. if top else edge + 55.)
			if i != stop:
				draw_set_transform(quay, 0, Vector2.ONE * .82)
				for j in range(-1, 2):
					_house(Vector2(j * 16, 0), rng.randf_range(11., 15.))
			else:
				draw_set_transform(quay, 0, Vector2.ONE * .58)
				_tower(Vector2.ZERO)
			draw_set_transform(Vector2.ZERO)
		var tint := VERMILION if i <= stop else INDIGO
		draw_circle(point, 16., INK, true, -1., true)
		draw_circle(point, 14., PAPER, true, -1., true)
		draw_circle(point, 11., tint, true, -1., true)
		_label(
			point + Vector2(0, 6),
			"%d" % (leaf * 10 + i + 1) if i + leaf * 10 < 80 else "泊",
			14,
			PAPER,
			36
		)
		if i == next:
			draw_arc(point, 21., 0., TAU, 48, PAPER, 2., true)
		var at := Vector2(point.x, caption)
		_label(at, names[i + leaf * 10], 23 if i != stop else 25, tint, 165, true)
	for i in 8:
		var p := Vector2(244 + i * 87, 547)
		draw_line(p - Vector2(43, 0), p + Vector2(43, 0), INDIGO, 1.2, true)
		draw_circle(p, 14., INDIGO, true, -1., true)
		draw_circle(p, 12., VERMILION if i <= leaf else PAPER, true, -1., true)
		_label(p + Vector2(0, 6), str(i + 1), 16, PAPER if i <= leaf else INDIGO, 34)
	_label(Vector2(134, 553), "芦灯渔村", 19, INK, 135)
	_label(Vector2(965, 553), "白帆船坞", 19, INK, 135)
