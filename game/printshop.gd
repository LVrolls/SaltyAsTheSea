extends Node
## Ink box. Releasing the handle is the only operation that commits a new impression.
const Art = preload("res://game/seal_art.gd")
const Handle = preload("res://game/hand_stamp.gd")
const Case = preload("res://ui/stamp_case.gd")
var cut := 0
var dye := 0
var size_id := 1
var turn := 0
var anchor := Vector2.INF
var count := 0
var label := LineEdit.new()
var hover := Vector2.INF
var held := false
var erasing := false
var erase_index := -1
var hint := ""
var _g
var _focus := false
var _pressed_index := -1
var _handle: Node3D
var _overlay := Node2D.new()
var _strike: Tween


func setup(g) -> void:
	_g = g
	g.desk.viewport.add_child(_overlay)
	_overlay.scale = g.chart.scale
	_overlay.z_index = 8
	_overlay.draw.connect(_proof)
	label.position = Vector2(1206, 748)
	label.size = Vector2(321, 50)
	label.placeholder_text = "可写地名，留空只印图案"
	label.max_length = 10
	var strip := StyleBoxFlat.new()
	strip.bg_color = Color("ffedc8")
	strip.set_corner_radius_all(4)
	strip.set_content_margin_all(9)
	strip.set_border_width_all(2)
	strip.border_color = Color("c5975d")
	label.add_theme_stylebox_override("normal", strip)
	label.add_theme_color_override("font_color", Color("183736"))
	label.add_theme_color_override("font_placeholder_color", Color("79502d"))
	label.add_theme_color_override("caret_color", Color("9b341a"))
	label.add_theme_font_override("font", g.hud.BODY)
	label.add_theme_font_size_override("font_size", 20)
	label.text_submitted.connect(func(_s): label.release_focus())
	label.hide()
	g.hud.add_child(label)


func open(target := Vector2.INF) -> void:
	if _g.modal != "" or _g._drag != -1 or _g._right_down or not _g.chart.draft.is_empty():
		return
	_focus = _g.desk.focused
	_g.modal = "stamp"
	count = 0
	turn = 0
	hint = ""
	held = false
	erasing = false
	anchor = target if _g.chart.contains(target) else Vector2.INF
	hover = Vector2.INF
	_g.set_view(true)
	if not _handle:
		_handle = Handle.new()
		_g.desk.add_child(_handle)
		_handle.hide()
	label.clear()
	label.show()
	_redraw()


func close() -> void:
	cancel_drag()
	erasing = false
	label.hide()
	anchor = Vector2.INF
	_g.modal = ""
	_g.set_view(_focus)
	_redraw()


func _redraw() -> void:
	_g.hud.queue_redraw()
	_overlay.queue_redraw()
	_g.desk.redraw()


func _stop() -> void:
	if _strike and _strike.is_running():
		_strike.kill()
	if _handle:
		_handle.hide()


func cancel_drag() -> void:
	if _g == null or _g.modal != "stamp":
		return
	held = false
	_pressed_index = -1
	erase_index = -1
	hover = Vector2.INF
	_stop()
	_redraw()


func _at(at: Vector2) -> Vector2:
	if _g.hud.hit(at) != "" or label.get_rect().has_point(at):
		return Vector2.INF
	var point: Vector2 = _g.chart.point(_g.desk.paper_at(at))
	return point if _g.chart.contains(point) else Vector2.INF


func _mark(point: Vector2) -> Dictionary:
	var title := label.text.strip_edges()
	return {
		"pos": point,
		"name": title if title != "" else Art.NAMES[cut],
		"cut": cut,
		"dye": dye,
		"size_id": size_id,
		"turn": turn,
		"caption": title != ""
	}


