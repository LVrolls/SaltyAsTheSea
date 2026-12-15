extends RefCounted
## Eight hand-coloured plates. Build in 260 x 150 coordinates and map the points
## directly so the host can keep its own drawing transform, including rotation.
const INK := Color("122d3a")
const PAPER := Color("fff2c7")
const GOLD := Color("ffc35b")
const RED := Color("c93820")
const FOAM := Color("b8efe0")
const DEEP := Color("0d3948")
var _h: CanvasItem
var _page: Transform2D
var _m: Transform2D
var _unit: float


static func scene(h: CanvasItem, key: String, rect: Rect2) -> void:
	if not rect.has_area():
		return
	var plate := new()
	plate._h = h
	plate._unit = minf(rect.size.x / 260.0, rect.size.y / 150.0)
	plate._page = Transform2D(0, rect.size / Vector2(260, 150), 0, rect.position)
	plate._place()
	plate._print(key)


func _place(x := 0.0, y := 0.0, s := 1.0, a := 0.0) -> void:
	_m = _page * Transform2D(a, Vector2(s, s), 0, Vector2(x, y))


func _points(v: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in range(0, v.size(), 2):
		p.append(_m * Vector2(v[i], v[i + 1]))
	return p


func _p(c: Color, v: Array, w := 0.0) -> void:
	var p := _points(v)
	_h.draw_colored_polygon(p, c)
	if w > 0:
		p.append(p[0])
		_h.draw_polyline(p, INK, w * _unit, true)


func _l(c: Color, w: float, v: Array) -> void:
	_h.draw_polyline(_points(v), c, w * _unit, true)


func _dot(c: Color, x: float, y: float, r: float) -> void:
	_h.draw_circle(_m * Vector2(x, y), r * _m.x.length(), c, true, -1, true)


func _wash(y1: float, y2: float, c: Color, d: Color) -> void:
	_h.draw_polygon(_points([0, y1, 260, y1, 260, y2, 0, y2]), [c, c, d, d])


# A curved gouge cut, tapered at both ends.
func _cut(c: Color, w: float, v: Array) -> void:
	var controls := _points(v)
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		var p := controls[0].bezier_interpolate(controls[1], controls[2], controls[3], t)
		var d := controls[0].bezier_derivative(controls[1], controls[2], controls[3], t)
		var side := d.orthogonal().normalized() * w * _m.x.length() * sin(PI * t) * .5
		upper.append(p + side)
		if i > 0 and i < 12:
			lower.append(p - side)
	lower.reverse()
	_h.draw_colored_polygon(upper + lower, c)


# Bezier contours for small silhouettes. Each pair after the start is a
# control point or the end of a cubic section.
func _silhouette(c: Color, points: Array, outline := 0.) -> void:
	var nodes := _points(points)
	var path := PackedVector2Array([nodes[0]])
	for i in range(0, nodes.size() - 1, 3):
		for step in range(1, 8):
			path.append(
				nodes[i].bezier_interpolate(nodes[i + 1], nodes[i + 2], nodes[i + 3], step / 7.)
			)
	if path[-1].is_equal_approx(path[0]):
		path.resize(path.size() - 1)
	_h.draw_colored_polygon(path, c)
	if outline > 0:
		path.append(path[0])
		_h.draw_polyline(path, INK, _unit * outline, true)


func _sky(top: Color, base: Color, x: float, y: float, r: float, disc := PAPER) -> void:
	_wash(0, 101, top, base)
	var ctr := Vector2(x, y)
	for i in 26:
		var tri := [x, y]
		for j in [0.0, 0.35]:
			var v := Vector2.from_angle(PI + PI * (i + j) / 26.0)
			var edge := (
				ctr
				+ (
					v
					* minf(
						(260 - x if v.x > 0 else x) / maxf(.001, absf(v.x)), y / maxf(.001, -v.y)
					)
				)
			)
			tri.append(clampf(edge.x, 0, 260))
			tri.append(clampf(edge.y, 0, 101))
		_p(Color(disc, .16), tri)
	_dot(Color(disc, .31), x, y, r + 4)
	_dot(disc, x, y, r)
	# Fine rings in the plate distinguish the solar disc from the flat wash.
	_h.draw_arc(_m * ctr, (r + 7) * _m.x.length(), PI, TAU, 36, Color(disc, .7), .95 * _unit, true)
	for i in 8:
		var a := (i * 79) % 183 + 2
		var b := (i * 19) % 51 + 30
		_l(Color(disc, .56), .85, [a, b, a + 27 + i * 5, b])


func _birds(x: float, y: float, s := 1.0, c := INK) -> void:
	_place(x, y, s, -.12)
	for b in [Vector2(0, 0), Vector2(19, -10), Vector2(37, -4)]:
		var a: float = b.x
		var d: float = b.y
		_p(
			c,
			[
				a - 10,
				d - 4,
				a - 4,
				d - 4,
				a,
				d - 1,
				a + 4,
				d - 5,
				a + 10,
				d - 6,
				a + 5,
				d - 3,
				a,
				d + 2,
				a - 5,
				d - 2
			]
		)
	_place()


func _sea(y: float, c: Color, low: Color, x: float) -> void:
	_wash(y, 150, c, low)
	_p(PAPER, [0, y, 260, y, 260, y + 1, 0, y + 1])
	for i in 38:
		var a := 4 + (i * 71) % 221
		var d := y + 3 + (i * 23) % int(145 - y)
		_l(Color(FOAM, .54), .93, [a, d, a + 5 + i % 27, d])
	if x > 0:
		for i in 16:
			var a := x + i * 7 % 17 - 9
			var d := y + 3 + i * 3
			var w := 22 - i + 6 * cos(i * 3.6)
			_p(Color(PAPER, .87), [a - w, d, a + w, d - 1, a + w * .4, d + 1, a - w * .6, d + 1.5])


# A reserved strip at the foot of each wave keeps the carved lines within the plate.
# Vary the spacing with depth and cut whitecaps only where the water turns over.
func _wave(y: float, a: float, c: Color, crest := FOAM) -> void:
	var path := []
	var tops: Array[int] = []
	for i in 66:
		var t := i * (.27 - (y - 102) * .0019) + y
		var d := y + a * (sin(t) + .33 * sin(t * 2) + .24 * cos(t * .57))
		path.append_array([i * 4, minf(146, d)])
		if i > 5 and i < 61 and d > path[-3] and path[-3] < path[-5]:
			tops.append(i - 1)
	_p(c, path + [260, 150, 0, 150])
	for i in tops:
		var x := 4 * i
		var peak: float = path[2 * i + 1]
		var start := maxi(i - 8, 1)
		var end := mini(i + 5, 64)
		var curl := path.slice(start * 2, 2 * (end + 1))
		for j in range(end - 1, start, -1):
			var height := 2.4 * (1.0 - absf(j - i) / 9)
			curl.append_array([j * 4, minf(149, path[2 * j + 1] + height)])
		_p(crest, curl)
		for j in range(maxi(i - 4, 2), i + 2):
			var level: float = path[2 * j + 1]
			if level <= 140:
				_l(Color(crest, .51), .86, [4 * j, level + 3, 4 * j - 4, level + 7])
		if peak < 137 and x < 210:
			_cut(
				Color(crest, .72),
				1.6,
				[x + 9, peak + 4, x + 27, peak + 14, x + 33, peak + 14, x + 47, peak + 11]
			)
		if peak <= 136:
			_l(Color(crest, .7), 1.1, [x + 3, peak + 5, x + 12, peak + 8, x + 19, peak + 9])
		if a >= 6 and (x + 4) % 12 != 0:
			_dot(crest, x + 3, peak - 2, 1.5)
			_dot(crest, x + 7, peak - 4, .82)


func _sloop(x: float, y: float, s: float, cloth := PAPER, pitch := 0.0) -> void:
	_place(x, y, s, pitch)
	_p(INK, [-22, -6, -16, 0, 15, 0, 23, -7, 0, -5])
	_l(INK, 1, [-1, -4, -1, -43])
	_p(cloth, [-3, -40, -4, -18, -7, -8, -20, -10, -11, -21], .7)
	_p(cloth, [1, -35, 17, -9, 2, -8, 4, -18], .7)
	_p(RED, [-1, -43, -15, -41, -2, -39])
	_p(Color("bb663b"), [-4, -27, -8, -14, -16, -11, -7, -10])
	_l(GOLD, .86, [-16, -4, 1, -3, 17, -5])
	_cut(PAPER, 1.4, [-31, 1, -7, 0, 12, 1, 24, 0])
	_place()


func _ship(pirate: bool) -> void:
	var sail := INK if pirate else PAPER
	var shade := Color("465064") if pirate else Color("d49052")
	_place(133, 115, 1, -.067 if pirate else -.024)
	_l(INK, 1.8, [-70, -25, -55, -10, 57, -9, 90, -25])
	_l(INK, 1, [-61, -18, -45, -85, 4, -105, 45, -77, 87, -25])
	_p(sail, [46, -68, 77, -25, 49, -21, 51, -45], 1)
	_p(shade, [53, -52, 75, -26, 65, -31])
	for k in 3:
		var x: int = [-44, 42, 0][k]
		var y: int = [-79, -75, -99][k]
		var w: int = [16, 15, 23][k]
		_l(INK, 2, [x, -12, x, y - 7])
		_p(
			RED,
			[
				x,
				y - 7,
				x - 14,
				y - 8,
				x - 28,
				y - 4,
				x - 18,
				y - 3,
				x - 25,
				y + 1,
				x - 9,
				y - 2,
				x,
				y - 1
			],
			.8
		)
		_l(INK, .9, [x - 16, -12, x, y + 5, x + 17, -13])
		for i in 2:
			var u := y + 6 + i * int((-y - 26) * .44)
			var d := y + 5 + int((-y - 26) * .44) if i == 0 else -23
			var r := w - 4 if i == 0 else w
			_p(
				sail,
				[
					x - r,
					u,
					x + r,
					u + 1,
					x + r + 3,
					(u + d) * .5,
					x + r + 6,
					d + 3,
					x + 3,
					d - 1,
					x - r - 4,
					d + 1,
					x - r + 3,
					(u + d) * .5
				],
				1.35
			)
			_p(
				shade,
				[
					x - r + 1,
					u + 2,
					x - r + 7,
					u + 2,
					x - r + 6,
					d - 7,
					x + 5,
					d - 2,
					x - r - 3,
					d,
					x - r + 4,
					(u + d) * .5
				]
			)
			_l(INK, 1.7, [x - r - 4, u - 1, x + r + 5, u])
			var fold := Color(PAPER, .4) if pirate else Color("a9502d8d")
			_cut(fold, 1.7, [x - r + 2, d - 5, x - 7, d - 4, x + 6, d - 8, x + r + 3, d - 1])
			_cut(
				fold,
				1.1,
				[x - r + 6, u + 2, x - r + 11, u + 7, x - r + 10, d - 6, x - r + 7, d - 3]
			)
			for j in 4:
				_l(
					Color(INK if not pirate else PAPER, .38),
					.7,
					[x + r - 3 * j, u + 4, x + r + 2 - 3 * j, u + 10 + j]
				)
	if pirate:
		_dot(PAPER, 1, -48, 11)
		_dot(INK, -3, -48, 2.9)
		_dot(INK, 5, -48, 2.9)
		_p(PAPER, [-5, -43, 7, -43, 6, -36, -4, -36])
		_p(INK, [1, -46, 3, -41, -1, -41])
		_l(PAPER, 2.5, [-13, -37, 15, -28])
		_l(PAPER, 2.5, [-13, -28, 15, -37])
		for x in [-2, 1, 4]:
			_l(INK, .85, [x, -38, x, -36])
	else:
		# The red north point matches the ship counter on the chart.
		for i in 8:
			var d := Vector2.from_angle(i * PI / 4)
			var center := Vector2(0, -44)
			var tip := center + d * (15 if i % 2 == 0 else 9)
			var root := center + d * 3
			var perp := d.orthogonal() * 3
			_h.draw_colored_polygon(
				[_m * center, _m * tip, _m * (root + perp)], RED if i == 6 else DEEP
			)
			_h.draw_colored_polygon([_m * center, _m * tip, _m * (root - perp)], GOLD)
		_dot(RED, 0, -44, 2.4)
	_l(INK, 1, [-66, -30, -58, -21, -45, -17, -29, -17, -23, -15, 22, -15, 45, -18, 75, -24])
	for i in 15:
		_l(INK, 1, [6 * i - 42, -19, 6 * i - 42, -14])
	_p(INK, [-68, -26, -41, -23, -34, -17, 32, -17, 71, -24, 54, -3, 28, 1, -38, 0, -60, -8])
	_l(GOLD, 2.4, [-63, -21, -44, -18, -34, -13, 38, -13, 64, -19])
	_l(RED, 3, [-53, -8, -26, -3, 39, -4, 56, -9])
	for i in 12:
		_dot(PAPER, -48 + 9 * i, -9, 1.4)
	_place()


func _print(key: String) -> void:
	match key:
		"pirate", "start":
			var black := key == "pirate"
			_sky(
				Color("af3430") if black else Color("3898ac"),
				Color("ffc561") if black else Color("ffe599"),
				184,
				59,
				34
			)
			_sea(92, Color("668383") if black else Color("44bdb3"), DEEP, 184)
			_birds(15, 36, .74)
			_wave(103, 4, Color("227485"))
			_ship(black)
			_cut(PAPER, 2.6, [62, 109, 85, 121, 161, 120, 188, 110])
			_cut(PAPER, 3.2, [180, 113, 192, 109, 199, 99, 205, 99])
			_dot(PAPER, 198, 101, 1.8)
			_dot(PAPER, 193, 102, 1)
			_wave(116, 6, DEEP)
			_wave(130, 5, Color("166878") if not black else Color("3c5164"))
			_wave(142, 3, INK)
		"calm":
			_sky(Color("d66843"), Color("ffcf72"), 93, 73, 27)
			_p(
				Color("995c55"),
				[0, 64, 21, 71, 45, 67, 83, 86, 160, 83, 208, 57, 222, 59, 260, 34, 260, 98, 0, 98]
			)
			_p(DEEP, [0, 74, 38, 82, 54, 89, 177, 87, 213, 72, 236, 70, 260, 56, 260, 97, 0, 97])
			for i in 11:
				var x := 194 + i * 6
				var y := 84 - i * 1.93
				_p(DEEP, [x - 4, y + 2, x, y - 7 - i % 4 * 3, x + 5, y + 2])
			_cut(Color("b1714b"), 3.8, [188, 84, 212, 81, 243, 59, 256, 61])
			_sea(88, Color("e69460"), Color("344160"), 93)
			_cut(Color("ffcc8e"), 1.8, [131, 114, 168, 112, 199, 115, 221, 115])
			_sloop(164, 111, 1.15)
			_birds(46, 34, 1.19)
			_wave(140, 3, DEEP, Color("f4bc7c"))
		"fish":
			_fishery()
		"storm":
			_storm()
		"beast":
			_beast()
		"ruin":
			_ruin()
		_:
			_port()


func _fish(x: float, y: float, s: float, angle: float, back: Color) -> void:
	_place(x, y, s, angle)
	_silhouette(
		GOLD,
		[-32, 4, -40, 1, -47, -13, -57, -14, -51, -3, -48, 10, -57, 22, -47, 20, -40, 9, -31, 9],
		1.6
	)
	_p(RED, [-19, -9, -26, -20, -10, -19, 8, -11], 1.4)
	_silhouette(
		PAPER,
		[-38, 5, -22, -6, 5, -31, 42, -1, 29, 15, 5, 18, -24, 10, -29, 9, -35, 10, -38, 9],
		1.8
	)
	_silhouette(back, [-36, 5, -17, -8, 7, -27, 40, -1, 13, -9, -15, 2, -36, 6])
	_cut(GOLD, 2.8, [-34, 7, -12, 4, -1, -2, 18, 0])
	_cut(INK, 1.7, [19, -11, 12, -5, 13, 5, 21, 10])
	_silhouette(GOLD, [10, 3, 6, 5, -3, 6, -7, 15, 0, 13, 10, 10, 10, 3], 1.1)
	_dot(GOLD, 26, -2, 4.6)
	_dot(INK, 26, -2, 2.9)
	_dot(PAPER, 27, -3, 1.15)
	_cut(INK, 1.15, [34, 3, 35, 4, 38, 3, 40, 2])
	_cut(Color(back, .66), 1.3, [-23, 8, -7, 11, 4, 8, 12, 7])
	_l(INK, .8, [-40, 4, -51, -8])
	_l(INK, .8, [-41, 8, -52, 16])
	_l(Color(INK, .6), .9, [-10, -14, -19, -17])
	for i in 6:
		_l(Color(PAPER, .82), 1, [9 - i * 5, -11 + i, 6 - i * 5, -8 + i, 9 - i * 5, -5 + i])
	_place()


func _fishery() -> void:
	_sky(Color("259697"), Color("fcdf8e"), 190, 47, 32)
	_sea(83, Color("28b7a9"), DEEP, 190)
	_wave(103, 6, Color("136274"))
	_fish(41, 73, .68, -1.03, Color("136274"))
	_fish(127, 57, 1.29, -.52, Color("047580"))
	_fish(213, 74, .81, .35, Color("bd3d22"))
	for i in 3:
		var sprays := [Vector2(30, 116), Vector2(94, 117), Vector2(190, 110)]
		_place(sprays[i].x, sprays[i].y, .7 if i == 0 else 1.)
		_p(
			FOAM,
			[
				-28,
				4,
				-34,
				-11,
				-16,
				-5,
				-21,
				-27,
				-5,
				-9,
				4,
				-23,
				3,
				-7,
				25,
				-14,
				18,
				-5,
				31,
				-5,
				14,
				6
			],
			1.2
		)
		_p(PAPER, [-28, 4, -18, 3, -14, -2, -4, 1, -2, -8, 4, -2, 13, -4, 12, 0, 23, -2, 12, 6])
		_cut(Color("188b9a"), 2, [-14, 3, -11, 4, -5, 7, 18, 5])
		_dot(PAPER, 10, -31, 2.5)
		_dot(PAPER, 15, -23, 1.6)
		_dot(PAPER, -26, -31, 1.9)
	_place()
	_cut(FOAM, 3, [136, 113, 147, 89, 152, 78, 165, 76])
	_cut(FOAM, 2, [153, 106, 158, 89, 170, 88, 179, 85])
	_dot(PAPER, 156, 82, 2)
	_dot(PAPER, 168, 82, 1.2)
	_wave(117, 6, Color("1c9195"))
	_wave(133, 8, DEEP)


func _storm() -> void:
	_wash(0, 110, Color("302b49"), Color("acbdb4"))
	# Shelf clouds recede towards the eye of the squall.
	for i in 4:
		var c := [Color("515870"), Color("39435c"), Color("293954"), Color("1c243b")][i] as Color
		var shelf := [0, 0, 260, 0]
		for x in range(260, -1, -5):
			var y := 38 - i * 9 + absf(134 - x) * .135 + 6 * sin(x * .047 + i * .72)
			shelf.append_array([x, y + 3 * cos(x * .151 + i)])
		_p(c, shelf)
	for i in 4:
		_cut(
			Color("a9dbdf70"), 1.2, [2, 20 + i * 9, 30, 35 + i * 9, 63, 21 + i * 7, 77, 19 + i * 7]
		)
		_cut(
			Color("adc6d951"),
			1.6,
			[169, 20 + i * 8, 204, 13 + i * 8, 219, 32 + i * 8, 259, 25 + i * 8]
		)
	for i in 49:
		var x := 16 + i * 53 % 242
		var y := 12 + i * 23 % 79
		var span := 7 + i % 8
		_l(Color("e4fbff73"), .98, [x, y, x - span, y + span * 1.53])
	var light := Color("fff9bc")
	_l(Color(light, .13), 12, [164, 12, 134, 42, 155, 39, 118, 78, 130, 76, 104, 108])
	_p(
		light,
		[
			159,
			0,
			124,
			50,
			145,
			45,
			107,
			85,
			122,
			81,
			88,
			123,
			141,
			70,
			128,
			71,
			167,
			31,
			142,
			37,
			176,
			0
		]
	)
	_l(light, 1.7, [135, 39, 106, 50, 101, 64, 80, 72])
	_l(light, 1.4, [137, 63, 166, 58, 181, 78, 198, 79])
	_l(light, .95, [109, 48, 97, 44, 86, 51, 80, 51])
	_l(light, 1.25, [154, 54, 184, 38, 197, 48, 215, 45])
	_l(light, .95, [179, 75, 181, 84, 190, 89])
	_sea(94, Color("a4b7ae"), DEEP, 113)
	_wave(102, 9, Color("275567"))
	_sloop(178, 116, 1.16, GOLD, .29)
	_breaker()
	_wave(117, 11, Color("123249"))
	_wave(135, 9, Color("1d5161"))
	_wave(143, 4, INK)


func _breaker() -> void:
	var blue := Color("173955")
	var pale := Color("87c8cb")
	_p(
		blue,
		[
			0,
			101,
			18,
			88,
			35,
			72,
			48,
			67,
			63,
			66,
			74,
			71,
			81,
			79,
			68,
			77,
			60,
			80,
			56,
			86,
			59,
			96,
			72,
			105,
			118,
			124,
			0,
			142
		]
	)
	_cut(Color("1a687a"), 12, [0, 106, 21, 102, 33, 60, 72, 72])
	_cut(pale, 3.5, [0, 102, 26, 90, 35, 60, 72, 72])
	_cut(pale, 2, [0, 112, 30, 99, 46, 68, 65, 75])
	_cut(pale, 1.4, [21, 111, 40, 98, 45, 80, 60, 77])
	_cut(pale, 2.2, [58, 77, 43, 85, 57, 107, 80, 111])
	for i in 7:
		_l(
			Color(pale, .71),
			.95,
			[31 + i * 3, 80 + .14 * (6 - i) * (6 - i), 23 + i * 3, 94 + .14 * (6 - i) * (6 - i)]
		)
	_p(
		FOAM,
		[
			9,
			96,
			29,
			73,
			41,
			65,
			51,
			61,
			64,
			62,
			77,
			68,
			83,
			78,
			80,
			85,
			72,
			78,
			72,
			82,
			68,
			78,
			58,
			81,
			60,
			76,
			67,
			73,
			60,
			70,
			53,
			72,
			45,
			71,
			36,
			78,
			35,
			74,
			24,
			88,
			23,
			84
		]
	)
	for i in 12:
		var x := 26 + i * 5
		var y := 63 + (x - 55) * (x - 55) * .013 + 2.7 * cos(i * 3.21)
		_dot(FOAM, x, y, 1.6 + i % 4 * .61)
		_dot(FOAM, x + 5, y - i % 7 - 5, 1.23)
	_cut(PAPER, 4, [17, 85, 47, 52, 70, 55, 80, 80])
	_cut(PAPER, 2, [31, 69, 51, 51, 80, 61, 84, 75])
	_cut(FOAM, 2, [58, 62, 72, 61, 85, 63, 93, 77])
	_dot(PAPER, 78, 83, 2)
	_dot(PAPER, 73, 89, 1.2)


func _arm(nodes: Array) -> void:
	var path := Curve2D.new()
	for i in range(0, nodes.size(), 2):
		var a := Vector2(nodes[maxi(0, i - 2)], nodes[maxi(0, i - 2) + 1])
		var b := Vector2(
			nodes[mini(nodes.size() - 2, i + 2)], nodes[mini(nodes.size() - 2, i + 2) + 1]
		)
		path.add_point(Vector2(nodes[i], nodes[i + 1]), (a - b) / 6, (b - a) / 6)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var rim := PackedVector2Array()
	var cups := PackedVector2Array()
	for i in 49:
		var t := i / 48.0
		var p := path.sample_baked_with_rotation(t * path.get_baked_length(), true)
		var side := p.y * (1.4 + 12 * pow(1 - t, 1.7))
		left.append(_m * (p.origin + side))
		right.append(_m * (p.origin - side))
		rim.append(_m * (p.origin + side * .45))
		if i % 3 == 1:
			cups.append(p.origin + side * .49)
	right.reverse()
	_h.draw_colored_polygon(left + right, Color("b53232"))
	_h.draw_colored_polygon(rim + right, Color("782337"))
	var loop := left + right
	loop.append(left[0])
	_h.draw_polyline(loop, INK, 1.6 * _unit, true)
	_h.draw_polyline(rim, Color("ed7143"), 2.5 * _unit, true)
	_h.draw_polyline(right.slice(23, 43), Color("f28645"), 1.5 * _unit, true)
	for i in cups.size():
		var p := cups[i]
		var r := 3.6 - .19 * i
		_dot(GOLD, p.x, p.y, r)
		_dot(INK, p.x, p.y, r * .52)


func _beast() -> void:
	_sky(Color("61364e"), Color("ffb365"), 129, 59, 42)
	_sea(93, Color("378189"), DEEP, -1)
	_arm([64, 115, 38, 85, 21, 76, 14, 57, 28, 47, 39, 58, 32, 64])
	_arm([186, 113, 225, 90, 243, 52, 232, 34, 219, 43, 226, 55])
	_wave(111, 7, Color("256175"))
	_arm([91, 113, 68, 79, 91, 40, 81, 16, 58, 14, 48, 29, 58, 43, 68, 38, 64, 29])
	_arm([172, 111, 197, 69, 172, 38, 186, 16, 209, 24, 201, 37, 193, 31])
	_dot(INK, 130, 95, 37)
	_dot(Color("88273a"), 130, 95, 35)
	_p(Color("c83c31"), [97, 85, 105, 70, 121, 61, 139, 62, 151, 70, 124, 69, 113, 75])
	_cut(Color("f46c46"), 3.5, [103, 78, 110, 63, 133, 56, 150, 68])
	_cut(Color("fc9754"), 2, [113, 73, 120, 68, 127, 67, 130, 68])
	for i in 5:
		_l(Color("df6448"), 1.1, [145 + i * 3, 70 + i * 2, 141 + i * 3, 79 + i])
	for x in [111, 149]:
		_dot(INK, x, 94, 11)
		_dot(GOLD, x, 94, 9)
		_p(INK, [x - 3, 94, x, 85, x + 3, 94, x, 102])
		_dot(PAPER, x + 2, 92, 1.7)
	_p(INK, [98, 78, 124, 92, 137, 92, 162, 78, 145, 94, 128, 99, 111, 93])
	_cut(Color("db5035"), 3.5, [101, 78, 111, 79, 124, 91, 130, 91])
	_cut(Color("db5035"), 3.5, [159, 78, 149, 79, 136, 91, 130, 91])
	for i in 3:
		_l(Color("49182c"), 1, [121 + i * 6, 100, 119 + i * 6, 106, 121 + i * 6, 112])
	_cut(Color("bd3435"), 3, [115, 101, 115, 112, 131, 104, 133, 110])
	_wave(112, 6, Color("178186"))
	_wave(126, 6, Color("0e485b"))
	_wave(142, 4, INK)


func _ruin() -> void:
	_sky(Color("756385"), Color("ffbf76"), 77, 65, 33)
	_birds(28, 38, 1)
	_sea(85, Color("75b0a5"), DEEP, 77)
	_p(DEEP, [34, 122, 69, 99, 111, 96, 134, 81, 187, 96, 215, 78, 260, 94, 260, 133, 76, 133])
	var stone := Color("d99559")
	for i in 3:
		var x := 89 + 54 * i
		var top := 58 if i == 0 else 38
		_place(x, 0)
		_p(stone, [-11, top, 10, top, 9, 94, 15, 99, 15, 104, -15, 104, -14, 99, -10, 94], 1.6)
		_p(PAPER, [-10, top, -4, top, -5, 94, -9, 94])
		_p(Color("7d4341"), [3, top, 9, top, 8, 93, 3, 93])
		_l(INK, 1.2, [-9, 94, 9, 94])
		_l(INK, 1.2, [0, top, 0, 93])
		_l(Color("714435"), .95, [-8, top + 5, 9, top + 5])
		_l(Color("714435"), .85, [-9, top + 24, 9, top + 24])
		for j in 4:
			_l(Color("95503a"), .7, [-6 + j * 4, top + 6, -9 + j * 4, top + 12])
		if i != 2:
			_l(INK, 1.15, [9, 71, 3, 76, 4, 81, -1, 84])
		_p(stone, [-16, top - 5, 15, top - 5, 15, top, 11, top + 5, -11, top + 5, -16, top], 1.5)
		_l(PAPER, 2, [-15, top - 3, 14, top - 3])
	_place()
	_p(stone, [119, 32, 124, 24, 139, 25, 143, 15, 171, 10, 223, 25, 218, 33], 1.7)
	_p(Color("70423e"), [152, 25, 171, 17, 199, 25])
	_l(PAPER, 2, [144, 16, 171, 11, 220, 25])
	_p(
		Color("36584c"),
		[116, 33, 138, 27, 151, 30, 162, 26, 181, 31, 155, 36, 151, 55, 147, 39, 138, 47, 135, 33]
	)
	_p(
		Color("32645c"),
		[
			47,
			119,
			68,
			105,
			98,
			98,
			119,
			111,
			148,
			94,
			169,
			97,
			186,
			105,
			221,
			82,
			260,
			68,
			260,
			133,
			74,
			127
		]
	)
	_p(Color("68824a"), [116, 33, 141, 23, 153, 28, 170, 24, 182, 30, 151, 32, 140, 29, 131, 34])
	_p(DEEP, [213, 95, 233, 69, 237, 47, 242, 69, 247, 59, 251, 73, 260, 62, 260, 119, 229, 121])
	_p(Color("869556"), [193, 102, 210, 84, 216, 87, 230, 75, 239, 81, 227, 81, 220, 90, 214, 89])
	_p(Color("9d6a4d"), [43, 121, 67, 105, 83, 101, 107, 105, 90, 107, 103, 118, 77, 116, 65, 122])
	_p(Color("db935a"), [43, 121, 67, 105, 83, 101, 71, 106, 63, 119])
	_p(Color("9d6a4d"), [119, 116, 147, 94, 159, 98, 169, 97, 187, 105, 158, 103])
	for j in 6:
		_l(Color("c7be7e"), 1, [127 + j * 5, 111 - j * 1.6, 122 + j * 5, 116 - j * 1.6])
	# A broken mast above the low-water line.
	_l(INK, 2.3, [24, 76, 41, 114])
	_l(INK, 1.4, [13, 95, 40, 81])
	_p(RED, [24, 76, 6, 85, 27, 83])
	_p(INK, [8, 101, 31, 107, 61, 104, 51, 119, 27, 117])
	_l(GOLD, 1.3, [16, 106, 28, 110, 57, 107])
	_wave(123, 4, Color("285263"))
	_wave(142, 4, INK)


func _port() -> void:
	_sky(Color("419cb8"), Color("fee7ab"), 65, 51, 31)
	_birds(38, 33, .9)
	_p(
		Color("598781"),
		[0, 84, 43, 72, 81, 80, 116, 64, 147, 68, 205, 48, 260, 55, 260, 111, 0, 111]
	)
	_p(
		Color("387070"),
		[
			0,
			88,
			28,
			85,
			34,
			82,
			54,
			90,
			89,
			79,
			115,
			74,
			127,
			81,
			152,
			59,
			185,
			73,
			222,
			60,
			260,
			47,
			260,
			100,
			0,
			99
		]
	)
	_sea(96, Color("44b5b4"), DEEP, 63)
	# Steeple and clock overlooking the stepped quays.
	_p(PAPER, [123, 84, 123, 49, 136, 49, 136, 84], 1.1)
	_p(Color("ba6142"), [132, 84, 132, 49, 136, 50, 136, 84])
	_p(RED, [120, 50, 130, 30, 139, 50], 1.25)
	_l(INK, 1, [130, 25, 130, 32])
	_dot(INK, 129, 56, 3.75)
	_dot(GOLD, 129, 56, 2.45)
	_l(INK, .9, [129, 54, 129, 56, 131, 56])
	_p(Color("fff2bd8a"), [74, 20, 184, 28, 184, 31, 74, 39])
	_p(Color("fff2bd8a"), [182, 28, 260, 21, 260, 35, 182, 31])
	for i in 10:
		var x := 88 + i * 17
		var d := 99
		var y := 83 - i * 13 % 21
		_place(x, d)
		var t := y - d
		_p(PAPER, [-10, 1, -10, t, 0, t - 8, 10, t, 10, 1], 1.15)
		_p(Color("bd7652"), [2, 0, 2, t - 5, 10, t, 10, 1])
		_p(RED, [-13, t, 0, t - 10, 13, t, 8, t, 0, t - 5, -8, t], 1.1)
		for j in [-5, 3]:
			_l(INK, 2.5, [j, t + 4, j, t + 9])
		_l(INK, 3, [0, -6, 0, 0])
	_place()
	_p(PAPER, [167, 96, 176, 39, 194, 39, 203, 96], 1.8)
	for i in 2:
		var y := 51 + i * 23
		_p(RED, [175 - i * 4, y, 195 + i * 4, y, 197 + i * 4, y + 11, 173 - i * 4, y + 11])
		_l(INK, 3, [184, y + 2, 184, y + 9])
	_p(Color("643b3377"), [188, 40, 193, 40, 202, 95, 193, 95])
	for i in 10:
		_l(Color("83503a"), .7, [192 + i * .58, 44 + i * 4, 188 + i * .58, 48 + i * 4])
	_p(INK, [169, 36, 201, 36, 197, 42, 173, 42])
	_l(INK, 1.5, [170, 36, 170, 30, 200, 30, 200, 36])
	_dot(Color("fff4a966"), 185, 29, 15)
	_p(GOLD, [176, 23, 194, 23, 194, 36, 176, 36], 2)
	_l(INK, 1.5, [185, 7, 185, 20])
	_dot(PAPER, 185, 30, 4.3)
	for x in [180, 190]:
		_l(INK, 1.1, [x, 24, x, 36])
	_p(RED, [172, 24, 180, 16, 185, 14, 191, 16, 198, 24], 1.5)
	_p(RED, [185, 6, 200, 9, 185, 12])
	_p(DEEP, [72, 104, 90, 96, 128, 97, 170, 88, 205, 92, 260, 81, 260, 115, 224, 121, 156, 107])
	_p(
		Color("627b4d"),
		[
			79,
			102,
			93,
			95,
			121,
			98,
			150,
			89,
			167,
			89,
			180,
			86,
			201,
			88,
			214,
			84,
			226,
			89,
			260,
			79,
			260,
			84,
			205,
			96,
			169,
			93,
			125,
			100
		]
	)
	_p(
		Color("915343"),
		[133, 101, 170, 94, 192, 96, 231, 90, 260, 86, 260, 112, 236, 104, 211, 105, 176, 98]
	)
	_p(Color("bf7953"), [158, 99, 170, 94, 192, 96, 183, 105, 200, 111, 169, 108])
	_p(Color("d79c5e"), [198, 102, 231, 90, 215, 99, 224, 107])
	_p(INK, [138, 102, 170, 93, 163, 106, 151, 104])
	for i in 5:
		_l(Color("ffa76f"), 1.1, [223 + 6 * i, 97, 227 + 6 * i, 93])
	_cut(FOAM, 2, [145, 112, 195, 109, 203, 124, 256, 119])
	_sloop(51, 114, 1.05)
	_sloop(109, 128, .74, GOLD)
	_wave(134, 4, Color("175969"))
	_wave(145, 2, INK)
