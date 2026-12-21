extends "res://game/heirloom.gd"
## A common joinery table for the waterways and the open sea.
const Seal = preload("res://ui/pilot_stamp.gd")
const WOOD = preload("res://art/walnut.png")
const INK := Color("163e48")
const RED := Color("99321d")
const GILT := Color("edbf71")
const PALE := Color("fff1cd")
const DARK := Color("24120c")
const TOKEN := Rect2(12, 554, 186, 176)
const FOLD := Rect2(1356, 27, 207, 62)
const PRESS := Rect2(1304, 886, 257, 90)
const RAYS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
var _edges := {}


func _shade(h, r: Rect2, light: Color, dark: Color, vertical := true) -> void:
	if light.a == 0.:
		light = Color(dark, 0.)
	if dark.a == 0.:
		dark = Color(light, 0.)
	var a := r.position
	var b := r.end
	h.draw_polygon(
		[a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)],
		[light, light, dark, dark] if vertical else [light, dark, dark, light]
	)


func _shadow(h, rect: Rect2, depth: float, curve := 5) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("100603ac")
	s.shadow_color = Color("100602aa")
	s.shadow_size = roundi(depth * 1.6)
	s.shadow_offset = Vector2(.52, .98) * depth
	s.set_corner_radius_all(curve)
	h.draw_style_box(s, rect)


func _bolt(h, p: Vector2) -> void:
	for row in [[6., "231006"], [5., "89532a"], [4., "efbd65"]]:
		h.draw_circle(p, row[0], Color(row[1]), true, -1., true)
	h.draw_arc(p, 4., -2.8, -.34, 14, PALE, 1.35, true)
	h.draw_line(p + Vector2(-2, 1.5), p + Vector2(2, -1.5), DARK, 1.6, true)


func _walnut(h) -> void:
	h.draw_texture_rect(WOOD, TABLE, false, Color("b49a94"))
	# Wide planks, caulk, and a strip of light on the worn leading edge.
	for y in [344, 588]:
		_shade(h, Rect2(0, y - 15, 1600, 15), Color.TRANSPARENT, Color("1a0b064d"))
		h._line(0, y, 1600, Color("130a06eb"))
		h._line(0, y + 2, 1600, Color("ffc66955"))
		for x in [18, 1582]:
			_bolt(h, Vector2(x, y + 24))
	_shade(h, Rect2(0, 0, 1600, 410), Color("190804bf"), Color.TRANSPARENT)
	_shade(h, Rect2(0, 508, 1600, 492), Color.TRANSPARENT, Color("140706d9"))
	_shade(h, Rect2(0, 0, 317, 1000), Color("1007066b"), Color.TRANSPARENT, false)
	_shade(h, Rect2(1180, 0, 420, 1000), Color.TRANSPARENT, Color("16090480"), false)


func _neighbors(i: int) -> int:
	var mask := 0
	var local := Folio.sheet(i)
	for k in 4:
		for other in bound:
			if other != i and Folio.sheet(other) == local + RAYS[k]:
				mask |= 1 << k
	return mask


# The rails keep the notes legible even when a magnified chart extends
# right under the brass instruments at the top and bottom of the desk.
func _rails(h) -> void:
	for y in [0., 881.]:
		var upper: bool = y == 0.
		var board := Rect2(0, y, 1600, 105 if upper else 119)
		var grain := WOOD.get_size() / TABLE.size
		h.draw_texture_rect_region(
			WOOD, board, Rect2(board.position * grain, board.size * grain), Color("816158")
		)
		_shade(
			h,
			board,
			Color("160c08a9") if upper else Color("160c0826"),
			Color("160c0833") if upper else Color("160c08c0")
		)
		var rim := 105 if upper else 880
		h._line(0, rim, 1600, DARK)
		h._line(0, rim + (1 if upper else -1), 1600, Color("e9a452ab"))
		h._line(0, rim + (-5 if upper else 6), 1600, Color("be875486"))
		for x in [15, 1585]:
			_bolt(h, Vector2(x, rim + (-19 if upper else 20)))


