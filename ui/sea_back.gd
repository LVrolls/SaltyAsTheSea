extends RefCounted
## Two reversible engraved plates. Keep the axes independent for edge-on flips.
const GOLD := Color("eab359")
const LIT := Color("ffedaf")
const BRONZE := Color("b57033")
const DARK := Color("432017")
const O := Vector2.ZERO


static func draw(h: CanvasItem, r: Rect2, opportunity: bool) -> void:
	var ink := Color("551521") if opportunity else Color("072334")
	var wash := Color("ae3623") if opportunity else Color("0c595b")
	var s := r.size / Vector2(356, 458)
	var c := r.get_center()
	h.draw_set_transform(c, 0, s)
	if r.has_area():
		_stock(h, 0, DARK, DARK)
		_stock(h, 2, LIT, Color("c87d30"))
		_stock(h, 5, DARK, DARK)
		_stock(h, 7, Color("fff0c0"), Color("ecc47c"))
		_stock(h, 12, ink, ink)
		_stock(h, 15, GOLD, BRONZE)
		_stock(h, 17, ink, ink)
		_stock(h, 23, GOLD, GOLD)
		_stock(h, 24.5, wash, ink)
		# A fine crossed lozenge screen under the relief work.
		var screen := PackedVector2Array()
		for i in range(-16, 17):
			for slope in [-1, 1]:
				var a := maxi(-150, 20 * i - 198)
				var b := mini(150, 20 * i + 198)
				screen.append(Vector2(a, (a - 20 * i) * slope))
				screen.append(Vector2(b, (b - 20 * i) * slope))
		h.draw_multiline(screen, Color("ffdc8730"), 1, true)
		for y in [-1, 1]:
			for x in [-1, 1]:
				h.draw_set_transform(c, 0, s * Vector2(x, y))
				_quarter(h, ink)
			h.draw_set_transform(c, 0, s * Vector2(1, y))
			_crest(h, ink, opportunity)
		# Keep the shorter hand card's medallion round. A flip only
		# compresses the horizontal axis, so never widen a turning plate.
		var ratio := clampf(s.x / s.y, 1., 1.2)
		h.draw_set_transform(c, 0, s * Vector2(1. / sqrt(ratio), sqrt(ratio)))
		_dial(h, ink, wash, opportunity)
	h.draw_set_transform(O)


static func _stock(h: CanvasItem, inset: float, top: Color, bottom: Color) -> void:
	var extent := Vector2(178, 229) - Vector2.ONE * inset
	var radius := maxf(5, 18 - inset)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for corner in 4:
		var center := (
			(extent - Vector2.ONE * radius) * Vector2.from_angle((corner + .5) * PI / 2).sign()
		)
		for i in 7:
			var p := center + Vector2.from_angle((corner + i / 6.) * PI / 2) * radius
			points.append(p)
			colors.append(top.lerp(bottom, .5 + p.y / 458.))
	h.draw_polygon(points, colors)


static func _lozenge(h: CanvasItem, p: Vector2, width: float, height: float, color: Color) -> void:
	var x := Vector2(width, 0)
	var y := Vector2(0, height)
	h.draw_colored_polygon([p - y, p + x, p + y, p - x], color)


# Join cubic sections at every third point, retaining a continuous gilt thread.
static func _curl(h: CanvasItem, knots: PackedVector2Array, width: float, color: Color) -> void:
	var path := PackedVector2Array([knots[0]])
	for i in range(0, knots.size() - 1, 3):
		for step in range(1, 13):
			path.append(
				knots[i].bezier_interpolate(knots[i + 1], knots[i + 2], knots[i + 3], step / 12.)
			)
	if width > 3:
		h.draw_polyline(path, DARK, width + 2, true)
		h.draw_polyline(path, BRONZE, width, true)
		h.draw_polyline(path, GOLD, width * .72, true)
		h.draw_polyline(path, LIT, width * .23, true)
	else:
		h.draw_polyline(path, color, width, true)


