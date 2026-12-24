extends RefCounted
## An unfolded register of the eight reaches. A nameplate, its miniature and the
## quote below it are one hit target. Picking one never sends the boat away.
const Fair = preload("res://game/canal_fair.gd")
const Guests = preload("res://game/passengers.gd")
const TEAL := Color("124850")
const INK := Color("222f2d")
const PAPER := Color("fff1cf")
const GOLD := Color("f9cb71")
const RED := Color("99321b")
const BRASS := Color("ad7438")
const BROWN := Color("502c17")
const SHEET := Rect2(74, 147, 1452, 649)

# A reach sits astride its channel. Its painting extends above the name, its
# two-bill result below. Leave the southwest corner free for the rolled sea chart.
const BERTHS := [
	Vector2(222, 492),
	Vector2(808, 269),
	Vector2(522, 354),
	Vector2(1074, 413),
	Vector2(554, 603),
	Vector2(1067, 655),
	Vector2(811, 712),
	Vector2(1378, 492)
]
# Each branch is divided at the landing. This lets us light just the second
# leg when continuing downriver, or the first one on the way home.
const CHANNELS := [
	[0, 1, [292, 356, 416, 257, 529, 237, 639, 251]],
	[1, 7, [944, 248, 1072, 225, 1228, 269, 1312, 363]],
	[0, 2, [359, 401, 430, 361]],
	[2, 7, [638, 354, 750, 340, 840, 348, 999, 300, 1083, 292, 1221, 334, 1285, 394]],
	[0, 3, [368, 450, 528, 437, 643, 407, 740, 400, 848, 419, 971, 413]],
	[3, 7, [1193, 415, 1282, 465]],
	[0, 4, [339, 531, 434, 589]],
	[4, 7, [665, 597, 824, 545, 962, 538, 1087, 550, 1221, 544]],
	[0, 5, [331, 582, 458, 666, 598, 684, 699, 628, 813, 614, 944, 649]],
	[5, 7, [1172, 652, 1280, 577]],
	[0, 6, [306, 645, 476, 730, 617, 744]],
	[6, 7, [971, 733, 1099, 731, 1236, 676, 1322, 573]],
	[0, 7, [420, 483, 577, 495, 786, 485, 976, 492, 1192, 484]],
	[1, 2, [702, 278, 630, 332]],
	[3, 4, [958, 430, 830, 495, 708, 555]],
	[5, 6, [955, 665, 911, 707]],
]

# Each colour block has the same baseline. The large end ports use the extra
# sky above it. Rasterise only once, as for the merchants' cargo tiles.
const PRINT := """<svg xmlns="http://www.w3.org/2000/svg" width="240" height="168"
viewBox="0 0 240 168"><g transform="translate(0 66)" fill="none" stroke="#30281d"
stroke-width="2.1" stroke-linejoin="round" stroke-linecap="round">%s</g></svg>"""
const HILLS := """
<path d="M5 96L22 77Q27 74 33 71L51 53 57 54 69 43 77 48 98 64 120 53 132 58
151 39 160 40 171 31 186 42 196 56 207 58 232 94" fill="#a6b49b" stroke="#697866"
stroke-width="1.5"/>
<path d="M82 64L97 70 75 50 68 46 71 58 65 57 51 75 61 69 53 81M129 75L172 34
164 48 167 49 158 61 165 58 157 72 174 56 173 45 191 69 180 61 196 81"
stroke="none" fill="#66877b"/>
<path d="M17 94L49 68 63 76 74 72 94 87 136 71 145 78 175 65 193 84 205 74 230 94"
fill="#627c5f" stroke="#48634e" stroke-width="1.4"/>
<path d="M6 97H235M12 91H47M193 92H225" stroke="#606a50" stroke-width="2.3"/>
"""
const PINE := """<g transform="translate(%d 97) scale(%s)" stroke="#243e36" stroke-width="1.4">
<path d="M0 0V-49M0-48L-6-33 -2-35 -10-23 -4-25 -12-13 -4-14 -14-4
0-9 12-6 4-16 10-14 3-26 8-24 2-35 5-32Z" fill="#315848"/>
<path d="M0-4V-35M0-26L-5-24M0-17L-7-15M0-10L-9-7" stroke="#d4c283"/></g>"""
const HOUSE := """<g transform="translate(%d %d) scale(%s)">
<path d="M-20-1V-29L10-38 24-25V0Z" fill="#fff0c9"/>
<path d="M-21-26V-2L5-1 4-23" fill="#c68c51"/>
<path d="M-27-24L-14-40 11-40 29-25 23-25 10-35 5-24Z" fill="#23414a"/>
<path d="M-18-27L-10-37M-10-27L-4-37M-3-27L3-37" stroke="#67918a"/>
<path d="M9-1V-16H17V-1M-13-15H-5V-8H-13Z" fill="#582713"/>
<path d="M-21-40H16M-17-24V-1" stroke="#48291b" stroke-width="3.2"/></g>"""
const LAMP := """<g transform="translate(%d %d)">
<path d="M0-16V20" stroke-width="2.4"/>
<path d="M-4-9Q-13 0-4 10H4Q13 0 4-9Z" fill="#c8391f"/>
<path d="M-2-7Q-6 0-2 7M2-7Q5 1 2 7" stroke="#ffb13c" stroke-width="1.9"/>
<path d="M-5-10H5M-4 10H4" stroke-width="3"/></g>"""
const JUNK := """<g transform="translate(%d %d) scale(%s)">
<path d="M-57-17L2-78 52-19M-33-13L-22-61 5-14" stroke-width="1.8"/>
<path d="M1-14V-91M-27-12V-68" stroke-width="3.8"/>
<path d="M0-91Q-12-97-32-88L-22-88 -27-83Q-11-89 0-82" fill="#c94323"/>
<path d="M-14-67L18-83Q42-55 38-26L-12-21Q-9-45-14-67Z" fill="%s"/>
<path d="M-14-54L26-70M-12-41L34-55M-12-31L37-41M1-74L4-22"/>
<path d="M-30-58L-24-27 -49-24Q-45-44-30-58Z" fill="#fff1c3"/>
<path d="M-41-42L-27-46M-46-32L-26-35"/>
<path d="M-71-22L-33-14H36L72-26 57-4Q-3 5-54-4Z" fill="#a24829"/>
<path d="M-59-15L-27-10 42-11 59-17" stroke="#ffcf72" stroke-width="3"/>
<path d="M-52-16V-23H-31L-26-14M-54-22L-47-29H-34L-27-22" fill="#493924"/>
</g>"""

