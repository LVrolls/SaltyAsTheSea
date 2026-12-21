extends RefCounted
## A diver's log kept inside the lid of a hinged salvage case.
const Brass = preload("res://ui/wreck_brass.gd")
const Seal = preload("res://ui/pilot_stamp.gd")
const WOOD = preload("res://art/walnut.png")
const INK := Color("14333a")
const TEAL := Color("15565a")
const RED := Color("973c22")
const PALE := Color("fff0c8")
const GOLD := Color("e8b766")
const RIM := Color("976438")
const LINE := Color("95683b93")
const DARK := Color("201009")
const VELVET := Color("0c292c")
const PAGE := Rect2(78, 72, 691, 850)
const TRAY := Rect2(826, 67, 699, 864)
var _paper: Texture2D


func _shade(h, r: Rect2, a: Color, b: Color, side := false) -> void:
	var p := r.position
	var q := r.end
	h.draw_polygon(
		[p, Vector2(q.x, p.y), q, Vector2(p.x, q.y)], [a, b, b, a] if side else [a, a, b, b]
	)


func _bolt(h, x: float, y: float) -> void:
	var p := Vector2(x, y)
	h.draw_circle(p + Vector2(1, 2), 7., DARK)
	h.draw_circle(p, 6., RIM)
	h.draw_circle(p - Vector2(1, 1), 5., GOLD)
	h.draw_arc(p, 5., -2.9, -.7, 10, PALE, 1.6, true)
	h.draw_line(p - Vector2(3, -3), p + Vector2(3, -3), DARK, 1.7, true)


func _case(h) -> void:
	h.draw_rect(Rect2(0, 0, 1600, 1000), Color("100806ce"))
	for x in [36, 807]:
		var r := Rect2(x, 30, 757, 931)
		h._box(Rect2(r.position + Vector2(4, 11), r.size), DARK, RIM, 17, 2)
		h._box(r, DARK, GOLD, 16, 2)
		h.draw_texture_rect(WOOD, r.grow(-6), false)
		h._box(r.grow(-11), Color("2910074d"), RIM, 9, 2)
		h._box(r.grow(-18), Color("2b130be1"), GOLD, 7, 1)
		h.draw_texture_rect(WOOD, r.grow(-22), false, Color("bd9c81"))
		for sx in [x + 22, x + 735]:
			for sy in [52, 939]:
				h._diamond(Vector2(sx, sy), 18, RIM)
				h._diamond(Vector2(sx, sy), 14, GOLD)
				_bolt(h, sx, sy)
	for y in [150, 457, 768]:
		h._box(Rect2(755, y, 90, 71), DARK, RIM, 3)
		for dy in [1, 20, 39, 58]:
			_shade(h, Rect2(756, y + dy, 88, 12), GOLD, RIM)
		for x in [768, 832]:
			for dy in [12, 55]:
				_bolt(h, x, y + dy)
		for dy in [-5, 23, 51]:
			_shade(h, Rect2(788, y + dy, 9, 26), RIM, PALE, true)
			_shade(h, Rect2(797, y + dy, 15, 26), GOLD, Color("693210"), true)
	h._box(TRAY, VELVET, GOLD, 7, 3)
	h._box(TRAY.grow(-9), Color.TRANSPARENT, Color("91693c"), 3)
	_shade(h, TRAY.grow(-12), Color("34605a5c"), Color("030f13a4"))
	h.draw_texture_rect(WOOD, TRAY.grow(-12), false, Color("47666320"))


func _sheet(h) -> void:
	if _paper == null:
		var noise := FastNoiseLite.new()
		noise.seed = 725
		noise.frequency = .39
		_paper = ImageTexture.create_from_image(noise.get_image(288, 288))
	for j in [3, 2, 1]:
		var offset := Vector2(2 * j, 3 * j)
		h.draw_rect(Rect2(PAGE.position + offset, PAGE.size), Color("c7a065"))
		h.draw_rect(Rect2(PAGE.position + offset, PAGE.size), Color("6e4823"), false, 1.5)
	_shade(h, PAGE, Color("ffedc5"), Color("e5c58e"))
	h.draw_texture_rect(WOOD, PAGE, false, Color("fcd39215"))
	_shade(h, Rect2(78, 72, 29, 850), Color("9343176b"), Color("93511200"), true)
	_shade(h, Rect2(678, 72, 91, 850), Color("80431900"), Color("71371370"), true)
	h.draw_rect(PAGE.grow(-18), LINE, false, 1.5)
	h.draw_rect(PAGE.grow(-22), LINE, false, 1.)
	for x in [98, 749]:
		for y in [92, 902]:
			h._diamond(Vector2(x, y), 6, RIM)


