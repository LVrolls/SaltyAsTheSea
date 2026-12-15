extends RefCounted
## A walnut block tray, three open ink pads and a proof on a scrap of paper.
const Art = preload("res://game/seal_art.gd")
const WOOD = preload("res://art/walnut.png")
const DARK := Color("172f30")
const BRASS := Color("ecbf73")
const BONE := Color("fee6b4")
const EARTH := Color("69371a")
const GREEN := Color("123e3f")


static func _case(h, r: Rect2) -> void:
	h._box(Rect2(r.position + Vector2(4, 10), r.size), Color("150a05ba"), Color.TRANSPARENT, 12)
	h._box(r, Color("512613"), BRASS, 10, 2)
	h.draw_texture_rect(WOOD, r.grow(-5), false)
	h._box(r.grow(-11), Color("331e10"), Color("ba864e"), 5, 2)
	h._box(r.grow(-16), DARK, Color("89653d"), 3)
	for i in 4:
		var c := Vector2(
			r.position.x + 9 if i % 2 else r.end.x - 9, r.position.y + 9 if i < 2 else r.end.y - 9
		)
		h.draw_circle(c, 5, BRASS)
		h.draw_line(c - Vector2(2, 2), c + Vector2(2, 2), EARTH, 1.5)


static func _block(h, s, i: int) -> void:
	var r := Rect2(58 + i * 133, 754, 125, 176)
	var id := "cut%d" % i
	var chosen: bool = not s.erasing and i == s.cut
	h.hits[id] = r
	h._box(r, Color("0a1818"), Color("bc8855"), 7)
	var rise := 12 if chosen or id == h.hover else 0
	var p := r.position + Vector2(6, 6 - rise)
	var top := Rect2(p, Vector2(113, 126))
	h._box(Rect2(p + Vector2(0, 14), top.size), Color("88411e"), Color("c37e43"), 7)
	h._box(top, Color("d9a15f"), Color("ffcd7a") if chosen else Color("88532c"), 7, 2)
	h._box(top.grow(-4), Color("f6deae").lightened(.18 if chosen else .0), EARTH, 5)
	h._box(top.grow(-9), Color.TRANSPARENT, Color("b18957"), 2)
	var place := Rect2(p + Vector2(14, 8), Vector2(85, 85))
	h.draw_texture_rect(Art.FILES[i], place, false, Art.INKS[s.dye] if chosen else Art.INKS[2])
	h._center(Rect2(p + Vector2(10, 90), Vector2(93, 26)), Art.NAMES[i], 20, EARTH, true)
	var ribbon := Rect2(p + Vector2(11, 126), Vector2(91, 27))
	h._box(ribbon, Color("a73921") if chosen else Color("5d321b"), BRASS, 4)
	h._center(ribbon, "◆  %d  ◆" % (i + 1) if chosen else "·  %d  ·" % (i + 1), 15, BONE, true)


static func _well(h, s, i: int) -> void:
	var p := Vector2(1258 + 110 * i, 435)
	var id := "dye%d" % i
	h.hits[id] = Rect2(p - Vector2(51, 48), Vector2(102, 129))
	var active: bool = s.dye == i
	h.draw_circle(p + Vector2(2, 7), 47, Color("091c1c"), true, -1, true)
	for pair in [
		[47, BRASS if active else Color("91663d")],
		[44, EARTH],
		[41, Color("d39d50")],
		[39, Color("673417")],
		[36, Art.INKS[i].darkened(.28)],
		[32, Art.INKS[i]]
	]:
		h.draw_circle(p, pair[0], pair[1], true, -1, true)
	for n in 75:
		var z := Vector2.from_angle(n * 2.4) * sqrt(n / 75.) * 31.
		h.draw_circle(p + z, 1.35, Color("f4d09313"))
	h.draw_arc(p, 34, 3.49, 4.95, 28, Color("ffffff52"), 2., true)
	if active or h.hover == id:
		h.draw_arc(p, 50, 0, TAU, 72, BONE, 2., true)
	if active:
		h._diamond(p + Vector2(0, 51), 6, BRASS)
	h._center(
		Rect2(p + Vector2(-49, 55), Vector2(98, 28)),
		Art.COLORS[i],
		19,
		BRASS if active else BONE,
		true
	)