func _dividers(h) -> void:
	# Hinged dividers, with a sliding arc and two steel points.
	h.draw_set_transform(Vector2(65, 278), .009)
	for side in [-1., 1.]:
		var end := Vector2(side * 46, 403)
		var u := end.normalized()
		var tip := end + u * 27
		var v := u.orthogonal()
		h.draw_line(Vector2(10, 13), end + Vector2(9, 14), Color("15080275"), 25., true)
		h.draw_line(Vector2(5, 6), end + Vector2(5, 6), Color("15080291"), 21., true)
		h.draw_colored_polygon([end + v * 5, tip, end - v * 5], Color("ae9a7f"))
		h.draw_line(end, tip, PALE, 1., true)
		for row in [
			[0., 17., "462515"],
			[0., 15., "875025"],
			[-1., 11., "f0b75b"],
			[2., 5., "ffe39a"],
			[-4., 1., "b9702b"]
		]:
			var shift: Vector2 = v * row[0]
			h.draw_line(shift, end + shift, Color(row[2]), row[1], true)
		for d in [22., 139., 385.]:
			var base: Vector2 = u * d
			h.draw_line(base + v * 11, base - v * 11, Color("693212"), 13., true)
			h.draw_line(base + v * 11, base - v * 11, GILT, 8., true)
			h.draw_line(base + v * 11 - u * 3, base - v * 11 - u * 3, PALE, 2., true)
	h.draw_arc(Vector2.ZERO, 145., 1.34, 1.80, 24, Color("552d11"), 9., true)
	h.draw_arc(Vector2.ZERO, 144., 1.34, 1.80, 24, Color("d39a45"), 6., true)
	for k in 15:
		var u := Vector2.from_angle(1.36 + .03 * k)
		h.draw_line(u * 141, u * (147. if k % 3 == 0 else 144.), DARK, 1., true)
	h.draw_circle(Vector2(0, -36), 15., Color("a57033"), false, 6., true)
	h.draw_arc(Vector2(0, -36), 16., -3.4, -.7, 16, PALE, 1.4, true)
	for row in [
		[0, 28, "412313"],
		[0, 26, "d9913c"],
		[0, 23, "ffda81"],
		[0, 21, "723e17"],
		[0, 18, "244b47"],
		[-1, 12, "ca8844"]
	]:
		h.draw_circle(Vector2(0, row[0]), row[1], Color(row[2]), true, -1., true)
	_bolt(h, Vector2.ZERO)
	for side in [-1, 1]:
		_bolt(h, Vector2(side * 16., 143))
	h.draw_set_transform(Vector2.ZERO)


func _quill(h) -> void:
	# A cut feather propped against the rim of the ink bottle.
	var p := Vector2(1525, 673)
	for row in [
		[16, 61, "17080654"],
		[10, 55, "170806a5"],
		[7, 49, "1a0f0b"],
		[0, 49, "3b1f13"],
		[0, 46, "d29a58"],
		[0, 43, "0b181b"],
		[0, 39, "163134"],
		[0, 31, "112020"]
	]:
		h.draw_circle(p + Vector2(2, row[0]), row[1], Color(row[2]), true, -1., true)
	h.draw_arc(p, 41., -3.3, -1., 32, Color("579393"), 3.2, true)
	h.draw_arc(p, 38., .25, 1.28, 22, Color("040c0e"), 6., true)
	p.y -= 12.
	for row in [[30, "180e0c"], [28, "a36a33"], [26, "edbd6d"], [22, "583119"], [20, "081117"]]:
		h.draw_circle(p, row[0], Color(row[1]), true, -1., true)
	h.draw_arc(p, 15., .4, 1.8, 24, Color("6d888a"), 1.5, true)
	var shaft := PackedVector2Array()
	var plume := PackedVector2Array()
	var tones := PackedColorArray()
	for j in 144:
		var t := j / 143.
		var stem := p + Vector2(-91. * t + 101. * t * t, -425. * t)
		shaft.append(stem)
		if t < .24:
			continue
		var s := (t - .24) / .76
		var breadth := 42. * pow(maxf(sin(s * PI), 0.), .73)
		var lean := Vector2((-91. + 202. * t) / 425., -1.)
		for side in [-1., 1.]:
			var reach := breadth * (.78 if side == 1 else 1.)
			if (j + int(side) * 7) % 23 in [0, 1]:
				reach *= .39
			var tip: Vector2 = (
				stem + lean * reach * (1.2 + sin(s * 4.)) + lean.orthogonal() * reach * side
			)
			var color := Color("ebc990") if side == 1 else Color("d4a562")
			color = color.lerp(Color("fff5d8"), .47 + .29 * sin(j * 5.) + .15 * s)
			h.draw_line(stem + Vector2(9, 11), tip + Vector2(9, 11), Color("130b084a"), 5., true)
			plume.append_array([stem, tip])
			tones.append(color)
	h.draw_multiline_colors(plume, tones, 3.5, true)
	h.draw_polyline(shaft, Color("9b6234"), 4.8, true)
	h.draw_polyline(shaft, Color("fff0bf"), 2.9, true)