func _sail(h, x: float, y: float, w: float, ht: float, col: Color) -> void:
	# A bellied square sail, with the inner seams following the wind.
	var canvas := PackedVector2Array()
	for side in [1., -1.]:
		for j in 11:
			var t: float = (j if side > 0 else 10 - j) / 10.
			canvas.append(
				Vector2(x + side * w * (.38 + .12 * t) + sin(PI * t) * 8., y + ht * t + side * 2)
			)
	h.draw_colored_polygon(canvas, col)
	canvas.append(canvas[0])
	h.draw_polyline(canvas, INK, 1.6, true)
	for k in 6:
		var t := k / 6.
		var a := Vector2(x + w * (t - .5) * .76, y + 1)
		h.draw_polyline(
			[a, a + Vector2(7, ht * .45), Vector2(x + w * (t - .5), y + ht - 1)],
			Color("43352075"),
			1.,
			true
		)


func _brig(h, i: int, tint: Color) -> void:
	var white := Color("f8dfa9")
	# Bowsprit, stays, jib, two or three fully rigged masts.
	h.draw_line(Vector2(90, 4), Vector2(156, -36), INK, 3., true)
	h.draw_line(Vector2(149, -31), Vector2(37, -124), INK, 1.3, true)
	for j in 2:
		var p := Vector2(132 - j * 34, -26)
		var triangle := PackedVector2Array(
			[p, p + Vector2(-66, -60 + j * 16), p + Vector2(-32, 10)]
		)
		h.draw_colored_polygon(triangle, white)
		h.draw_polyline(triangle, INK, 1.5, true)
	for m in 2 if i % 2 == 0 else 3:
		var x: float = [40., -30., -86.][m]
		var height: float = [125., 147., 104.][m] - float(i % 3) * 4
		var peak := Vector2(x, -height)
		for dx in [-39, 35]:
			h.draw_line(peak, Vector2(x + dx, 0), INK, 1.2, true)
		h.draw_line(Vector2(x, 0), peak, INK, 4., true)
		h.draw_colored_polygon(
			[
				peak,
				peak + Vector2(-41, -3),
				peak + Vector2(-33, 3),
				peak + Vector2(-40, 8),
				peak + Vector2(0, 10)
			],
			tint
		)
		var y: float = -height + 16.
		for j in 3 if m < 2 else 2:
			var ht: float = (height - 39.) / (3. if m < 2 else 2.)
			var w: float = 36. + j * 12. if m < 2 else 40.
			h.draw_line(Vector2(x - w * .55, y - 3), Vector2(x + w * .55, y + 1), INK, 3., true)
			_sail(h, x, y, w, ht - 4, white if (j + m + i) % 5 != 0 else tint.lightened(.18))
			y += ht
		for a in range(-3, 4):
			h.draw_line(Vector2(x, -37), Vector2(x + a * 6, 5), INK, 1., true)
	if i % 2 == 0:
		var tri := PackedVector2Array(
			[Vector2(-64, -98), Vector2(-113, -42), Vector2(-71, -30), Vector2(-64, -98)]
		)
		h.draw_colored_polygon(tri, white)
		h.draw_polyline(tri, INK, 2., true)


func _cut(h, points: PackedVector2Array, col: Color) -> void:
	h.draw_colored_polygon(points, col)
	points.append(points[0])
	h.draw_polyline(points, INK, 1.6, true)


func _lantern(h, p: Vector2) -> void:
	for j in 5:
		h.draw_circle(p, 26. - j * 4.5, Color("ffc86b1e"), true, -1., true)
	h.draw_rect(Rect2(p - Vector2(6, 9), Vector2(12, 18)), INK)
	h.draw_rect(Rect2(p - Vector2(4, 6), Vector2(8, 12)), GOLD)
	h.draw_rect(Rect2(p - Vector2(2, 5), Vector2(4, 10)), PALE)