static func _quarter(h: CanvasItem, ink: Color) -> void:
	# Rope edging and turned corner.
	var stitches := PackedVector2Array()
	for i in 25:
		stitches.append(Vector2(158, 7 * i))
		stitches.append(Vector2(161, 7 * i + 4))
	for i in 18:
		stitches.append(Vector2(7 * i, 209))
		stitches.append(Vector2(7 * i + 4, 212))
	h.draw_multiline(stitches, GOLD, 1.65, true)
	h.draw_polyline(
		[Vector2(120, 211), Vector2(140, 211), Vector2(160, 191), Vector2(160, 171)], LIT, 2, true
	)
	_lozenge(h, Vector2(146, 197), 13, 13, GOLD)
	_lozenge(h, Vector2(146, 197), 10, 10, ink)
	_lozenge(h, Vector2(146, 197), 5, 7, LIT)
	# A pair of opposing breakers growing out of the same stem.
	_curl(
		h,
		[
			Vector2(22, 106),
			Vector2(72, 108),
			Vector2(80, 173),
			Vector2(116, 173),
			Vector2(149, 173),
			Vector2(149, 132),
			Vector2(124, 130),
			Vector2(100, 128),
			Vector2(102, 159),
			Vector2(119, 153)
		],
		7,
		GOLD
	)
	h.draw_circle(Vector2(120, 151), 5, LIT, true, -1, true)
	_curl(
		h,
		[
			Vector2(67, 123),
			Vector2(111, 163),
			Vector2(144, 73),
			Vector2(110, 54),
			Vector2(94, 47),
			Vector2(91, 60),
			Vector2(102, 74)
		],
		5,
		GOLD
	)
	h.draw_circle(Vector2(104, 73), 4.5, LIT, true, -1, true)
	_curl(
		h,
		[
			Vector2(112, 122),
			Vector2(134, 112),
			Vector2(144, 90),
			Vector2(141, 50),
			Vector2(134, 68),
			Vector2(131, 69),
			Vector2(133, 85)
		],
		2.3,
		GOLD
	)
	_curl(
		h,
		[
			Vector2(103, 158),
			Vector2(76, 129),
			Vector2(99, 164),
			Vector2(80, 185),
			Vector2(73, 192),
			Vector2(63, 184),
			Vector2(70, 179)
		],
		2.5,
		LIT
	)
	_curl(h, [Vector2(140, 160), Vector2(136, 188), Vector2(97, 196), Vector2(93, 174)], 2, GOLD)
	_curl(h, [Vector2(137, 175), Vector2(124, 195), Vector2(98, 201), Vector2(82, 193)], 1.5, GOLD)
	_curl(h, [Vector2(139, 123), Vector2(145, 110), Vector2(145, 103), Vector2(144, 94)], 2, LIT)
	h.draw_circle(Vector2(139, 123), 3, GOLD, true, -1, true)
	_lozenge(h, Vector2(139, 22), 9, 18, GOLD)
	_lozenge(h, Vector2(139, 22), 5, 12, ink)
	_lozenge(h, Vector2(139, 22), 2, 6, LIT)
	_lozenge(h, Vector2(120, 36), 4, 7, LIT)
	# Split tails on the folded banner behind the crest.
	var ribbon := PackedVector2Array(
		[
			Vector2(9, 140),
			Vector2(55, 131),
			Vector2(80, 155),
			Vector2(61, 155),
			Vector2(64, 171),
			Vector2(37, 156),
			Vector2(16, 164),
			Vector2(9, 140)
		]
	)
	h.draw_colored_polygon(ribbon.slice(0, 7), ink)
	h.draw_polyline(ribbon, GOLD, 2.5, true)
	h.draw_colored_polygon([Vector2(38, 155), Vector2(54, 134), Vector2(53, 161)], BRONZE)
	_curl(
		h,
		[
			Vector2(10, 165),
			Vector2(47, 158),
			Vector2(56, 176),
			Vector2(47, 190),
			Vector2(39, 199),
			Vector2(26, 195),
			Vector2(30, 185)
		],
		4,
		GOLD
	)
	_lozenge(h, Vector2(65, 194), 4, 6, GOLD)


static func _crest(h: CanvasItem, ink: Color, opportunity: bool) -> void:
	var p := Vector2(0, 161)
	_lozenge(h, p, 58, 45, GOLD)
	_lozenge(h, p, 53, 42, ink)
	h.draw_circle(p, 32, ink, true, -1, true)
	h.draw_arc(p, 32, 0, TAU, 48, GOLD, 3, true)
	h.draw_arc(p, 27, 0, TAU, 48, LIT, 1.3, true)
	for x in [-41, 41]:
		_lozenge(h, Vector2(x, 161), 5, 7, LIT)
	if opportunity:
		h.draw_circle(p, 18, LIT, true, -1, true)
		h.draw_circle(p + Vector2(7, -5), 15, ink, true, -1, true)
		_lozenge(h, p + Vector2(6, -3), 6, 10, GOLD)
	else:
		h.draw_line(p + Vector2(0, -18), p + Vector2(0, 8), LIT, 4, true)
		h.draw_line(p + Vector2(-12, 4), p + Vector2(12, 4), LIT, 3, true)
		h.draw_arc(p + Vector2(0, 14), 5, 0, TAU, 20, LIT, 3, true)
		_curl(
			h,
			[
				p + Vector2(-17, -4),
				p + Vector2(-12, -21),
				p + Vector2(12, -21),
				p + Vector2(17, -4)
			],
			3,
			LIT
		)
		for d in [-1, 1]:
			h.draw_colored_polygon(
				[p + Vector2(12 * d, -6), p + Vector2(19 * d, 0), p + Vector2(21 * d, -11)], LIT
			)