# Trace a deckle with short fibres and the occasional deep tear. Its UVs are
# cut directly from the textured folio, avoiding a flat solid paper surround.
func _outline(i: int, attached: int, full: bool) -> Array:
	var key := Vector3i(i, attached, int(full))
	if _edges.has(key):
		return _edges[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 33151 + i * 73
	var base := Rect2(Vector2.ZERO, Folio.SIZE) if full else Chart.AREA
	var size := base.size
	var route := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y), Vector2.ZERO]
	var edge := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var lines := []
	for k in 4:
		var start: Vector2 = route[k]
		var end: Vector2 = route[k + 1]
		var outside := not attached & (1 << k)
		var count := ceili(start.distance_to(end) / 8.) if outside else 1
		var line := PackedVector2Array()
		var ray := Vector2(RAYS[k])
		for j in count:
			var delta := 0.
			if j != 0:
				delta = rng.randf_range(.6, 3.5) + sin(j * .3) + .8 * sin(j * .7)
				if rng.randf() < .04:
					delta += rng.randf_range(3., 9.)
			var p := start.lerp(end, float(j) / count)
			if outside:
				p += ray * ((0. if full or j == 0 else 12.) - absf(delta))
			line.append(p)
			edge.append(p)
			uv.append((p + base.position) / Folio.SIZE)
			colors.append(Color.WHITE.lerp(Color("e6bd85"), 0. if full else .045 * (i % 3)))
		line.append(end)
		lines.append(line)
	_edges[key] = [edge, uv, colors, lines]
	return _edges[key]


func _plate(h, i: int, r: Rect2, lifted := false) -> void:
	if not TABLE.intersects(r.grow(16.)):
		return
	var attached := _neighbors(i) if not lifted or ready_to_join else 0
	var full := _single()
	var cut := _outline(i, attached, full)
	var tex: Texture2D = papers[i].get_texture()
	var size := Folio.SIZE if full else FIELD
	h.draw_set_transform(r.position, 0., Vector2.ONE * zoom)
	h.draw_polygon(cut[0], cut[2], cut[1], tex)
	for k in 4:
		if attached & (1 << k):
			continue
		var v := Vector2(RAYS[k])
		var line: PackedVector2Array = cut[3][k]
		h.draw_polyline(line, Color("75351469"), 3., true)
		h.draw_polyline(Transform2D(0., -v * 1.1) * line, Color("ffecb7d9"), 1., true)
		if not full:
			h.draw_line(line[0], line[-1], Color("7542249c"), 1.4, true)
	# Alternating lifts where the old paper was folded before rolling it.
	for k in range(1, 4):
		var x := size.x * .25 * k
		_shade(h, Rect2(x - 45, 0, 45, size.y), Color.TRANSPARENT, Color("71361b12"), false)
		_shade(h, Rect2(x, 0, 64, size.y), Color("fff9cc2e"), Color.TRANSPARENT, false)
	h.draw_set_transform(Vector2.ZERO)
	if not full:
		_caption(h, i, r)
	for pin in leaf.pins:
		if Folio.index(Atlas.page(pin.pos)) == i:
			var p := project(pin.pos) + r.get_center() - _paper_rect(i).get_center()
			var radius := clampf(23. * zoom, 13., 34.)
			h.g.pieces._icon(h, pin.kind, p - Vector2(0, radius * .43), radius)


func _caption(h, i: int, r: Rect2) -> void:
	var title := " ".join(Atlas.title(Folio.sheet(i)).split(""))
	var p := r.position + Vector2(26, 19) * clampf(zoom, .8, 1.2)
	if (
		loose >= 0
		and (p.distance_to(seam(loose)) < 68. or (i == loose and _joint(loose) == Vector2.ONE))
	):
		p.x += 42.
	var size := clampi(roundi(zoom * 29.), 19, 32)
	h.draw_string_outline(h.BOOK, p + Vector2(0, size), title, 0, -1., size, 4, PALE)
	h._type(p.x, p.y + size, title, size, RED, 160, 0, true)
	h._line(p.x, p.y + size + 6, size * 3.6, Color(INK, .7))