func _cutter(h, pirate: bool) -> void:
	var x := 11.
	var peak := Vector2(x, -145)
	var sail := Color("7b3525") if pirate else Color("edd39a")
	h.draw_line(Vector2(x, -2), peak, INK, 4., true)
	h.draw_line(Vector2(86, 1), Vector2(158, -29), INK, 3., true)
	h.draw_line(peak, Vector2(150, -26), INK, 1.7, true)
	h.draw_line(peak, Vector2(-119, -17), INK, 1.7, true)
	_cut(
		h,
		[
			peak,
			peak + Vector2(-14, -1),
			peak + Vector2(-41, 5),
			peak + Vector2(-45, 14),
			peak + Vector2(-13, 10),
			peak + Vector2(0, 12)
		],
		INK if pirate else RED
	)
	_cut(
		h,
		[
			Vector2(7, -96),
			Vector2(-50, -109),
			Vector2(-78, -78),
			Vector2(-100, -22),
			Vector2(7, -16)
		],
		sail
	)
	_cut(h, [Vector2(6, -129), Vector2(-44, -111), Vector2(6, -102)], PALE)
	h.draw_line(Vector2(11, -96), Vector2(-57, -112), INK, 3., true)
	h.draw_line(Vector2(13, -16), Vector2(-109, -22), INK, 3., true)
	for j in 8:
		h.draw_polyline(
			[
				Vector2(3 - j * 7, -96 - j * 1.5),
				Vector2(-5 - j * 10, -58 - j * 3),
				Vector2(-5 - j * 13.2, -18 - j * .65)
			],
			Color("38271678"),
			1.,
			true
		)
	for j in 2:
		var v := Vector2(20 + j * 30, -124 + j * 29)
		_cut(h, [v, v + Vector2(88, 93 - 21 * j), v + Vector2(28, 98 - 25 * j)], PALE)
	h.draw_line(Vector2(132, -25), Vector2(18, -10), INK, 1., true)
	if pirate:
		# The privateer's pennant carries the same anchor device as the ring.
		var p := Vector2(-33, -56)
		h.draw_circle(p, 22., Color("512b20"), true, -1., true)
		h.draw_arc(p, 21., 0, TAU, 48, GOLD, 1.5, true)
		h.draw_line(p - Vector2(0, 12), p + Vector2(0, 14), GOLD, 3., true)
		h.draw_line(p - Vector2(10, 5), p + Vector2(10, -5), GOLD, 3., true)
		h.draw_arc(p, 13., .3, PI - .3, 20, GOLD, 3., true)
		h.draw_circle(p - Vector2(0, 13), 3., GOLD, false, 2., true)
	else:
		h.draw_line(Vector2(-112, -23), Vector2(-112, -72), INK, 3., true)
		_lantern(h, Vector2(-112, -70))


func _junk(h) -> void:
	# Stiff battens fan out from the luff.
	for j in 3:
		var x: float = [-78., -15., 66.][j]
		var ht: float = [83., 137., 101.][j]
		var w: float = [54., 84., 61.][j]
		var peak := Vector2(x, -ht - 18.)
		h.draw_line(Vector2(x, 0), peak, INK, 4., true)
		h.draw_colored_polygon(
			[
				peak,
				peak - Vector2(30, 2),
				peak + Vector2(-19, 5),
				peak + Vector2(-28, 11),
				peak + Vector2(0, 8)
			],
			RED
		)
		var last_a := Vector2.ZERO
		var last_b := Vector2.ZERO
		for k in 8:
			var t := k / 7.
			var a := peak + Vector2(w * (.04 + .65 * t), 13. + ht * t)
			var b := peak + Vector2(w * (-.4 - .16 * sin(t * PI) + .1 * t), 19. + ht * t * .8)
			if k > 0:
				var dye := TEAL if j != 1 else RED
				_cut(h, [last_a, last_b, b, a], dye.lightened(.19 + t * .20))
				h.draw_line(last_a - Vector2(3, 0), last_b - Vector2(5, 0), INK, 2., true)
			last_a = a
			last_b = b
		h.draw_line(peak + Vector2(-10, 20), Vector2(x + 22, -20), Color("ffeccc85"), 1.5, true)
		h.draw_line(last_a, Vector2(x + 25, 0), INK, 1.3, true)


