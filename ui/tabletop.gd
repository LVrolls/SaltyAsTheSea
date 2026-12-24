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
	h.hits["measure_card"] = Rect2(29, 926, 285, 34)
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
	# The compass shows the reported drift, never the course or the ship's position.
	var hint: String = h.g.nav.hint
	var current := hint.get_slice(" · ", 0)
	var direction: int = h.HEADINGS.find(current.left(-2))
	if direction >= 0 and current.right(2) in ["缓流", "急流"]:
		_flow(h, direction, current.ends_with("急流"))
		var title: String = h.v.event_title
		if hint.contains("引水员领过旧河道"):
			title += " · 旧河道"
		h._type(68, 29, title, 18, stamp, 122, 0, true)
		h._type(68, 51, "上段", 16, INK, 33, 0, true)
		h._type(106, 51, current, 20, OXIDE, 84, 0, true)
	else:
		_anchor(h, stamp)
		h._type(66, 41, h.v.event_title, 24, stamp, 125, 0, true)
	# Fold-over tab, deliberately proud of the card edge.
	h.draw_colored_polygon([Vector2(313, 46), Vector2(322, 49), Vector2(313, 55)], INK)
	h._box(Rect2(194, 17, 128, 34), SHADE, Color.TRANSPARENT, 3)
	h._box(Rect2(194, 14, 128, 35), OXIDE.lightened(.11) if active else OXIDE, INK, 3)
	_wash(h, Rect2(198, 17, 120, 29), Color("f4be7c33"), Color("3e0e0440"))
	h._line(198, 17, 120, BRASS)
	h._line(198, 46, 120, BRASS)
	h._type(205, 38, "牌匣 D · %d" % h.v.discards.size(), 17, CREAM, 84, 0, true)
	for x in [290, 295]:
		h.draw_polyline([Vector2(x, 26), Vector2(x + 5, 31), Vector2(x, 36)], DAWN, 2., true)
	# Keep the whole report after the current, including any resupply at port.
	var report := hint.split(" · ", true, 1)[-1]
	var both: bool = h.g.story.sight != "" and h.g.action_result != ""
	_lookout(h, report, both)
	_observation(h, both)
	_scale(h)
	h.draw_set_transform(Vector2.ZERO)


func _anchor(h, stamp: Color) -> void:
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


func _flow(h, direction: int, swift: bool) -> void:
	var c := Vector2(39, 33)
	var ink := OXIDE if swift else TEAL
	_coin(h, c, 23., ink)
	_rim(h, c, 21., BRASS, 1.5)
	for i in 16:
		var spoke := Vector2.from_angle(i * PI / 8.)
		h.draw_line(c + spoke * (16 if i % 4 == 0 else 18), c + spoke * 20., DAWN, 1., true)
	var u := Vector2.from_angle(direction * PI / 4.)
	var v := u.orthogonal()
	var tail := c - u * 14.
	var tip := c + u * 17.
	h.draw_line(tail, c + u * 5., CREAM, 4., true)
	for side in [-1, 1]:
		var wing: Vector2 = v * side
		h.draw_colored_polygon(
			[tip, c - u * 2. + wing * 10., c + u * 2.], CREAM if side == 1 else BRASS
		)
		for k in 2:
			var barb := tail + u * (4. + k * 5.)
			h.draw_line(barb, barb - u * 4. + wing * 5., DAWN, 2., true)


func _lookout(h, report: String, both: bool) -> void:
	var label := "现在可见"
	var color := TEAL
	var clue := report.trim_suffix("。").trim_prefix("引水员领过旧河道，")
	if clue.begins_with("途中见"):
		label = "途中见"
		color = OXIDE
		clue = clue.trim_prefix("途中见")
	elif clue.begins_with("未见陆地，"):
		label = "未见陆地"
		color = Color("684a34")
		clue = clue.trim_prefix("未见陆地，")
	elif clue.contains("海界"):
		label = "海界"
		color = OXIDE
	elif clue.begins_with("已抵") or clue.begins_with("引水员领回"):
		label = "到港"
		clue = clue.replace("引水员领回", "已回").replace("已补满粮", "补给已满")
	elif clue == "已过故乡西岸":
		label = "引水员"
	elif h.v.event_key == "start":
		label = "白帆港"
	var tag := Rect2(15, 63, 75, 20) if both else Rect2(15, 65, 75, 26)
	h._box(tag, color, Color.TRANSPARENT, 2)
	h._center(tag, label, 16, CREAM, true)
	h._type(97, tag.get_center().y + 7, clue, 19, INK, 202, 0, true)
	h._line(15, 119 if both else 96, 283, Color("99603599"))


func _observation(h, both: bool) -> void:
	var sight: String = h.g.story.sight
	if not sight.is_empty():
		# When two cards are in play, reserve the last line for the other result.
		var y := 85 if both else 101
		h._box(Rect2(15, y, 75, 33), Color("fff5c075"), TEAL, 2, 2)
		h._type(46, y + 23, "观测", 17, TEAL, 39, 0, true)
		var eye := Vector2(31, y + 16)
		for side in [-1, 1]:
			h.draw_polyline(
				[
					eye + Vector2(-10, 0),
					eye + Vector2(-4, 5 * side),
					eye + Vector2(4, 5 * side),
					eye + Vector2(10, 0)
				],
				TEAL,
				1.5,
				true
			)
		_coin(h, eye, 3., TEAL)
		h._type(97, y + 13, sight.get_slice(" · ", 0), 17, TEAL, 202)
		h._type(97, y + (31 if both else 33), sight.get_slice(" · ", 1), 17, TEAL, 202)
		if not both:
			return
	var note: String = h.g.action_result if h.g.action_result != "" else h.v.event_text
	if h.v.event_key == "start" and h.v.ap == 2 and h.g.action_result == "":
		note = "可按 3 捞起浮箱，得一份货物"
	h._type(15, 135 if both else 124, note.trim_suffix("。"), 17, INK, 283, 1)


