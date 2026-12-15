extends RefCounted
## The close-up is framed by the engraved brass fittings of the captain's lens.
const OAK := preload("res://art/walnut.png")
const INK := Color("142b2c")
const GILT := Color("ffdf8f")
const RIM := Color("ca8640")
const WHITE := Color("fff1cd")
const LEATHER := Color("123a3b")
const COPPER := Color("a1381d")
const SHADE := Color("190c05b0")
const LIGHTS := ["随船时刻", "日照", "薄暮", "月夜"]


static func _brass(h, r: Rect2, bg: Color, corner := 8) -> void:
	h._box(Rect2(r.position + Vector2(2, 6), r.size), SHADE, Color.TRANSPARENT, corner)
	h._box(r, Color("804321"), Color("41210d"), corner, 2)
	h._box(r.grow(-3), RIM, GILT, corner - 1, 2)
	h._box(r.grow(-6), bg, Color("56331e"), corner - 3, 2)
	h._box(r.grow(-10), Color.TRANSPARENT, Color("efc37180"), corner - 5, 1)


static func _stud(h, p: Vector2) -> void:
	h.draw_circle(p, 6., Color("462411"), true, -1, true)
	h.draw_circle(p, 4.5, RIM, true, -1, true)
	h.draw_arc(p, 4., PI, TAU, 10, GILT, 1.5, true)
	h.draw_line(p - Vector2(2, 2), p + Vector2(2, 2), Color("573018"), 1.6, true)


static func _glass(h, p: Vector2) -> void:
	var end := p + Vector2(25, 28)
	for strip in [[14., Color("321309")], [10., RIM], [7., GILT], [4., Color("884321")]]:
		h.draw_line(p, end, strip[1], strip[0], true)
	for part in [
		[23., Color("341509")], [21., RIM], [18., GILT], [16., INK], [13., Color("26767a")]
	]:
		h.draw_circle(p, part[0], part[1], true, -1, true)
	h.draw_arc(p, 10., PI * 1.02, PI * 1.5, 20, Color("c0f2df"), 3., true)
	h._diamond(p + Vector2(4, 4), 4, GILT)


static func _key(h, id: String, rect: Rect2, label: String, size := 20, paint := LEATHER) -> void:
	_brass(h, rect, paint.lightened(.14) if h.hover == id else paint)
	h._center(rect, label, size, WHITE, true)
	h.hits[id] = rect


static func _arrow(h, id: String, p: Vector2, dir: int) -> void:
	var r := Rect2(p - Vector2(32, 32), Vector2(64, 64))
	_brass(h, r, COPPER if h.hover == id else LEATHER, 26)
	h.draw_polyline(
		[p + Vector2(-5 * dir, -10), p + Vector2(6 * dir, 0), p + Vector2(-5 * dir, 10)],
		GILT,
		4.,
		true
	)
	h.hits[id] = r


static func _clock(h, p: Vector2, light: int, night: float) -> void:
	h.draw_circle(p, 30, INK, true, -1, true)
	h.draw_arc(p, 27, 0., TAU, 56, GILT, 1.5, true)
	var sky := Color("13465b") if light != 2 else Color("90382a")
	h.draw_circle(p, 23, sky, true, -1, true)
	if light == 3 or (light == 0 and night > .5):
		h.draw_circle(p, 16, WHITE, true, -1, true)
		h.draw_circle(p + Vector2(7, -5), 14, sky, true, -1, true)
		h._diamond(p + Vector2(7, -7), 4, GILT)
	else:
		for i in 12:
			var v := Vector2.from_angle(i * PI / 6)
			h.draw_line(p + v * 14, p + v * 20, GILT, 2., true)
		h.draw_circle(p, 11, Color("ffb631"), true, -1, true)
		h.draw_circle(p - Vector2(1, 2), 9, GILT, true, -1, true)


static func draw(h, lens) -> void:
	if lens.quiet:
		return
	var item: Dictionary = lens.items[lens.index]
	var tags := {
		"ship": "船棋", "village": "故乡", "harbor": "港镇", "mark": "手稿", "pin": "标记棋", "paper": "海图"
	}
	_brass(h, Rect2(30, 26, 331, 93), LEATHER, 13)
	_glass(h, Vector2(81, 69))
	h._type(130, 66, item.title, 26, WHITE, 209, 0, true)
	h._type(131, 96, "观物镜    /    " + tags[item.kind], 17, GILT, 190)
	_key(h, "lens_hide", Rect2(1184, 32, 162, 63), "净景   H", 19)
	_key(h, "back", Rect2(1357, 32, 210, 63), "回到航海桌  L", 19)
	var bar := Rect2(38, 852, 1524, 123)
	_brass(h, bar, Color("522e1e"), 17)
	h.draw_texture_rect_region(OAK, bar.grow(-11), Rect2(63, 86, 1297, 166))
	h.draw_rect(bar.grow(-11), Color("260e0952"))
	h._box(bar.grow(-12), Color.TRANSPARENT, RIM, 4)
	for x in [62, 1538]:
		_stud(h, Vector2(x, 879))
		_stud(h, Vector2(x, 948))
	if lens.items.size() > 1:
		_arrow(h, "lens_prev", Vector2(121, 912), -1)
		_arrow(h, "lens_next", Vector2(343, 912), 1)
	h._type(
		155, 908, "%02d  /  %02d" % [lens.index + 1, lens.items.size()], 24, WHITE, 154, 1, true
	)
	h._type(155, 939, "左右键换景", 17, GILT, 154, 1)
	h._type(401, 908, "拖动环看   ·   滚轮远近", 21, WHITE, 335, 0, true)
	h._type(401, 939, "按住 Shift 拖动可平移", 17, GILT, 326)
	_key(h, "lens_reset", Rect2(716, 878, 144, 70), "复位  R", 19)
	_key(h, "lens_light", Rect2(871, 878, 240, 70), "")
	_clock(h, Vector2(916, 913), lens.light, h.g.desk.watch.night)
	h._type(954, 909, LIGHTS[lens.light], 21, WHITE, 139, 1, true)
	h._type(954, 936, "空格换光", 16, GILT, 139, 1)
	_key(h, "lens_photo", Rect2(1124, 878, 212, 70), "拍照   Enter", 22, COPPER)
	if not lens.last_file.is_empty():
		_key(h, "lens_album", Rect2(1347, 878, 160, 70), "打开相册")
	else:
		h._type(1343, 908, "照片不含边框", 17, WHITE, 168, 1)
		h._type(1343, 938, "1920 × 1200", 17, GILT, 168, 1)
	if not lens.notice.is_empty():
		_brass(h, Rect2(560, 769, 480, 64), LEATHER)
		h._center(Rect2(560, 769, 480, 64), lens.notice, 20, WHITE, true)
