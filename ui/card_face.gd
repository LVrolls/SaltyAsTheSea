extends RefCounted
## Both the chart and the 3D hand use the same 215 × 231 engraved cards.
const STOCK := Color("ffeac0")
const INK := Color("192f33")
const FOIL := Color("e2ad57")
const GILT := Color("ffe6a2")
const BANDS := {
	"基础": Color("155353"), "机缘": Color("a53920"), "港口": Color("234865"), "永久": Color("633552")
}

static var _grain: ImageTexture


static func draw_cards(h) -> void:
	for i in h.v.cards.size():
		var data: Dictionary = h.v.cards[i]
		var id := "card%d" % i
		var can: bool = h.v.can_play(i)
		var over: bool = not h.as_hand and h.hover == id and can
		var pos := Vector2(35 + 226 * i, 733 if over else 745)
		if can and not h.as_hand:
			h.hits[id] = Rect2(pos.x, 732, 215, 244)
		h.draw_set_transform(pos - (Vector2(35, 745) if h.as_hand else Vector2.ZERO))
		if data.kind == "机缘" and data.used:
			_empty_slot(h, data.title)
			continue
		var band: Color = BANDS[data.kind]
		_print(h, data, band, over, can)
		if not can:
			_seal(h, _reason(h.v, data))
	h.draw_set_transform(Vector2.ZERO)


# The lining is visible only after an opportunity leaves the hand. Keep the
# regular paper and reason stamp for cards the captain can still inspect.
static func _empty_slot(h, title: String) -> void:
	var rect := Rect2(0, 0, 215, 231)
	var stitch := Color("da9756")
	h._box(rect, Color("974127"), Color("371612"), 12, 2)
	h._box(rect.grow(-4), Color("351619"), Color("cd804a"), 9, 1)
	_wash(h, rect.grow(-8), Color("32131b"), Color("742523"))
	if _grain:
		h.draw_texture_rect(_grain, Rect2(10, 10, 195, 210), false)
	for x in [15, 200]:
		h.draw_dashed_line(Vector2(x, 24), Vector2(x, 207), stitch, 2, 7)
		for y in [16, 215]:
			h._diamond(Vector2(x, y), 5, FOIL)
			h._diamond(Vector2(x, y), 2, GILT)
	for y in [16, 215]:
		h.draw_dashed_line(Vector2(24, y), Vector2(191, y), stitch, 2, 7)
	_shell_seal(h)
	h._type(20, 129, title, 23, GILT, 175, 1, true)
	h._type(20, 164, "已入弃牌堆", 28, Color("fff5d4"), 175, 1, true)
	h._box(Rect2(65, 177, 31, 29), Color("f1c077"), GILT, 5, 2)
	h._type(65, 199, "D", 22, Color("44201a"), 31, 1, true)
	h._type(101, 199, "翻看", 22, GILT, 53, 1, true)


static func _shell_seal(h) -> void:
	var center := Vector2(107.5, 63)
	for side in [-1, 1]:
		var d := Vector2(side, 0)
		h.draw_line(center + d * 39, center + d * 79, FOIL, 1.6, true)
		h._diamond(center + d * 67, 5, FOIL)
		h._diamond(center + d * 67, 2, GILT)
	# Pressed vermilion wax with a fluted shell and pearl.
	h.draw_circle(center + Vector2(0, 3), 38, Color("230d10"), true, -1, true)
	h.draw_circle(center, 37, Color("ad321f"), true, -1, true)
	h.draw_arc(center, 36, 0, TAU, 60, Color("e07341"), 2.5, true)
	h.draw_circle(center, 31, Color("7b201a"), true, -1, true)
	h.draw_arc(center, 30, 0, TAU, 56, FOIL, 1.5, true)
	var foot := center + Vector2(0, 14)
	for i in range(-3, 4):
		var d := Vector2.from_angle(-PI * .5 + i * .34)
		var p := foot + d * (31 - i * i)
		var side := d.orthogonal() * (4.6 - absf(i) * .5)
		h.draw_colored_polygon([foot, p + side, p - side], FOIL)
		h.draw_circle(p, side.length(), FOIL, true, -1, true)
		h.draw_line(foot, p, GILT, 1.7, true)
	h.draw_circle(foot, 8, Color("7b201a"), true, -1, true)
	h.draw_circle(foot, 6, GILT, true, -1, true)
	h.draw_circle(foot - Vector2(2, 2), 2.5, Color.WHITE, true, -1, true)


