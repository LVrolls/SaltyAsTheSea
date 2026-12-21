extends "res://tests/table_test.gd"
## Exercise the actual HUD, mouse capture and reader from an isolated table.
const Pilotage = preload("res://game/pilotage.gd")
const CENTER := Vector2(800, 488)


func _move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e, true)


func _closed() -> void:
	_check(game.modal == "" and not game.rack.dragging, "the pickup has been returned")
	_check(
		game.chart.draft.is_empty() and game.chart.route.is_empty(),
		"no ink or routing side effects"
	)


func _inventory() -> void:
	var items: Array[int] = game.story.rolls
	for i in 9:
		var key := "scroll%d" % i
		_check(game.hud.hits.has(key) == (i in items), "show only acquired manuscripts")
		if i in items and game.hud.hits.has(key):
			var area: Rect2 = game.hud.hits[key]
			_check(game.hud.hit(area.get_center()) == key, "unobstructed pickup %d" % i)
			var pose: Vector4 = game.rack._rests[i]
			_check(
				game.hud.hit(Vector2(pose.x, pose.y)) == key, "physical center picks its own roll"
			)
			var portrait = game.rack._portraits[i]
			_check(portrait._title == Pilotage.title(i), "the painted band names this sea")
			_check(portrait.own_world_3d and portrait.get_camera_3d() != null, "isolated 3D camera")
			for j in items:
				if j < i and game.hud.hits.has("scroll%d" % j):
					_check(
						not area.grow(-.1).intersects(game.hud.hits["scroll%d" % j]),
						"independent pickups"
					)
	_check(game.rack._portraits.size() == items.size(), "no portraits of missing charts")


func _cancel_cases() -> void:
	var at: Vector2 = game.hud.hits.scroll4.get_center()
	for mode in ["escape", "right", "off table", "returned", "focus", "system cancel"]:
		_pointer(at, true)
		_check(game.rack.dragging, "left press captures before opening")
		_move(CENTER)
		_key(KEY_M)
		_check(game.rack.dragging and game.modal == "", "other actions cannot steal the roll")
		match mode:
			"escape":
				_key(KEY_ESCAPE)
			"right":
				_mouse(MOUSE_BUTTON_RIGHT, true, CENTER)
				_mouse(MOUSE_BUTTON_RIGHT, false, CENTER)
			"off table":
				_pointer(Vector2(821, 45), false)
			"returned":
				_pointer(at, false)
			"focus":
				game.rack.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			"system cancel":
				var e := InputEventMouseButton.new()
				e.position = CENTER
				e.button_index = MOUSE_BUTTON_LEFT
				e.canceled = true
				root.push_input(e, true)
		_closed()
		_pointer(at, false)
		await _redraw()
		_closed()


func _read(id: int, pull: bool) -> void:
	var snapshot := var_to_bytes(game.story.pack())
	if pull:
		var at: Vector2 = game.hud.hits["scroll%d" % id].get_center()
		_pointer(at, true)
		_move(CENTER)
		await _redraw()
		_check(game.rack.dragging and game.modal == "", "drag waits for release")
		_pointer(CENTER, false)
		await _redraw()
	else:
		await _choose("scroll%d" % id)
	_check(game.modal == "atlas" and not game.rack.dragging, "open the reader")
	if id in game.story.bound:
		_check(game.manuscript.selected == id, "the sewn sheet opens under the lens")
	else:
		_check(game.manuscript.loose == id, "unroll precisely the picked loose sheet")
	_check(not game.hud.hits.has("scroll4"), "closed rolls cannot steal clicks through paper")
	_key(KEY_ESCAPE)
	await _redraw()
	_closed()
	_check(game.rack._launch == -1, "closing retires the flight")
	_check(snapshot == var_to_bytes(game.story.pack()), "a pickup cannot earn or sew paper")


func _flow() -> void:
	await _open()
	_inventory()
	await _cancel_cases()
	await _read(4, true)
	_key(KEY_TAB)
	await _settle(true)
	_inventory()
	await _cancel_cases()
	game.story.river = 4
	game.story.ship = 1
	game.set_view(false)
	await _settle(false)
	for id in [5, 1, 8, 3, 6, 0, 7, 2]:
		game.story.reach(Pilotage.Folio.sheet(id))
		for bearing in Pilotage.route(id):
			Pilotage.light(game.story, id, bearing)
		_check(Pilotage.trade(game.story, id), "acquire manuscript %d" % id)
		game._refresh(false)
		await _redraw()
		_inventory()
	for id in game.story.rolls:
		await _read(id, id % 2 == 0)
	_check(game.story.stitch(5), "bind the eastern chart")
	await _read(5, true)
	game.queue_free()
	await process_frame
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("chart rack: %d failures" % errors)
	quit(1 if errors else 0)
