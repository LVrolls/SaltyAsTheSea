extends RefCounted
## The captain can read only the same reports that reached the table.
const Seal = preload("res://ui/pilot_stamp.gd")
const Stock = preload("res://art/walnut.png")
const INK := Color("252b2c")
const BLUE := Color("135557")
const RED := Color("933c28")
const BROWN := Color("754825")
const RULE := Color("885b3299")
const GOLD := Color("ebc479")


static func draw(h) -> void:
	_binding(h)
	_leaf(h, -1)
	_leaf(h, 1)
	_bookmark(h)
	_watch(h)
	_ledger(h)


static func _binding(h) -> void:
	var r := Rect2(112, 72, 1376, 844)
	for i in range(13, 0, -1):
		var shadow := r.grow(i * 2)
		shadow.position += Vector2(6, 16)
		h._box(shadow, Color("0c050616"), Color.TRANSPARENT, 20)
	h._box(r.grow(4), Color("371a11"), Color("1e0e0d"), 19, 3)
	h._box(r, Color("673021"), Color("c17640"), 17, 3)
	h.draw_texture_rect(Stock, r.grow(-6), false, Color("efae7a80"))
	h._box(r.grow(-9), Color("411b1666"), Color("e4af63"), 10, 2)
	h._box(r.grow(-15), Color.TRANSPARENT, Color("be753d"), 8)
	for y in [79, 898]:
		for x in range(140, 1460, 10):
			h._line(x, y, 6, Color("ffcd8380"))
	for x in [119, 1481]:
		for y in range(103, 892, 10):
			h.draw_line(Vector2(x, y), Vector2(x, y + 6), Color("efc77999"))
	h._box(Rect2(750, 65, 100, 858), Color("351610"), Color("814025"), 10, 3)
	for x in [112, 1488]:
		for y in [72, 916]:
			h.draw_set_transform(
				Vector2(x, y), 0, Vector2(1 if x == 112 else -1, 1 if y == 72 else -1)
			)
			h.draw_colored_polygon(
				[Vector2(0, 12), Vector2(12, 0), Vector2(74, 0), Vector2(0, 74)], Color("995222")
			)
			h.draw_polygon(
				[Vector2(1, 13), Vector2(13, 1), Vector2(69, 1), Vector2(1, 69)],
				[GOLD, Color("fff4b8"), Color("e9aa4e"), Color("bd722e")]
			)
			h.draw_line(Vector2(7, 54), Vector2(54, 7), BROWN, 1.2, true)
			h.draw_line(Vector2(7, 56), Vector2(56, 7), Color("ffe39c"), 1.8, true)
			h.draw_arc(Vector2.ZERO, 31, 0.18, 1.39, 24, Color("ab602a"), 1.5, true)
			h._diamond(Vector2(25, 25), 4, BROWN)
			h.draw_circle(Vector2(15, 15), 6, BROWN, true, -1, true)
			h.draw_circle(Vector2(14, 14), 4, GOLD, true, -1, true)
			h.draw_circle(Vector2(13, 13), 2, Color("fff2be"), true, -1, true)
	h.draw_set_transform(Vector2.ZERO)


static func _leaf(h, side: int) -> void:
	# Follow the arc of the loose paper into the gutter. Only the folded edge
	# needs close stations, leaving the printed area almost flat.
	var profile := [
		[0, 17, "6b4023"],
		[3, 14, "a67842"],
		[9, 9, "c59c61"],
		[20, 4, "dab578"],
		[38, 0, "ead09a"],
		[72, -4, "f5dfac"],
		[142, -6, "fff0c6"],
		[307, -5, "f9e8be"],
		[552, 1, "f0d9a5"],
		[626, 4, "eacc92"],
		[644, 4, "f7dfaa"],
		[647, 4, "cca369"]
	]
	for i in range(7, -1, -1):
		var top := PackedVector2Array()
		var bottom := PackedVector2Array()
		var colors := PackedColorArray()
		for p in profile:
			var a := Vector2(800 + side * (p[0] + i * 0.48), 108 + p[1] + i * 2.3)
			top.append(a)
			bottom.append(a + Vector2(0, 752))
			var c := Color(p[2])
			if i > 0:
				c = c.darkened(0.17 if i % 2 else 0.33)
			colors.append(c)
		for j in range(1, top.size()):
			var a := colors[j - 1]
			var b := colors[j]
			h.draw_polygon(
				[top[j - 1], top[j], bottom[j], bottom[j - 1]],
				[a, b, b.darkened(.04), a.darkened(.04)]
			)
			if i == 0:
				var u := float(profile[j - 1][0]) / 647.
				var v := float(profile[j][0]) / 647.
				h.draw_polygon(
					[top[j - 1], top[j], bottom[j], bottom[j - 1]],
					[Color("ffcfa715")],
					[Vector2(u, 0), Vector2(v, 0), Vector2(v, 1), Vector2(u, 1)],
					Stock
				)
		h.draw_polyline(bottom, Color("784624ac"), 1.2, true)
		h.draw_line(top[-1], bottom[-1], RULE, 1.2, true)
	for y in [182, 322, 496, 670, 810]:
		var p := Vector2(800 + side * 13, y)
		h.draw_circle(p + Vector2.DOWN, 4.5, Color("f8deb1"), true, -1, true)
		h.draw_circle(p, 4, BROWN, true, -1, true)
		h.draw_line(p, Vector2(800, y + 3), Color("70411f"), 5, true)
		h.draw_line(p, Vector2(800, y + 3), GOLD, 2, true)