# Blend from top to bottom without changing the atlas material.
static func _wash(h, rect: Rect2, top: Color, bottom: Color) -> void:
	var a := rect.position
	var b := rect.end
	h.draw_polygon([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)], [top, top, bottom, bottom])


static func _paper(h, over: bool) -> void:
	var r := Rect2(0, 0, 215, 231)
	if not h.as_hand:
		h._box(Rect2(4, 7, 215, 231), Color("120c0799"), Color.TRANSPARENT, 12)
	h._box(r, Color("945026"), Color("482411"), 12, 2)
	h._box(r.grow(-2), FOIL, Color("ffffe7") if over else GILT, 10, 2)
	h._box(r.grow(-5), STOCK, Color("7d451e"), 7, 2)
	h._box(r.grow(-9), Color.TRANSPARENT, Color("c58845"), 4)
	_wash(h, Rect2(10, 145, 195, 75), Color("fff6d7"), Color("f6d897"))
	if not _grain:
		# Fine fibres and mottling are shared across all five prints.
		var img := Image.create(195, 210, false, Image.FORMAT_RGBA8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 290
		var noise := FastNoiseLite.new()
		noise.frequency = 0.055
		for y in img.get_height():
			for x in img.get_width():
				var stain := noise.get_noise_2d(x, y) * 0.088 + rng.randf_range(-0.073, 0.073)
				img.set_pixel(
					x, y, Color(Color("572605") if stain > 0. else Color.WHITE, absf(stain))
				)
		_grain = ImageTexture.create_from_image(img)


static func _etching(h, data: Dictionary, can: bool) -> void:
	var sky := Color("75c7c8")
	if data.kind == "机缘":
		sky = Color("ed8953")
	if data.key == "journal":
		sky = Color("192745")
	elif data.icon == "compass":
		sky = Color("dab273")
	var night: bool = data.key == "journal"
	var center := Vector2(107.5, 58 if can else 50)
	_wash(h, Rect2(9, 9, 197, 101), sky, Color("bd7284") if night else Color("ffebb0"))
	if night:
		_journal(h)
	else:
		# Fan of engraved sunlight, with an uninterrupted silhouette at the horizon.
		for j in 19:
			var angle := PI + j * PI / 18.
			var ray := Vector2.from_angle(angle)
			var length := minf(
				98. / maxf(.01, absf(ray.x)), (center.y - 9.) / maxf(.01, absf(ray.y))
			)
			var edge := center + ray * length
			var delta := ray.orthogonal() * 3.
			h.draw_colored_polygon([center, edge + delta, edge - delta], Color("fff9c647"))
		if data.icon == "compass":
			var radius := 45 if can else 37
			h.draw_circle(center, radius, Color("ffedb2"))
			for rad in [radius - 7, radius]:
				h.draw_arc(center, rad, 0, TAU, 56, Color("ae5024"), 1.5, true)
			for i in 40:
				var dir := Vector2.from_angle(i * TAU / 40.)
				h.draw_line(
					center + dir * (radius - 6),
					center + dir * radius,
					Color("985a28"),
					2 if i % 5 == 0 else 1
				)
		else:
			_wash(h, Rect2(9, 76, 197, 34), Color("6dbab1"), Color("154956"))
			h._line(9, 76, 197, Color("fff7d0"))
			for row in 6:
				for col in 5:
					var x := 9 + col * 37 + (row * 13 + col * 7) % 19
					h._line(x, 80 + row * 5, 9 + (col + row * 3) % 12, Color("d2f8d691"))
		var pic := Rect2(7, 10, 201, 96) if can else Rect2(26, 9, 163, 78)
		if data.icon == "compass":
			pic = Rect2(12, 11, 191, 92) if can else Rect2(34, 9, 147, 70)
		h.draw_texture_rect(h.ICON[data.icon], pic, false)
	h.draw_texture_rect(_grain, Rect2(10, 10, 195, 210), false)


# A gilt logbook, ribbon and white quill against the navigator's night sky.
static func _journal(h) -> void:
	for p in [
		Vector2(29, 61), Vector2(59, 52), Vector2(85, 20), Vector2(174, 67), Vector2(149, 86)
	]:
		h._diamond(p, 4, GILT)
		h.draw_line(p - Vector2(0, 7), p + Vector2(0, 7), GILT, 1.2, true)
	for i in 26:
		h.draw_circle(Vector2(15 + i * 51 % 181, 15 + i * 29 % 76), 1.3, Color("fbeacb"))
	h.draw_circle(Vector2(106, 57), 39, Color("efae5c"))
	h.draw_arc(Vector2(106, 57), 43, 0, TAU, 48, GILT, 1.3, true)
	h.draw_colored_polygon(
		[Vector2(49, 94), Vector2(138, 82), Vector2(167, 94), Vector2(94, 103)], INK
	)
	var pages := PackedVector2Array(
		[Vector2(57, 40), Vector2(129, 30), Vector2(144, 86), Vector2(70, 98), Vector2(59, 94)]
	)
	h.draw_colored_polygon(pages, Color("ffdf91"))
	pages.append(pages[0])
	h.draw_polyline(pages, INK, 4, true)
	h.draw_line(Vector2(71, 93), Vector2(141, 82), Color("a25829"), 1.5, true)
	h.draw_colored_polygon(
		[Vector2(81, 89), Vector2(95, 87), Vector2(97, 105), Vector2(90, 101), Vector2(83, 107)],
		Color("d43923")
	)
	var cover := PackedVector2Array(
		[Vector2(54, 37), Vector2(123, 25), Vector2(143, 77), Vector2(69, 89), Vector2(62, 86)]
	)
	h.draw_colored_polygon(cover, Color("a03839"))
	cover.append(cover[0])
	h.draw_polyline(cover, INK, 4, true)
	h.draw_polyline(
		[Vector2(67, 39), Vector2(119, 30), Vector2(135, 73), Vector2(79, 82), Vector2(67, 39)],
		GILT,
		2,
		true
	)
	h.draw_line(Vector2(61, 38), Vector2(72, 86), Color("531e29"), 5, true)
	var c := Vector2(100, 56)
	h.draw_arc(c, 13, 0, TAU, 40, FOIL, 1.5, true)
	for i in 4:
		var dir := Vector2.from_angle(i * PI * .5 - .21)
		h.draw_colored_polygon(
			[c + dir * 19, c + dir.orthogonal() * 5, c - dir.orthogonal() * 5], GILT
		)
	var plume := PackedVector2Array(
		[
			Vector2(129, 67),
			Vector2(127, 47),
			Vector2(137, 35),
			Vector2(135, 44),
			Vector2(142, 28),
			Vector2(159, 15),
			Vector2(160, 37),
			Vector2(151, 44),
			Vector2(157, 43),
			Vector2(147, 58),
			Vector2(129, 67)
		]
	)
	h.draw_colored_polygon(plume, Color("fff8d6"))
	h.draw_polyline(plume, INK, 3, true)
	h.draw_line(Vector2(117, 89), Vector2(154, 28), INK, 3, true)
	h.draw_line(Vector2(116, 89), Vector2(130, 66), GILT, 2, true)


static func _corners(h, data: Dictionary, band: Color) -> void:
	# Folded silk pennant, with a brass selvage carried around the notch.
	var pennant := PackedVector2Array(
		[Vector2(5, 9), Vector2(69, 9), Vector2(61, 24), Vector2(69, 40), Vector2(5, 40)]
	)
	h.draw_colored_polygon(pennant, band.darkened(.15))
	h.draw_polyline(pennant, GILT, 2, true)
	h._type(9, 31, data.kind, 21, h.WHITE, 49, 1, true)
	# A cut stone held by an eight-sided copper bezel.
	var gem := Vector2(183, 31)
	h.draw_circle(gem + Vector2(1, 3), 24, Color("2a150da0"))
	h.draw_circle(gem, 24, Color("563019"))
	h.draw_circle(gem, 22, GILT)
	h.draw_circle(gem, 20, Color("082e30"))
	for j in 8:
		var a := Vector2.from_angle((j - .5) * PI * .25)
		var b := Vector2.from_angle((j + .5) * PI * .25)
		var glint := .5 - .5 * a.y
		h.draw_colored_polygon(
			[gem + a * 20, gem + b * 20, gem + b * 14, gem + a * 14],
			Color("08725c").lerp(Color("79f9c6"), glint)
		)
	h._type(163, 40, str(data.cost), 27, Color("fffbe4"), 40, 1, true)


static func _nameplate(h, title: String, band: Color) -> void:
	h.draw_rect(Rect2(5, 105, 205, 42), Color("663015"))
	_wash(h, Rect2(5, 107, 205, 37), band.lightened(.08), band.darkened(.31))
	for y in [106, 144]:
		h._line(5, y, 205, GILT)
	for x in [23, 192]:
		var c := Vector2(x, 126)
		h._diamond(c, 8, FOIL)
		h._diamond(c, 5, band.darkened(.3))
		h._diamond(c, 3, GILT)
		h.draw_line(c - Vector2(0, 11), c + Vector2(0, 11), GILT, 1.4, true)
	h._type(29, 138, title, 28, Color("100e14"), 157, 1, true)
	h._type(29, 136, title, 28, Color("fff9e1"), 157, 1, true)


static func _print(h, data: Dictionary, band: Color, over: bool, can: bool) -> void:
	_paper(h, over)
	_etching(h, data, can)
	_corners(h, data, band)
	_nameplate(h, data.title, band)
	var lines: PackedStringArray = data.text.split("\n")
	var cooldown: int = h.v.cooldown_for(data)
	if cooldown > 0 and data.rate == 0 and data.cooldown == 0:
		lines.append("用后冷却 %d 回合" % cooldown)
	var count := lines.size() + int(data.rate > 0)
	var spacing := 22 if count > 2 else 28
	var y := 193 - (count - 1) * spacing * .5
	var font_size := 27 if count == 1 else (22 if count == 2 else 19)
	for line in lines:
		h._type(15, y, line, font_size, INK, 185, 1, count == 1)
		y += spacing
	if data.rate > 0:
		var guaranteed: bool = data.rate == 100
		var rate: String = "本回合必成" if guaranteed else "成功率 %d%%" % data.rate
		if cooldown > 0 and data.cooldown == 0:
			rate = ("必成" if guaranteed else "%d%%" % data.rate) + " · 冷却 %d 回合" % cooldown
		h._type(10, y, rate, 20, Color("145942") if guaranteed else Color("902814"), 195, 1, true)
	if count == 1:
		for y_edge in [161, 209]:
			h._line(56, y_edge, 43, Color("ab6a35b0"))
			h._line(116, y_edge, 43, Color("ab6a35b0"))
			h._diamond(Vector2(108, y_edge), 4, Color("ab6a35"))
	for x in [14, 201]:
		h._diamond(Vector2(x, 215), 4, Color("ac7038"))


static func _reason(v, data: Dictionary) -> String:
	if data.cooldown > 0:
		return "%d 回合后可用" % data.cooldown
	if data.used:
		return "下次出港恢复" if data.key in ["journal", "supply"] else "已使用"
	if v.food == 0:
		return "补给耗尽"
	if data.key == "supply" and v.food == v.max_food:
		return "补给已满"
	if data.key == "journal":
		return "暂无判定"
	return "行动点不足"


static func _seal(h, text: String) -> void:
	h._box(Rect2(1, 1, 213, 229), Color("1b253a50"), Color.TRANSPARENT, 11)
	var r := Rect2(21, 72, 173, 32)
	h._box(Rect2(23, 74, 173, 32), Color("230f0991"))
	h._box(r, Color("382321"), GILT, 5, 2)
	for x in [31, 184]:
		h._diamond(Vector2(x, 88), 3, FOIL)
	h._center(r, text, 21, Color("fff3d1"), true)


static func draw_groups(h) -> void:
	# Brass shortcut keys on the felt. Leave room for the lifted card.
	for i in 3:
		var keys: Array = [[0, 1], [2], [3, 4]][i]
		if h.g.hand._active in keys:
			continue
		if i == 1 and h.v.cards[2].used:
			keys = []
		var center: int = [522, 800, 1078][i]
		var title: String = ["基础手牌", "机缘牌", "港口与永久"][i]
		var width: int = 21 * title.length() + 30 * keys.size() + 13
		var x := center - width * .5
		h._type(x, 785, title, 21, Color("0f1a1c"), 21 * title.length(), 1, true)
		h._type(x, 783, title, 21, GILT, 21 * title.length(), 1, true)
		x += 21 * title.length() + 13
		for key in keys:
			h._box(Rect2(x, 764, 25, 27), Color("522915"), Color("27130e"), 5)
			h._box(Rect2(x, 762, 25, 25), Color("eab363"), Color("ffdc96"), 5)
			_wash(h, Rect2(x + 2, 764, 21, 21), Color("fff5c4"), Color("d38943"))
			h._type(x, 782, str(key + 1), 21, Color("472611"), 25, 1, true)
			x += 30
		if i == 1 and h.g.hand._active in [1, 3]:
			continue
		for side in [-1, 1]:
			var p := Vector2(center + side * (width * .5 + 13), 775)
			var d := Vector2(side, 0)
			h._diamond(p, 5, FOIL)
			h._diamond(p, 2, GILT)
			h.draw_line(p + d * 5, p + d * 38, Color("97411b"), 3)
			h.draw_line(p + d * 5 - Vector2.DOWN, p + d * 38 - Vector2.DOWN, FOIL, 1.5)
			h.draw_circle(p + d * 42, 2, GILT)