func _proof() -> void:
	if _g.modal != "stamp":
		return
	# Lift the miniature off the paper so it cannot cover the new print.
	# Leave a faint registration ring at the captain's estimate only.
	if _g.chart.contains(_g.chart.marker):
		var pawn: Vector2 = _g.chart.pixel(_g.chart.marker)
		if _g.chart.AREA.grow(-19).has_point(pawn):
			for i in 4:
				_overlay.draw_arc(
					pawn,
					17.,
					i * PI * .5 - .48,
					i * PI * .5 + .48,
					12,
					Color("12575ba3"),
					1.6,
					true
				)
	if erasing:
		if erase_index >= 0:
			_ring(_g.chart.marks[erase_index])
		return
	var at := hover if hover.is_finite() else anchor
	if not at.is_finite():
		return
	var p: Vector2 = _g.chart.pixel(at)
	var area: Rect2 = _g.chart.AREA
	var radius := Art.diameter(p, area, size_id, turn) * .5 + 3
	Art.print_on(_overlay, p, area, _mark(at), .61)
	for i in 4:
		_overlay.draw_arc(
			p, radius, i * PI / 2. - .28, i * PI / 2. + .28, 12, Color("9c371a"), 2., true
		)
	_overlay.draw_circle(p, 3.5, Color("ffeed0"))
	_overlay.draw_circle(p, 2., Color("8c2c15"))


func _radius(mark: Dictionary, p: Vector2) -> float:
	return Art.diameter(p, _g.chart.AREA, mark.size_id, mark.turn) * .5


func _ring(mark: Dictionary) -> void:
	var p: Vector2 = _g.chart.pixel(mark.pos)
	var radius := _radius(mark, p)
	var red := Color("a62716") if held else Color("ba411c")
	_overlay.draw_circle(p, radius, Color(red, .19 if held else .09))
	_overlay.draw_arc(p, radius, 0, TAU, 64, Color("fff3ca"), 6., true)
	_overlay.draw_arc(p, radius, 0, TAU, 64, red, 3., true)
	var size := minf(11., radius * .4)
	var badge := p + Vector2(.707, -.707) * (radius - size)
	_overlay.draw_circle(badge, size, Color("fff3ca"), true, -1, true)
	_overlay.draw_circle(badge, size * .82, red, true, -1, true)
	for side in [-1, 1]:
		var d := Vector2(1, side) * size * .38
		_overlay.draw_line(badge - d, badge + d, Color("fff3ca"), 2., true)


func _stamp_at(point: Vector2) -> int:
	if not point.is_finite():
		return -1
	var sheet = _g.chart
	var pixel: Vector2 = sheet.pixel(point)
	var best := -1
	var nearest := INF
	# The nearest centre wins. Lift the top print first when centres coincide.
	for i in range(sheet.marks.size() - 1, -1, -1):
		var mark: Dictionary = sheet.marks[i]
		if not mark.has("cut") or not sheet.contains(mark.pos):
			continue
		var p: Vector2 = sheet.pixel(mark.pos)
		var distance := pixel.distance_to(p)
		if distance < nearest and distance <= _radius(mark, p):
			nearest = distance
			best = i
	return best


func _erase(point: Vector2) -> void:
	var index := _pressed_index
	cancel_drag()
	if index < 0 or _stamp_at(point) != index:
		return
	var mark: Dictionary = _g.chart.marks.pop_at(index)
	_g._undo.append({"kind": "restore", "group": "marks", "item": mark, "at": index})
	count += 1
	hint = "已擦去「%s」。按右键可恢复。" % mark.name
	_save_chart()
	_g.sound.play("draw")


func _save_chart() -> void:
	_g.chart.queue_redraw()
	_g._checkpoint()
	if _g.save_warning != "":
		hint = _g.save_warning


func _undo() -> void:
	if count <= 0:
		return
	cancel_drag()
	var restore: bool = _g._undo.back().kind == "restore"
	var previous: String = _g.message
	_g._undo_last()
	_g.message = previous
	count -= 1
	hint = "已恢复刚擦去的印记。" if restore else "已揭去上一枚印记。"
	_save_chart()


func _move(point: Vector2, high: bool) -> void:
	var pixel: Vector2 = _g.chart.pixel(point)
	var width := Art.diameter(pixel, _g.chart.AREA, size_id, turn)
	_handle.position = _g.desk._on_table(pixel) + Vector3.UP * (63. if high else .25)
	_handle.scale = Vector3.ONE * clampf(width / 95., .55, 1.25)
	_handle.rotation.y = -turn * PI / 12.
	_handle.show()


