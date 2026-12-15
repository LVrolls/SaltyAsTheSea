extends RefCounted
## The two seated controls are drawn in the same coordinates as their hit areas.
const WOOD = preload("res://art/walnut.png")
const INK := Color("32231b")
const OXIDE := Color("973d24")
const TEAL := Color("164447")
const CREAM := Color("fff0bf")
const BRASS := Color("dea14f")
const DAWN := Color("ffdc88")
const COPPER := Color("955122")
const SHADE := Color("1c100c99")


func draw_footer(h: Control) -> void:
	_deck(h)
	_helm(h)


func _coin(h, p: Vector2, r: float, col: Color) -> void:
	h.draw_circle(p, r, col, true, -1., true)


func _rim(h, p: Vector2, r: float, col: Color, line := 1.) -> void:
	h.draw_circle(p, r, col, false, line, true)


func _bolt(h, p: Vector2) -> void:
	_coin(h, p, 5., INK)
	_coin(h, p, 4., COPPER)
	_coin(h, p - Vector2(0, 1), 3., DAWN)
	h.draw_line(p + Vector2(-2, 1), p + Vector2(2, -2), INK, 1.5, true)


# A directional wash over the paper, brass and enamel. Leave the rim exposed.
func _wash(h, r: Rect2, light: Color, shade: Color) -> void:
	var half := light.lerp(shade, .5)
	h.draw_polygon(
		[r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)],
		[light, half, shade, half]
	)


func _deck(h) -> void:
	var active: bool = h.hover == "decks"
	var face := Rect2(15, 790, 313, 181)
	h.hits["decks"] = Rect2(12, 786, 330, 203)
	h._box(Rect2(22, 801, 320, 188), SHADE, Color.TRANSPARENT, 14)
	for i in range(5, 0, -1):
		var page := Rect2(face.position + Vector2(i * 2., i * 3.), face.size)
		h.draw_set_transform(page.get_center(), deg_to_rad([0., .4, -.6, -.15, .7, .2][i]))
		page.position = -page.size * .5
		h._box(page, Color("ad7740") if i % 2 == 0 else Color("dfbc87"), INK, 13)
		h._line(-141, 88, 278, Color("ffe49c"))
	h.draw_set_transform(Vector2.ZERO)
	if active:
		face.position.y -= 4
	h.draw_set_transform(face.position)
	var r := Rect2(Vector2.ZERO, face.size)
	h._box(r, Color("ffefc8") if active else Color("efdaa8"), INK, 13, 2)
	_wash(h, r.grow(-6), Color("fff9d969"), Color("ae592b29"))
	h._box(r.grow(-5), Color.TRANSPARENT, Color("a2703f"), 9, 1)
	h._box(r.grow(-9), Color.TRANSPARENT, Color("ad835655"), 6, 1)
	for i in 52:
		var pos := Vector2(11 + i * 53 % 278, 10 + i * 37 % 161)
		h.draw_line(pos, pos + Vector2(4 + i % 8, -1), Color("90562224"), 1.)
	for side in [0, 1]:
		for i in 7:
			var z := Vector2(11 if side == 0 else 302, 144 + i * 4)
			h.draw_line(
				z,
				z + Vector2((28 - i * 4) * (1 - side * 2), 26 - i * 4),
				Color("835c393d"),
				1.,
				true
			)
	var stamp := OXIDE if h.v.event_key in ["storm", "pirate", "beast"] else TEAL
	h._line(14, 57, 285, stamp)
	h._line(14, 60, 285, Color("996035"))
	h._diamond(Vector2(153, 58), 5, stamp)
	# Engraved anchor seal.
	var c := Vector2(38, 32)
	_coin(h, c, 21., stamp)
	_rim(h, c, 18., DAWN)
	_rim(h, c + Vector2(0, -9), 3., CREAM, 2.)
	h.draw_line(c + Vector2(0, -6), c + Vector2(0, 11), CREAM, 2.5, true)
	h.draw_line(c + Vector2(-7, -3), c + Vector2(7, -3), CREAM, 2., true)
	h.draw_arc(c, 11., .19, PI - .19, 16, CREAM, 2., true)
	for s in [-1, 1]:
		h._diamond(c + Vector2(11 * s, 3), 3, CREAM)
	h._type(66, 41, h.v.event_title, 24, stamp, 125, 0, true)
	# Fold-over tab, deliberately proud of the card edge.
	h.draw_colored_polygon([Vector2(313, 46), Vector2(322, 49), Vector2(313, 55)], INK)
	h._box(Rect2(194, 17, 128, 34), SHADE, Color.TRANSPARENT, 3)
	h._box(Rect2(194, 14, 128, 35), OXIDE.lightened(.11) if active else OXIDE, INK, 3)
	_wash(h, Rect2(198, 17, 120, 29), Color("f4be7c33"), Color("3e0e0440"))
	h._line(198, 17, 120, BRASS)
	h._line(198, 46, 120, BRASS)
	h._type(205, 38, "翻看牌堆", 17, CREAM, 84, 0, true)
	for x in [290, 295]:
		h.draw_polyline([Vector2(x, 26), Vector2(x + 5, 31), Vector2(x, 36)], DAWN, 2., true)
	_rows(h, h.g.nav.hint, 83, INK)
	h._line(18, 114, 119, Color("93633091"))
	h._line(176, 114, 119, Color("93633091"))
	h.draw_polyline(
		[
			Vector2(143, 114),
			Vector2(151, 109),
			Vector2(162, 109),
			Vector2(170, 114),
			Vector2(162, 119),
			Vector2(151, 119),
			Vector2(143, 114)
		],
		TEAL,
		1.5,
		true
	)
	_coin(h, Vector2(156.5, 114), 4., TEAL)
	_coin(h, Vector2(157.5, 113), 1., CREAM)
	var observation: String = h.g.story.sight if h.g.story.sight != "" else h.v.event_text
	if h.g.action_result != "" and h.g.story.sight == "":
		observation = h.g.action_result
	_rows(h, observation, 140, TEAL)
	h.draw_set_transform(Vector2.ZERO)


