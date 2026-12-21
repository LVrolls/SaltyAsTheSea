extends RefCounted
## The seam is in the captain's chart miles. Moving the paper on the desk
## must never move a boat, uncover a sighting, or alter the working chart.
const Atlas = preload("res://game/atlas.gd")
const Chart = preload("res://game/chart.gd")
const Captains = preload("res://game/captains.gd")
const Folio = preload("res://game/folio.gd")
const HOME := Vector2(-1.45, .15)
const FIELD := Chart.AREA.size
const PITCH := Chart.MILE * Chart.MIN_ZOOM
const MAX_ZOOM := 5.
const MIN_ZOOM := .28
const TABLE := Rect2(0, 0, 1600, 1000)
const PULL := 6.

var leaf: Chart
var papers: Dictionary[int, SubViewport] = {}
var captain := ""
var notes: Array[Dictionary] = []
var cursor := -1
var bound: Array[int] = []
# Only the unbound scrolls are on the rack.
var rolls: Array[int] = []
var selected := -1
var use_id := -1
var print_id := -1
var loose := -1
var loose_at := Vector2.ZERO
var origin := Vector2.ZERO
var zoom := 1.
var pointer := Vector2.ZERO
var press := Vector2.INF
var ready_to_join := false
var printing := false
var at_sea := false
var has_press := false
var notice := ""
var opened := 1.
var _start := Vector2.ZERO
var _grip := Vector2.ZERO
var _moved := false
var _gesture := ""
var _opening: Tween


func open(g, first := -1) -> void:
	close()
	at_sea = g.modal != "canal" and not g.story.inland()
	has_press = g.modal != "canal"
	bound.assign(g.story.bound)
	for i: int in g.story.rolls:
		if not bound.has(i):
			rolls.append(i)
	selected = first if first in bound else bound[0]
	# Keep the original strokes intact. The printing table clips each one
	# against the field of the individual leaf, even across multiple folds.
	leaf = Chart.new()
	leaf.marker = Vector2.INF
	leaf.planning = false
	leaf.strokes.assign(g.chart.strokes)
	leaf.marks = g.chart.marks.duplicate(true)
	leaf.pins = g.chart.pins.duplicate(true)
	if g.save is Captains.Career:
		captain = g.save.book.info(g.save.number).title
	for i in bound:
		_develop(g, i)
	_index_ink(g)
	_fit()
	if first in rolls:
		_unroll(g, first)
	elif first in bound and not _single():
		_focus(Atlas.center(Folio.sheet(first)), 1.15)
	else:
		g.sound.play("draw")
	if _single() and g.hud.is_inside_tree() and DisplayServer.get_name() != "headless":
		opened = 0.
		_opening = g.hud.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_opening.tween_method(_unfold.bind(g.hud), 0., 1., .35).set_delay(.2)
	g.hud.queue_redraw()


func _unfold(amount: float, hud: Control) -> void:
	opened = amount
	hud.queue_redraw()


func _finish_opening() -> void:
	if _opening:
		_opening.kill()
		_opening = null
	opened = 1.


func close() -> void:
	_finish_opening()
	for view in papers.values():
		if is_instance_valid(view):
			view.queue_free()
	papers.clear()
	if is_instance_valid(leaf):
		leaf.free()
	leaf = null
	bound.clear()
	rolls.clear()
	notes.clear()
	cursor = -1
	captain = ""
	selected = -1
	use_id = -1
	print_id = -1
	loose = -1
	printing = false
	ready_to_join = false
	notice = ""
	_release()


func _develop(g, i: int) -> void:
	if not papers.has(i):
		var copy: Chart = g.folio.paper(Folio.sheet(i))
		papers[i] = g.folio._viewport(copy, 1.6)
		copy.spread()


func _laid(p: Vector2) -> bool:
	return Atlas.inside(p) and Folio.index(Atlas.page(p)) in bound


func _index_ink(g) -> void:
	notes.clear()
	for mark in leaf.marks:
		if _laid(mark.pos):
			notes.append({"pos": mark.pos, "name": mark.name})
	for pin in leaf.pins:
		if _laid(pin.pos):
			notes.append({"pos": pin.pos, "name": g.hud.TOOLS[8 + pin.kind]})
	for path in leaf.strokes:
		if path.size() < 2:
			continue
		var right := floori(path.size() / 2.)
		var mid := path[right] if path.size() % 2 else path[right - 1].lerp(path[right], .5)
		if not _laid(mid):
			for sample in path:
				if _laid(sample):
					mid = sample
					break
		if _laid(mid):
			notes.append({"pos": mid, "name": "墨线"})


