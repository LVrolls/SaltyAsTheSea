extends RefCounted
## Shipboard tools are picked from their own recesses. They carry the same key
## letters at the village and at sea, even when their order changes.
const STORM = preload("res://art/cuts/storm.svg")
const PORT = preload("res://art/cuts/port.svg")
const ISLAND = preload("res://art/cuts/island.svg")
const BEACON = preload("res://art/cuts/beacon.svg")
const WOOD = preload("res://art/walnut.png")
const GOLD := Color("e4af59")
const LIT := Color("ffdf9b")
const WHITE := Color("fff2cb")
const COPPER := Color("99532a")
const BRONZE := Color("794222")
const INK := Color("281a14")
const VELVET := Color("113637")
const TEAL := Color("1c5853")
const RED := Color("9b351d")
const SHADE := Color("120a06a3")
const DECK := [
	["measure", "量尺", "R"],
	["loupe", "观物镜", "L"],
	["stamp", "印章", "P"],
	["journal", "日志", "J"],
	["people", "人物", ""],
	["trial", "试航", "B"]
]
const VILLAGE := [
	["loupe", "观物镜", "L"],
	["measure", "量尺", "R"],
	["stamp", "印章", "P"],
	["fleet", "船模", "G"],
	["practice", "推筹码", ""],
	["try_decks", "翻牌", "D"]
]


static func frame(h, r: Rect2, lining := VELVET) -> void:
	h._box(Rect2(r.position + Vector2(4, 7), r.size), SHADE, Color.TRANSPARENT, 13)
	h._box(r, BRONZE, INK, 12, 2)
	h._box(r.grow(-3), INK, GOLD, 9, 2)
	h.draw_texture_rect_region(WOOD, r.grow(-6), Rect2(34, 64, r.size.x - 12., r.size.y - 12.))
	h._box(r.grow(-7), Color("52220d55"), Color("ca8c53"), 5)
	h._box(r.grow(-11), INK, GOLD, 4, 1)
	h._box(r.grow(-14), lining, Color("120e0b"), 3)
	h.tabletop._wash(h, r.grow(-15), Color("ffe4af0d"), Color("08060b36"))


static func chest(h, village := false) -> void:
	var area := Rect2(1414, 257, 192, 311) if village else Rect2(-5, 524, 178, 252)
	var entries := VILLAGE if village else DECK
	frame(h, area)
	var inset := area.grow(-13)
	var cell := inset.size / Vector2(2, 3)
	for i in entries.size():
		var rect := Rect2(inset.position + cell * Vector2(i % 2, i / 2), cell)
		var item: Array = entries[i]
		var key: String = item[0]
		h.hits[key] = rect
		var over: bool = h.hover == key or (key == "loupe" and h._prop == "loupe")
		var c := rect.get_center()
		var p := c - Vector2(0, 11)
		if i >= 2:
			h._line(
				int(rect.position.x) + 3, int(rect.position.y), int(cell.x) - 6, Color("c0935173")
			)
		if over:
			h._box(rect.grow(-1), Color("40716a"), LIT, 5)
		var size := 1.14 if village else 1.
		h.draw_set_transform(p - Vector2(0, 4 if over else 0), 0, Vector2.ONE * size)
		_device(h, key)
		h.draw_set_transform(Vector2.ZERO)
		var label: String = item[1] + (" " + item[2] if item[2] else "")
		h._type(
			rect.position.x + 2,
			rect.end.y - 6,
			label,
			18 if village else 16,
			LIT if over else WHITE,
			rect.size.x - 4,
			1,
			true
		)
	for y in [area.position.y + 11, area.end.y - 11]:
		for x in [area.position.x + 11, area.end.x - 11]:
			h.tabletop._bolt(h, Vector2(x, y))


static func _circle(h, p: Vector2, r: float, c: Color) -> void:
	h.draw_circle(p, r, c, true, -1., true)