func _rows(h, text: String, y: int, color: Color) -> void:
	# Aim for two balanced lines, reducing the font only on very long sightings.
	var font: Font = h.BODY
	var width := 275.
	var split := text.length()
	if font.get_string_size(text, 0, -1, 17).x > width:
		split = ceili(text.length() * .5)
		for i in range(1, text.length() - 1):
			if "，。·；".contains(text[i]) and abs(i - split) < 4:
				split = i if text[i] == "·" else i + 1
				break
		while split < text.length() and "，。！？".contains(text[split]):
			split += 1
	else:
		y += 9
	h._type(19, y, text.left(split).strip_edges(), 17, color, width)
	if split < text.length():
		h._type(19, y + 21, text.substr(split).strip_edges(), 17, color, width)


func _prompt(h, port: bool, ready: bool) -> String:
	if port:
		return "补给耗尽，请靠港卸货" if h.v.food == 0 else "已到港，可卸货结算"
	if h.g.story.pending:
		return "根据左侧线索，点图摆船"
	if h.g.chart.route.is_empty():
		return "在图上点选下一段目标"
	if h.v.ap == 2:
		return "先打出一张消耗行动点的牌"
	if not ready:
		return "请检查航程和补给"
	if h.v.food == 1:
		return "补给仅余一份，尽快靠港"
	if h._cruise_hint:
		return "加速只缩短航行动画"
	return "航程 %.1f 海里   ·   补给 −1" % h.g.remaining()


func _helm(h) -> void:
	var port: bool = h.g.nav.port != ""
	var ready: bool = h.g.can_sail()
	var plate := Rect2(1259, 789, 326, 193)
	h._box(Rect2(1260, 796, 328, 193), SHADE, Color.TRANSPARENT, 22)
	h._box(plate, Color("5c311c"), INK, 17, 4)
	h._box(plate.grow(-4), COPPER, BRASS, 14, 2)
	h.draw_texture_rect_region(WOOD, plate.grow(-7), Rect2(370, 111, 553, 310))
	h._box(plate.grow(-6), Color("60321840"), INK, 10, 3)
	h._box(plate.grow(-10), Color.TRANSPARENT, Color("ffc876a3"), 7)
	for x in [1277, 1567]:
		_bolt(h, Vector2(x, 963))
	# Brass nameplate and recessed screws.
	var label := Rect2(1273, 803, 298, 40)
	h._box(Rect2(1273, 806, 298, 40), SHADE, Color.TRANSPARENT, 8)
	h._box(label, COPPER, INK, 7, 2)
	h._box(label.grow(-3), Color("efc77c"), DAWN, 5, 2)
	_wash(h, label.grow(-5), Color("ffe8ad64"), Color("a8652832"))
	h._line(1281, 839, 281, Color("a9682a"))
	for x in [1286, 1557]:
		_bolt(h, Vector2(x, 823))
	h._center(label.grow(-16), _prompt(h, port, ready), 18, INK, true)
	var action := "dock" if port else "step"
	var c := Vector2(1347, 909)
	_wheel(h, c, action, ready or port)
	var fast := Rect2(1422, 857, 143, 51)
	var quit := Rect2(1422, 916, 143, 40)
	if port:
		_key(h, Rect2(1422, 865, 143, 76), "step", "继续航行", ready)
	else:
		h._cruise_area = fast
		_key(h, fast, "cruise", "加速   F", ready)
		_key(h, quit, "retire", "结束本轮", true)