func _ferry(h) -> void:
	# A shallow estuary ferry. Passengers line up under the awning.
	h.draw_line(Vector2(55, 0), Vector2(55, -139), INK, 4., true)
	h.draw_line(Vector2(-93, -4), Vector2(55, -135), INK, 1.3, true)
	h.draw_line(Vector2(120, -5), Vector2(55, -135), INK, 1.3, true)
	_cut(h, [Vector2(58, -120), Vector2(85, -64), Vector2(113, -19), Vector2(59, -24)], PALE)
	_cut(h, [Vector2(50, -113), Vector2(-45, -58), Vector2(51, -56)], PALE)
	h.draw_colored_polygon([Vector2(55, -140), Vector2(20, -130), Vector2(55, -130)], RED)
	h.draw_rect(Rect2(-90, -46, 128, 43), Color("884a30"))
	for j in 7:
		var x: float = -87. + j * 18.
		h.draw_rect(Rect2(x, -44, 14, 23), Color("ffda87"))
		h.draw_circle(Vector2(x + 7, -33), 4., INK)
		h.draw_circle(Vector2(x + 7, -25), 7., INK)
		h.draw_line(Vector2(x - 2, -52), Vector2(x - 2, -11), INK, 3., true)
	_cut(h, [Vector2(-106, -42), Vector2(-84, -58), Vector2(29, -58), Vector2(47, -42)], INK)
	h.draw_line(Vector2(-103, -44), Vector2(46, -44), GOLD, 2., true)
	for j in 5:
		var x: float = -78. + j * 23.
		h.draw_line(Vector2(x, -19), Vector2(x - 52, 30), INK, 3., true)
	_lantern(h, Vector2(38, -36))


func _ship(h, i: int) -> void:
	var tint: Color = [RED, TEAL, Color("83412e"), INK, Color("1c635f"), RED][i]
	match i:
		0, 1:
			_brig(h, i, tint)
		2, 5:
			_cutter(h, i == 2)
		3:
			_ferry(h)
		4:
			_junk(h)
	var low := i in [3, 5]
	var stern := Vector2(-124, -20 if low else -33)
	var hull := PackedVector2Array(
		[
			stern,
			Vector2(-62, -15 if low else -27),
			Vector2(-52, -15),
			Vector2(40, -10),
			Vector2(123, -24),
			Vector2(99, 7),
			Vector2(69, 20),
			Vector2(-82, 20),
			Vector2(-111, 7)
		]
	)
	h.draw_colored_polygon(hull, INK)
	for j in 3:
		var p := Vector2(0, j * 7)
		h.draw_polyline(
			[
				Vector2(-110, -13) + p,
				Vector2(-24, -5) + p,
				Vector2(44, -4) + p,
				Vector2(105, -15) + p
			],
			GOLD if j != 1 else tint,
			1.6,
			true
		)
	if not low:
		for j in 6:
			h.draw_rect(Rect2(-111 + j * 9, -26 + j, 5, 6), PALE)
	if i == 2:
		for j in 11:
			h.draw_rect(Rect2(-92 + j * 17, -4, 6, 5), Color("b66541"))