static func _glass(h) -> void:
	var center := Vector2(-6, -5)
	var handle := Vector2(21, 18)
	h.draw_line(Vector2(3, 4), handle + Vector2(1, 4), SHADE, 12., true)
	h.draw_line(Vector2(3, 4), handle, INK, 10., true)
	h.draw_line(Vector2(3, 4), handle, GOLD, 7., true)
	h.draw_line(Vector2(9, 8), Vector2(18, 15), RED, 7., true)
	h.draw_line(Vector2(4, 2), handle - Vector2(0, 2), LIT, 1., true)
	_circle(h, center + Vector2(2, 4), 18, SHADE)
	_circle(h, center, 18, INK)
	_circle(h, center, 17, GOLD)
	_circle(h, center, 14, BRONZE)
	_circle(h, center, 13, Color("74aeb0"))
	h.draw_arc(center, 16, PI, TAU - .3, 18, LIT, 2., true)
	h.draw_arc(center, 10, 3.4, 4.95, 18, WHITE, 2.6, true)
	h.draw_arc(center, 11, .25, 1.3, 15, Color("224e58"), 2.2, true)
	_circle(h, center + Vector2(6, -6), 1.8, WHITE)


static func _dividers(h) -> void:
	var c := Vector2(0, -12)
	h.draw_arc(c, 19., .76, 2.38, 24, COPPER, 3., true)
	h.draw_arc(c, 18., .76, 2.38, 24, LIT, 1.5, true)
	for side in [-1, 1]:
		var end := Vector2(side * 17, 21)
		h.draw_line(c + Vector2(3, 4), end + Vector2(3, 4), SHADE, 5., true)
		h.draw_line(c, end, WHITE, 2., true)
		var mid := c.lerp(end, .75)
		h.draw_line(c, mid, COPPER, 7., true)
		h.draw_line(c, mid, GOLD, 4., true)
		h.draw_line(c - Vector2(1, 1), mid - Vector2(1, 1), LIT, 1.4, true)
		h.draw_line(mid, mid + Vector2(-3 * side, -6), BRONZE, 1.6, true)
	h.draw_line(c, Vector2(0, -23), GOLD, 4., true)
	_circle(h, c, 7., INK)
	_circle(h, c, 6., GOLD)
	h.tabletop._bolt(h, c)


static func _stamp(h) -> void:
	h._box(Rect2(-16, 9, 37, 15), SHADE, Color.TRANSPARENT, 3)
	h._box(Rect2(-18, 13, 36, 7), RED, INK, 2)
	h._box(Rect2(-19, 6, 38, 10), GOLD, INK, 2)
	h._line(-15, 10, 30, LIT)
	h.draw_colored_polygon(
		[Vector2(-12, 6), Vector2(-4, -4), Vector2(4, -4), Vector2(12, 6)], COPPER
	)
	_circle(h, Vector2(0, -11), 12., INK)
	_circle(h, Vector2(0, -11), 11., Color("b34220"))
	h.draw_arc(Vector2(0, -11), 8., 3.5, 4.9, 12, Color("ffbc71"), 2.5, true)
	h._line(-6, 0, 12, GOLD)
	h.draw_line(Vector2(0, -1), Vector2(0, 5), GOLD, 3., true)


static func _journal(h) -> void:
	h._box(Rect2(-14, -16, 35, 41), SHADE, Color.TRANSPARENT, 4)
	h._box(Rect2(-17, -18, 35, 40), COPPER, INK, 3)
	h._box(Rect2(-12, -18, 29, 38), WHITE, BRONZE, 2)
	h._box(Rect2(-18, -22, 35, 39), RED, INK, 3)
	h._box(Rect2(-15, -19, 29, 33), Color.TRANSPARENT, GOLD, 2)
	h.draw_line(Vector2(-10, -20), Vector2(-10, 15), GOLD, 1., true)
	for y in [-14, 8]:
		h._line(-17, y, 7, LIT)
	h._diamond(Vector2(2, -3), 8, GOLD)
	h._diamond(Vector2(2, -3), 5, RED)
	h._diamond(Vector2(2, -3), 3, LIT)
	h.draw_colored_polygon(
		[Vector2(8, 17), Vector2(14, 17), Vector2(14, 24), Vector2(11, 21), Vector2(8, 24)], RED
	)