static var _paths: Array[PackedVector2Array] = []
static var _foam := PackedVector2Array()
static var _stock: ImageTexture
static var _skiff: ImageTexture
static var _prints: Array[ImageTexture] = []


static func draw(h, r) -> void:
	var net: Dictionary = r.state.river.net
	var here: int = r.state.river.leaf
	var end := 0 if net.reverse else 7
	var pick: int = r.choice
	_scroll(h)
	_margins(h)
	_heading(h, net, end, pick)
	_routes(h, net.path, here, pick, end)
	for i in BERTHS.size():
		_reach(h, r.network[i], i, i == here, i == pick, i in net.seen, i in net.path, r.stop.place)
	_ticket(h, r, here, end, pick)


static func _wash(h, rect: Rect2, a: Color, b: Color, vertical := false) -> void:
	var p := rect.position
	var q := rect.end
	h.draw_polygon(
		[p, Vector2(q.x, p.y), q, Vector2(p.x, q.y)], [a, a, b, b] if vertical else [a, b, b, a]
	)


static func _spindle(h, x: int) -> void:
	var tints := ["421a0e", "ad622e", "dfa568", "ffe7b0", "ffefc4", "e4b479", "945425", "4d240f"]
	for i in 7:
		_wash(h, Rect2(x - 18 + i * 5, 142, 5, 657), Color(tints[i]), Color(tints[i + 1]))
	for y in [140, 798]:
		for j in [0, 1, 2]:
			var top: int = y + (1 if y == 140 else -1) * [0, 12, 20][j]
			var r := Rect2(x - 21, top - 4, 42, 11 if j == 0 else 6)
			h._box(r, BROWN, Color("311909"), 3)
			var brass := r.grow(-1.)
			brass.size.x *= .5
			_wash(h, brass, Color("965222"), GOLD)
			brass.position.x += brass.size.x
			_wash(h, brass, GOLD, Color("713817"))
			h.draw_line(r.position + Vector2(7, 2), r.position + Vector2(25, 2), PAPER, 1.5, true)


static func _scroll(h) -> void:
	h.draw_rect(Rect2(0, 128, 1600, 872), Color("24150955"))
	for k in 4:
		h._box(
			Rect2(54, 150 + k * 3, 1500, 654).grow(k * 4), Color("14080136"), Color.TRANSPARENT, 11
		)
	_wash(h, SHEET, Color("ffebbf"), Color("edd099"), true)
	if not _stock:
		var pulp := FastNoiseLite.new()
		pulp.frequency = .12
		pulp.fractal_octaves = 5
		_stock = ImageTexture.create_from_image(pulp.get_image(726, 325))
	h.draw_texture_rect(_stock, SHEET, false, Color("f9ce9a20"))
	var fibres := PackedVector2Array()
	for j in 614:
		var at := Vector2(94 + hash(j + 212) % 1403, 155 + hash(j * 421) % 635)
		fibres.append(at)
		fibres.append(at + Vector2(4 + j % 12, float(j % 4) * .42 - .6))
	h.draw_multiline(fibres, Color("8d602625"), .9, true)
	for s in [-1, 1]:
		var x: int = 800 + s * 717
		var y: int = 471 + s * 324
		var deep := Color("701e0477")
		var clear := Color(deep, .0)
		_wash(
			h,
			Rect2(x - (64 if s > 0 else 0), 147, 64, 649),
			clear if s > 0 else deep,
			deep if s > 0 else clear
		)
		_wash(
			h,
			Rect2(74, y - (28 if s > 0 else 0), 1452, 28),
			clear if s > 0 else deep,
			deep if s > 0 else clear,
			true
		)
	for x in [437, 800, 1163]:
		_wash(h, Rect2(x - 24, 147, 24, 649), Color("85421500"), Color("85421519"))
		_wash(h, Rect2(x, 147, 20, 649), Color("fffed74a"), Color("fffed700"))
		h.draw_line(Vector2(x, 147), Vector2(x, 796), Color("813c1736"), 1.3)
	for x in [75, 1525]:
		_spindle(h, x)
	for i in 2:
		h.draw_rect(Rect2(103, 162, 1394, 618).grow(-5 * i), TEAL if i == 0 else RED, false, 1.5)
	for x in [108, 1492]:
		for y in [167, 775]:
			h.draw_set_transform(
				Vector2(x, y), 0., Vector2(1 if x < 800 else -1, 1 if y < 500 else -1)
			)
			h.draw_polyline(
				[Vector2(0, 46), Vector2(12, 46), Vector2(12, 10), Vector2(44, 10), Vector2(44, 0)],
				RED,
				2.,
				true
			)
			h.draw_rect(Rect2(6, 5, 18, 17), TEAL, false, 1.7)
			h._diamond(Vector2(15, 13), 3, RED)
	h.draw_set_transform(Vector2.ZERO)