func _landmark(h, i: int) -> void:
	if i == 5:
		var p := Vector2(669, 330)
		h.draw_colored_polygon(
			[p + Vector2(-8, 0), p + Vector2(-127, -24), p + Vector2(-124, 16)], Color("ffd29355")
		)
		_cut(
			h,
			[p + Vector2(-8, 6), p + Vector2(8, 6), p + Vector2(15, 50), p + Vector2(-15, 50)],
			PALE
		)
		_cut(
			h,
			[p + Vector2(-12, 16), p + Vector2(10, 22), p + Vector2(11, 31), p + Vector2(-12, 24)],
			RED
		)
		_cut(h, [p + Vector2(-12, -9), p + Vector2(0, -21), p + Vector2(12, -9)], RED)
		_lantern(h, p)
	if i == 1:
		# A white fluke breaching behind the whaler.
		var p := Vector2(611, 400)
		var tail := PackedVector2Array(
			[
				Vector2(-10, 0),
				Vector2(-14, -22),
				Vector2(-34, -30),
				Vector2(-50, -46),
				Vector2(-23, -45),
				Vector2(-4, -39),
				Vector2(14, -54),
				Vector2(37, -61),
				Vector2(29, -42),
				Vector2(9, -24),
				Vector2(5, 0)
			]
		)
		_cut(h, Transform2D(.14, p) * tail, PALE)
		for s in [-1, 1]:
			for j in 5:
				h.draw_line(
					p + Vector2(s * 4, -26),
					p + Vector2(s * (9 + j * 5), -43 + s * -3),
					Color("77432283"),
					1.1,
					true
				)
	if i == 3:
		for j in 12:
			var x := 135 + posmod(j * 31, 190)
			var y := 275 + j * 11
			_shade(h, Rect2(x, y, 689 - x, 8), Color("f3e3c26b"), Color("f3e3c207"))