static func _bookmark(h) -> void:
	for i in [6, 0]:
		h.draw_set_transform(Vector2(1322 + i, 82 + i))
		h.draw_colored_polygon(
			[Vector2.ZERO, Vector2(55, 0), Vector2(55, 123), Vector2(27, 103), Vector2(0, 123)],
			Color("481a164c") if i else Color("942d21")
		)
	for x in [4, 50]:
		h.draw_line(Vector2(x, 1), Vector2(x, 113), GOLD, 1.5, true)
	h._line(4, 5, 47, GOLD)
	h.draw_circle(Vector2(27, 44), 5, GOLD, false, 3, true)
	h.draw_line(Vector2(27, 49), Vector2(27, 80), GOLD, 4, true)
	h.draw_line(Vector2(17, 56), Vector2(37, 56), GOLD, 3, true)
	h.draw_arc(Vector2(27, 62), 17, 0.36, 2.78, 24, GOLD, 3, true)
	for x in [11, 43]:
		_cut(h, [x, 63, x - 4, 71, x + 4, 71], GOLD)
	h.draw_set_transform(Vector2.ZERO)


static func _watch(h) -> void:
	var s = h.g.story
	var sailing: bool = h.v.phase == "sailing"
	var tools: bool = h.v.phase in ["sailing", "port"]
	h._type(209, 184, "航 海 日 志", 43, INK, 302, 0, true)
	h._type(514, 159, s.HULLS[s.ship] + "  ·  " + h.g.desk.watch.label(), 21, BLUE, 214, 2, true)
	var date := "白帆港  ·  待启航"
	if sailing:
		date = "第 %d 航次   /   第 %d 回合" % [h.v.runs, h.v.turn]
	elif not tools:
		date = "第 %d 航次  ·  已结束" % h.v.runs
	h._type(475, 189, date, 18, BROWN, 253, 2)
	for y in [206, 211]:
		h._line(209, y, 520, BROWN)
	_vignette(h)
	var objective: String = s.objective()
	if sailing and s.pending:
		var cue := "参考上段水流和见闻，推定船位。" if h.g.nav.sightings.is_empty() else "从望见的岸标反推船位，再摆船棋。"
		h._type(210, 404, "眼下  ·  " + cue, 22, RED, 519, 0, true)
		h._type(210, 432, "远航目标  /  " + objective, 17, BROWN, 519)
	else:
		h._type(210, 422, objective, 25, RED, 520, 0, true)
	h._line(209, 442, 520, RULE)
	var current: String = h.g.nav.hint
	var sight: String = s.sight
	if not sailing:
		current = "从白帆港向东三海里是拾贝滩，再往东三海里，就到灯塔港。"
		sight = "先在海图上量出方位，写好题注。出航后，照着岸影和水流来摆船。"
	elif sight.is_empty():
		sight = "打出测绘牌，记下纬度和最近的陆标。"
	var notes := [
		["瞭望" if sailing else "阿澜", current],
		["观测" if sailing else "备忘", sight],
		["已测海岸", "、".join(s.samples) if s.samples else "靠近白帆海的地标，打出测绘牌。"]
	]
	for i in 3:
		var y := 493 + i * 99
		var kind: int = [1 if sailing else 0, 2, 0 if sailing else 1][i]
		Seal.draw(h, Vector2(235, y + 3), kind)
		h._type(273, y + 10, notes[i][0], 20, [RED, BLUE, Color("394680")][kind], 92, 0, true)
		_paragraph(h, 376, y + 10, notes[i][1], 354)
		h._line(209, y + 49, 520, RULE)
	h._button("log_measure", Rect2(209, 770, 145, 51), "拿起量尺 R", tools, "chosen", 18)
	h._button("log_stamp", Rect2(365, 770, 145, 51), "取出图章 P", tools, "chosen", 18)
	h._button("people", Rect2(521, 770, 208, 51), "联系同行者", true, "paper", 20)


