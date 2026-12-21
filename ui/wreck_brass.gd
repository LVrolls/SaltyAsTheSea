extends RefCounted
## Turned brass, glass and small recovered objects. Profiles are (half-width, y).
const COPPER := ["552215", "af5230", "e89960", "ffddb0", "d7854c", "a24425", "652918", "b6683d"]
const BRASS := ["5f3116", "be7b34", "efbe6b", "ffedaf", "d49c43", "a96621", "65350d", "dd994a"]
const IVORY := ["997248", "c8ac7e", "f3e0b8", "fff4ce", "edd2a0", "dcbf8d", "ab7b49", "e4c590"]
const SILVER := ["3c5159", "93a3a2", "d7e4df", "fffde9", "b9d1d1", "688081", "32464a", "c8dacc"]
const JADE := ["04272d", "156661", "30a49c", "a1ded2", "32938b", "096363", "123842", "467b74"]
const GOLD := "efbd69"
const LIGHT := "fff2c8"
const DARK := "33180d"
var h
var _ghost := false
var _shadow := false


func _ink(code: String) -> Color:
	if _shadow:
		return Color("100a079f")
	var c := Color(code)
	if _ghost:
		return Color("081e22").lerp(Color("54837b"), c.get_luminance() * .75)
	return c


func _line(a: Vector2, b: Vector2, code: String, w := 1.5) -> void:
	h.draw_line(a, b, _ink(code), w, true)


func _disk(x: float, y: float, r: float, code: String, w := -1.) -> void:
	h.draw_circle(Vector2(x, y), r, _ink(code), w < 0, w, true)


func _arc(x: float, y: float, r: float, a: float, b: float, code: String, w := 2.) -> void:
	h.draw_arc(Vector2(x, y), r, a, b, 36, _ink(code), w, true)


func _lathe(rows: Array, palette: Array) -> void:
	var steps := [-1., -.87, -.68, -.48, -.15, .36, .81, 1.]
	if _shadow:
		steps = [-1., 1.]
	for j in range(1, rows.size()):
		var a: Vector2 = rows[j - 1]
		var b: Vector2 = rows[j]
		for k in range(1, steps.size()):
			var left: float = steps[k - 1]
			var right: float = steps[k]
			var c := _ink(palette[k - 1])
			var d := _ink(palette[k])
			h.draw_polygon(
				[
					Vector2(left * a.x, a.y),
					Vector2(right * a.x, a.y),
					Vector2(right * b.x, b.y),
					Vector2(left * b.x, b.y)
				],
				[c, d, d, c]
			)


func _band(y: float, r: float, ht := 5., met := BRASS) -> void:
	_lathe([Vector2(r, y), Vector2(r, y + ht)], met)
	_line(Vector2(-r, y), Vector2(r, y), met[2])
	_line(Vector2(-r, y + ht), Vector2(r, y + ht), met[0])


func _rivet(x: float, y: float, r := 4.) -> void:
	_disk(x + 1, y + 2, r + 1, DARK)
	_disk(x, y, r, "a3672a")
	_disk(x - .7, y - 1, r * .8, GOLD)
	_disk(x - 1, y - 2, r * .38, LIGHT)


func _port(x: float, y: float, r: float) -> void:
	for row in [
		[1.03, DARK],
		[1., "99501e"],
		[.94, GOLD],
		[.86, "b47631"],
		[.73, LIGHT],
		[.69, DARK],
		[.57, "0c2b31"]
	]:
		_disk(x, y, r * row[0], row[1])
	_arc(x, y, r * .91, -3.05, -.65, LIGHT, 2.6)
	_arc(x, y, r * .93, .2, 2.1, "7e390f", 2.3)
	_arc(x, y, r * .55, .1, 2.05, "428b85", 2.7)
	_arc(x, y, r * .47, -2.9, -1.3, "528889", 4.)
	_arc(x, y, r * .45, -2.5, -2.05, "c7e5cf", 3.5)