func _sewn(h, i: int) -> void:
	var mask := _neighbors(i)
	var r := sheet_rect(i)
	for k in [1, 2]:
		if not mask & (1 << k):
			continue
		var across := Vector2(RAYS[k])
		var along := Vector2(across.y, across.x)
		var a := r.position + across * r.size
		var b := r.end
		h.draw_line(a - across * 1.3, b - across * 1.3, Color("7a3b184f"), 2.4, true)
		h.draw_line(a + across, b + across, Color("fff3c7bb"), 1.6, true)
		h.draw_dashed_line(a, b, Color("89452072"), 1., 7., true, true)
		# Two small linen repairs straddling the cut, never an internal frame.
		for u in [.16, .84]:
			var at := a.lerp(b, u)
			for j in range(-1, 2):
				var c := at + along * j * 6.
				var d := across * 6. - along * 1.65
				for p in [c + d, c - d]:
					h.draw_circle(p, 1.9, Color("734521"), true, -1., true)
				h.draw_line(c - d, c + d, Color("7b4926"), 2.6, true)
				h.draw_line(c - d, c + d, Color("f1c47b"), 1.4, true)


func _impression(h, center: Vector2, into: Vector2, i: int) -> void:
	# A half print on a straight edge, a quarter rose on a diagonal tear.
	var ink := Color("992e1be6") if not ready_to_join else Color("0c6453")
	var diagonal := into.x != 0. and into.y != 0.
	var half := PI * .25 if diagonal else PI * .5
	var radius := 48. if diagonal else 39.
	var start := into.angle() - half
	var end := into.angle() + half
	var path := PackedVector2Array([center])
	for j in 33:
		path.append(center + Vector2.from_angle(lerpf(start, end, j / 32.)) * radius)
	h.draw_colored_polygon(path, Color("fff0ccb9"))
	h.draw_arc(center, radius, start, end, 32, ink, 2.35, true)
	h.draw_arc(center, radius - 5., start, end, 32, ink, 1.4, true)
	for j in 13:
		var u := Vector2.from_angle(lerpf(start, end, (j + .5) / 13.))
		h.draw_line(center + u * (radius - 4.), center + u * (radius - 1.), ink, 1.6, true)
	if diagonal:
		for j in 4:
			var ray := Vector2.from_angle(lerpf(start, end, (j + .5) * .25))
			h.draw_colored_polygon(
				[
					center + ray * 5.,
					center + ray * 22. - ray.orthogonal() * 4.,
					center + ray * (radius - 8.),
					center + ray * 19. + ray.orthogonal() * 4.
				],
				ink
			)
	else:
		var tex: Texture2D = Chart.Cut.FILES[i % 8]
		var side := Vector2.ONE - into.abs() * .5
		var uv := Rect2(into.max(Vector2.ZERO) * .5, side)
		h.draw_texture_rect_region(
			tex,
			Rect2(center + (uv.position - Vector2.ONE * .5) * 64., side * 64.),
			Rect2(uv.position * tex.get_size(), side * tex.get_size()),
			ink
		)


func _opened_paper(h) -> void:
	var r := _paper_rect(bound[0])
	var width := r.size.x * lerpf(.04, 1., opened)
	var visible := Rect2(r.get_center() - Vector2(width, r.size.y) * .5, Vector2(width, r.size.y))
	var tex: Texture2D = papers[bound[0]].get_texture()
	var limited := visible.size / r.size * tex.get_size()
	_shadow(h, visible, 12.)
	h.draw_texture_rect_region(tex, visible, Rect2((tex.get_size() - limited) * .5, limited))
	var rad := lerpf(34., 2., opened)
	for x in [visible.position.x, visible.end.x]:
		h.draw_set_transform(Vector2(x, visible.get_center().y), PI * .5)
		_tube(h, r.size.y, rad)
	h.draw_set_transform(Vector2.ZERO)


func _spread(h) -> void:
	if opened < 1. and _single():
		if opened > 0.:
			_opened_paper(h)
		return
	for i in bound:
		_shadow(h, _paper_rect(i).grow(-3.), 11.)
	for i in bound:
		_plate(h, i, _paper_rect(i))
	for i in bound:
		_sewn(h, i)
	if loose < 0:
		return
	var stamp := seam(loose)
	var direction := _joint(loose)
	var size := FIELD * zoom
	var grip := loose_at - size * direction * .5
	_impression(h, stamp, -direction, loose)
	var piece := Rect2(loose_at - size * .5, size)
	if not ready_to_join:
		_shadow(h, piece, 20.)
	_plate(h, loose, piece, true)
	_impression(h, grip, direction, loose)


