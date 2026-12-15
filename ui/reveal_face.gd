extends RefCounted
## A 356 × 458 encounter print shared by the deal and the logbook.
const Art = preload("res://ui/encounter_art.gd")
const Back = preload("res://ui/sea_back.gd")
const Voyage = preload("res://game/voyage.gd")
const INK := Color("132e37")
const BRONZE := Color("9a5327")
const GOLD := Color("eab359")
const GILT := Color("ffecaa")
const PAPER := Color("fff1cf")
const BANDS := {
	"start": Color("14535a"),
	"calm": Color("a5442d"),
	"pirate": Color("842431"),
	"fish": Color("086560"),
	"beast": Color("682741"),
	"port": Color("204c72"),
	"storm": Color("293f62"),
	"ruin": Color("694760")
}

static var _fibres: ImageTexture


static func draw(h, record: Dictionary) -> void:
	var key := str(record.get("event", ""))
	var card := Rect2(0, 0, 356, 458)
	if not Voyage.EVENTS.has(key):
		Back.draw(h, card, false)
		return
	var band: Color = BANDS[key]
	var turn := int(record.get("turn", 0))
	var title: String = Voyage.EVENTS[key][0]
	var text := str(record.get("text", Voyage.EVENTS[key][1]))
	var clue := str(record.get("clue", ""))
	h._box(card.grow(-1), GOLD, Color("432017"), 17, 2)
	h._box(card.grow(-4), PAPER, BRONZE, 14, 2)
	h._box(card.grow(-10), band, BRONZE, 8, 2)
	h._box(card.grow(-14), PAPER, GILT, 5, 1)
	_wash(h, Rect2(16, 293, 324, 146), PAPER, Color("f2d196"))
	_header(h, band, turn)
	Art.scene(h, key, Rect2(17, 58, 322, 186))
	_name(h, band, title)
	_stock(h)
	_paragraph(h, text, 337 if clue else 348, 23, INK)
	if clue:
		_divider(h, 379, BRONZE)
		_paragraph(h, clue, 408, 18, band.darkened(.21))
	else:
		_anchor(h, band)
	for x in [24, 332]:
		h._diamond(Vector2(x, 431), 6, BRONZE)
		h._diamond(Vector2(x, 431), 3, GILT)


# The paper grain is shared by all eight prints. A fixed integer pattern keeps
# the scene independent of the voyage's shuffle and of the global RNG.
static func _stock(h) -> void:
	if not _fibres:
		var image := Image.create(168, 216, false, Image.FORMAT_RGBA8)
		var pulp := FastNoiseLite.new()
		pulp.frequency = .073
		for y in image.get_height():
			for x in image.get_width():
				var tone := (
					pulp.get_noise_2d(x, y) * .086
					+ (float(hash(Vector2i(x, y)) & 255) / 255. - .5) * .114
				)
				image.set_pixel(
					x, y, Color(Color("542502") if tone > 0 else Color.WHITE, absf(tone))
				)
		_fibres = ImageTexture.create_from_image(image)
	h.draw_texture_rect(_fibres, Rect2(14, 16, 328, 426), false)
	var edge := PackedVector2Array()
	for x in [11, 342]:
		for i in 58:
			var y := 21 + i * 7
			if y < 236 or y > 301:
				edge.append(Vector2(x, y))
				edge.append(Vector2(x + 2, y + 3))
	h.draw_multiline(edge, Color("ffdd90c7"), 1.2, true)


static func _wash(h, r: Rect2, top: Color, bottom: Color) -> void:
	var a := r.position
	var b := r.end
	h.draw_polygon([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)], [top, top, bottom, bottom])


static func _header(h, band: Color, turn: int) -> void:
	var label := "第 %02d 回合" % turn if turn > 0 else "航海遭遇"
	for sign_x in [-1, 1]:
		var x := int(178 + sign_x * 136)
		var c := Vector2(x, 36)
		h.draw_circle(c, 15, band, true, -1, true)
		h.draw_arc(c, 13, 0, TAU, 36, GOLD, 1.4, true)
		_star(h, c, 12, GILT, BRONZE)
		for offset in [-2, 2]:
			h.draw_line(
				c + Vector2(-18 * sign_x, offset),
				c + Vector2(-64 * sign_x, offset),
				BRONZE,
				1.3,
				true
			)
		h._diamond(c + Vector2(-66 * sign_x, 0), 5, band)
	h._type(110, 44, label, 22, band, 136, 1, true)
	h._line(17, 55, 322, BRONZE)
	h._line(17, 57, 322, GOLD)