static func _dial(h: CanvasItem, ink: Color, wash: Color, opportunity: bool) -> void:
	h.draw_circle(O, 120, ink, true, -1, true)
	h.draw_arc(O, 118, 0, TAU, 128, GOLD, 4, true)
	h.draw_arc(O, 112, 0, TAU, 128, LIT, 1.4, true)
	var ticks := PackedVector2Array()
	for i in 96:
		var d := Vector2.from_angle(i * TAU / 96)
		if i % 4 == 0:
			h.draw_circle(d * 105, 3.6, GOLD, true, -1, true)
		else:
			ticks.append(d * 101)
			ticks.append(d * 109)
	h.draw_multiline(ticks, GOLD, 1.5, true)
	h.draw_circle(O, 98, wash, true, -1, true)
	h.draw_arc(O, 98, 0, TAU, 128, GOLD, 2, true)
	for i in 32:
		var d := Vector2.from_angle(i * TAU / 32)
		var t := d.orthogonal()
		var tip := d * (93 if i % 2 == 0 else 85)
		h.draw_colored_polygon([O, tip, d * 58 + t * 5], GOLD if opportunity else ink)
		h.draw_colored_polygon([O, tip, d * 58 - t * 5], BRONZE if opportunity else Color("2e8480"))
		h.draw_line(d * 62, tip, LIT if opportunity else Color("d1f7c3bc"), 1.25, true)
		if i % 2 == 1:
			h.draw_circle(d * 91, 1.9, GOLD, true, -1, true)
	if opportunity:
		_shell(h, ink)
	else:
		_rose(h, ink)


static func _rose(h: CanvasItem, ink: Color) -> void:
	h.draw_circle(O, 67, ink, true, -1, true)
	h.draw_arc(O, 67, 0, TAU, 80, GOLD, 3, true)
	h.draw_arc(O, 61, 0, TAU, 80, GOLD, 1.5, true)
	for j in [1, 2, 0]:
		for i in range(j, 16, 2 if j == 1 else 4):
			var d := Vector2.from_angle(i * TAU / 16)
			var t := d.orthogonal()
			var tip := d * (94 if j == 0 else (77 if j == 2 else 54))
			var a := d * 20 + t * (17 if j == 0 else 10)
			var b := d * 20 - t * (17 if j == 0 else 10)
			h.draw_colored_polygon([O, a, tip], LIT if j == 0 else GOLD)
			h.draw_colored_polygon([O, b, tip], Color("b13a22") if j == 0 else BRONZE)
			h.draw_polyline([O, a, tip, b, O], ink, 2, true)
			h.draw_line(d * 25, tip, GOLD if j == 0 else BRONZE, 1.2, true)
	h.draw_circle(O, 24, ink, true, -1, true)
	h.draw_arc(O, 21, 0, TAU, 32, GOLD, 3, true)
	h.draw_circle(O, 13, Color("aa3925"), true, -1, true)
	_lozenge(h, O, 8, 15, LIT)
	_lozenge(h, O, 15, 7, LIT)


static func _shell(h: CanvasItem, ink: Color) -> void:
	h.draw_circle(O, 65, ink, true, -1, true)
	h.draw_arc(O, 65, 0, TAU, 80, LIT, 2, true)
	var foot := Vector2(0, 32)
	for side in [-1, 1]:
		_lozenge(h, Vector2(side * 25, 32), 12, 10, GOLD)
		_lozenge(h, Vector2(side * 25, 32), 7, 5, BRONZE)
		_lozenge(h, Vector2(side * 40, 23), 4, 7, LIT)
		h.draw_circle(Vector2(side * 46, 15), 1.7, LIT, true, -1, true)
	# Neighbouring ribs share a seam so the flutes form a closed scallop.
	for i in range(-4, 5):
		var d := Vector2.from_angle(i * .265 - PI * .5)
		var a := foot + d.rotated(-.1325) * (78 - 1.45 * (i - .5) * (i - .5))
		var b := foot + d.rotated(.1325) * (78 - 1.45 * (i + .5) * (i + .5))
		var ridge := (a + b) * .5 + d * 9
		var rib := PackedVector2Array([foot])
		for j in 13:
			rib.append(a.bezier_interpolate(a + d * 12, b + d * 12, b, j / 12.))
		h.draw_colored_polygon(rib, GOLD)
		h.draw_colored_polygon([foot, ridge, b], BRONZE)
		h.draw_line(foot, ridge.lerp(a, .35), LIT, 2, true)
		h.draw_polyline(rib, ink, 1.7, true)
		h.draw_line(foot, b, ink, 1.7, true)
	h.draw_circle(foot, 16, ink, true, -1, true)
	h.draw_circle(foot, 13, BRONZE, true, -1, true)
	h.draw_circle(foot + Vector2(-1, -2), 11, LIT, true, -1, true)
	h.draw_circle(foot + Vector2(-4, -5), 5, Color.WHITE, true, -1, true)