func _wheel(h, c: Vector2, id: String, enabled: bool) -> void:
	var over: bool = h.hover == id and enabled
	if enabled:
		h.hits[id] = Rect2(c - Vector2(58, 57), Vector2(116, 114))
	_coin(h, c + Vector2(0, 5), 56., SHADE)
	for i in 8:
		var u := Vector2.from_angle(i * TAU / 8. + .3927)
		var a := c + u * 46
		var tip := c + u * 65
		h.draw_line(a, tip, INK, 12., true)
		h.draw_line(a, tip, COPPER, 8., true)
		h.draw_line(a - Vector2(1, 1), tip - Vector2(1, 1), DAWN, 2.5, true)
		_coin(h, tip, 6., INK)
		_coin(h, tip, 4.5, BRASS)
		_coin(h, tip - Vector2(1, 1), 2.4, DAWN)
	_coin(h, c, 57., INK)
	_coin(h, c, 54., BRASS)
	_coin(h, c, 50., Color("84421e"))
	_rim(h, c, 51., DAWN)
	for i in 8:
		var at := c + Vector2.from_angle(i * TAU / 8.) * 50.
		_coin(h, at, 3.5, INK)
		_coin(h, at, 2., BRASS)
	_coin(h, c, 46., INK)
	_coin(h, c, 43., Color("5b2719"))
	var pressed: bool = over and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	c.y -= 0 if pressed else (5 if over else 3)
	var top := Color("b33c20") if enabled else Color("745848")
	if over:
		top = top.lightened(.14)
	_coin(h, c, 42., top)
	_rim(h, c, 40., DAWN if enabled else BRASS, 2.)
	_rim(h, c, 36., Color("ffdf8c75"))
	h.draw_arc(c, 46., PI * 1.12, PI * 1.65, 22, Color("fff0b68a"), 2., true)
	h.draw_arc(c, 37., PI * 1.08, PI * 1.85, 24, Color("ffe7ad99"), 2., true)
	h.draw_arc(c, 38., .35, 2.65, 24, Color("67201099"), 3., true)
	var fg := CREAM if enabled else Color("d8bf9f")
	var dock := id == "dock"
	h._center(Rect2(c - Vector2(35, 26), Vector2(70, 31)), "靠港" if dock else "航行", 24, fg, true)
	h._center(Rect2(c + Vector2(-29, 3), Vector2(58, 24)), "卸货" if dock else "空格", 15, fg)


func _key(h, r: Rect2, id: String, title: String, enabled: bool) -> void:
	var over: bool = enabled and h.hover == id
	if enabled:
		h.hits[id] = r
	h._box(Rect2(r.position + Vector2(0, 4), r.size), SHADE, Color.TRANSPARENT, 7)
	h._box(r, COPPER, INK, 8, 2)
	var face := r.grow(-3)
	face.position.y -= (
		0 if over and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else (5 if over else 3)
	)
	h._box(face, BRASS, DAWN, 6, 1)
	var col := TEAL if id != "retire" else Color("643b27")
	if not enabled:
		col = Color("6e5947")
	h._box(face.grow(-4), col.lightened(.13) if over else col, INK, 4, 1)
	_wash(h, face.grow(-6), Color("fff0cd21"), Color("210e0736"))
	if id == "cruise":
		for x in [12, 19]:
			var p := face.position + Vector2(x, face.size.y * .5)
			h.draw_polyline(
				[p + Vector2(0, -6), p + Vector2(6, 0), p + Vector2(0, 6)],
				DAWN if enabled else BRASS,
				2.6,
				true
			)
		face.position.x += 12
	h._center(
		face, title, 20 if id != "retire" else 17, CREAM if enabled else Color("d8bf9f"), true
	)