# An inset rose and some pale off-register prints in the empty margins.
static func _margins(h) -> void:
	var c := Vector2(266, 708)
	var blue := Color("355454bc")
	var ochre := Color("9f4f2bb6")
	for i in [42, 47, 51]:
		h.draw_arc(c, i, 0, TAU, 64, blue if i != 47 else ochre, 1.5, true)
	for j in 48:
		var v := Vector2.from_angle(j * TAU / 48.)
		h.draw_line(c + v * (34 if j % 3 == 0 else 39), c + v * 46, blue, 1., true)
	for j in 8:
		var u := Vector2.from_angle(j * TAU / 8.)
		var tip := c + u * (57 if j % 2 == 0 else 40)
		for sign_y in [-1, 1]:
			var side: Vector2 = c + u * 11 + u.orthogonal() * sign_y * 7.
			var tone := ochre if j % 2 else blue
			h.draw_colored_polygon([c, tip, side], tone if sign_y == 1 else PAPER)
			h.draw_polyline([c, tip, side, c], tone, 1.3, true)
	h.draw_circle(c, 8., BROWN, true, -1., true)
	h.draw_circle(c, 6., GOLD, true, -1., true)
	h._diamond(c, 4, RED)
	for at in [
		Vector2(194, 298),
		Vector2(221, 315),
		Vector2(257, 291),
		Vector2(1225, 214),
		Vector2(1257, 229)
	]:
		var p: Vector2 = at
		h.draw_polyline(
			[p + Vector2(-11, -5), p + Vector2(-4, -3), p, p + Vector2(6, -7), p + Vector2(11, -8)],
			blue,
			1.8,
			true
		)
	var shelf := Rect2(1317, 551, 152, 108)
	if not _skiff:
		var shoreline := """<path d="M3 91H56M86 91H217M18 96H99M172 96H236M32 84H207"
	stroke="#365755" stroke-width="2.8"/>
	<path d="M28 84Q14 29 7 14L42 73 34 8 50 66 66 26 55 82" fill="#849758"
	stroke="#5e6440"/>
	<path d="M13 21L23 46M71 24L62 46M211 55L219 34" stroke="#946932" stroke-width="6"/>
	<path d="M219 81L224 47 213 66 211 38 204 75 193 59 199 83" fill="#647951"/>"""
		var cameo := Image.new()
		cameo.load_svg_from_string(PRINT % (shoreline + JUNK % [134, 84, 1.05, "#f3d592"]), 2.)
		cameo.generate_mipmaps()
		_skiff = ImageTexture.create_from_image(cameo)
	h.draw_texture_rect(_skiff, shelf, false, Color("f5dfaba5"))


static func _heading(h, net: Dictionary, end: int, pick: int) -> void:
	h._box(Rect2(144, 195, 43, 68), RED, Color("79311a"), 4)
	h._box(Rect2(147, 198, 37, 62), Color.TRANSPARENT, PAPER, 2)
	h._type(147, 224, "逢", 22, PAPER, 37, 1, true)
	h._type(147, 251, "五", 22, PAPER, 37, 1, true)
	h._type(199, 225, "运河商路图", 34, TEAL, 180, 0, true)
	var dest := "白帆港" if end == 7 else "芦灯村"
	h._type(201, 258, "第 %d 趟  ·  往%s" % [net.lap + 1, dest], 20, RED, 186, 0, true)
	h._type(1276, 217, "已到过  %d / 8" % net.seen.size(), 21, TEAL, 179, 2, true)
	h._type(1279, 252, "点地名选下一站" if pick >= 0 else "本趟最后一站", 20, RED, 176, 2)
	if pick >= 0:
		h._type(1305, 283, "←   →  换线", 18, TEAL, 150, 2)
	for item in [[684, "9c6738", "横渡多跑一段"], [715, "367975", "直航剩一段"]]:
		var y: int = item[0]
		var sample := PackedVector2Array(
			[Vector2(1245, y + 4), Vector2(1262, y - 3), Vector2(1282, y + 2)]
		)
		h.draw_polyline(sample, BROWN, 11., true)
		h.draw_polyline(sample, PAPER, 8., true)
		h.draw_polyline(sample, Color(item[1]), 6., true)
		h._type(1294, y + 8, item[2], 20, INK, 170, 0, true)
	h._line(1252, 734, 188, BRASS)
	h._type(1224, 760, "两单净收 · 出闸余时", 20, RED, 240, 1, true)