func _desk() -> Rect2:
	return Rect2(46, 117, 1508 if rolls.is_empty() else 1236, 743)


func _single() -> bool:
	return loose < 0 and bound.size() == 1


func _fit() -> void:
	var desk := _desk()
	var extent := Rect2(Vector2.ZERO, Vector2.ZERO)
	for i in bound:
		extent = extent.expand(Vector2(Folio.sheet(i)) * FIELD)
	extent = extent.grow_individual(FIELD.x / 2., FIELD.y / 2., FIELD.x / 2., FIELD.y / 2.)
	if _single():
		extent = Rect2(-Chart.ORIGIN, Folio.SIZE)
	else:
		extent = extent.grow(20.)
	if loose >= 0:
		# Leave thumb room beyond the hub, regardless of the correct edge.
		var half := (extent.position.abs().max(extent.end)).max(FIELD * 1.13)
		extent = Rect2(-half, half * 2.)
	var ratio := desk.size / extent.size
	zoom = minf(ratio.x, ratio.y)
	origin = desk.get_center() - extent.get_center() * zoom
	cursor = -1


func project(world: Vector2) -> Vector2:
	return origin + world * (PITCH * zoom)


func point(pixel: Vector2) -> Vector2:
	return (pixel - origin) / (PITCH * zoom)


func sheet_rect(i: int) -> Rect2:
	var size := FIELD * zoom
	return Rect2(project(Atlas.center(Folio.sheet(i))) - size * .5, size)


func _paper_rect(i: int) -> Rect2:
	if _single():
		return Rect2(origin - Chart.ORIGIN * zoom, Folio.SIZE * zoom)
	return sheet_rect(i)


func roll_rect(i: int) -> Rect2:
	var slot := rolls.find(i)
	if slot < 0:
		return Rect2()
	var dy := minf(108., 700. / maxi(1, rolls.size()))
	return Rect2(1303, 452 - (rolls.size() - 1) * dy * .5 + slot * dy, 268, 79)


func _anchor(i: int) -> int:
	var nearest := bound[0]
	var dest := Folio.sheet(i)
	for j in bound:
		if (
			dest.distance_squared_to(Folio.sheet(j))
			< dest.distance_squared_to(Folio.sheet(nearest))
		):
			nearest = j
	return nearest


func _joint(i: int) -> Vector2:
	return Vector2(Folio.sheet(i) - Folio.sheet(_anchor(i)))


func seam(i: int) -> Vector2:
	return sheet_rect(i).get_center() - _joint(i) * FIELD * zoom * .5


func _paper_at(p: Vector2) -> int:
	for i in bound:
		if _paper_rect(i).has_point(p):
			return i
	return -1


func _scroll_at(p: Vector2) -> int:
	for i in rolls:
		if roll_rect(i).has_point(p):
			return i
	return -1


func _limit() -> void:
	# Never strand a sheet off the table, even while panning a concave join.
	var desk := _desk().grow(-74.)
	var delta := Vector2.INF
	for i in bound:
		var sheet := sheet_rect(i)
		if desk.intersects(sheet):
			return
		var p := desk.get_center().clamp(sheet.position, sheet.end)
		var d := p.clamp(desk.position, desk.end) - p
		if d.length_squared() < delta.length_squared():
			delta = d
	origin += delta


func _zoom(g, pixel: Vector2, toward: bool) -> void:
	var world := point(pixel)
	zoom = clampf(zoom * (1.25 if toward else .8), MIN_ZOOM, MAX_ZOOM)
	origin += pixel - project(world)
	_limit()
	g.hud.queue_redraw()


func _focus(world: Vector2, scale_factor: float) -> void:
	zoom = scale_factor
	origin = _desk().get_center() - world * PITCH * zoom
	selected = Folio.index(Atlas.page(world))