static func _paragraph(h, x: int, y: int, t: String, w: int) -> void:
	var sz := 21
	if h.BODY.get_string_size(t, 0, -1, sz).x <= w:
		h._type(x, y, t, sz, INK, w)
		return
	var parts := t.split(" ｜ ", true, 1)
	if parts.size() == 1:
		var n := ceili(t.length() / 2.)
		for offset in [-1, 0, -2, 1, -3, 2, -4, 3]:
			var i: int = n + offset
			if i >= 0 and i < t.length() and "，。、·".contains(t[i]):
				n = i + 1
				break
		parts = [t.left(n).trim_suffix("·"), t.substr(n)]
	for i in 2:
		h._type(x, y - 14 + i * 29, parts[i].strip_edges(), sz, INK, w)


static func _ledger(h) -> void:
	var page: int = h.g.log_page
	var logbook: Array = h.g.story.logbook
	var pages := maxi(1, ceili(logbook.size() / 6.))
	h._type(870, 181, "航行纪事", 33, INK, 225, 0, true)
	h._type(1083, 180, "新记在前", 19, BROWN, 205, 2)
	for y in [206, 211]:
		h._line(870, y, 520, BROWN)
	for x in [930, 935]:
		h.draw_line(Vector2(x, 212), Vector2(x, 740), Color("a744325e"), 1.5, true)
	_rose(h)
	for i in 6:
		var n := page * 6 + i
		var y := 263 + i * 88
		h._line(870, y + 37, 520, RULE)
		if n >= logbook.size():
			h._line(870, y - 7, 520, Color("5e848632"))
			continue
		h._type(870, y, "%02d" % (n + 1), 22, RED, 56, 1, true)
		_paragraph(h, 951, y, logbook[n], 438)
	if logbook.is_empty():
		h._type(946, 265, "解缆时，记下第一笔。", 22, BROWN, 424, 1, true)
	h._button("newer", Rect2(870, 770, 104, 51), "较新", page > 0, "paper", 19)
	h._type(978, 803, "%d / %d" % [page + 1, pages], 19, BROWN, 90, 1, true)
	h._button("older", Rect2(1073, 770, 104, 51), "较早", page + 1 < pages, "paper", 19)
	h._button("back", Rect2(1192, 770, 198, 51), "回到航海桌", true, "action", 20)


static func _rose(h) -> void:
	var p := Vector2(1134, 486)
	var ink := Color("96512a22")
	for r in [94, 101, 123]:
		h.draw_circle(p, r, ink, false, 2, true)
	for i in 64:
		var d := Vector2.from_angle(i * TAU / 64)
		h.draw_line(p + d * 102, p + d * (123 if i % 4 == 0 else 111), ink, 2, true)
		if i % 4 == 0:
			var tip := p + d * (167 if i % 16 == 0 else (122 if i % 8 == 0 else 86))
			h.draw_colored_polygon([p, tip, p + d.rotated(.23) * 50], ink)
			h.draw_polyline([p, tip, p + d.rotated(-.23) * 50], ink, 1.6, true)


static func _cut(h, coords: Array, wash: Color, stroke := Color.TRANSPARENT) -> void:
	var path := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		path.append(Vector2(coords[i], coords[i + 1]))
	if wash.a > 0:
		h.draw_colored_polygon(path, wash)
		path.append(path[0])
	if stroke.a > 0:
		h.draw_polyline(path, stroke, 1.7, true)


