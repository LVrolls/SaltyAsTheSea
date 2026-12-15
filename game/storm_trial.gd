extends Node
## A three-leg passage on a disposable chart. Corrections are graded from
## the written bearings. No real voyage, world map or career RNG is involved.
const Sheet = preload("res://game/trial_sheet.gd")
const Face = preload("res://ui/storm_case.gd")
const Folio = preload("res://game/folio.gd")
const LEGS := [Vector2(2, 0), Vector2(2, 0), Vector2(-1, -2)]
const HOURS := [12., 17., 22., 31.]
const SECONDS := [4.1, 5.4, 3.4]
const BEACON := Vector2(2, -2)
const TOLERANCE := .38
var sheet: Sheet
var leg := 0
var running := false
var guess := Vector2.INF
var passed := false
var elapsed := 0.
var misses := 0
var reply := ""
var taking := false
var photo := ""
var _g
var _origin := Vector2.ZERO
var _target := Vector2.ZERO
var _focus := false
var _basis: Basis
var _thunder := false
var _held := false
var _prior := Vector2.ZERO
var _ruling := Node2D.new()
var _owned: Array[PackedVector2Array] = []


func setup(game) -> void:
	_g = game
	_g.desk.viewport.add_child(_ruling)
	_ruling.scale = _g.chart.scale
	_ruling.z_index = 4
	_ruling.draw.connect(_draw_grid)
	_ruling.hide()


func open() -> void:
	if _g.modal not in ["", "help"] or _g.travelling or _g.previewing or _g.hidden_ui:
		return
	if (
		_g._drag != -1
		or _g._right_down
		or not _g.chart.draft.is_empty()
		or _g.hand.held >= 0
		or _g.pieces._kind >= 0
	):
		return
	_focus = _g.desk.focused
	_basis = _g.desk.boat.basis
	_thunder = _g._thunder
	_g.modal = "trial"
	_g.flight.stop()
	_g.hud.clear_hover()
	_g.hand.update_cards(false)
	_g.tray.visible = false
	_g.desk.set_focus(false, false)
	_g.chart.hide()
	sheet = Sheet.new()
	sheet.planning = false
	sheet.scale = _g.chart.scale
	_g.desk.viewport.add_child(sheet)
	_stamp(BEACON, 3, "北灯塔", 0, true)
	leg = 0
	misses = 0
	photo = ""
	_owned.clear()
	_launch()


func _launch() -> void:
	_origin = sheet.marker
	_target = _origin + LEGS[leg]
	sheet.route.assign([_target])
	sheet.last_target = Vector2.INF
	guess = Vector2.INF
	reply = ""
	passed = false
	running = true
	elapsed = 0.
	_g.hidden_ui = false
	_g._thunder = false
	_g.desk.face(LEGS[leg])
	_g.sound.play("sail")
	_refresh()
	tick(0.)


func _stamp(p: Vector2, block: int, label: String, dye: int, caption: bool) -> void:
	sheet.marks.append(
		{
			"pos": p,
			"name": label,
			"cut": block,
			"dye": dye,
			"size_id": 0,
			"turn": 0,
			"caption": caption
		}
	)


func _refresh() -> void:
	sheet.queue_redraw()
	_ruling.visible = not running and not passed
	_ruling.queue_redraw()
	_g.desk.arrange(sheet)
	_g.desk.redraw()
	_g.hud.hits.clear()
	_g.hud.clear_hover()
	_g.hud.queue_redraw()


func _draw_grid() -> void:
	if not sheet:
		return
	var c := Color("16424e54")
	for x in range(-7, 8):
		_ruling.draw_dashed_line(
			sheet.pixel(Vector2(x, -4)), sheet.pixel(Vector2(x, 4)), c, 1.4, 5., true, true
		)
	for y in range(-3, 4):
		_ruling.draw_dashed_line(
			sheet.pixel(Vector2(-7.5, y)), sheet.pixel(Vector2(7.5, y)), c, 1.4, 5., true, true
		)


func tick(dt: float) -> void:
	if not running:
		return
	elapsed = minf(elapsed + dt, SECONDS[leg])
	var t := elapsed / float(SECONDS[leg])
	var speed := smoothstep(0., .25, t) * (1. - smoothstep(.78, 1., t))
	var hour := lerpf(HOURS[leg], HOURS[leg + 1], smoothstep(0., 1., t))
	var rain := smoothstep(.03, .39, t) * (1. - smoothstep(.72, .98, t))
	if leg == 2:
		rain = 0.
	var surge := clampf((t - .14) / .8, 0., 1.) if leg == 1 else 0.
	_g.squall.expose(hour, elapsed, speed, 0., rain, surge)
	_g.sound.set_passage(speed, 0.)
	_g.hud.queue_redraw()
	if t < 1.:
		return
	running = false
	_g.squall.settle()
	_g.desk.set_focus(false, false)
	_g.hidden_ui = false
	sheet.last_target = _target
	sheet.route.clear()
	_g.sound.play("arrive")
	_refresh()