func _unroll(g, i: int) -> void:
	printing = false
	ready_to_join = false
	loose = i if loose != i else -1
	if loose >= 0:
		_develop(g, i)
	_fit()
	if loose >= 0:
		_park()
	notice = ""
	g.sound.play("draw")
	g.hud.queue_redraw()


func _park() -> void:
	# Set it down on a free patch, keeping the impression on the old
	# manuscript exposed and never placing the new paper on its own seam.
	var size := FIELD * zoom
	var room := _desk().grow(-8.)
	var least := INF
	for corner: Vector2 in [
		room.end,
		Vector2(room.end.x, room.position.y),
		Vector2(room.position.x, room.end.y),
		room.position
	]:
		var center := corner + (room.get_center() - corner).sign() * size * .5
		var rect := Rect2(center - size * .5, size)
		var overlap := 0.
		for j in bound:
			overlap += rect.intersection(sheet_rect(j)).get_area()
		if rect.grow(26.).has_point(seam(loose)) or _aligned(center, center):
			overlap += size.x * size.y
		if overlap < least:
			least = overlap
			loose_at = center


func _aligned(p: Vector2, center: Vector2) -> bool:
	var field := sheet_rect(loose)
	# Let the player match real paper edges or bring the two impressions
	# together directly with a fingertip. Nothing snaps from a wrong side.
	var tolerance := (field.size * .16).clamp(Vector2(34, 28), Vector2(88, 65))
	var error := (field.get_center() - center).abs()
	return (error.x <= tolerance.x and error.y <= tolerance.y) or p.distance_to(seam(loose)) < 47.


func _carry(g, p: Vector2) -> void:
	var center := p + _grip
	ready_to_join = _aligned(p, center) and _scroll_at(p) == -1 and g.hud.hit(p) == ""
	if ready_to_join:
		loose_at = sheet_rect(loose).get_center()
	else:
		loose_at = center.clamp(Vector2(65, 131), Vector2(1380, 854))
	g.hud.queue_redraw()


func _drop(g) -> void:
	var i := loose
	if ready_to_join and g.story.stitch(i):
		bound.assign(g.story.bound)
		rolls.erase(i)
		selected = i
		loose = -1
		_index_ink(g)
		_fit()
		g._checkpoint()
		g.sound.play("place")
		notice = "%s的骑缝印合上了。" % Atlas.title(Folio.sheet(i))
	else:
		notice = "印纹没对上。再挪一挪，试试另一边。"
		g.sound.play("draw")
	ready_to_join = false
	g.hud.queue_redraw()


# True asks the owner to return to the desk, or take the signed print order.
func action(g, id: String) -> bool:
	_finish_opening()
	if id in ["back", "canal_close", "heirloom"]:
		g.sound.play("draw")
		return true
	if leaf == null or (id == "heirloom_print" and not has_press):
		return false
	if id.begins_with("unroll_"):
		var suffix := id.trim_prefix("unroll_")
		if suffix.is_valid_int() and int(suffix) in rolls:
			_unroll(g, int(suffix))
		return false
	match id:
		"heirloom_print":
			if loose >= 0:
				_unroll(g, loose)
			printing = not printing
		"heirloom_home":
			cursor = -1
			_focus(HOME, 3.5)
		"heirloom_fit":
			_fit()
		"heirloom_in", "heirloom_out":
			_zoom(g, _desk().get_center(), id == "heirloom_in")
		"heirloom_note", "heirloom_prior":
			if notes.is_empty():
				return false
			if id == "heirloom_prior":
				cursor = posmod(cursor - 1 if cursor >= 0 else -1, notes.size())
			else:
				cursor = posmod(cursor + 1, notes.size())
			_focus(notes[cursor].pos, 2.25 if zoom > 3. and notes.size() == 1 else 3.8)
		_:
			return false
	notice = ""
	_release()
	g.sound.play("draw")
	g.hud.queue_redraw()
	return false


func _key(g, code: Key) -> bool:
	match code:
		KEY_ESCAPE, KEY_M, KEY_C:
			return action(g, "back")
		KEY_MINUS, KEY_KP_SUBTRACT:
			action(g, "heirloom_out")
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			action(g, "heirloom_in")
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			action(g, "heirloom_note" if code == KEY_BRACKETRIGHT else "heirloom_prior")
		KEY_HOME:
			action(g, "heirloom_home")
		KEY_0, KEY_KP_0:
			action(g, "heirloom_fit")
	return false