static func _bake() -> void:
	for link in CHANNELS:
		var pts := PackedVector2Array([BERTHS[link[0]]])
		for j in range(0, link[2].size(), 2):
			pts.append(Vector2(link[2][j], link[2][j + 1]))
		pts.append(BERTHS[link[1]])
		var curve := Curve2D.new()
		for j in pts.size():
			var a := pts[maxi(j - 1, 0)]
			var b := pts[mini(j + 1, pts.size() - 1)]
			var tangent := (
				a.direction_to(b) * minf(pts[j].distance_to(a), pts[j].distance_to(b)) * .38
			)
			curve.add_point(pts[j], -tangent, tangent)
		curve.bake_interval = 6.
		_paths.append(curve.get_baked_points())

		# Broken wave crests, varied in length and distance from shore.
		var line := _paths[-1]
		for j in range(2, line.size() - 2, 3):
			var v := line[j - 1].direction_to(line[j + 1])
			var pos := line[j] + v.orthogonal() * (4.1 * sin(1.37 * j) + 1.2 * cos(.79 * j))
			_foam.append(pos)
			_foam.append(pos + v * (3.5 + j % 7))


static func _arrows(h, line: PackedVector2Array, forward: bool, solid: bool) -> void:
	if solid:
		h.draw_polyline(line, Color("752611"), 9., true)
		h.draw_polyline(line, Color("d85727"), 6., true)
		h.draw_polyline(line, Color("fbd576"), 2., true)
	for j in range(19, line.size() - 15, 23 if solid else 10):
		var v := line[j - 1].direction_to(line[j + 1]) * (1 if forward else -1)
		var normal := v.orthogonal()
		for k in [11, 8]:
			var size: float = k if solid else k * .68
			var p := line[j] - v * size * .55
			h.draw_colored_polygon(
				[p + normal * size, p + v * size * 1.4, p - normal * size, p + v * size * .4],
				RED if k == 11 else GOLD
			)


static func _routes(h, path: Array, here: int, pick: int, end: int) -> void:
	if not _paths:
		_bake()
	# Print one layer across the whole river before adding the next, leaving
	# real confluences at both ends. Ochre crosscuts have their own banks.
	for layer in [[6., "244f4b"], [3., "fff2ca"], [0., "276565"], [-5., "568d83"], [-8., "367975"]]:
		for j in 13:
			h.draw_polyline(_paths[j], Color(layer[1]), (24. if j == 12 else 17.) + layer[0], true)
	for j in range(13, 16):
		for layer in [[18., "604522"], [15., "ffecac"], [12., "9c6738"]]:
			h.draw_polyline(_paths[j], Color(layer[1]), layer[0], true)
	h.draw_multiline(_foam, Color("fff8cf9d"), 1.55, true)
	for j in CHANNELS.size():
		if j == 13:
			_bridge(h)
		var a: int = CHANNELS[j][0]
		var b: int = CHANNELS[j][1]
		var line := _paths[j]
		if a in path and b in path and absi(path.find(a) - path.find(b)) == 1:
			h.draw_polyline(line, Color("ffe4a4"), 3., true)
		if (a == here and b == pick) or (b == here and a == pick):
			_arrows(h, line, a == here, true)
		elif (a == pick and b == end) or (b == pick and a == end):
			_arrows(h, line, a == pick, false)


static func _bridge(h) -> void:
	h.draw_set_transform(Vector2(849, 486), -.49)
	h.draw_rect(Rect2(-31, -12, 62, 24), BROWN)
	for j in 10:
		var x := -30 + 6 * j
		h.draw_rect(Rect2(x, -11, 5, 22), Color("deb16c" if j % 2 else "eac38a"))
	for s in [-1, 1]:
		h.draw_line(Vector2(-33, 13 * s), Vector2(33, 13 * s), BROWN, 5., true)
		h.draw_line(Vector2(-33, 13 * s), Vector2(33, 13 * s), GOLD, 2., true)
		for j in range(-1, 2):
			h.draw_circle(Vector2(29 * j, 13 * s), 4., BROWN, true, -1., true)
			h.draw_circle(Vector2(29 * j, 13 * s), 2.7, GOLD, true, -1., true)
	h.draw_set_transform(Vector2.ZERO)


