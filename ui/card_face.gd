extends RefCounted
## Both the chart and the 3D hand use the same 215 × 231 engraved cards.
const STOCK := Color("ffeac0")
const INK := Color("192f33")
const FOIL := Color("e2ad57")
const GILT := Color("ffe6a2")
const BANDS := {
	"基础": Color("155353"), "机缘": Color("a53920"), "港口": Color("234865"), "永久": Color("633552")
}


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
		var band: Color = BANDS[data.kind]
		_print(h, data, band, over, can)
		if not can:
			_seal(h, _reason(h.v, data))
	h.draw_set_transform(Vector2.ZERO)


static func _print(h, data: Dictionary, band: Color, over: bool, can: bool) -> void:
	var r := Rect2(0, 0, 215, 231)
	if not h.as_hand:
		h._box(Rect2(4, 7, 215, 231), Color("120c0799"), Color.TRANSPARENT, 12)
	h._box(r, Color("a36a36"), Color("4d2415"), 12, 2)
	h._box(r.grow(-2), STOCK, Color("fffbda") if over else FOIL, 10, 3)
	h._box(r.grow(-7), Color.TRANSPARENT, Color("a8773a"), 6, 1)
	# A small sunburst printed behind the nautical engraving.
	var center := Vector2(107.5, 60)
	h.draw_circle(center, 46, Color("fff6d6"))
	for j in 32:
		var ray := Vector2.from_angle(TAU * j / 32.)
		var ortho := ray.orthogonal() * 2.2
		var edge := center + ray * Vector2(93, 49)
		h.draw_colored_polygon([center, edge + ortho, edge - ortho], Color("c482372e"))
	var picture := Rect2(10, 19, 195, 93) if can else Rect2(51, 10, 113, 54)
	h.draw_texture_rect(h.ICON[data.icon], picture, false)
	# Cloth corner flag and one cut emerald matching the action tokens.
	h.draw_colored_polygon(
		[Vector2(9, 8), Vector2(67, 8), Vector2(60, 22), Vector2(67, 36), Vector2(9, 36)], band
	)
	h._type(10, 28, data.kind, 18, h.WHITE, 48, 1, true)
	var gem := Vector2(184, 29)
	h.draw_circle(gem + Vector2(1, 2), 21, Color("623512"))
	h.draw_circle(gem, 21, FOIL)
	h.draw_circle(gem, 19, Color("103c38"))
	for j in 8:
		var a := Vector2.from_angle(j * PI * .25)
		var b := Vector2.from_angle((j + 1) * PI * .25)
		h.draw_colored_polygon(
			[gem + a * 18, gem + b * 18, gem + b * 13, gem + a * 13],
			Color("60ddae") if j in [4, 5, 6] else Color("157962")
		)
	h._type(165, 37, str(data.cost), 24, h.WHITE, 38, 1, true)
	h.draw_rect(Rect2(5, 108, 205, 40), band.darkened(.35))
	h.draw_rect(Rect2(5, 110, 205, 35), band)
	for y in [110, 144]:
		h._line(5, y, 205, FOIL)
	for x in [23, 192]:
		h._diamond(Vector2(x, 127), 5, GILT)
	h._type(29, 136, data.title, 26, h.WHITE, 157, 1, true)
	var lines: PackedStringArray = data.text.split("\n")
	var cooldown: int = h.v.cooldown_for(data)
	if cooldown > 0 and data.rate == 0 and data.cooldown == 0:
		lines.append("用后冷却 %d 回合" % cooldown)
	var count := lines.size() + int(data.rate > 0)
	var spacing := 22 if count > 2 else 27
	var y := 193 - (count - 1) * spacing * .5
	for line in lines:
		h._type(11, y, line, 20 if count < 3 else 18, INK, 193, 1)
		y += spacing
	if data.rate > 0:
		var guaranteed: bool = data.rate == 100
		var rate: String = "本回合必成" if guaranteed else "成功率 %d%%" % data.rate
		if cooldown > 0 and data.cooldown == 0:
			rate = ("必成" if guaranteed else "%d%%" % data.rate) + " · 冷却 %d 回合" % cooldown
		h._type(11, y, rate, 19, Color("145942") if guaranteed else Color("902814"), 193, 1, true)
	if count == 1:
		h._line(67, 164, 32, Color("ab6a35a0"))
		h._line(116, 164, 32, Color("ab6a35a0"))
		h._diamond(Vector2(108, 164), 4, Color("ab6a35"))
	for x in [14, 201]:
		h._diamond(Vector2(x, 216), 3, Color("ac7038"))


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
	h._box(Rect2(1, 1, 213, 229), Color("28313642"), Color.TRANSPARENT, 11)
	var r := Rect2(24, 65, 167, 37)
	h._box(Rect2(26, 68, 167, 37), Color("230f0991"))
	h._box(r, Color("382321"), GILT, 5, 2)
	h._center(r, text, 21, Color("fff3d1"), true)


static func draw_groups(h) -> void:
	# Gold type on the dark table runner above each family of cards.
	for i in 3:
		if h.g.hand._active in [[0, 1], [2], [3, 4]][i]:
			continue
		var center: int = [522, 800, 1078][i]
		var title: String = ["基础手牌   1 · 2", "机缘牌   3", "港口与永久   4 · 5"][i]
		var length: int = [96, 72, 107][i]
		for side in [-1, 1]:
			if i == 1 and h.g.hand._active in [1, 3]:
				continue
			var p := Vector2(center + side * length, 776)
			h._diamond(p, 4, FOIL)
			h.draw_line(p, p + Vector2(side * 28, 0), FOIL, 1.5)
		h._type(center - length, 784, title, 20, Color("0f1a1c"), length * 2, 1, true)
		h._type(center - length, 782, title, 20, GILT, length * 2, 1, true)
