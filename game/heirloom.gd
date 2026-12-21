extends RefCounted
## A reading copy of the captain's ink. Never borrow the working chart's
## camera, the trading map or a vessel's position to show this page.
const Atlas = preload("res://game/atlas.gd")
const Chart = preload("res://game/chart.gd")
const Captains = preload("res://game/captains.gd")
const Folio = preload("res://game/folio.gd")
const SCALE := 1.05
const SHEET := Rect2(Vector2(68, 173), Folio.SIZE * SCALE)
const MAP := Rect2(SHEET.position + Chart.AREA.position * SCALE, Chart.AREA.size * SCALE)
const HOME := Vector2(-1.45, .15)
var leaf: Chart
var paper: SubViewport
var captain := ""
var notes: Array[Dictionary] = []
var dots: Array[PackedVector2Array] = []
var cursor := -1
var drag := Vector2.INF


func open(g) -> void:
	close()
	leaf = Chart.new()
	leaf.marker = Vector2.INF
	leaf.planning = false
	leaf.strokes.assign(g.chart.strokes)
	leaf.marks = g.chart.marks.duplicate(true)
	leaf.pins = g.chart.pins.duplicate(true)
	# A fold can run right through a stroke. Leave all strokes available
	# so panning between sheets still shows a single continuous pen line.
	for mark in leaf.marks:
		notes.append({"pos": mark.pos, "name": mark.name})
	for pin in leaf.pins:
		notes.append({"pos": pin.pos, "name": g.hud.TOOLS[8 + pin.kind]})
	for stroke in leaf.strokes:
		var right := floori(stroke.size() / 2.)
		var middle := (
			stroke[right] if stroke.size() % 2 else stroke[right - 1].lerp(stroke[right], .5)
		)
		notes.append({"pos": middle, "name": "墨线"})
	for i in 9:
		dots.append(PackedVector2Array())
	for note in notes:
		if Atlas.inside(note.pos):
			var id := Atlas.page(note.pos)
			dots[Folio.index(id)].append((note.pos - Atlas.center(id)) / Atlas.SIZE)
	if g.save is Captains.Career:
		captain = g.save.book.info(g.save.number).title
	leaf.focus_on(HOME, 1.6)
	if not notes.is_empty():
		_focus_note(0)
	paper = g.folio._viewport(leaf, 1.25)
	g.sound.play("draw")


func close() -> void:
	if is_instance_valid(paper):
		paper.queue_free()
	paper = null
	leaf = null
	notes.clear()
	dots.clear()
	cursor = -1
	captain = ""
	drag = Vector2.INF


func _focus_note(index: int) -> void:
	cursor = posmod(index, notes.size())
	leaf.focus_on(notes[cursor].pos, 1.5)


func _redraw(g) -> void:
	paper.render_target_update_mode = SubViewport.UPDATE_ONCE
	g.hud.queue_redraw()


func _zoom(g, local: Vector2, toward: bool) -> void:
	if leaf.zoom_at(local, 1.25 if toward else .8):
		_redraw(g)


# Report dismissal to the owner. It knows which page to put back on the desk.
func action(g, id: String) -> bool:
	if id in ["back", "canal_close", "heirloom"]:
		g.sound.play("draw")
		return true
	if not leaf:
		return false
	var page := Folio.index(leaf.page)
	match id:
		"heirloom_next", "heirloom_prev":
			var step := 1 if id == "heirloom_next" else -1
			leaf.whole_page(Folio.sheet(posmod(page + step, 9)))
		"heirloom_home":
			leaf.focus_on(HOME, 1.6)
		"heirloom_fit":
			leaf.whole_page(leaf.page)
		"heirloom_in", "heirloom_out":
			_zoom(g, Chart.ORIGIN, id == "heirloom_in")
			return false
		"heirloom_note", "heirloom_prior":
			if notes.is_empty():
				return false
			if cursor == 0 and notes.size() == 1:
				leaf.focus_on(notes[0].pos, 3.0 if leaf.magnification < 3. else 1.5)
			elif id == "heirloom_prior":
				_focus_note(cursor - 1 if cursor >= 0 else -1)
			else:
				_focus_note(cursor + 1)
		_:
			if not id.match("heirloom_page?") or id[-1] not in "012345678":
				return false
			leaf.whole_page(Folio.sheet(int(id[-1])))
	if id not in ["heirloom_note", "heirloom_prior"]:
		cursor = -1
	drag = Vector2.INF
	g.sound.play("draw")
	_redraw(g)
	return false


func _key(g, code: Key) -> bool:
	match code:
		KEY_ESCAPE, KEY_M, KEY_C:
			return action(g, "back")
		KEY_LEFT, KEY_RIGHT:
			action(g, "heirloom_prev" if code == KEY_LEFT else "heirloom_next")
		KEY_MINUS, KEY_KP_SUBTRACT:
			action(g, "heirloom_out")
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			action(g, "heirloom_in")
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			action(g, "heirloom_note" if code == KEY_BRACKETRIGHT else "heirloom_prior")
		KEY_HOME:
			action(g, "heirloom_home")
		KEY_0:
			action(g, "heirloom_fit")
		_:
			if code >= KEY_1 and code <= KEY_9:
				action(g, "heirloom_page%d" % (code - KEY_1))
	return false


func input(g, e: InputEvent) -> bool:
	if e is InputEventKey and e.pressed and not e.echo:
		return _key(g, e.keycode)
	if e is InputEventMouseMotion:
		if drag.is_finite() and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			if leaf.pan_by((e.position - drag) / SCALE):
				cursor = -1
				_redraw(g)
			drag = e.position
			Input.set_default_cursor_shape(Input.CURSOR_DRAG)
		else:
			drag = Vector2.INF
			g.hud.point(e.position)
			if MAP.has_point(e.position):
				Input.set_default_cursor_shape(Input.CURSOR_MOVE)
	elif e is InputEventMouseButton:
		if not e.pressed or e.canceled:
			if e.button_index == MOUSE_BUTTON_LEFT:
				drag = Vector2.INF
				g.hud.point(e.position)
				if MAP.has_point(e.position):
					Input.set_default_cursor_shape(Input.CURSOR_MOVE)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			return action(g, "back")
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if MAP.has_point(e.position):
				drag = e.position
				Input.set_default_cursor_shape(Input.CURSOR_DRAG)
			elif not e.double_click:
				return action(g, g.hud.hit(e.position))
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if MAP.has_point(e.position):
				var toward: bool = e.button_index == MOUSE_BUTTON_WHEEL_UP
				_zoom(g, (e.position - SHEET.position) / SCALE, toward != g.invert_zoom)
	return false