static func _nameplate(
	h, center: Vector2, label: String, active: bool, selected: bool, over: bool
) -> void:
	h.draw_set_transform(center)
	var width := 199 if label.length() > 5 else 177
	var left := -width * .5
	var tint := RED if selected else (TEAL if active else Color("766043"))
	if over:
		tint = tint.lightened(.15)
	var corners := PackedVector2Array()
	for p in [
		Vector2(left, -14), Vector2(left + 8, -21), Vector2(-left - 8, -21), Vector2(-left, -14)
	]:
		corners.append(p)
	for j in 4:
		corners.append(corners[3 - j] * Vector2(1, -1))
	var shadow := Transform2D(0., Vector2(1, 4)) * corners
	h.draw_colored_polygon(shadow, Color("3c2416a0"))
	h.draw_colored_polygon(corners, tint)
	corners.append(corners[0])
	h.draw_polyline(corners, BROWN, 3.8, true)
	h.draw_polyline(corners, PAPER if over else GOLD, 1.7, true)
	for sign_x in [-1, 1]:
		var p := Vector2(sign_x * (-left - 12), 0)
		h._diamond(p, 5, GOLD)
		h._diamond(p, 2, BROWN)
	h._type(left + 18, 9, label, 25, PAPER, width - 36, 1, true)
	h.draw_set_transform(Vector2.ZERO)


static func _reach(
	h, row: Dictionary, i: int, here: bool, pick: bool, seen: bool, passed: bool, quay: String
) -> void:
	var center: Vector2 = BERTHS[i]
	var id := "region%d" % i
	var over: bool = h.hover == id and row.open
	if row.open:
		var rise := 165 if i in [0, 7] else 99
		h.hits[id] = Rect2(center - Vector2(111, rise), Vector2(222, rise + 52))
		if over:
			center.y -= 4
	if here or pick or over:
		h.draw_circle(center - Vector2(0, 21), 83., Color("fff1b348"), true, -1., true)
	_paint(h, center - Vector2(0, 15), i, here or row.open)
	var label: String = "芦灯村" if i == 0 else ("白帆港" if i == 7 else row.name)
	_nameplate(h, center, label, here or row.open, pick, over)
	if here:
		_marker(h, center + Vector2(49 if i == 7 else 71, -67), "在此", RED)
	elif row.guest and row.open:
		_marker(h, center + Vector2(77, -67), "客", Color("a4461e"))
	if seen and not here:
		h.draw_set_transform(center + Vector2(-79, -45), -.19)
		h._box(Rect2(-16, -16, 32, 32), Color("fce3b7"), RED, 3, 2)
		h._box(Rect2(-13, -13, 26, 26), Color.TRANSPARENT, RED, 1)
		h._type(-13, 8, "访", 20, RED, 26, 1, true)
		h.draw_set_transform(Vector2.ZERO)
	var caption := "已过" if passed else "下趟可选"
	if row.open:
		var f: Dictionary = row.forecast
		if f.blocked:
			caption = f.blocked
		else:
			var left := "余%d刻" % f.free if f.free >= 0 else "晚%d刻" % -f.free
			caption = "+%d文  ·  %s" % [f.gain, left]
	if here:
		caption = quay
	if i in [0, 7]:
		var tag := Rect2(center - Vector2(76, -20), Vector2(152, 36))
		h._box(
			Rect2(tag.position + Vector2(0, 2), tag.size), Color("411d0cab"), Color.TRANSPARENT, 4
		)
		h._box(tag, Color("ffebbd"), BROWN, 4, 2)
		h._box(tag.grow(-3), Color.TRANSPARENT, BRASS, 2)
		h._center(tag, caption, 20, RED if pick or here else INK, true)
	else:
		h._type(
			center.x - 108, center.y + 47, caption, 21, RED if pick or here else INK, 216, 1, true
		)


static func _marker(h, p: Vector2, label: String, tint: Color) -> void:
	h.draw_line(p + Vector2(0, -19), p + Vector2(0, 50), BROWN, 3., true)
	h.draw_circle(p + Vector2(0, -21), 4., BRASS, true, -1., true)
	var w := 20 * label.length() + 12
	var flag := PackedVector2Array(
		[
			Vector2(0, -16),
			Vector2(w + 9, -16),
			Vector2(w, 0),
			Vector2(w + 9, 16),
			Vector2(0, 16),
			Vector2(0, -16)
		]
	)
	h.draw_set_transform(p)
	h.draw_colored_polygon(flag, tint)
	h.draw_polyline(flag, BROWN, 2., true)
	for y in [-13, 13]:
		h._line(1, y, w + 2, GOLD)
	h._type(2, 7, label, 19, PAPER, w, 1, true)
	h.draw_set_transform(Vector2.ZERO)


# Quote a passenger alongside the freight. If a change of course strands a
# rider, identify the missed call before the player confirms the new route.
static func _passage(s: Dictionary, pick: int, row: Dictionary) -> String:
	var n: Dictionary = s.river.net
	var rider: Dictionary = n.guest
	if rider.is_empty():
		if row.fare:
			return "%s%d文，直达只付%d文" % [row.guest, row.fare, row.direct]
		return row.guest if row.guest else "无"
	var ticket := Guests.prompt(s)
	if rider.visited or ticket.action == "":
		return "%s到岸付%d文" % [rider.name, ticket.fee]
	if pick == rider.leaf:
		return "%s同行  ·  %d 文" % [rider.name, rider.fee]
	if n.path.size() == 1 and Guests.CROSS[pick] == rider.leaf:
		return "需横渡  ·  %d 文" % rider.fee
	var quay: String = Guests.STOPS[rider.leaf * 10 + rider.quay][1]
	return "错过%s只收%d文" % [quay, ticket.direct]


