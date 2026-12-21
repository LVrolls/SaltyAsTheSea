extends "res://game/heirloom.gd"
## Folded on the quay, unfolded on its own reading board.
const Seal = preload("res://ui/pilot_stamp.gd")
const Case = preload("res://ui/folio_case.gd")
const INK := Color("163e48")
const RED := Color("99321d")
const GILT := Color("edbf71")
const PALE := Color("fff1cd")
const TOKEN := Rect2(12, 554, 186, 176)


func token(h, r, place := TOKEN.position) -> void:
	var over: bool = h.hover == "heirloom"
	var origin: Vector2 = place + Vector2(5, 32) - Vector2(0, 6 if over else 0)
	h.draw_set_transform(origin, -.115)
	# The four pleats cast different shadows on the walnut. Another two
	# engraved sheets peek out between the cover and the cotton tie.
	var edge := PackedVector2Array(
		[
			Vector2(0, 0),
			Vector2(40, -6),
			Vector2(81, 0),
			Vector2(122, -5),
			Vector2(164, 0),
			Vector2(164, 95),
			Vector2(122, 90),
			Vector2(81, 95),
			Vector2(40, 89),
			Vector2(0, 95)
		]
	)
	for row in [
		[6, 19, "1d0c05a0"],
		[3, 13, "5b2d11"],
		[3, 11, "dba968"],
		[-1, 7, "8a5633"],
		[-1, 5, "f0d398"],
		[0, 2, "6c391d"]
	]:
		h.draw_colored_polygon(Transform2D(0, Vector2(row[0], row[1])) * edge, Color(row[2]))
	for i in 4:
		var panel := [edge[i], edge[i + 1], edge[8 - i], edge[9 - i]]
		var tone := Color(["f7e0aa", "d7b17a", "ffeab9", "e3c58d"][i])
		h.draw_colored_polygon(panel, tone.lightened(.13) if over else tone)
		var p := edge[i]
		var end := edge[i + 1]
		for d in [6., 9., 85., 88.]:
			var c := RED if d in [6., 88.] else INK
			h.draw_line(p + Vector2(0, d), end + Vector2(0, d), c, 1.15, true)
		h.draw_line(p, p + Vector2(0, 95), PALE, 1.4, true)
		h.draw_line(end, end + Vector2(0, 95), Color("884a1963"), 1.7, true)
	var hub := Vector2(33, 42)
	for tip in [
		Vector2(83, 9), Vector2(164, 30), Vector2(164, 62), Vector2(111, 82), Vector2(51, 80)
	]:
		h.draw_line(hub, tip, Color(INK, .38), 1., true)
	for j in 18:
		var p := Vector2(5 + (67 * j) % 155, 12 + (47 * j) % 67)
		h.draw_line(p, p + Vector2(6, -1), Color(RED, .18), 1.4, true)
	_rose(h, hub)
	_sample(h, r._g.chart)
	# Woven red tape and an embossed lighthouse seal.
	for band in [
		[-1, 23, "4c201a80"],
		[-2, 20, "772715"],
		[-1, 16, "ac3823"],
		[1, 1, "efb467"],
		[12, 1, "efb467"]
	]:
		h.draw_rect(Rect2(123 + band[0], -5, band[1], 106), Color(band[2]))
	h.draw_colored_polygon(
		[
			Vector2(121, 61),
			Vector2(141, 60),
			Vector2(150, 115),
			Vector2(138, 109),
			Vector2(129, 117)
		],
		RED
	)
	Seal.draw(h, Vector2(130, 62), 0)
	h.draw_set_transform(Vector2.ZERO)
	var tag := Rect2(place + Vector2(6, 125), Vector2(168, 48))
	h._tab(
		"heirloom",
		tag,
		"展开大地图  M" if over else "大地图  M",
		Color("914023") if over else Color("174544"),
		20
	)
	h.hits["heirloom"] = Rect2(place, TOKEN.size)