static func _star(h, c: Vector2, r: float, a: Color, b: Color) -> void:
	for i in 8:
		var dir := Vector2.from_angle(i * PI / 4)
		var tip := c + dir * r * (1. if i % 2 == 0 else .58)
		var root := c + dir * r * .25
		h.draw_colored_polygon([c, tip, root + dir.orthogonal() * r * .22], a)
		h.draw_colored_polygon([c, tip, root - dir.orthogonal() * r * .22], b)


static func _name(h, band: Color, title: String) -> void:
	h.draw_rect(Rect2(11, 242, 334, 57), BRONZE)
	_wash(h, Rect2(12, 244, 332, 53), band.lightened(.07), band.darkened(.31))
	for y in [245, 295]:
		h._line(13, y, 330, GILT)
	for side in [-1, 1]:
		var c := Vector2(178 + 123 * side, 270)
		_star(h, c, 17, GILT, GOLD)
		h.draw_circle(c, 3.5, band, true, -1, true)
		h._diamond(c, 2, GILT)
		for vertical in [-1, 1]:
			var path := PackedVector2Array()
			for i in 17:
				var t := float(i) / 16.0
				var a := Vector2(-30, 5).bezier_interpolate(
					Vector2(-20, 6), Vector2(-9, 22), Vector2(0, 19), t
				)
				path.append(c + a * Vector2(side, vertical))
			h.draw_polyline(path, GOLD, 1.2, true)
		for off in [-25, 25]:
			h._diamond(c + Vector2(off, 0), 4, GOLD)
			h._diamond(c + Vector2(off, 0), 2, GILT)
	h._type(81, 285, title, 34, INK, 194, 1, true)
	h._type(81, 282, title, 34, PAPER, 194, 1, true)


static func _divider(h, y: int, c: Color) -> void:
	for x in [42, 195]:
		h._line(x, y, 119, c)
	for x in [165, 191]:
		h._diamond(Vector2(x, y), 2, c)
	h._diamond(Vector2(178, y), 6, c)
	h._diamond(Vector2(178, y), 3, GILT)


static func _anchor(h, c: Color) -> void:
	var p := Vector2(178, 408)
	for x in [51, 210]:
		h._line(x, 408, 95, BRONZE)
		h._diamond(Vector2(x, 408), 4, BRONZE)
		h._diamond(Vector2(x + 95, 408), 4, BRONZE)
	h.draw_arc(p, 20, 0, TAU, 44, BRONZE, 1.4, true)
	h.draw_arc(p - Vector2(0, 10), 3.5, 0, TAU, 20, c, 2.2, true)
	h.draw_line(p - Vector2(0, 7), p + Vector2(0, 12), c, 3, true)
	h.draw_line(p - Vector2(8, 3), p + Vector2(8, -3), c, 2.5, true)
	h.draw_arc(p - Vector2(0, 2), 13, .23, PI - .23, 24, c, 2.8, true)
	for i in [-1, 1]:
		h.draw_colored_polygon(
			[p + Vector2(i * 14, -1), p + Vector2(i * 7, 4), p + Vector2(i * 14, 6)], c
		)


# Keep two clauses together and never strand a closing quote on its own.
static func _paragraph(h, text: String, cy: int, size: int, col: Color) -> void:
	var width := 292
	var font: Font = h.BODY
	var lines := PackedStringArray([text])
	if font.get_string_size(text, 0, -1, size).x > width or text.contains("\n"):
		var best := INF
		var split := 0
		for i in range(1, text.length()):
			if "，、。！？」· ".contains(text[i]) or text[i - 1] == "「":
				continue
			var score := absf(text.length() * .5 - i)
			if "，。！".contains(text[i - 1]):
				score -= 6.
			elif text[i - 1] == "\n":
				score -= 50.
			elif text[i] == "「" or text.left(i).ends_with("途中见") or text.left(i).ends_with("看见"):
				score -= 3.
			elif text.left(i).ends_with(" · "):
				score -= 4.
			if score < best:
				split = i
				best = score
		lines = PackedStringArray(
			[text.left(split).strip_edges(), text.substr(split).strip_edges()]
		)
	var actual := size
	for line in lines:
		while actual > 13 and font.get_string_size(line, 0, -1, actual).x > width:
			actual -= 1
	var y := cy + actual * .37 - (lines.size() - 1) * (actual + 5) * .5
	for line in lines:
		var visible := line
		if font.get_string_size(line, 0, -1, actual).x > width:
			# Very old saves can contain longer notes than the current lookout.
			visible = line.left(20)
			while visible and font.get_string_size(visible + "…", 0, -1, actual).x > width:
				visible = visible.left(-1)
			visible += "…"
		h._type(32, y, visible, actual, col, width, 1)
		y += actual + 5
