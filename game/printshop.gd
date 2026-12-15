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
var hint := ""
var _g
var _focus := false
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
	_g.chart.queue_redraw()
	_g._checkpoint()
	if _g.save_warning != "":
		hint = _g.save_warning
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
		cut = id[-1].to_int()
	elif id.begins_with("dye") and id[-1].to_int() in range(3):
		dye = id[-1].to_int()
	elif id.begins_with("scale") and id[-1].to_int() in range(3):
		size_id = id[-1].to_int()
	elif id == "stamp_turn" or id == "stamp_left":
		turn = posmod(turn + (1 if id == "stamp_turn" else -1), 24)
	elif id == "stamp_anchor" and anchor.is_finite():
		_print(anchor)
		return
	elif id == "stamp_undo":
		if count <= 0:
			return
		_stop()
		_g._undo_last()
		count -= 1
		_g.chart.queue_redraw()
		_g._checkpoint()
		hint = "已揭去上一枚印记。"
	else:
		return
	_g.sound.play("click")
	_redraw()


func input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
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
		return
	if ev is InputEventMouseMotion:
		_g.hud.point(ev.position)
		var point := _at(ev.position)
		if hover == point:
			return
		hover = point
		if held:
			if hover.is_finite():
				_move(hover, true)
			else:
				_handle.hide()
		_redraw()
		return
	if not ev is InputEventMouseButton or label.get_rect().has_point(ev.position) and not held:
		return
	_pointer(ev)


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
	if not ev.pressed:
		if held:
			held = false
			if point.is_finite():
				_print(point)
			else:
				cancel_drag()
		return
	label.release_focus()
	var id: String = _g.hud.hit(ev.position)
	if id != "":
		action(id)
		if not id.begins_with("cut"):
			return
	elif not point.is_finite():
		return
	_stop()
	held = true
	hover = point
	_handle.set_face(Art.FILES[cut], Art.INKS[dye])
	if hover.is_finite():
		_move(point, true)
	_redraw()


func draw_case(h) -> void:
	Case.draw(h, self)