static func _auction_terms(s: Dictionary, pick: int) -> String:
	var gap: int = Fair.threshold(pick) - s.reputation
	return "同价优先" if gap <= 0 else "同价优先差%d信义" % gap


static func _ticket(h, r, here: int, end: int, pick: int) -> void:
	var row: Dictionary = r.network[pick if pick >= 0 else here]
	var guest: Dictionary = r.state.river.net.guest
	var final_gate := pick < 0
	var note := Rect2(37, 816, 1526, 164)
	h._slip(note)
	h._box(Rect2(48, 827, 326, 142), TEAL, BRASS, 4, 2)
	h._box(Rect2(54, 833, 314, 130), Color.TRANSPARENT, Color("e3b87490"), 3)
	var tag := "横渡" if row.detour else ("末段" if pick == end else "支流")
	var label: String = "白帆港船坞" if end == 7 else "芦灯村"
	if not final_gate:
		label = row.name
	h._type(
		71,
		863,
		("到港" if end == 7 else "回村") if final_gate else tag + "   ·   " + row.place,
		20,
		GOLD,
		280,
		1,
		true
	)
	h._type(69, 907, label, 31, PAPER, 284, 1, true)
	h._type(
		69,
		945,
		"本埠余 %d 刻" % maxi(0, 12 - r.state.river.clock) if final_gate else row.gain,
		19,
		h.FOAM,
		284,
		1
	)
	if not final_gate:
		var f: Dictionary = row.forecast
		var cargo: String = row.order
		if not f.blocked:
			cargo = "%s   补%d文  收%d文" % [row.goods, f.first, row.pay]
		var heading := "船资"
		var sum := ""
		if f.blocked:
			heading = "舱位"
			sum = f.blocked + " · " + f.reason
		elif f.short:
			heading = "本钱"
			sum = "照单备货还差%d文" % f.short
		elif f.capital < 0:
			sum = f.reason
		else:
			sum = "预计%d / 300文" % f.capital
			if f.capital >= 300:
				sum = "约%d文 · 够买船" % f.capital
		_entry(h, 402, 860, "首单", cargo, 285)
		_entry(h, 778, 860, heading, sum, 236)
		h._line(403, 874, 686)
		_entry(h, 402, 906, "行情", row.outlook, 285)
		if guest or row.guest:
			_entry(h, 778, 906, "船客", _passage(r.state, pick, row), 236)
		else:
			_entry(h, 778, 906, "竞拍", _auction_terms(r.state, pick), 236)
		_entry(h, 402, 951, "沿途", row.tale, 285)
		var trip := "再跑一段到船坞" if pick == end else "再跑两段到船坞"
		if guest or row.guest:
			trip = "余一段 · 客钱另算" if pick == end else "余两段 · 客钱另算"
		_entry(h, 778, 951, "照单", trip, 236)
	else:
		h._type(408, 879, "本趟最后一站，办完手里的货再过闸。", 25, INK, 656, 0, true)
		h._type(408, 933, "先回码头，出闸后未交的货单作废。", 21, RED, 650)
	var confirm := "定下商路，回码头" if not r.route_pending else "选%s · 看航线" % row.place
	if final_gate:
		confirm = "查看到港航线" if end == 7 else "查看回村航线"
	h._button("set_region", Rect2(1113, 834, 418, 62), confirm + "   空格", true, "action", 22)
	if r.can_board or guest:
		h._button(
			"manifest",
			Rect2(1113, 907, 200, 51),
			"看客票  P" if guest or r.state.river.net.at_start else "看闸口客票  P",
			true,
			"chosen",
			20
		)
		h._button("back", Rect2(1325, 907, 206, 51), "先逛本埠   Esc", true, "quiet", 18)
	else:
		h._button("back", Rect2(1113, 907, 418, 51), "先逛本埠   Esc", true, "quiet", 19)


static func _entry(h, x: int, y: int, tag: String, text: String, width: int) -> void:
	h._box(Rect2(x, y - 26, 59, 35), RED if tag in ["船资", "舱位", "船客", "本钱"] else TEAL, BRASS, 2)
	h._type(x + 3, y, tag, 19, PAPER, 53, 1, true)
	h._type(x + 72, y, text, 21, INK, width, 0, true)


static func _paint(h, p: Vector2, i: int, active: bool) -> void:
	if not _prints:
		for j in BERTHS.size():
			var image := Image.new()
			image.load_svg_from_string(PRINT % _vignette(j), 2.)
			image.generate_mipmaps()
			_prints.append(ImageTexture.create_from_image(image))
	var big := i == 0 or i == 7
	var size := Vector2(215, 150) if big else Vector2(186, 130)
	var at := p - Vector2(size.x * .5, size.y)
	h.draw_texture_rect(_prints[i], Rect2(at + Vector2(2, 3), size), false, Color("41180843"))
	h.draw_texture_rect(
		_prints[i], Rect2(at, size), false, Color.WHITE if active else Color("dbcbaccc")
	)