func _tube(h, width: float, radius: float) -> void:
	# The mouth on the left stays open. A coil of dark paper sits inside
	# the pale cut edge. The sheet catches a narrow highlight at the top.
	var x := -width * .5
	var box := Rect2(x, -radius, width, radius * 2.)
	_shadow(h, box, 11.)
	_shade(h, Rect2(x, -radius, width, radius * .49), Color("b47d49"), Color("fff0c5"))
	_shade(h, Rect2(x, -radius * .51, width, radius * .81), Color("fff0c5"), Color("edcd90"))
	_shade(h, Rect2(x, radius * .30, width, radius * .70), Color("edcd90"), Color("84471f"))
	h.draw_texture_rect(WOOD, box, false, Color("fff9d11c"))
	for j in 4:
		var p := Vector2(x + 8 + j * 4., -radius)
		for offset in [0., width - 30]:
			h.draw_line(
				p + Vector2.RIGHT * offset,
				p + Vector2(offset, radius * 2.),
				Color("73371c6e"),
				1.,
				true
			)
	for z in range(10, 0, -1):
		var at := Vector2(x, 0)
		var color := Color("9c6834") if z % 2 else Color("f4d497")
		if z < 6:
			color = Color("3a170d")
		var ellipse := PackedVector2Array()
		for j in 32:
			ellipse.append(
				at + Vector2(.32, 1.) * Vector2.from_angle(TAU * j / 32.) * radius * z / 10.
			)
		h.draw_colored_polygon(ellipse, color)


func _roll(h, i: int) -> void:
	var box := roll_rect(i)
	var key := "unroll_%d" % i
	var over: bool = h.hover == key
	var at := box.get_center() + Vector2(0, -6 if over else 0)
	h.hits[key] = box
	if loose != i:
		h.g.rack.on_board(h, i, box, over)
		return
	h.draw_set_transform(at, -.026)
	var ribbon := Rect2(47, -34, 34, 70)
	h.draw_colored_polygon(
		[Vector2(49, 3), Vector2(80, 3), Vector2(88, 47), Vector2(69, 39), Vector2(55, 51)], RED
	)
	_shade(h, ribbon, Color("b64c2f"), Color("651311"))
	for x in [51, 77]:
		h.draw_line(Vector2(x, -34), Vector2(x, 33), GILT, 1.6, true)
	Seal.draw(h, Vector2(64, 3), i % 3)
	h._type(-113, 8, "卷回桌边", 21, GILT if over else PALE, 145, 1, true)
	h.draw_set_transform(Vector2.ZERO)


func _tag(h, id: String, r: Rect2, title: String, red := false) -> void:
	var hot: bool = id == h.hover
	h.hits[id] = r
	_shadow(h, r, 5., 8)
	var c := Color("99371e") if red else Color("174344")
	h._box(r, c.lightened(.14) if hot else c, Color("784020"), 7, 2)
	h.draw_texture_rect(WOOD, r.grow(-3), false, Color("fffde41f"))
	h._box(r.grow(-4), Color.TRANSPARENT, PALE if hot else GILT, 5)
	_shade(h, r.grow(-3), Color("ffdda125"), Color("100b0934"))
	h._center(r, title, 21, PALE, true)
	for x in [r.position.x + 16, r.end.x - 16]:
		if r.size.x > 119:
			h._diamond(Vector2(x, r.get_center().y), 3, GILT)


func _header(h) -> void:
	var plate := Rect2(44, 22, 445, 70)
	_shadow(h, plate, 5., 7)
	h._box(plate, Color("56351e"), Color("966139"), 8, 2)
	_shade(h, plate.grow(-3), Color("ffe5a6"), Color("c18747"))
	h.draw_texture_rect(WOOD, plate.grow(-3), false, Color("fff8df26"))
	h._box(plate.grow(-7), Color.TRANSPARENT, Color("72441e"), 2)
	for x in [61, 472]:
		_bolt(h, Vector2(x, 56))
	h._type(83, 68, "海 图 桌", 30, DARK, 146, 0, true)
	h._type(
		221,
		66,
		"船长手稿" if captain.is_empty() else captain + "  藏",
		21,
		Color("64321e"),
		224,
		2,
		true
	)
	_tag(h, "back", FOLD, "卷起海图   M", true)
	if at_sea:
		if h.g.story.licensed:
			_tag(
				h, "official", Rect2(669, 30, 191, 56), "对照正本" if not h.g.chart.official else "换回手稿"
			)
		_tag(h, "estuary", Rect2(877, 30, 202, 56), "白帆海全图" if h.g.chart.zoomed else "白帆河口")
		_tag(h, "find", Rect2(1097, 30, 182, 56), "找船棋")