func helmet(canvas, p: Vector2, scale_factor := 1.) -> void:
	h = canvas
	h.draw_set_transform(p, 0., Vector2.ONE * (.94 * scale_factor))
	# Copper gorget with a two-part collar.
	_lathe(
		[Vector2(59, 26), Vector2(76, 39), Vector2(67, 58), Vector2(48, 72), Vector2(26, 78)],
		COPPER
	)
	_band(75, 31, 4.)
	for side in [-1, 1]:
		_rivet(side * 46, 59)
	_band(30, 69, 14., COPPER)
	_band(38, 71)
	_band(26, 71)
	_disk(0, -68, 11, DARK, 7.)
	_arc(0, -68, 11, -3.1, .1, GOLD, 4.)
	_disk(0, -13, 60, DARK)
	var layers := 18 if scale_factor < .6 else 37
	for j in layers:
		var t := float(j) / layers
		var a := Color("672b16").lerp(Color("d27a46"), minf(t * 1.8, 1.)).lerp(
			Color("ffd59a"), t * t
		)
		h.draw_circle(Vector2(-21 * t, -13 - 29 * t), 59 * (1. - t), a, true, -1., true)
	_arc(0, -13, 57, -2.9, -1.34, "f9c184", 2.)
	_arc(0, -13, 53, -2.27, -1.7, LIGHT, 2.7)
	_band(-69, 12, 6.)
	for s in [-1, 1]:
		h.draw_set_transform(
			p + Vector2(50 * s, -7) * scale_factor, s * .12, Vector2(.54, .94) * scale_factor
		)
		_port(0, 0, 28)
		_line(Vector2(0, -16), Vector2(0, 16), GOLD, 4.)
		_line(Vector2(-15, 0), Vector2(15, 0), GOLD, 4.)
	h.draw_set_transform(p, 0., Vector2.ONE * (.94 * scale_factor))
	for s in [-1, 1]:
		_rivet(57 * s, 28, 5.)
	_port(0, 1, 39)
	for j in 8 if scale_factor >= .6 else 0:
		var q := Vector2.from_angle((j + .5) * PI / 4) * 32
		_rivet(q.x, q.y + 1, 2.)
	for x in [-13, 0, 13]:
		var dy := sqrt(23. * 23. - x * x)
		_line(Vector2(x, 1 - dy), Vector2(x, 1 + dy), "855526", 2.8)
		_line(Vector2(x - 1, 1 - dy), Vector2(x - 1, 1 + dy), GOLD, 1.2)
	_line(Vector2(-24, 1), Vector2(24, 1), GOLD, 2.3)
	h.draw_set_transform(Vector2.ZERO)
	h = null


func _bell() -> void:
	_disk(0, -45, 10, DARK, 9.)
	_disk(0, -45, 10, GOLD, 5.)
	_rivet(0, 40, 10.)
	_lathe(
		[
			Vector2(10, -38),
			Vector2(22, -34),
			Vector2(29, -26),
			Vector2(32, -18),
			Vector2(35, 6),
			Vector2(41, 20),
			Vector2(53, 30)
		],
		BRASS
	)
	_band(-39, 15)
	_band(-24, 31, 3.)
	_band(15, 41, 3.)
	_band(29, 55, 6.)
	_line(Vector2(-51, 37), Vector2(50, 37), "8e4f18", 3.)
	for j in 8:
		var d := Vector2.from_angle(j * PI / 4)
		_line(d * 4, d * (14 if j % 2 == 0 else 9), "754119", 3.)
	_disk(0, 0, 4, LIGHT)
	for x in [-30, -17, 21, 28]:
		_line(Vector2(x, 20), Vector2(x - 3, 25), "579285", 1.7)


func _comb() -> void:
	for i in 16:
		var x: float = i * 8. - 60.
		var y := -2. if i == 11 else 42. - x * x * .003
		_line(Vector2(x, -12), Vector2(x, y), "9a6f42", 6.)
		_line(Vector2(x - 1, -12), Vector2(x - 1, y), IVORY[2], 4.)
	_lathe(
		[Vector2(14, -45), Vector2(31, -38), Vector2(54, -31), Vector2(65, -23), Vector2(65, -4)],
		IVORY
	)
	_band(-10, 65, 5., IVORY)
	for s in [-1, 1]:
		for k in 3:
			var x: float = s * (19. + k * 16.)
			_arc(x, -19, 7., -PI, 0., "865834", 2.7)
			_line(Vector2(x, -22), Vector2(x, -17), "ba6022", 3.)
	_disk(0, -28, 11, "956338")
	_disk(0, -28, 8, "327977")
	_disk(-3, -30, 3, "b8e0cf")


