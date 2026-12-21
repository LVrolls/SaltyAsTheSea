extends RefCounted

## The four flooded rooms share a sheet of finds. Each clue has a matching
## silhouette, so even two light finds dealt together can be told apart.
const ROOMS := {
	"light": preload("res://art/dive/ware.svg"),
	"chest": preload("res://art/dive/strongbox.svg"),
	"seal": preload("res://art/dive/dispatch.svg"),
	"relic": preload("res://art/dive/relic.svg"),
}
const FINDS := preload("res://art/dive/finds.svg")
const GRAIN := preload("res://art/walnut.png")

# Leave the relic and its title clear of the compass marks.
const GAP_START := .12
const GAP_END := .69
const CLUES := {
	"碗底泛银": 6,
	"小鱼衔珠": 7,
	"铜扣滚动": 8,
	"锡杯浮沉": 9,
	"箱缝透金": 10,
	"木盖松动": 11,
	"银锭散落": 12,
	"暗锁生锈": 13,
}


func draw(
	h: CanvasItem, rect: Rect2, profile: int, _slot: int, hovered: bool, card: Dictionary
) -> void:
	var kind: String = card.get("kind", "light")
	var room: Texture2D = ROOMS.get(kind, ROOMS.light)
	var light := Color(1.12, 1.09, 1.02) if hovered else Color.WHITE
	h.draw_texture_rect(room, rect, false, light)
	var index := 14  # Wax dispatch
	if kind == "relic":
		index = clampi(profile, 0, 5)
	elif kind != "seal":
		index = CLUES.get(card.get("hint", ""), 10 if kind == "chest" else 6)
	var cell := FINDS.get_size() / Vector2(3, 5)
	var src := Rect2(Vector2(index % 3, floori(index / 3.)) * cell, cell)
	h.draw_texture_rect_region(FINDS, rect, src, light)


# Faint rule lines and a turned compass rose let the card gaps reveal
# the chart. The rose is engraved in the space between all three frames.
func draw_table(h: CanvasItem, rect: Rect2, profile: int) -> void:
	h.draw_rect(rect, Color("0a3950"))
	h.draw_texture_rect(GRAIN, rect, false, Color("3a9ddb4c"))
	h.draw_set_transform(rect.position, 0., rect.size / Vector2(1600, 1000))
	var ctr := Vector2(556, 500)
	var ink := Color("e7d39941")
	var wash := Color("9cdabb18")
	var shadow := Color("05142096")
	var grid := PackedVector2Array()
	for i in range(1, 20):
		grid.append(Vector2(i * 80, 20))
		grid.append(Vector2(i * 80, 980))
	for i in range(1, 13):
		grid.append(Vector2(20, i * 80))
		grid.append(Vector2(1580, i * 80))
	h.draw_multiline(grid, wash)
	var rays := PackedVector2Array()
	for i in 96:
		var angle := fposmod(i * TAU / 96 + profile * .086, TAU)
		if angle > GAP_START and angle < GAP_END:
			continue
		var ray := Vector2.from_angle(angle)
		if i % 6 == 0:
			rays.append(ctr + ray * 24)
			rays.append(ctr + ray * 407)
		rays.append(ctr + ray * 389)
		rays.append(ctr + ray * 400)
	for off in [Vector2(0, 1.45), Vector2.ZERO]:
		var pigment := ink if off == Vector2.ZERO else shadow
		for radius in [182, 190, 270, 274, 382, 389, 400]:
			var start := GAP_END if radius > 350 else 0.
			var end := TAU + GAP_START if radius > 350 else TAU
			h.draw_arc(ctr + off, radius, start, end, 144, pigment, 1.4, true)
	h.draw_multiline(rays, ink, 1.3, true)
	for angle in [GAP_START, GAP_END]:
		var ray := Vector2.from_angle(angle)
		var tip := ctr + ray * 391
		var wing := ray.orthogonal() * 4.5
		h.draw_colored_polygon(
			[tip - 10 * ray, tip + wing, tip + 10 * ray, tip - wing], Color("e9ce8860")
		)
		h.draw_circle(tip, 2.5, shadow, true, -1, true)
	for radius in [18, 23, 26]:
		h.draw_circle(ctr, radius, ink, false, 1.3, true)
	for i in 8:
		var ray := Vector2.from_angle(i * PI / 4)
		var tip := ctr + ray * (34 if i % 2 == 0 else 18)
		var wing := ray.orthogonal() * 5
		h.draw_colored_polygon([ctr, ctr + wing, tip], Color("e9ce8880"))
		h.draw_colored_polygon([ctr, ctr - wing, tip], Color("061f2b"))
	h.draw_circle(ctr, 5, shadow, true, -1, true)
	h.draw_circle(ctr, 2.8, Color("d8bb77"), true, -1, true)
	_border(h)
	h.draw_set_transform(Vector2.ZERO)


func _border(h: CanvasItem) -> void:
	var brass := Color("deb57761")
	h.draw_rect(Rect2(3, 3, 1594, 994), Color("041820b8"), false, 7)
	h.draw_rect(Rect2(9, 9, 1582, 982), brass, false, 1.5)
	h.draw_rect(Rect2(20, 20, 1560, 960), brass, false, 1.5)
	h.draw_rect(Rect2(24, 24, 1552, 952), Color("a4c4b433"), false, 1)
	var divs := PackedVector2Array()
	for side in [0, 1]:
		for j in range(2, 78):
			divs.append(Vector2(20 + j * 20, 9 + 982 * side))
			divs.append(
				Vector2(20 + j * 20, (9 + 982 * side) + (1 - 2 * side) * (11 if j % 4 == 0 else 6))
			)
		for j in range(2, 48):
			divs.append(Vector2(9 + 1582 * side, 20 + j * 20))
			divs.append(
				Vector2((9 + 1582 * side) + (1 - 2 * side) * (11 if j % 4 == 0 else 6), 20 + j * 20)
			)
	h.draw_multiline(divs, brass, 1.25, true)
	for x in [19, 1581]:
		for y in [19, 981]:
			var c := Vector2(x, y)
			h.draw_circle(c, 15, Color("071f27"), true, -1, true)
			h.draw_circle(c, 13, brass, false, 2, true)
			h.draw_circle(c, 8, Color("9c6739"), true, -1, true)
			h.draw_circle(c - Vector2(1, 1), 6, Color("dda35c"), true, -1, true)
			h.draw_line(c - Vector2(4, -3), c + Vector2(4, -3), Color("633820"), 2, true)
