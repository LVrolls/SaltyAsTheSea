extends "res://game/chart.gd"
## Only the printed copy receives the pilot's cartouche. Ink is always drawn
## last. A player using the western margin as a notebook keeps that space.
var corrections := -1


func _has_notes(border: Rect2) -> bool:
	for stroke in strokes:
		for i in range(1, stroke.size()):
			var bounds := Rect2(pixel(stroke[i - 1]), Vector2.ZERO).expand(pixel(stroke[i]))
			if border.intersects(bounds.grow(7)):
				return true
	return false


func _frame(_title: String, _edition: String, zero: Vector2, inset: bool) -> void:
	var border := Rect2(125, 98, 242, 147)
	var omit := corrections >= 0 and _has_notes(border)
	var text := "三印  ·  复测 %d 次" % corrections if omit else "白帆海  ·  试航笺"
	super._frame("暴风试航", text, zero, inset)
	if corrections < 0 or omit:
		return
	draw_rect(border, Color("f6d59133"))
	draw_rect(border, INDIGO, false, 2.)
	draw_rect(border.grow(-5), VERMILION, false, 1.)
	for x in [125, 367]:
		for y in [98, 245]:
			var p := Vector2(x, y)
			draw_circle(p, 6., PAPER, true, -1., true)
			draw_circle(p, 5., INDIGO, false, 1.8, true)
			draw_circle(p, 2.5, RUST, true, -1., true)
	_label(Vector2(246, 134), "白帆港领航凭据", 23, INDIGO)
	for i in 3:
		var point := Vector2(179 + 67 * i, 174)
		draw_arc(point, 29, 0., TAU, 64, VERMILION, 1.5, true)
		draw_arc(point, 26, 0., TAU, 64, VERMILION, .85, true)
		draw_texture_rect(
			Cut.FILES[[7, 5, 2][i]], Rect2(point - Vector2(23, 23), Vector2(46, 46)), false, RUST
		)
	_label(Vector2(246, 229), "三段齐印   ·   复测 %d 次" % corrections, 17, INK, 224)


func _cross(p: Vector2) -> void:
	super._cross(p)
	if p.distance_to(pixel(marker)) > 52.:
		return
	# Continue the two pen lines until they clear the ship's base.
	for dx in [-1, 1]:
		for dy in [-1, 1]:
			var v := Vector2(dx, dy)
			_stroke([p + v * 18, p + v * 31], RUST, 3.)
			_stroke([p + v * 29, p + v * 35], VERMILION, 1.3)


func caption_rect(mark: Dictionary) -> Rect2:
	var bounds := super.caption_rect(mark)
	# Leave the southern approach to the last fix clear of its caption.
	if corrections >= 0 and mark == marks.back():
		bounds.position.y = pixel(mark.pos).y - 60.
	return bounds