func _check_fix() -> void:
	# The last sight is an absolute reference, so earlier errors need not
	# be carried into the final landfall.
	var reference := (
		BEACON + Vector2.RIGHT * 2.
		if leg == 2
		else _target + (Vector2.DOWN if leg == 0 else Vector2.UP)
	)
	if guess.distance_to(reference) > TOLERANCE:
		misses += 1
		reply = ["先找到红叉，再垂直往下数一格。", "北在上方。从这一次的红叉向上数一格。", "和北灯塔对齐，向右数两格。别从红叉起算。"][leg]
		if guess.distance_to(_target) < .28 and leg < 2:
			reply = "船棋正压着红叉。从船底向%s移一格。" % ("南" if leg == 0 else "北")
		_g.sound.play("click")
	else:
		passed = true
		sheet.strokes.append(PackedVector2Array([_origin, guess]))
		_stamp(guess, [7, 5, 2][leg], Face.TITLES[leg], 1, false)
		sheet.last_target = Vector2.INF
		_g.sound.play("press")
		reply = ["南流记下了。下一段，从你刚摆的船棋向东出发。", "巨浪已经过去。天亮后，留心北灯塔的方位。", "三枚航印已齐。试航时画的线可以印成一张纪念海图。"][leg]
	_refresh()


func _set_guess(p: Vector2) -> void:
	var snap := p.round()
	guess = snap if p.distance_to(snap) < .24 and sheet.contains(snap) else p
	sheet.marker = guess
	reply = ""
	_refresh()


func cancel_drag() -> void:
	if not sheet:
		return
	if _held:
		_held = false
		guess = _prior
		sheet.marker = _origin if not guess.is_finite() else guess
	sheet.draft.clear()
	_refresh()


func _mouse(e: InputEventMouseButton) -> void:
	if e.canceled:
		cancel_drag()
		return
	if e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		if _held or not sheet.draft.is_empty():
			cancel_drag()
		elif not _owned.is_empty() and not running:
			sheet.strokes.erase(_owned.pop_back())
			_refresh()
		return
	if e.button_index != MOUSE_BUTTON_LEFT:
		return
	var px: Vector2 = _g.desk.paper_at(e.position)
	var p := sheet.point(px)
	var key: String = _g.hud.hit(e.position)
	if e.pressed:
		if key != "":
			if not e.double_click:
				action(key)
		elif not running and not passed and sheet.contains(p):
			if e.shift_pressed:
				sheet.draft.append(px)
			else:
				_held = true
				_prior = guess
				_set_guess(p)
	elif _held:
		if not sheet.contains(p) or key != "":
			cancel_drag()
			return
		_held = false
		_set_guess(p)
		_g.sound.play("place")
	elif not sheet.draft.is_empty():
		if sheet.draft.size() > 1:
			var stroke := PackedVector2Array()
			for point in sheet.draft:
				stroke.append(sheet.point(point))
			sheet.strokes.append(stroke)
			_owned.append(stroke)
		sheet.draft.clear()
		_refresh()


func input(e: InputEvent) -> void:
	if taking:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE, KEY_B:
				close()
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				action("trial_next")
			KEY_H:
				if running:
					_g.hidden_ui = not _g.hidden_ui
					_g.hud.hits.clear()
					_g.hud.queue_redraw()
			KEY_R:
				action("trial_replay")
	elif e is InputEventMouseButton:
		_mouse(e)
	elif e is InputEventMouseMotion:
		_g.hud.point(e.position)
		if running or passed:
			return
		var px: Vector2 = _g.desk.paper_at(e.position)
		var p := sheet.point(px)
		if sheet.contains(p):
			if _held:
				_g.desk.place(px, false)
			elif not sheet.draft.is_empty() and sheet.draft[-1].distance_to(px) >= 2.:
				sheet.draft.append(px)
				sheet.queue_redraw()
				_g.desk.redraw()
			Input.set_default_cursor_shape(Input.CURSOR_CROSS)


func action(id: String) -> void:
	if taking or not sheet:
		return
	if id == "back":
		close()
		return
	if _held or not sheet.draft.is_empty():
		return
	match id:
		"trial_next":
			if running:
				tick(SECONDS[leg])
			elif passed:
				if leg == 2:
					close()
				else:
					leg += 1
					_launch()
			elif guess.is_finite():
				_check_fix()
		"trial_replay":
			if not running and not passed:
				sheet.marker = _origin
				_launch()
		"trial_print":
			if passed and leg == 2:
				_print()


func _print() -> void:
	if not photo.is_empty() and FileAccess.file_exists(photo):
		OS.shell_show_in_file_manager(photo)
		return
	if DisplayServer.get_name() == "headless":
		return
	taking = true
	var copy := Sheet.new()
	copy.marker = Vector2.INF
	copy.planning = false
	copy.marks.assign(sheet.marks.duplicate(true))
	copy.corrections = misses
	copy.marks[-1].caption = true
	copy.marks[-1].name = "推测终点"
	copy.strokes.assign(sheet.strokes.duplicate())
	var proof: SubViewport = _g.folio._viewport(copy, 2.)
	await RenderingServer.frame_post_draw
	var image := proof.get_texture().get_image()
	proof.queue_free()
	photo = Folio._write_image(image, "暴风试航", _g.folio._directory())
	reply = "已印好纪念海图，点「查看」找到图片。" if not photo.is_empty() else "印制失败，请检查图片目录或磁盘空间。"
	taking = false
	_g.hud.queue_redraw()


func close() -> void:
	if not sheet or taking:
		return
	_held = false
	running = false
	_g.hidden_ui = false
	_ruling.hide()
	sheet.hide()
	sheet.queue_free()
	sheet = null
	_g.chart.show()
	_g.modal = ""
	_g.desk.set_focus(_focus, false)
	_g._resting_view()
	_g._thunder = _thunder
	_g.hud.hits.clear()
	_g.hud.clear_hover()
	_g._refresh(false)
	_g.desk.boat.basis = _basis