static func _device(h, key: String) -> void:
	match key:
		"loupe":
			_glass(h)
		"measure":
			_dividers(h)
		"stamp":
			_stamp(h)
		"journal":
			_journal(h)
		"people", "try_decks":
			for side in [-1, 1]:
				var p := Vector2(8 * side - 16, 3 * side - 17)
				h._box(Rect2(p + Vector2(2, 4), Vector2(34, 38)), SHADE, Color.TRANSPARENT, 3)
				h._box(Rect2(p, Vector2(34, 38)), WHITE, BRONZE, 2)
				if key == "people":
					h.draw_texture_rect(
						h.faces[(side + 1) / 2], Rect2(p + Vector2(2, 2), Vector2(30, 32)), false
					)
				else:
					h._box(
						Rect2(p + Vector2(2, 2), Vector2(30, 34)),
						RED if side > 0 else TEAL,
						GOLD,
						2
					)
					h.draw_texture_rect(
						BEACON, Rect2(p + Vector2(3, 5), Vector2(28, 28)), false, WHITE
					)
		"trial":
			_circle(h, Vector2(2, 3), 23., SHADE)
			_circle(h, Vector2.ZERO, 23., GOLD)
			_circle(h, Vector2.ZERO, 21., RED)
			h.draw_texture_rect(STORM, Rect2(-19, -18, 38, 38), false, WHITE)
		"practice":
			for i in 3:
				var p := Vector2(9 * i - 9, 5 - i * 5)
				_circle(h, p + Vector2(2, 4), 15., SHADE)
				_circle(h, p, 15., INK)
				_circle(h, p, 14., GOLD)
				_circle(h, p, 12., RED if i != 1 else TEAL)
				for j in 8:
					var u := Vector2.from_angle(j * TAU / 8.)
					h.draw_line(p + u * 9, p + u * 13, WHITE, 3., true)
				h._diamond(p, 6, WHITE)
		"fleet":
			h.draw_texture_rect(h.ICON.sail, Rect2(-37, -20, 74, 39), false)


# Cloth markers hang off the right edge, leaving the inkwell free to tap.
static func pennant(
	h, id: String, y: int, title: String, key: String, tint: Color, art: Texture2D
) -> void:
	var over: bool = h.hover == id
	var x := 1379. if over else 1387.
	var r := Rect2(x, y, 1610. - x, 54)
	h.hits[id] = r
	var cut := PackedVector2Array()
	for offset in [Vector2(-2, 6), Vector2.ZERO]:
		cut = PackedVector2Array(
			[
				r.position + offset,
				r.position + Vector2(14, 27) + offset,
				Vector2(x, r.end.y) + offset,
				r.end + offset,
				Vector2(r.end.x, y) + offset,
				r.position + offset
			]
		)
		h.draw_colored_polygon(cut, SHADE if offset else tint.lightened(.1) if over else tint)
	h.draw_polyline(cut, INK, 3., true)
	for i in [0, 1]:
		var a := Vector2(x + 9, y + 5 + 44 * i)
		h.draw_dashed_line(a, Vector2(1601, a.y), Color("fedba67d"), 1.3, 4., true, true)
		h.draw_line(a, Vector2(x + 20, y + 27), LIT, 1., true)
	h.draw_texture_rect(art, Rect2(x + 24, y + 7, 40, 40), false, WHITE)
	h._type(x + 68, y + 34, title, 20, WHITE, 94, 1, true)
	h._box(Rect2(x + 165, y + 12, 37, 30), Color("321c15a4"), GOLD, 5)
	h._type(x + 165, y + 33, key, 16, LIT, 37, 1, true)


static func letter(h, r: Rect2) -> void:
	h.hits["pilotage"] = r
	if h.hover == "pilotage":
		r.position.y -= 4
	h._box(Rect2(r.position + Vector2(2, 5), r.size), SHADE, Color.TRANSPARENT, 6)
	h._box(r, Color("efcf93"), INK, 5, 2)
	h._box(r.grow(-4), Color.TRANSPARENT, Color("bb8950"), 3)
	var c := r.position + Vector2(26, r.size.y * .5)
	for shift in [-1, 1]:
		h.draw_line(c + Vector2(-21, 18 * shift), c, Color("835838"), 1.2, true)
	_circle(h, c + Vector2(1, 3), 17., COPPER)
	_circle(h, c, 17., Color("c04320"))
	_circle(h, c, 14., RED)
	h.draw_texture_rect(BEACON, Rect2(c - Vector2(12, 12), Vector2(24, 24)), false, WHITE)
	h._type(r.position.x + 46, c.y + 6, "引水笺  I", 19, INK, r.size.x - 50, 1, true)