func _scale(h) -> void:
	# Printed scale, inside the original deck face. The strip doubles as a handle for the ruler.
	var lead: Dictionary = h.g.ruler.slips.sight_line(h.g)
	if lead:
		var inset := Rect2(14, 137, 285, 31)
		var hot: bool = h.hover == "measure_card"
		h._box(Rect2(14, 140, 285, 32), COPPER, INK, 5, 2)
		if hot:
			inset.position.y -= 2
		h._box(inset, Color("ffda92") if hot else Color("edb664"), INK, 5, 2)
		_wash(h, inset.grow(-3), Color("ffe4a575"), Color("8e350c60"))
		h._box(inset.grow(-3), Color.TRANSPARENT, CREAM if hot else BRASS, 3, 1)
		for x in [29., 284.]:
			_bolt(h, Vector2(x, inset.get_center().y))
		h._center(inset.grow_individual(-24, 0, -24, 0), lead.label, 19, INK, true)
		return
	h._box(
		Rect2(14, 140, 285, 29), TEAL.lightened(.16) if h.hover == "measure_card" else TEAL, INK, 3
	)
	for x in [20, 260]:
		for i in 7:
			var point := Vector2(x + i * 5, 144)
			h.draw_line(point, point + Vector2.DOWN * (11 if i % 3 == 0 else 6), BRASS, 1.5, true)
		h._line(x, 162, 30, BRASS)
	h._box(Rect2(65, 144, 24, 21), DAWN, INK, 3)
	h._center(Rect2(65, 144, 24, 21), "R", 16, TEAL, true)
	h._type(96, 161, "量距  ·  辨方位", 17, CREAM, 158, 0, true)


func _prompt(h, ready: bool, coast: bool) -> String:
	if h.g.blocked_hint != "":
		return h.g.blocked_hint
	if h.hover == "retire":
		return "放弃后，货物全部丢失" if h.v.loot else "放弃航次，返回母港"
	if h.hover == "step" and ready:
		return "航行到下回合 · 补给 −1"
	if h._cruise_hint and coast:
		return "跳过出牌 · 补给 −1"
	if h._cruise_hint and ready and h.g.nav.port == "" and h.v.food > 1:
		return "加速只缩短航行动画"
	return h.g.sail_hint()


func _helm(h) -> void:
	var port: bool = h.g.nav.port != ""
	var ready: bool = h.g.can_sail()
	var coast: bool = h.g.can_coast()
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
	h._center(label.grow_individual(-18, -3, -18, -3), _prompt(h, ready, coast), 22, INK, true)
	var next := "摆船" if h.g.story.pending else ("定向" if h.g.chart.route.is_empty() else "出牌")
	var action := "dock" if port else ("step" if ready else "helm_help")
	var title := "靠港" if port else ("航行" if ready else next)
	var c := Vector2(1347, 909)
	_wheel(h, c, action, title)
	var fast := Rect2(1422, 857, 143, 51)
	var quit := Rect2(1422, 916, 143, 40)
	if port:
		var onward := Rect2(1422, 865, 143, 76)
		if ready or h.v.food == 0:
			_key(h, onward, "step", "继续航行", ready)
		else:
			_key(h, onward, "helm_help", "续航先" + next, true)
	else:
		h._cruise_area = fast
		if h.g.can_restore_course():
			_key(h, fast, "restore_course", "撤销挪船", true)
		elif coast:
			_key(h, fast, "coast", "弃牌快航  F", true)
		else:
			_key(h, fast, "cruise", "加速   F", ready)
		_key(h, quit, "retire", "放弃航次", true)


func _wheel(h, c: Vector2, id: String, title: String) -> void:
	var over: bool = h.hover == id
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
	var top := TEAL if id == "helm_help" else Color("b33c20")
	if over:
		top = top.lightened(.14)
	_coin(h, c, 42., top)
	_rim(h, c, 40., DAWN, 2.)
	_rim(h, c, 36., Color("ffdf8c75"))
	h.draw_arc(c, 46., PI * 1.12, PI * 1.65, 22, Color("fff0b68a"), 2., true)
	h.draw_arc(c, 37., PI * 1.08, PI * 1.85, 24, Color("ffe7ad99"), 2., true)
	h.draw_arc(c, 38., .35, 2.65, 24, Color("67201099"), 3., true)
	h._center(Rect2(c - Vector2(35, 26), Vector2(70, 31)), title, 24, CREAM, true)
	h._center(
		Rect2(c + Vector2(-29, 3), Vector2(58, 24)),
		"卸货" if id == "dock" else ("提示" if id == "helm_help" else "空格"),
		15,
		CREAM
	)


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
	if id in ["cruise", "coast"]:
		for x in [12, 19]:
			var p := face.position + Vector2(x, face.size.y * .5)
			h.draw_polyline(
				[p + Vector2(0, -6), p + Vector2(6, 0), p + Vector2(0, 6)],
				DAWN if enabled else BRASS,
				2.6,
				true
			)
		face = face.grow_side(SIDE_LEFT, -20)
	var size := 17 if id == "retire" else (18 if id == "coast" else 20)
	h._center(face, title, size, CREAM if enabled else Color("d8bf9f"), true)