static func _vignette(i: int) -> String:
	var plate := HILLS
	for j in [[25, .7], [41, .95], [50, .55], [192, .76], [205, 1.1], [217, .5]]:
		plate += PINE % j
	match i:
		0:
			plate = (
				"""<circle cx="73" cy="-4" r="36" fill="#d45732" stroke="none"/>
			<path d="M9 8H76M33 12H97M81-19H135" stroke="#f8dfab" stroke-width="3"/>
			<path d="M112-26Q123-30 127-24Q131-35 142-34M149-16Q155-17 160-12L170-20"
			stroke-width="2.5"/>
			<path d="M0 66L35 13 49 22 64 38 88 15 103 20 130 5 145 6 167 27 177 24 230 85"
			fill="#93a997" stroke="#697969"/>
			<path d="M13 67L35 18 30 47 40 42 37 57 64 65 96 33 104 36 130 9 125 28
			137 21 132 34 142 30 141 38 162 31 173 47 134 68" fill="#668675" stroke="none"/>"""
				+ plate
			)
			plate += HOUSE % [135, 64, 1.18] + HOUSE % [83, 69, 1.57] + HOUSE % [170, 83, 1.41]
			plate += """<path d="M25 93Q113-1 210 94L182 98Q118 37 50 99Z" fill="#b3713f"/>
			<path d="M39 83Q115 8 196 84" stroke="#fde1a4" stroke-width="4"/>
			<path d="M42 73V83M59 58V70M82 47V56M109 38V52M139 40V56M165 54V67M186 69V80"
			stroke-width="4.4"/><path d="M40 75Q110-1 191 72" stroke-width="3.3"/>
			<path d="M61 91Q110 67 181 87L149 98H77Z" fill="#579588" stroke="#3f6559"/>
			<path d="M65 92H103M128 91H154M105 86H134" stroke="#ffe2a8"/>
			<path d="M42 95V1H67" stroke-width="4"/>"""
			plate += LAMP % [62, 16]
		1:
			plate += """<path d="M118 87Q93 42 127 39L130 16H143L145 41Q157 50 161 85
			M158 68L162 25H176L182 79" fill="#bd6236"/>
			<path d="M124 17H149M159 25H180" stroke-width="5"/>
			<path d="M135 10Q116-2 102 7T79 8M169 16Q147 0 139 6" stroke="#786742"
			stroke-width="3"/>
			<path d="M134 24V34M121 47L136 48M164 31V48" stroke="#e9a14a"/>
			<path d="M34 69L158 57 198 77 69 95Z" fill="#c58b4a"/>"""
			for n in 4:
				var s := 6 * n
				plate += (
					"""<g transform="translate(%d %d)">
				<path d="M0-5L116-17Q129-15 120-7L0 6" fill="#ab5d29"/>
				<path d="M3-2L115-14" stroke="#fdd388" stroke-width="3.2"/>
				<circle r="6" fill="#f1bb68"/><circle r="2" fill="#874528"/></g>"""
					% [42 + n * 14, 68 + s]
				)
			plate += """<path d="M77 58L117 79 113 90M130 53L172 75 168 84" stroke-width="6"/>
			<path d="M77 58L117 79 113 90M130 53L172 75 168 84" stroke="#ffc96e" stroke-width="2.8"/>"""
		2:
			plate += HOUSE % [61, 83, 1.25]
			plate += """<path d="M54 94V22M188 94V10M45 29L199 17" stroke-width="5"/>
			<path d="M45 28L199 16" stroke="#f2bb7d" stroke-width="1.4"/>"""
			for n in 5:
				var tone: String = ["#26476d", "#568db1", "#fffbda", "#49798f", "#173c5c"][n]
				plate += (
					"""<g transform="translate(%d %d)">
				<path d="M0 0L22-2Q29 29 10 60L-13 57Q3 34 0 0Z" fill="%s"/>
				<path d="M5 5Q7 19 4 36M-7 51L11 54M-3 45L14 48" stroke="#f5d282" stroke-width="2.8"/>
				<path d="M16 12Q19 32 8 44" stroke="#203951"/></g>"""
					% [60 + n * 25, 29 - n * 2, tone]
				)
		3:
			plate = """<circle cx="162" cy="35" r="27" stroke="none" fill="#c84d2d"/>""" + plate
			plate += """<path d="M32 95Q63-7 127 47L175 94" fill="#719552" stroke="#3d5c3c"/>
			<path d="M44 74Q110 3 140 60M42 85Q92 26 147 72M54 89Q95 37 139 88M72 92
			Q107 54 138 96" stroke="#bed66a" stroke-width="5.4"/>
			<path d="M71 94Q126 43 170 68L193 94" fill="#b8bc66" stroke="#597443"/>
			<path d="M81 94Q124 58 175 76M100 95Q143 68 180 84M124 96Q142 82 181 91"
			stroke-width="4.8" stroke="#426f44"/>
			<path d="M101 94H198V86H101Z" fill="#efd896"/>"""
			plate += _pavilion(149, 87, .93)
		4:
			plate += """<path d="M12 67L59 72H176L223 63 202 93 36 93Z" fill="#a7381c"/>
			<path d="M22 74L53 80H182L211 72M31 85L49 88H183L207 83" stroke="#f6c350"
			stroke-width="3.4"/><path d="M49 72V14M190 72V14" stroke-width="3.8"/>
			<path d="M33 22H61M176 22H207"/>
			<path d="M47 74H191V67H47Z" fill="#e5b153"/>"""
			plate += _pavilion(119, 67, .84)
			plate += LAMP % [38, 37] + LAMP % [202, 37]
			plate += """<circle cx="120" cy="54" r="19" fill="#e4a12b"/>
			<circle cx="120" cy="54" r="13" fill="#c34a29" stroke="#ffdf83"/>
			<circle cx="120" cy="54" r="5.5" fill="#ffd77d"/>"""
		5:
			plate += """<path d="M79 93L119 39 140 55 164 22 205 93Z" fill="#fff5d3"/>
			<path d="M164 25L186 88H200M119 42L125 87H158" fill="#9fbcb0" stroke="none"/>
			<path d="M149 62L162 72 169 62M111 77L119 68" stroke="#99b7aa"/>
			<path d="M39 33H170V44H36Z" fill="#a2542a"/>
			<path d="M132 44V95H144V44Z" fill="#96512c"/>
			<path d="M15 89H183M36 95H189" stroke="#11647b" stroke-width="3.3"/>
			<g transform="translate(82 52)"><circle r="38" fill="#91603d" stroke-width="3.8"/>
			<circle r="33" fill="#9bb0a2" stroke="#ffd67b"/>"""
			for k in 12:
				plate += (
					"""<g transform="rotate(%d)"><path d="M0 0V-34" stroke-width="3.8"/>
				<path d="M-3-46H3V-37H-3Z" fill="#bb5c2a"/></g>"""
					% [k * 30]
				)
			plate += """<path d="M-17 44L0 0 17 44" stroke-width="6.8"/>
			<circle r="9" fill="#e1ad62"/><circle r="4" fill="#bd3b28"/></g>"""
		6:
			plate += JUNK % [63, 90, .68, "#3f75a2"] + JUNK % [139, 95, .91, "#cf4929"]
		7:
			plate = (
				"""<circle cx="125" cy="-4" r="43" fill="#db6131" stroke="none"/>
			<path d="M83-22H115M146-13H196M110-18H134M141-8H172"
			stroke="#f8dfab" stroke-width="2.7"/>
			<path d="M46-4Q52-3 59 2Q67-10 78-9M60 10Q70 9 74 15Q81 9 86 9"
			stroke-width="2.5"/>"""
				+ plate
			)
			plate += HOUSE % [146, 89, 1.35] + HOUSE % [196, 83, 1.17]
			plate += """<path d="M148 76L156-24H177L187 76Z" fill="#fff3cf"/>
			<path d="M167-17L178 71H185L176-23" fill="#b78255" stroke="none"/>
			<path d="M155-7L179-12 181 4 153 11ZM151 27L183 19 184 35 150 42Z"
			fill="#bd3927"/><path d="M149-22H184V-16H149Z" fill="#133c44"/>
			<path d="M153-22V-39H179V-22Z" fill="#fbc949"/>
			<path d="M161-35V-22M173-35V-22M166-44V-57" stroke-width="3.3"/>
			<path d="M143-38L166-54 190-38Z" fill="#a9381e"/>
			<path d="M149 60H193V78H149Z" fill="#c99958"/>"""
			plate += JUNK % [158, 95, .65, "#fff9e5"] + JUNK % [83, 96, 1.08, "#fff7d0"]
	return plate


static func _pavilion(x: int, y: int, scale: float) -> String:
	return (
		"""<g transform="translate(%d %d) scale(%s)">
	<path d="M-40-34H40V0H-40Z" fill="#fce0ab"/>
	<path d="M-41-35V0M-20-33V0M20-33V0M41-33V0" stroke="#a0321c" stroke-width="6"/>
	<path d="M-35-25H-27V-13H-35ZM35-25H27V-13H35ZM-13 0V-24H13V0" fill="#1d4141"/>
	<path d="M-66-50Q-43-38-24-62H24Q43-38 66-50L49-32H-49Z" fill="#993e25"/>
	<path d="M-59-43Q-43-41-28-53M-40-38L-19-57M-24-37L-12-57M-8-37L-5-57
	M59-43Q43-41 28-53M40-38L19-57M24-37L12-57M8-37L5-57" stroke="#f8ab4f"/>
	<path d="M-35-66Q0-58 35-66" stroke-width="5.5"/>
	<path d="M-50-33H50M-43-1H43" stroke-width="3.5"/>
	<path d="M-26-43H26" stroke="#f8d877" stroke-width="3"/></g>"""
		% [x, y, scale]
	)
