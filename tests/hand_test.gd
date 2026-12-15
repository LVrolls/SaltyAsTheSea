extends SceneTree
## Physical hand input at the table. No test touches the captain's save.
const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
var slot := "user://hand-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
var g
var failures := 0


func _initialize() -> void:
	call_deferred("_flow")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _redraw() -> void:
	await process_frame
	await process_frame


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		root.push_input(e, true)


func _press(p: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = p
	e.pressed = down
	e.button_index = button
	root.push_input(e, true)


func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e, true)


func _card(i: int) -> Vector2:
	return g.hand.card_rect(i).get_center()


func _snapshot() -> Array:
	return [
		g.v.ap,
		g.v.loot,
		g.v.food,
		g.v.cards.duplicate(true),
		g.v.discards.duplicate(),
		g.chart.route.duplicate(),
		g.chart.marker,
		g.story.sight,
		g._undo.size(),
		FileAccess.get_sha256(slot)
	]


func _inspect() -> void:
	var before := _snapshot()
	var start := _card(2)
	var boat: Vector2 = g.desk.screen_for(g.chart.pixel(g.chart.marker))
	var rest: Transform3D = g.hand.cards[2].transform
	_press(start, true)
	_check(g.hand.held == 2 and _snapshot() == before, "press picks up without spending")
	await create_timer(.43).timeout
	var read: Transform3D = g.hand.cards[2].transform
	_check(
		read.origin.z > rest.origin.z + 100. and absf(read.basis.z.y) > .01, "tilts closer to lens"
	)
	_press(start, false)
	_check(g.hand.held == -1 and _snapshot() == before, "release after reading returns the card")
	await create_timer(.31).timeout
	_check(g.hand.cards[2].position.distance_to(rest.origin) < .5, "returns to original seat")
	for cancel in ["back", "outside", "escape", "right", "focus", "window", "os"]:
		_press(start, true)
		_move(boat)
		_check(g.hand.over_chart and g.hand.held == 2, "can play over chart")
		for key in [KEY_1, KEY_5, KEY_TAB, KEY_E, KEY_M, KEY_R, KEY_J, KEY_H, KEY_SPACE, KEY_F]:
			_key(key)
		_press(boat, true, MOUSE_BUTTON_WHEEL_UP)
		_press(boat, true)
		_check(
			g.hand.held == 2 and g._drag == -1 and not g.desk.focused and g.modal == "",
			"exclusive capture"
		)
		var end := boat
		match cancel:
			"back":
				end = start
			"outside":
				end = g.hud.hits["decks"].get_center()
			"escape":
				_key(KEY_ESCAPE)
			"right":
				_press(boat, true, MOUSE_BUTTON_RIGHT)
				_press(boat, false, MOUSE_BUTTON_RIGHT)
			"focus":
				g.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			"window":
				g.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			"os":
				var event := InputEventMouseButton.new()
				event.position = boat
				event.button_index = MOUSE_BUTTON_LEFT
				event.canceled = true
				root.push_input(event, true)
		_press(end, false)
		_check(g.hand.held == -1 and _snapshot() == before, "cancel cleanly by " + cancel)
	_press(_card(3), true)
	_move(boat)
	_check(g.hand.held == 3 and not g.v.can_play(3), "can inspect disabled card")
	_press(boat, false)
	_key(KEY_4)
	_check(_snapshot() == before, "unavailable card consumes nothing")
	_press(_card(1), true)
	_press(_card(0), false)
	_check(_snapshot() == before, "release over a different card cancels without motion event")


func _exclusive() -> void:
	var boat: Vector2 = g.desk.screen_for(g.chart.pixel(g.chart.marker))
	var shelf: Vector2 = g.hud.hits["tool8"].get_center()
	for target in [boat, shelf]:
		_press(target, true)
		_press(_card(2), true)
		_key(KEY_3)
		_check(g.hand.held == -1 and g.v.ap == 2, "existing drag owns the pointer")
		_key(KEY_ESCAPE)
		_press(_card(2), false)
	g.act("tool2")
	_press(boat, true)
	_press(_card(2), true)
	_key(KEY_3)
	_check(not g.chart.draft.is_empty() and g.hand.held == -1 and g.v.ap == 2, "ink owns input")
	_key(KEY_ESCAPE)
	_press(_card(2), false)
	g.act("tool0")
	await _redraw()


func _play() -> void:
	var route: Array = g.chart.route.duplicate()
	var marker: Vector2 = g.chart.marker
	var boat: Vector2 = g.desk.screen_for(g.chart.pixel(marker))
	_press(_card(4), true)
	_check(not g.v.cards[4].used, "no consumption on mouse down")
	_press(_card(4) + Vector2(2, -3), false)
	_check(g.v.cards[4].used and g.v.ap == 2, "short click plays free journal on release")
	_press(_card(2), true)
	_move(boat)
	await create_timer(.32).timeout
	var card: Transform3D = g.hand.cards[2].transform
	var center: Vector2 = (
		Vector2(800, 500)
		+ Vector2(card.origin.x, -card.origin.y) * g.desk._focal_length() / -card.origin.z
	)
	_check(
		center.x - boat.x > 165. and card.origin.z < -220.,
		"playing hand draws back and keeps ship clear"
	)
	_press(boat, false)
	_press(boat, false)
	_check(g.v.cards[2].used and g.v.loot == 1 and g.v.ap == 1, "drop plays exactly once")
	_check(
		g.chart.route == route and g.chart.marker == marker and g._drag == -1,
		"no fallthrough to chart or ship"
	)
	_check(g.v.discards.size() == 1 and g.v.can_move(), "played card enters discard pile")
	_key(KEY_1)
	_check(g.v.ap == 0 and g.story.sight != "", "number keys still resolve survey")
	_key(KEY_TAB)
	await _redraw()
	_check(g.desk.focused and not g.hand.visible and g.hand.held == -1, "leaning in dismisses hand")


func _flow() -> void:
	g = Table.instantiate()
	g.save = Save.new(slot)
	g.story.river = 4
	g.story.briefed = true
	g.story.ship = 1
	g.chart.route.append(Vector2(2.5, 0))
	root.add_child(g)
	await _redraw()
	_key(KEY_SPACE)
	await _redraw()
	_check(g.hand.visible and g.v.phase == "sailing", "opening hand dealt")
	await _inspect()
	await _exclusive()
	await _play()
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	print("hand: %d failures" % failures)
	quit(1 if failures else 0)