static func hint(h) -> void:
	if h.g.hand.held >= 0 or h.g.rack.dragging or h.g.pieces._kind >= 0 or h.g._drag != -1:
		return
	var key: String = h.hover
	var copy := ""
	match key:
		"measure_card":
			var lead: Dictionary = h.g.ruler.slips.sight_line(h.g)
			if lead:
				copy = "从你的题注起量，亲手摆船" if lead.reverse else "从船棋起量，落笔不改航线"
		"measure":
			copy = "在海图上量距、画弧"
			if h.g.story.inland():
				copy = "练习量距与摆船"
			elif h.v.phase == "sailing":
				copy += "、摆船"
		"loupe":
			copy = "放大看海图和船模"
		"journal":
			copy = "翻看航海日志和观测记录"
		"stamp":
			copy = "把木刻图章印在海图上"
		"people":
			copy = "找船员打听消息"
		"trial":
			copy = "暴风试航 · 不存档"
		"practice":
			copy = "练习用空舱换物资"
		"try_decks":
			copy = "试打机缘牌"
		"pilotage":
			copy = "替阿澜校灯，换取海图"
		_:
			if key == "" and h._prop != "":
				if h.g.story.inland() and not h.g.story.briefed and h._prop != "loupe":
					return
				copy = (
					{
						"lamp": "拨动灯芯",
						"ink": "蘸墨画图",
						"compass": "定航向",
						"journal": "翻开航海手册",
						"loupe": "拿起观物镜"
					}
					. get(h._prop, "")
				)
	if copy.is_empty():
		if not h.g.story.inland():
			_course_key(h)
		return
	# All tips live in the narrow margin above the chart, never atop a waypoint.
	var width: float = h.BOOK.get_string_size(copy, 0, -1, 18).x + 56.
	var r := Rect2(800 - width * .5, 154, width, 40)
	h._box(Rect2(r.position + Vector2(0, 3), r.size), SHADE, Color.TRANSPARENT, 6)
	h._box(r, INK, GOLD, 6)
	h._center(r, copy, 18, WHITE, true)
	for side in [-1, 1]:
		h._diamond(r.get_center() + Vector2((width * .5 - 15) * side, 0), 4, GOLD)


# A temporary key above the first chart, in the same recess as the tool hints.
# Never cover the captain's marks, or put anything on the printable sheet.
static func _course_key(h) -> void:
	var copy: String = h.g.Flow.chart_key(h.g)
	if copy.is_empty():
		return
	var width: float = h.BOOK.get_string_size(copy, 0, -1, 20).x + 86.
	var r := Rect2(800 - width * .5, 154, width, 40)
	h._box(Rect2(r.position + Vector2(1, 4), r.size), SHADE, Color.TRANSPARENT, 5)
	h._box(r, BRONZE, INK, 5, 2)
	h._box(r.grow(-3), Color("efce8d"), GOLD, 3)
	h.tabletop._wash(h, r.grow(-4), Color("fff6c581"), Color("ac5d2533"))
	for side in [-1, 1]:
		h.tabletop._bolt(h, r.get_center() + Vector2((width * .5 - 14) * side, 0))
	var p := r.position + Vector2(40, 20)
	if h.g.story.pending:
		for side in [-1, 1]:
			var arm := Vector2(10 * side, 9)
			h.draw_line(p - arm, p + arm, RED, 3.3, true)
	elif h.g.chart.route.is_empty():
		for i in 10:
			h.draw_arc(p, 11., i * TAU / 10., (i + .68) * TAU / 10., 4, TEAL, 2.2, true)
	else:
		_circle(h, p, 8., WHITE)
		h.draw_arc(p, 8., 0., TAU, 24, RED, 2.5, true)
		_circle(h, p, 3., RED)
		for i in 4:
			var v := Vector2.from_angle(i * PI / 2.)
			h.draw_line(p + v * 9., p + v * 13., RED, 2., true)
	h._type(r.position.x + 60, r.position.y + 27, copy, 20, INK, width - 86, 1, true)