static func draw(h, s) -> void:
	_case(h, Rect2(41, 35, 1085, 122))
	h._type(82, 108, h.Atlas.title(h.g.chart.page) + "  ·  木刻印匣", 29, BRASS, 323, 0, true)
	h._line(416, 97, 658, Color("866c43"))
	var caption: String = s.hint
	var keys := "右键撤回    ·    滚轮调大小    ·    Q / E 转动    ·    P 收起"
	if s.erasing:
		keys = "右键撤回    ·    再点「擦旧章」或选章退出    ·    P 收起"
		if s.erase_index >= 0:
			var mark: Dictionary = h.g.chart.marks[s.erase_index]
			caption = ("松开擦去「%s」，移出红圈取消。" if s.held else "点按擦去「%s」。") % mark.name
		elif caption == "":
			caption = "把指针移到旧章上，确认红圈后点按。普通题注会保留。"
	elif caption == "":
		caption = "选好章，按「印在 B 点」，或在纸上另选位置。" if s.anchor.is_finite() else "点选下方图章，再点海图。也可以直接拖到纸上。"
	h._type(415, 84, caption, 21, BONE, 660, 2)
	h._type(415, 127, keys, 17, Color("c4d9c6"), 660, 2)
	_case(h, Rect2(31, 723, 1110, 239))
	for i in 8:
		_block(h, s, i)
	_case(h, Rect2(1170, 34, 397, 928))
	h._slip(Rect2(1202, 67, 331, 279))
	h._type(1230, 111, "印样", 20, EARTH, 116, 0, true)
	h._type(1348, 111, "第 %02d 号  ·  " % (s.cut + 1) + Art.NAMES[s.cut], 19, EARTH, 152, 2, true)
	h._line(1228, 125, 279, Color("b58954"))
	h.draw_set_transform(Vector2(1368, 215), s.turn * PI / 12.)
	var width: float = [108., 143., 179.][s.size_id]
	width /= 1. + .15 * absf(sin(s.turn * PI / 6.))
	h.draw_texture_rect(
		Art.FILES[s.cut],
		Rect2(-Vector2.ONE * width * .5, Vector2.ONE * width),
		false,
		Art.INKS[s.dye]
	)
	h.draw_set_transform(Vector2.ZERO)
	h._center(Rect2(1223, 300, 290, 32), "可撤回  %d  步" % s.count, 17, EARTH)
	h._center(Rect2(1208, 350, 322, 35), "印  泥", 19, BRASS, true)
	for i in 3:
		_well(h, s, i)
	h._line(1205, 529, 326, Color("826540"))
	for i in 3:
		h._button(
			"scale%d" % i,
			Rect2(1206 + i * 110, 549, 102, 52),
			["小印", "中印", "大印"][i],
			true,
			"action" if i == s.size_id else "paper",
			18
		)
	h._button("stamp_left", Rect2(1206, 616, 98, 50), "左转", true, "chosen", 18)
	h._center(
		Rect2(1304, 616, 125, 50),
		"%d°" % (s.turn * 15 if s.turn <= 12 else (s.turn - 24) * 15),
		22,
		BRASS,
		true
	)
	h._button("stamp_turn", Rect2(1429, 616, 99, 50), "右转", true, "chosen", 18)
	h._line(1205, 688, 326, Color("826540"))
	h._type(1208, 732, "题名", 20, BRASS, 125, 0, true)
	h._type(1326, 732, "和印记一起保存", 17, BONE, 198, 2)
	h._button("stamp_undo", Rect2(1206, 812, 155, 50), "撤回", s.count > 0, "quiet", 18)
	h._button(
		"stamp_erase",
		Rect2(1372, 812, 156, 50),
		"擦旧章",
		true,
		"action" if s.erasing else "paper",
		18
	)
	if s.anchor.is_finite() and not s.erasing:
		h._button("stamp_anchor", Rect2(1206, 875, 168, 55), "印在 B 点", true, "action", 20)
		h._button("back", Rect2(1382, 875, 146, 55), "收起  Esc", true, "paper", 18)
	else:
		h._button("back", Rect2(1206, 875, 322, 55), "收匣回桌  Esc", true, "paper", 20)