func _print(h, i: int) -> void:
	var r := Rect2(122, 234, 603, 208)
	h.draw_rect(r.grow(5), TEAL, false, 1.5)
	h.draw_rect(r.grow(2), TEAL, false, 2.3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 704 + i
	var skies := [
		Color("87b4ad"),
		Color("88979a"),
		Color("d5936a"),
		Color("5d8590"),
		Color("78b4b1"),
		Color("0d3047")
	]
	_shade(h, r, skies[i], Color("408180") if i == 5 else Color("ffe2a6"))
	var sun := Vector2(593 if i % 2 == 0 else 250, 309 + 10 * (i % 3))
	for j in 46:
		var a := Vector2.from_angle(TAU * j / 46)
		h.draw_line(sun + a * 40, sun + a * rng.randf_range(51, 69), Color("ffecb175"), 1.3, true)
	h.draw_circle(sun, 39., Color("d05c34") if i % 2 == 0 else PALE, true, -1., true)
	for j in 54:
		var p := Vector2(rng.randf_range(126, 612), rng.randf_range(248, 373))
		h.draw_line(
			p,
			p + Vector2(rng.randf_range(10, 104), 0),
			Color("ffebbb80"),
			rng.randf_range(.75, 2.1),
			true
		)
	for side in [-1, 1]:
		var cliff := PackedVector2Array()
		for j in 43:
			var x: float = 423.5 + side * (301.5 - j * 4.)
			var y := 391. - (42 - j) * (1.4 + sin(j * .28 + i) * .38) - rng.randf_range(1, 10)
			cliff.append(Vector2(x, y))
		var base := cliff[0]
		cliff.append(Vector2(cliff[-1].x, 395))
		cliff.append(Vector2(base.x, 395))
		h.draw_colored_polygon(cliff, TEAL)
		for k in 38:
			var q := cliff[k] + Vector2(0, 4)
			h.draw_line(q, Vector2(q.x + side * minf(k * 3, 23), 393), Color("efc2786d"), 1., true)
	for j in 5:
		var p := Vector2(213 if i % 2 == 0 else 593, 266) + Vector2(j * 18, 13 * sin(j * 4.))
		h.draw_polyline([p + Vector2(-8, 0), p + Vector2(0, 4), p + Vector2(9, -3)], INK, 1.9, true)
	_shade(h, Rect2(122, 388, 603, 54), Color("487b77"), INK)
	_landmark(h, i)
	h.draw_set_transform(Vector2(413, 397), -.05 + i * .014)
	_ship(h, i)
	h.draw_set_transform(Vector2.ZERO)
	for j in 216:
		var p := Vector2(rng.randf_range(124, 674), rng.randf_range(390, 438))
		if p.y < 413 and absf(p.x - 411) < 123:
			continue
		var w := rng.randf_range(7., 46.)
		h.draw_polyline(
			[p, p + Vector2(w * .43, -2), p + Vector2(w, 0)],
			Color("ffdd978e") if j % 3 == 0 else Color("99c6b28c"),
			1.5,
			true
		)
	h.draw_texture_rect(_paper, r, false, Color("e4cb962b"))


# Prefer breaking between the two phrases of a letter.
func _letter(
	h, x: int, y: int, value: String, sz: int, width: int, color := INK, align := 0
) -> void:
	var limit := floori(float(width) / sz)
	var n := value.length()
	var split_at := -1
	var best := n
	for k in range(maxi(3, n - limit), mini(limit + 1, n - 2)):
		if value[k - 1] in ["，", "。", "！", "？", "\n"]:
			var penalty := absi(2 * k - n) + (3 if value[k - 1] == "，" else 0)
			if penalty < best:
				best = penalty
				split_at = k
	if split_at < 0 or n < limit * .77:
		h._wrap(x, y, value, sz, color, width)
	else:
		h._type(x, y, value.left(split_at).strip_edges(), sz, color, width, align)
		h._type(x, y + sz + 8, value.substr(split_at).strip_edges(), sz, color, width, align)


func _entry(h, y: int, label: String, value: String, accent: Color) -> void:
	h._line(121, y - 34, 605, LINE)
	var dy := 13 if value.length() <= 22 else 0
	h._type(125, y + dy, label, 23, accent, 104, 0, true)
	h._diamond(Vector2(231, y + dy - 8), 4, accent)
	h._wrap(252, y + dy, value, 22, INK, 472)


func _note(h, book: Dictionary, art) -> void:
	var i: int = book.index
	var item: Dictionary = book.items[i]
	var found: bool = i in book.found
	_sheet(h)
	h._type(121, 137, "沉 船 手 记    /    %02d" % [i + 1], 21, RED, 336, 0, true)
	h._line(326, 129, 267, LINE)
	h._diamond(Vector2(597, 129), 5, RED)
	h._type(119, 204, item.title, 52, INK, 478, 0, true)
	h.draw_set_transform(Vector2(668, 157), -.15, Vector2.ONE * 1.77)
	for side in [-1, 1]:
		h.draw_colored_polygon(
			[
				Vector2(side * 4, 9),
				Vector2(side * 18, 11),
				Vector2(side * 22, 31),
				Vector2(side * 14, 27),
				Vector2(side * 8, 35)
			],
			Color("86351e")
		)
	Seal.draw(h, Vector2.ZERO, 1 if found else 0)
	h.draw_set_transform(Vector2.ZERO)
	_print(h, i)
	_letter(h, 124, 489, item.text, 24, 595)
	_entry(h, 596, "航 向", item.clue, TEAL)
	_entry(h, 692, "水 况", item.hazard, RED)
	h._line(121, 753, 605, LINE)
	h._line(121, 757, 605, LINE)
	h._type(
		127,
		804,
		("已寻回" if found else "待寻") + "  ·  " + item.relic,
		24,
		TEAL if found else RED,
		450,
		0,
		true
	)
	_letter(h, 127, 838, item.ending if found else "集齐双印，可上浮交信，或进船长室找信物。", 21, 440)
	art.relic(h, Vector2(649, 825), i, true)
	h.draw_texture_rect(_paper, PAGE, false, Color("d5a85e15"))
	# The bottom corner folds over the final printed rule.
	var q := PAGE.end
	h.draw_colored_polygon(
		[q - Vector2(49, 0), q - Vector2(44, 40), q - Vector2(0, 48)], Color("33170144")
	)
	h.draw_polygon(
		[q - Vector2(45, 0), q - Vector2(37, 35), q - Vector2(0, 45)],
		[Color("a37037"), Color("ffe9b8"), Color("c28b48")]
	)
	h.draw_colored_polygon([q - Vector2(45, 0), q, q - Vector2(0, 45)], Color("bd8946"))
	h.draw_line(q - Vector2(45, 0), q - Vector2(0, 45), PALE, 1.)


func _slot(h, book: Dictionary, i: int, art) -> void:
	var r := Rect2(853 + (i % 3) * 220, 260 + floori(i / 3.) * 213, 205, 198)
	var key := "wreck_%d" % i
	h.hits[key] = r
	var hot: bool = h.hover == key
	var selected: bool = i == book.index
	var found: bool = i in book.found
	var c := r.get_center()
	var edge := PALE if hot else (GOLD if selected else RIM)
	h._box(r.grow(4), DARK, edge, 7, 3 if selected else 1)
	h._box(r, Color("0e2122"), edge, 4)
	_shade(h, r.grow(-3), Color("122527"), Color("296561") if selected or hot else Color("1d4646"))
	h.draw_texture_rect(_paper, r.grow(-3), false, Color("69999614"))
	_shade(
		h, Rect2(r.position + Vector2(3, 3), Vector2(199, 42)), Color("020c1080"), Color("020c1000")
	)
	h._box(r.grow(-6), Color.TRANSPARENT, Color(edge, .45), 3)
	for j in 2:
		h.draw_arc(c + Vector2(0, -18), 67 + j * 5, 0, TAU, 72, Color("efd28a22"), 1., true)
	art.relic(h, c + Vector2(0, -18), i, found)
	if book.near == i:
		# An ensign marks the wreck beneath the boat, even on another page.
		var p := r.position + Vector2(6, -2)
		var pennant := PackedVector2Array(
			[p, p + Vector2(31, 0), p + Vector2(31, 47), p + Vector2(15, 39), p + Vector2(0, 47)]
		)
		h.draw_colored_polygon(pennant, RED)
		h.draw_polyline(pennant, GOLD, 1.4, true)
	h._type(
		r.position.x + 14,
		r.position.y + 30,
		str(i + 1),
		20,
		PALE if book.near == i else GOLD,
		30,
		0,
		true
	)
	if found:
		h.draw_circle(r.position + Vector2(178, 25), 12., Color("1b6457"), true, -1., true)
		h.draw_polyline(
			[
				r.position + Vector2(171, 25),
				r.position + Vector2(176, 30),
				r.position + Vector2(185, 20)
			],
			PALE,
			2.4,
			true
		)
	var tag := Rect2(c.x - 82, r.end.y - 47, 164, 38)
	h._box(tag.grow(2), DARK, edge, 4)
	if selected or hot:
		_shade(h, tag, Color("f6d58e"), Color("bd8034"))
	else:
		_shade(h, tag, Color("1f3a37"), Color("0b2326"))
	h._center(tag, book.items[i].relic, 22, INK if selected or hot else PALE, true)
	for side in [-1, 1]:
		h._diamond(c + Vector2(70 * side, 71), 3, INK if selected or hot else GOLD)
	if selected:
		h._diamond(Vector2(c.x, r.position.y - 2), 8, GOLD)


func _controls(h, book: Dictionary) -> void:
	h._line(859, 703, 632, RIM)
	h._diamond(Vector2(1175, 703), 7, GOLD)
	var lines: int = (
		2 if h.BODY.get_string_size(book.status, 0, -1, 22).x > 612 or "\n" in book.status else 1
	)
	if lines == 2:
		_letter(h, 869, 749, book.status, 22, 612, PALE, 1)
	else:
		h._type(869, 764, book.status, 22, PALE, 612, 1)
	var actions := [["wreck_practice", "试潜   P"]]
	if book.plot:
		actions.append(["wreck_ink", "看旧记 G" if book.get("marked", false) else "印沉船 G"])
		actions.append(["wreck_plot", "量海图 R"])
	if book.can_dive:
		actions.append(["wreck_start", "下潜   空格"])
	var w := minf(385., 648. / actions.size() - 14.)
	var x := 1175. - (w + 14) * actions.size() * .5 + 7.
	for n in actions.size():
		var key: String = actions[n][0]
		var primary := n == actions.size() - 1
		h._button(
			key,
			Rect2(x + n * (w + 14), 811, w, 66),
			actions[n][1],
			true,
			"action" if primary else "chosen",
			22
		)


func draw(h, book: Dictionary) -> void:
	var art := Brass.new()
	_case(h)
	_note(h, book, art)
	art.helmet(h, Vector2(933, 157))
	h._type(1030, 154, "沉 船 寻 宝", 40, GOLD, 304, 0, true)
	h._line(1031, 175, 448, RIM)
	h._type(1031, 212, "信物  %d / 6      ·      选一件信物翻看手记" % book.found.size(), 21, PALE, 460)
	h._button("back", Rect2(1337, 106, 146, 54), "返回   Esc", true, "quiet", 20)
	for i in 6:
		_slot(h, book, i, art)
	_controls(h, book)