func _rose(h, center: Vector2) -> void:
	h.draw_circle(center, 18., Color("f9de9d"), true, -1., true)
	h.draw_circle(center, 17., RED, false, 1.3, true)
	h.draw_circle(center, 14., INK, false, 1., true)
	for j in 8:
		var v := Vector2.from_angle(j * PI / 4)
		var tip := center + v * (24 if j % 2 == 0 else 13)
		var base := center + v * 4
		var c := RED if j == 6 else INK
		h.draw_colored_polygon([center, base + v.orthogonal() * 4., tip], c)
		h.draw_polyline([center, base - v.orthogonal() * 4., tip], c, 1., true)
	h.draw_circle(center, 2.6, GILT)


func _sample(h, chart: Chart) -> void:
	# A real pen stroke peeks out. Fit only the last line to this pleat
	# and cap its sample count even for a long ruler tracing.
	var patch := Rect2(62, 25, 41, 41)
	if not chart.strokes.is_empty() and chart.strokes[-1].size() >= 2:
		var stroke := chart.strokes[-1]
		var line := PackedVector2Array()
		var bounds := Rect2(stroke[0], Vector2.ZERO)
		for i in mini(48, stroke.size()):
			var p := stroke[roundi(float(i) * (stroke.size() - 1) / mini(47, stroke.size() - 1))]
			bounds = bounds.expand(p)
			line.append(p)
		var scale := 40. / maxf(.001, maxf(bounds.size.x, bounds.size.y))
		for i in line.size():
			line[i] = patch.get_center() + (line[i] - bounds.get_center()) * scale
		h.draw_polyline(line, INK, 2.4, true)
	if not chart.marks.is_empty():
		var mark := chart.marks[-1]
		if mark.has("cut") and not mark.caption:
			var stamp := Rect2(69, 56, 25, 25) if chart.strokes else patch
			h.draw_texture_rect(Chart.Cut.FILES[mark.cut], stamp, false, Chart.Cut.INKS[mark.dye])
			return
		h._type(53, 79, mark.name.left(4), 13, RED, 62, 1, true)
	if chart.strokes.is_empty() and not chart.pins.is_empty():
		h.g.pieces._icon(h, chart.pins[-1].kind, patch.get_center(), 24.)
	elif chart.strokes.is_empty():
		h.draw_dashed_line(Vector2(60, 59), Vector2(101, 27), RED, 2., 5., true, true)
		h._diamond(Vector2(60, 59), 4, INK)
		h._diamond(Vector2(101, 27), 5, RED)


func _page_tab(h, i: int) -> void:
	var key := "heirloom_page%d" % i
	var id := Folio.sheet(i)
	var active := id == leaf.page
	var over: bool = h.hover == key
	var box := Rect2(1240 + (i % 3) * 96, 242 + floori(i / 3.) * 91, 88, 83)
	h.hits[key] = box
	var panel: Color = RED if active else (h.WATER if over else Color("24494a"))
	h._box(box, panel, GILT if active or over else Color("65807b"), 4, 2)
	var mini := Rect2(box.position + Vector2(6, 6), Vector2(76, 42))
	h.draw_rect(mini, PALE if active or over else Color("e5c38f"))
	h.draw_rect(mini.grow(-3), Color(RED, .62), false, 1., true)
	var field := mini.grow(-6)
	var rose := field.position + Vector2(56, 7)
	h.draw_line(rose, field.position, Color(INK, .23), 1., true)
	h.draw_line(rose, field.end - Vector2(61, 0), Color(RED, .34), 1., true)
	h.draw_line(rose, field.end - Vector2(28, 0), Color(INK, .25), 1., true)
	h.draw_circle(rose, 4.2, Color(INK, .55), false, 1., true)
	for k in 4:
		var v := Vector2.from_angle(k * PI * .5)
		h.draw_line(rose, rose + v * 6., Color(RED if k == 3 else INK, .75), 1.25, true)
	# A pan across a seam lights the visible part of both adjacent sheets.
	var window := field.size * Chart.MIN_ZOOM / leaf.magnification
	var mid := field.get_center() + (leaf.view_center - Atlas.center(id)) * field.size / Atlas.SIZE
	var boundary := field.intersection(Rect2(mid - window * .5, window))
	if boundary.has_area():
		h.draw_rect(boundary, Color(RED, .18))
		h.draw_rect(boundary, RED, false, 1.6, true)
	for p in dots[i]:
		var point: Vector2 = field.get_center() + p * field.size
		h.draw_circle(point, 3.7, INK, true, -1., true)
		h.draw_circle(point, 2.2, GILT, true, -1., true)
	h._type(box.position.x, box.end.y - 10, Atlas.title(id), 19, PALE, box.size.x, 1, true)


