extends RefCounted
## Air pipes behind the gauge, timber and brass trim on the settlement slip.
const GRAIN = preload("res://art/walnut.png")
const SHADOW := Color("201717")
const COPPER := Color("b36741")
const GILT := Color("efbd78")
const GLINT := Color("ffe9b9")
const BRONZE := Color("774327")


static func pipe(h, p: Vector2) -> void:
	var mount := Rect2(p.x - 235, p.y + 113, 470, 65)
	h._box(
		Rect2(mount.position + Vector2(2, 5), mount.size), Color("081719af"), Color.TRANSPARENT, 16
	)
	h._box(mount, BRONZE, SHADOW, 16, 2)
	h._box(mount.grow(-5), Color("6e4528"), GILT, 12, 2)
	h.draw_texture_rect(GRAIN, mount.grow(-10), false, Color("d79664ad"))
	for s in [-1, 1]:
		var base := p + Vector2(193 * s, 145)
		for k in [[29, SHADOW], [26, GILT], [23, BRONZE], [19, COPPER], [16, SHADOW]]:
			h.draw_circle(base, k[0], k[1], true, -1, true)
		for i in 5:
			var rivet := base + Vector2.from_angle(i * PI / 4.) * 22
			h.draw_circle(rivet, 2.3, GLINT, true, -1, true)
		var line := PackedVector2Array()
		line.append(p + Vector2(148 * s, 74))
		for i in 13:
			var t := i * PI / 24
			line.append(p + Vector2((161 + 32 * sin(t)) * s, 106 - 32 * cos(t)))
		line.append(p + Vector2(193 * s, 145))
		for k in [[24, SHADOW], [18, BRONZE], [13, COPPER], [7, GILT], [2, GLINT]]:
			h.draw_polyline(line, k[1], k[0], true)
		for y in [107, 116, 125]:
			h._box(Rect2(p.x + 193 * s - 15, p.y + y - 5, 30, 10), BRONZE, SHADOW, 3)
			h._box(Rect2(p.x + 193 * s - 13, p.y + y - 4, 26, 5), GILT, Color.TRANSPARENT, 2)

		h.draw_circle(base, 12, COPPER, true, -1, true)
		h.draw_circle(base, 9, GILT, true, -1, true)
		h.draw_circle(base, 6, BRONZE, true, -1, true)
		h.draw_arc(base, 9, -2.8, -.6, 20, GLINT, 2, true)


static func clipboard(h) -> void:
	var plank := Rect2(260, 59, 1080, 872)
	h._box(Rect2(269, 74, 1080, 872), Color("021619ae"), Color.TRANSPARENT, 19)
	h._box(plank, SHADOW, BRONZE, 19, 3)
	h._box(plank.grow(-6), BRONZE, GILT, 14, 2)
	h.draw_texture_rect(GRAIN, plank.grow(-11), false, Color("c9a488"))
	h._box(plank.grow(-20), Color("2e190745"), COPPER, 6, 2)
	h._slip(Rect2(298, 96, 1004, 793))
	h.draw_texture_rect(GRAIN, Rect2(312, 110, 976, 765), false, Color("ffdbb50f"))
	for y in [122, 851]:
		for x in [329, 1271]:
			h._diamond(Vector2(x, y), 6, BRONZE)
	for y in [73, 915]:
		for x in [275, 1325]:
			h.draw_circle(Vector2(x, y), 8, SHADOW, true, -1, true)
			h.draw_circle(Vector2(x - 1, y - 1), 6, GILT, true, -1, true)
			h.draw_line(Vector2(x - 5, y + 3), Vector2(x + 3, y - 5), BRONZE, 2, true)
	var bar := Rect2(659, 74, 282, 54)
	h._box(Rect2(661, 82, 282, 54), Color("31170c75"), Color.TRANSPARENT, 9)
	h._box(bar, BRONZE, SHADOW, 9, 2)
	for k in 13:
		var tint := GILT.lerp(BRONZE, absf(k - 4) / 9.)
		h.draw_rect(Rect2(665, 78 + 3 * k, 270, 3), tint)
	for x in [689, 911]:
		h.draw_circle(Vector2(x, 99), 10, BRONZE, true, -1, true)
		h.draw_circle(Vector2(x, 97), 8, GLINT, true, -1, true)
		h.draw_circle(Vector2(x, 98), 5, SHADOW, true, -1, true)
	h._line(664, 118, 272, GLINT)