func _pick(g, p: Vector2) -> bool:
	notice = ""
	_release()
	var i := _scroll_at(p)
	if i >= 0:
		_unroll(g, i)
		if loose < 0:
			return false
		_gesture = "pull"
	elif g.hud.hit(p) != "":
		var id: String = g.hud.hit(p)
		if at_sea and id in ["find", "estuary", "official"]:
			g.act(id)
			return false
		if id != "heirloom_print":
			return action(g, id)
		action(g, id)
		if not printing:
			return false
		_gesture = "stamp"
	elif printing and _paper_at(p) >= 0:
		print_id = _paper_at(p)
		g.sound.play("place")
		return true
	elif loose >= 0 and Rect2(loose_at - FIELD * zoom * .5, FIELD * zoom).has_point(p):
		_gesture = "carry"
		_grip = loose_at - p
	else:
		_gesture = "pan"
		_start = origin
	if _gesture in ["pull", "carry"]:
		_start = loose_at
	press = p
	g.hud.queue_redraw()
	return false


func _move(g, p: Vector2) -> void:
	if not _moved and press.distance_to(p) < PULL:
		return
	_moved = true
	if _gesture in ["carry", "pull"]:
		_carry(g, p)
	elif _gesture == "stamp":
		g.hud.queue_redraw()
	elif _gesture == "pan":
		cursor = -1
		origin = _start + p - press
		_limit()
		g.hud.queue_redraw()
	Input.set_default_cursor_shape(Input.CURSOR_DRAG)


func _end(g, p: Vector2) -> bool:
	if not press.is_finite():
		return false
	_move(g, p)
	if _moved:
		if _gesture in ["carry", "pull"]:
			_drop(g)
		elif _gesture == "stamp" and _paper_at(p) >= 0 and g.hud.hit(p) == "":
			print_id = _paper_at(p)
			g.sound.play("place")
			return true
	elif _gesture not in ["pull", "stamp"]:
		if loose >= 0:
			if p.distance_to(seam(loose)) < 47. or (_gesture == "pan" and _aligned(p, p)):
				ready_to_join = true
				_drop(g)
			elif _gesture == "pan":
				loose_at = p
				_drop(g)
		elif _paper_at(p) >= 0:
			selected = _paper_at(p)
			if at_sea and not printing:
				use_id = selected
				g.sound.play("draw")
				return true
			_focus(Atlas.center(Folio.sheet(selected)), 1.4 if zoom < 1.3 else 2.2)
	_release()
	g.hud.queue_redraw()
	return false


func _release() -> void:
	press = Vector2.INF
	_gesture = ""
	_grip = Vector2.ZERO
	_moved = false
	ready_to_join = false


func cancel() -> void:
	if _gesture in ["pull", "carry"]:
		loose_at = _start
	_release()
	printing = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _point(g, p: Vector2) -> void:
	g.hud.point(p)
	if g.hud.hover != "":
		return
	if printing:
		Input.set_default_cursor_shape(Input.CURSOR_CROSS)
		g.hud.queue_redraw()
	elif _scroll_at(p) >= 0 or (at_sea and loose < 0 and _paper_at(p) >= 0):
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	else:
		Input.set_default_cursor_shape(Input.CURSOR_MOVE)


func input(g, e: InputEvent) -> bool:
	if e is InputEventKey and e.pressed and not e.echo:
		return _key(g, e.keycode)
	if e is InputEventMouseMotion:
		pointer = e.position
		if press.is_finite() and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_move(g, pointer)
		else:
			if press.is_finite():
				cancel()
				g.hud.queue_redraw()
			_point(g, pointer)
	elif e is InputEventMouseButton:
		_finish_opening()
		pointer = e.position
		if e.canceled:
			cancel()
			g.hud.queue_redraw()
		elif e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			return action(g, "back")
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				return _pick(g, pointer)
			if _end(g, pointer):
				return true
			_point(g, pointer)
		elif (
			e.pressed
			and not press.is_finite()
			and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		):
			_zoom(g, pointer, (e.button_index == MOUSE_BUTTON_WHEEL_UP) != g.invert_zoom)
	return false