func _die(h, p: Vector2) -> void:
	for row in [
		[12, 37, "2b140a"],
		[8, 37, "813813"],
		[5, 37, "b87b32"],
		[0, 37, "f5ca71"],
		[0, 34, "5c2f15"],
		[0, 31, "a26927"],
		[-4, 26, "50220b"],
		[-9, 26, "cb8538"],
		[-11, 25, "ffe1a0"],
		[-11, 21, "17393b"]
	]:
		h.draw_circle(p + Vector2(0, row[0]), row[1], Color(row[2]), true, -1., true)
	h.draw_texture_rect(
		Chart.Cut.FILES[3], Rect2(p - Vector2(18, 29), Vector2(36, 36)), false, GILT
	)


func _instruction() -> String:
	if printing:
		return "把印章按在要印的海图上"
	if ready_to_join:
		return "印合了，松手缀图"
	if not notice.is_empty():
		return notice
	if not rolls.is_empty():
		return "拖动散页，对齐纸边的红印" if loose >= 0 else "从桌边拖出卷轴，沿着骑缝印拼图"
	if cursor >= 0:
		return "手记  ·  " + notes[cursor].name
	return "拖纸移图   ·   滚轮缩放   ·   " + ("点海图带回航海桌" if at_sea else "右键收起")


func _wheel(h, p: Vector2, plus: bool) -> void:
	var key := "heirloom_in" if plus else "heirloom_out"
	h.hits[key] = Rect2(p - Vector2(36, 36), Vector2(72, 72))
	var hot: bool = h.hover == key
	for row in [
		[4, 34, "170c06"],
		[1, 33, "814824"],
		[0, 31, "d89340"],
		[0, 25, "ffde92"],
		[0, 23, "582d13"],
		[0, 21, "154547"]
	]:
		h.draw_circle(p + Vector2(0, row[0]), row[1], Color(row[2]), true, -1., true)
	for j in 40:
		var u := Vector2.from_angle(TAU * j / 40.)
		h.draw_line(p + u * 26, p + u * 31., PALE if j % 2 else DARK, 1.3, true)
	h.draw_arc(p, 31., -3., -.56, 28, PALE, 2., true)
	if hot:
		h.draw_circle(p, 21., Color("44877b"))
	h.draw_line(p - Vector2(11, 0), p + Vector2(11, 0), PALE, 3., true)
	if plus:
		h.draw_line(p - Vector2(0, 11), p + Vector2(0, 11), PALE, 3., true)


func _footer(h) -> void:
	_tag(h, "heirloom_fit", Rect2(92, 904, 191, 56), "展平   0")
	h.hits["heirloom_fit"] = Rect2(115, 904, 145, 56)
	_wheel(h, Vector2(79, 931), false)
	_wheel(h, Vector2(296, 931), true)
	if not notes.is_empty():
		if notes.size() > 1:
			_tag(h, "heirloom_prior", Rect2(363, 901, 134, 59), "上一处")
			_tag(h, "heirloom_note", Rect2(506, 901, 134, 59), "下一处")
		else:
			_tag(h, "heirloom_note", Rect2(365, 901, 237, 59), "循着墨迹")
	var x := 366 if notes.is_empty() else 659
	var end_x := 1287 if has_press else 1563
	h._type(x + 1, 941, _instruction(), 23, Color("110905"), end_x - x, 1, true)
	h._type(x, 939, _instruction(), 23, PALE if not ready_to_join else GILT, end_x - x, 1, true)
	if has_press:
		_tag(
			h,
			"heirloom_print",
			Rect2(1340, 901, 213, 59),
			"    放下印章" if printing else "    印制手稿",
			true
		)
		h.hits["heirloom_print"] = PRESS
		var pos := Vector2(1356, 927)
		if printing and not PRESS.has_point(pointer):
			pos = pointer - Vector2(0, 34)
		elif h.hover == "heirloom_print":
			pos.y -= 6
		_die(h, pos)


func draw(h, r = null) -> void:
	if leaf == null:
		return
	at_sea = r == null and not h.g.story.inland()
	has_press = r == null
	_walnut(h)
	if rolls.is_empty():
		_dividers(h)
		_quill(h)
	_spread(h)
	_rails(h)
	for i in rolls:
		_roll(h, i)
	_header(h)
	_footer(h)
