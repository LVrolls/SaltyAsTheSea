extends RefCounted
## A single print held between two brass rollers. The sheet itself is the PNG proof.
const Seal = preload("res://ui/pilot_stamp.gd")
const WOOD = preload("res://art/walnut.png")
const BRASS := Color("ebb76e")
const CREAM := Color("fcecc6")
const DARK := Color("0c2d31")
const FADED := Color("8d532c")
const PROOF := Rect2(200, 146, 1200, 662)
const BRONZE := Color("8a572e")


static func _frame(h) -> void:
	var rect := Rect2(42, 38, 1516, 924)
	h._box(
		Rect2(rect.position + Vector2(1, 12), rect.size), Color("0f0805a3"), Color.TRANSPARENT, 13
	)
	h._box(rect, Color("472613"), BRASS, 12, 3)
	h.draw_texture_rect(WOOD, rect.grow(-5), false)
	h._box(rect.grow(-13), DARK, BRASS, 6, 2)
	h._box(rect.grow(-20), Color.TRANSPARENT, Color("8b643e"), 3)
	for p in [Vector2(61, 57), Vector2(1539, 57), Vector2(61, 943), Vector2(1539, 943)]:
		h._diamond(p, 10, Color("8b643e"))
		h.draw_circle(p, 5, BRASS)
		h.draw_line(p - Vector2(2, 2), p + Vector2(2, 2), FADED, 2.)


static func _brass(h, r: Rect2, vertical: bool) -> void:
	var axis := Vector2.RIGHT if vertical else Vector2.DOWN
	var across := Vector2(axis.y, axis.x)
	var previous := r.position
	var tone := Color("5e361a")
	for step in [
		[.11, "c58746"], [.27, "ffe6a0"], [.54, "cd8948"], [.83, "773b18"], [1., "ce8d47"]
	]:
		var next: Vector2 = r.position + r.size * axis * step[0]
		var width := across * r.size
		var shade := Color(step[1])
		h.draw_polygon([previous, next, next + width, previous + width], [tone, shade, shade, tone])
		previous = next
		tone = shade


# A walnut spindle is carried by two pairs of turned brass collars.
static func _roller(h, x: int) -> void:
	var post := Rect2(x - 19, 172, 38, 610)
	h._box(Rect2(post.position + Vector2(6, 7), post.size), Color("04191b"), Color.TRANSPARENT, 16)
	h._box(post, Color("461f0f"), BRONZE, 16, 2)
	h.draw_texture_rect(WOOD, post.grow_individual(-3, -22, -3, -22), false)
	for stripe in [[-13, 5, "ffd5925e"], [-8, 1, "ffe2a59e"], [4, 12, "1b080976"]]:
		h.draw_rect(Rect2(x + stripe[0], 192, stripe[1], 570), Color(stripe[2]))
	for y in [193, 247, 707, 761]:
		h._box(Rect2(x - 24, y - 11, 48, 25), Color("271507"), Color.TRANSPARENT, 4)
		h._box(Rect2(x - 24, y - 11, 48, 22), BRONZE, BRASS, 4)
		_brass(h, Rect2(x - 22, y - 10, 44, 20), true)
		h._line(x - 21, y - 7, 42, Color("ffde96"))
		h._line(x - 21, y + 7, 42, Color("52270e"))


static func _proof(h, f) -> void:
	var bed := PROOF.grow(12)
	h._box(Rect2(bed.position + Vector2(4, 8), bed.size), Color("051a19"), Color.TRANSPARENT, 5)
	h._box(bed, Color("472613"), BRONZE, 5, 2)
	h.draw_texture_rect(WOOD, bed.grow(-3), false)
	h._box(PROOF.grow(5), Color("2a170d"), BRASS, 2)
	h.draw_texture_rect(f.details.get_texture(), PROOF, false)
	for side in [-1, 1]:
		var x: int = 800 + side * 670
		for y in [247, 707]:
			_brass(h, Rect2(mini(x, x - 64 * side), y - 8, 64, 16), false)
			var screw := Vector2(x - 61 * side, y)
			h.draw_circle(screw, 8., Color("553016"), true, -1., true)
			h.draw_circle(screw, 6., BRASS, true, -1., true)
			h.draw_arc(screw, 5., -2.8, -.2, 14, CREAM, 1.5, true)
			h.draw_line(screw - Vector2(3, -2), screw + Vector2(3, -2), Color("57321a"), 2., true)
		_roller(h, x)


static func _controls(h, f, joined: bool) -> void:
	var x := 299 if joined else 468
	h._button(
		"leaf_save",
		Rect2(x, 841, 326, 55),
		"保存单张   ·   PNG" if joined else "保存海图   ·   PNG",
		not f.busy,
		"action",
		21
	)
	if joined:
		h._button(
			"leaf_all", Rect2(x + 338, 841, 326, 55), "保存拼接海图   ·   PNG", not f.busy, "paper", 20
		)
		x += 338
	h._button(
		"leaf_folder",
		Rect2(x + 338, 841, 326, 55),
		"查看已保存的图片",
		not f.last_file.is_empty() and not f.busy,
		"quiet",
		20
	)
	var hint := "单张保留图框，拼接海图沿纸缝相连，空处透明。" if joined else "整张海图连同图框一起保存。"
	h._type(184, 926, f.notice if f.notice else hint, 18, CREAM, 1232, 1)


static func draw(h) -> void:
	var f = h.g.folio
	_frame(h)
	Seal.draw(h, Vector2(129, 101), 0)
	h._type(173, 113, "海 图 印 坊", 33, BRASS, 240, 0, true)
	h._type(441, 110, "只印船长手稿，棋子和航线留在桌上。", 20, CREAM, 718, 1)
	h._button("back", Rect2(1221, 75, 276, 54), "返回海图桌   Esc", true, "chosen", 20)
	var sheets: Array[Vector2i] = f.laid()
	if f.details and f.selected in sheets:
		_proof(h, f)
		_controls(h, f, sheets.size() > 1)