func _index(h) -> void:
	h._type(1243, 211, "九海索引", 27, GILT, 160, 0, true)
	h._type(1406, 210, "按 1 至 9", 17, h.FOAM, 112, 2)
	for i in 9:
		_page_tab(h, i)
	h._line(1243, 531, 276)
	h._type(1243, 579, "我的手记", 25, GILT, 158, 0, true)
	h._type(1386, 578, "共 %d 处" % notes.size(), 19, PALE, 132, 2)
	var text := (
		"墨线 %d   题注与图章 %d   棋子 %d" % [leaf.strokes.size(), leaf.marks.size(), leaf.pins.size()]
	)
	h._type(1244, 621, text, 19, h.FOAM, 274)
	if notes.is_empty():
		h._wrap(1244, 679, "出海后，在图上画一座岛、写个地名，或摆下第一枚棋子。", 20, PALE, 271)
		return
	if cursor >= 0:
		h._type(1244, 689, "%d  /  %d" % [cursor + 1, notes.size()], 18, GILT, 91)
		h._type(1340, 690, notes[cursor].name, 23, PALE, 178, 2, true)
	else:
		h._type(1244, 689, "沿着墨迹找回走过的海。", 20, PALE, 274)
	if notes.size() > 1 and cursor >= 0:
		h._button("heirloom_prior", Rect2(1243, 729, 131, 65), "上一处", true, "quiet", 20)
		h._button("heirloom_note", Rect2(1387, 729, 132, 65), "下一处", true, "chosen", 20)
	else:
		var label := "定位手记"
		if cursor >= 0:
			label = "细看这一处" if leaf.magnification < 3. else "看看周边"
		h._button("heirloom_note", Rect2(1243, 729, 276, 65), label, true, "chosen", 21)


func _controls(h) -> void:
	h._button("heirloom_prev", Rect2(72, 840, 138, 62), "←  上一页", true, "quiet", 20)
	h._button("heirloom_next", Rect2(222, 840, 138, 62), "下一页  →", true, "quiet", 20)
	h._button(
		"heirloom_out",
		Rect2(405, 840, 76, 62),
		"−",
		leaf.magnification > Chart.MIN_ZOOM,
		"chosen",
		27
	)
	h._type(482, 880, "× %.2f" % leaf.magnification, 22, PALE, 124, 1, true)
	h._button(
		"heirloom_in",
		Rect2(608, 840, 76, 62),
		"＋",
		leaf.magnification < Chart.MAX_ZOOM,
		"chosen",
		27
	)
	h._button("heirloom_fit", Rect2(696, 840, 137, 62), "整页  0", true, "quiet", 20)
	h._button("heirloom_home", Rect2(845, 840, 183, 62), "白帆港  Home", true, "quiet", 19)
	h._type(1050, 879, "按住左键拖图   ·   滚轮缩放   ·   右键收起", 20, h.FOAM, 468, 2)


func draw(h, r) -> void:
	h.draw_rect(Rect2(0, 0, 1600, 1000), Color("140e08b5"))
	Case._frame(h)
	Seal.draw(h, Vector2(106, 107), 0)
	h._type(152, 121, "九海大地图", 35, GILT, 215, 0, true)
	h._type(365, 119, "船长手稿" if captain.is_empty() else captain + "  藏", 24, PALE, 347, 0, true)
	h._type(705, 116, "哪怕失了船，下一次出海还能接着画。", 21, h.FOAM, 548, 2)
	h._button("back", Rect2(1281, 76, 239, 62), "收起大地图  Esc", true, "chosen", 21)
	h._box(
		Rect2(SHEET.position + Vector2(4, 9), SHEET.size), Color("030f11c2"), Color.TRANSPARENT, 6
	)
	h.draw_texture_rect(paper.get_texture(), SHEET, false)
	for pin in leaf.pins:
		if leaf.contains(pin.pos):
			var p: Vector2 = SHEET.position + leaf.pixel(pin.pos) * SCALE
			r._g.pieces._icon(h, pin.kind, p - Vector2(0, 12), 25.)
	_index(h)
	_controls(h)