func _print(point: Vector2) -> void:
	if not _g.chart.contains(point):
		return
	_stop()
	_handle.set_face(Art.FILES[cut], Art.INKS[dye])
	_move(point, false)
	var mark := _mark(point)
	_g.chart.marks.append(mark)
	_g._undo.append({"kind": "mark"})
	count += 1
	hover = Vector2.INF
	anchor = Vector2.INF
	hint = "「%s」已印在手稿上，右键可以撤回。" % mark.name
	label.clear()
	_save_chart()
	_g.sound.play("press")
	_strike = create_tween()
	var floor_y := _handle.position.y
	_handle.position.y += 53.
	(
		_strike
		. tween_property(_handle, "position:y", floor_y, .078)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_IN)
	)
	_strike.tween_interval(.1)
	(
		_strike
		. tween_property(_handle, "position:y", floor_y + 111., .23)
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_IN)
	)
	_strike.tween_callback(_handle.hide)
	_redraw()


func action(id: String) -> void:
	if id == "back" or id == "stamp":
		close()
		return
	if held:
		return
	hint = ""
	if id.begins_with("cut") and id[-1].to_int() in range(8):
		erasing = false
		erase_index = -1
		cut = id[-1].to_int()
	elif id.begins_with("dye") and id[-1].to_int() in range(3):
		dye = id[-1].to_int()
	elif id.begins_with("scale") and id[-1].to_int() in range(3):
		size_id = id[-1].to_int()
	elif id == "stamp_turn" or id == "stamp_left":
		turn = posmod(turn + (1 if id == "stamp_turn" else -1), 24)
	elif id == "stamp_anchor" and anchor.is_finite() and not erasing:
		_print(anchor)
		return
	elif id == "stamp_erase":
		cancel_drag()
		erasing = not erasing
	elif id == "stamp_undo":
		_undo()
	else:
		return
	_g.sound.play("click")
	_redraw()


func input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		_shortcut(ev)
	elif ev is InputEventMouseMotion:
		_motion(ev.position)
	elif ev is InputEventMouseButton and (held or not label.get_rect().has_point(ev.position)):
		_pointer(ev)


func _shortcut(ev: InputEventKey) -> void:
	if label.has_focus():
		if ev.keycode == KEY_ESCAPE:
			label.release_focus()
		return
	if ev.keycode in [KEY_P, KEY_ESCAPE]:
		close()
	elif ev.keycode == KEY_Z and ev.ctrl_pressed:
		action("stamp_undo")
	elif ev.keycode >= KEY_1 and ev.keycode <= KEY_8:
		action("cut%d" % (ev.keycode - KEY_1))
	elif ev.keycode in [KEY_Q, KEY_E]:
		action("stamp_left" if ev.keycode == KEY_Q else "stamp_turn")


func _motion(position: Vector2) -> void:
	_g.hud.point(position)
	var point := _at(position)
	if hover == point:
		return
	hover = point
	if erasing:
		erase_index = _stamp_at(point)
		if held and erase_index != _pressed_index:
			erase_index = -1
	elif held:
		if hover.is_finite():
			_move(hover, true)
		else:
			_handle.hide()
	_redraw()


func _pointer(ev: InputEventMouseButton) -> void:
	if ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
		if held:
			cancel_drag()
		else:
			action("stamp_undo")
		return
	if ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and ev.pressed:
		action(
			(
				"scale%d"
				% clampi(size_id + (1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -1), 0, 2)
			)
		)
		return
	if ev.button_index != MOUSE_BUTTON_LEFT:
		return
	var point := _at(ev.position)
	if ev.pressed:
		_press(point, _g.hud.hit(ev.position))
	elif held:
		held = false
		if erasing:
			_erase(point)
		elif point.is_finite():
			_print(point)
		else:
			cancel_drag()


func _press(point: Vector2, id: String) -> void:
	label.release_focus()
	if id != "":
		action(id)
		if not id.begins_with("cut"):
			return
	elif not point.is_finite():
		return
	_stop()
	held = true
	hover = point
	if erasing:
		erase_index = _stamp_at(point)
		_pressed_index = erase_index
	else:
		_handle.set_face(Art.FILES[cut], Art.INKS[dye])
		if hover.is_finite():
			_move(point, true)
	_redraw()


func draw_case(h) -> void:
	Case.draw(h, self)