# A two-masted coaster, lantern and headland in three inks. This frontispiece
# is decorative, independent of every course the player can sail.
static func _vignette(h) -> void:
	h.draw_set_transform(Vector2(210, 223))
	var ivory := Color("fff0c0")
	var dark := Color("214344")
	var wash := Color("38666a94")
	h.draw_circle(Vector2(334, 77), 43, Color("d8733caa"), true, -1, true)
	for i in 18:
		var a := Vector2.from_angle(-PI + i * PI / 17.)
		var p := Vector2(334, 77)
		h.draw_line(p + a * 47, p + a * (57 if i % 2 else 67), Color("b1582875"), 1.25, true)
	_cut(
		h,
		[2, 109, 30, 87, 55, 93, 89, 66, 106, 84, 148, 69, 177, 94, 192, 84, 215, 105, 270, 110],
		Color("58777563")
	)
	_cut(
		h,
		[
			219,
			111,
			257,
			96,
			281,
			101,
			303,
			90,
			333,
			105,
			368,
			94,
			397,
			95,
			413,
			80,
			453,
			89,
			481,
			70,
			511,
			109
		],
		Color("64796780")
	)
	_cut(
		h,
		[
			0,
			108,
			68,
			105,
			178,
			109,
			242,
			108,
			332,
			106,
			462,
			105,
			519,
			110,
			494,
			124,
			390,
			140,
			207,
			149,
			76,
			135,
			24,
			124
		],
		Color("255d5f4f")
	)
	for i in 104:
		var y := 108 + i * 13 % 43
		var half := int(229 - (y - 108) * 2.9)
		var x := 260 - half + i * 93 % (half * 2)
		h._line(x, y, 7 + (i * 29) % 33, ivory if i % 3 == 0 or abs(x - 324) < 22 else wash)
	h._line(6, 108, 512, dark)
	for p in [Vector2(230, 31), Vector2(257, 46), Vector2(209, 54)]:
		h.draw_polyline(
			[p + Vector2(-12, -5), p + Vector2(-5, -4), p, p + Vector2(3, -5), p + Vector2(10, -9)],
			dark,
			2,
			true
		)
	# Lantern, gallery, sloping masonry and a keeper's cottage.
	_cut(
		h,
		[352, 114, 377, 105, 388, 98, 405, 97, 418, 86, 460, 80, 475, 93, 499, 96, 518, 114],
		dark
	)
	_cut(h, [407, 91, 414, 36, 433, 36, 440, 88], ivory, dark)
	_cut(h, [421, 90, 429, 37, 433, 37, 440, 86], wash)
	for y in [46, 69]:
		_cut(
			h,
			[419 - y * .13, y, 428 + y * .13, y, 429 + y * .13, y + 10, 418 - y * .13, y + 10],
			RED
		)
	h.draw_rect(Rect2(413, 22, 21, 17), dark)
	h.draw_rect(Rect2(416, 24, 14, 11), GOLD)
	_cut(h, [408, 23, 423, 13, 439, 23], RED, dark)
	h.draw_line(Vector2(423, 14), Vector2(423, 9), dark, 2, true)
	h.draw_rect(Rect2(406, 35, 35, 4), dark)
	h.draw_rect(Rect2(447, 68, 22, 21), ivory)
	_cut(h, [443, 69, 458, 56, 474, 69], RED, dark)
	h.draw_rect(Rect2(455, 76, 5, 10), dark)
	for i in 12:
		var x := 392 + i * 8
		var y := 88 + absi(6 - i) * 3
		h.draw_line(Vector2(x, y), Vector2(x - 14, y + 10), Color("ffdd9899"), 1.2, true)
	# Standing rigging and sails.
	_cut(h, [32, 112, 76, 115, 125, 115, 163, 109, 199, 104, 177, 126, 67, 126, 50, 118], dark)
	h._line(60, 117, 115, GOLD)
	for x in range(76, 167, 13):
		h.draw_circle(Vector2(x, 122), 1.6, ivory)
	_cut(h, [177, 111, 219, 92, 206, 97], dark, dark)
	_cut(h, [38, 114, 93, 11, 152, 31, 209, 99], Color.TRANSPARENT, dark)
	for mast in [Vector2(93, 10), Vector2(151, 28)]:
		var x := int(mast.x)
		var y := int(mast.y)
		h.draw_line(mast, Vector2(x, 118), dark, 3, true)
		_cut(h, [x, y + 3, x - 17, y, x - 33, y + 4, x - 15, y + 6, x, y + 10], RED)
		for k in 2:
			var a := y + 17 + k * 35
			var b := a + 29 if k == 0 else 108
			var w := 19 + 5 * k
			h._line(x - w - 4, a, 2 * w + 8, dark)
			_cut(
				h,
				[
					x - w,
					a,
					x + w,
					a,
					x + w + 7,
					a + 14,
					x + w + 5,
					b,
					x + 3,
					b - 5,
					x - w,
					b - 2,
					x - w + 5,
					a + 12
				],
				ivory,
				dark
			)
			_cut(
				h,
				[
					x - w,
					a + 2,
					x - w + 11,
					a + 3,
					x - w + 15,
					a + 17,
					x - w + 9,
					b - 6,
					x - w + 2,
					b - 4,
					x - w + 6,
					a + 12
				],
				wash
			)
			for d in [3, 9, 15]:
				h.draw_line(
					Vector2(x + d, a + 3), Vector2(x + d + 4, b - 6), Color("94552371"), 1, true
				)
	_cut(h, [167, 50, 202, 97, 183, 103, 177, 76], ivory, dark)
	_cut(h, [66, 64, 61, 105, 26, 106], ivory, dark)
	h.draw_set_transform(Vector2.ZERO)