func _signet() -> void:
	for row in [[35., 18., DARK], [35., 14., "b88136"], [39., 4., GOLD], [30., 3., LIGHT]]:
		_disk(0, 10, row[0], row[2], row[1])
	_arc(0, 10, 36., 2., 3.2, LIGHT, 5.)
	_arc(0, 10, 34., -.25, .95, "794318", 5.)
	_lathe([Vector2(41, -33), Vector2(44, -25), Vector2(40, -8), Vector2(35, 0)], BRASS)
	_disk(0, -24, 32, DARK)
	_disk(0, -24, 30, GOLD)
	_disk(0, -24, 26, "863124")
	_disk(0, -26, 22, "b33922")
	_arc(0, -25, 22, -2.9, -1.2, "ff8656", 3.)
	_line(Vector2(0, -40), Vector2(0, -10), LIGHT, 3.)
	_line(Vector2(-10, -32), Vector2(10, -32), GOLD, 4.)
	_arc(0, -25, 14, .27, PI - .27, GOLD, 4.)
	_disk(0, -40, 3, GOLD, 2.)


func _watch() -> void:
	_disk(0, -48, 11, GOLD, 4.)
	_band(-47, 9, 11.)
	_port(0, 7, 47)
	_disk(0, 7, 38, IVORY[2])
	for i in 60:
		var u := Vector2.from_angle(i * TAU / 60)
		var q := Vector2(0, 7)
		_line(q + u * 35, q + u * (27 if i % 5 == 0 else 32), DARK, 2.8 if i % 5 == 0 else 1.1)
	_disk(0, 23, 8, "9e773b", 1.5)
	_disk(0, 23, 5, "205760")
	_disk(-2, 21, 4, IVORY[2])
	_line(Vector2(0, 7), Vector2(19, -11), "1f4e54", 3.5)
	_line(Vector2(0, 7), Vector2(-17, -2), DARK, 4.)
	_rivet(0, 7, 4.)


func _urn() -> void:
	_lathe(
		[
			Vector2(21, -51),
			Vector2(14, -35),
			Vector2(17, -26),
			Vector2(36, -15),
			Vector2(42, -4),
			Vector2(42, 11),
			Vector2(35, 29),
			Vector2(21, 45),
			Vector2(21, 51)
		],
		JADE
	)
	# A missing chip in the porcelain lip matches the potter's letter.
	_band(-53, 22, 5., IVORY)
	h.draw_colored_polygon([Vector2(6, -54), Vector2(10, -48), Vector2(16, -54)], _ink("123842"))
	_line(Vector2(10, -49), Vector2(7, -42), "0e4243")
	_line(Vector2(6, -54), Vector2(10, -48), LIGHT, 1.5)
	_band(-30, 18, 4.)
	_band(44, 24, 6.)
	_band(25, 36, 3., IVORY)
	for i in range(-3, 4):
		_arc(11 * i, -7, 6, 0., PI, IVORY[2], 2.7)
	for x in [-23, 0, 23]:
		for i in 6:
			var q := Vector2.from_angle(i * PI / 3) * 6
			_disk(q.x + x, q.y + 11, 3.6, LIGHT)
		_disk(x, 11, 4, GOLD)


func _whistle() -> void:
	_disk(0, -55, 11, SILVER[2], 4.)
	_lathe(
		[Vector2(12, -49), Vector2(17, -37), Vector2(17, 40), Vector2(10, 54), Vector2(10, 63)],
		SILVER
	)
	_band(-43, 17)
	_band(-35, 19, 4., SILVER)
	_band(37, 18, 5.)
	_band(58, 11, 4., SILVER)
	_line(Vector2(0, 14), Vector2(0, 30), DARK, 19.)
	_line(Vector2(-11, 12), Vector2(10, 12), LIGHT, 3.)
	_disk(0, -9, 8, "325057")
	_disk(0, -9, 6, GOLD, 3.)
	_disk(-2, -10, 2, LIGHT)


func relic(canvas, p: Vector2, i: int, known: bool, scale_factor := 1.) -> void:
	h = canvas
	_ghost = not known
	for pass_no in 2:
		_shadow = pass_no == 0
		h.draw_set_transform(
			p + (Vector2(3, 6) * scale_factor if _shadow else Vector2.ZERO),
			[-.18, -.17, .23, .19, -.1, .96][i],
			Vector2.ONE * scale_factor
		)
		match i:
			0:
				_bell()
			1:
				_comb()
			2:
				_signet()
			3:
				_watch()
			4:
				_urn()
			5:
				_whistle()
	h.draw_set_transform(Vector2.ZERO)
	h = null
	_ghost = false
