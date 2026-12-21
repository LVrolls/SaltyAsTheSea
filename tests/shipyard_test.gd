extends SceneTree
## Visit the model display from the village, port and open sea on a disposable save.
const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
const GOAL := Vector2(2.5, 0)
const STAND := Vector2(540, 480)
var path := "user://shipyard-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
var game
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _redraw() -> void:
	await process_frame
	await process_frame


func _open() -> void:
	game = Table.instantiate()
	game.save = Save.new(path)
	root.add_child(game)
	await _redraw()
	_check(game.save_warning.is_empty(), "read isolated checkpoint")


func _key(code: Key, held := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev, true)
	if held:
		ev.echo = true
		root.push_input(ev, true)
		ev.echo = false
	ev.pressed = false
	root.push_input(ev, true)
	await _redraw()


func _pointer(at: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = at
	ev.pressed = down
	root.push_input(ev, true)


func _motion(start: Vector2, end: Vector2, down: bool) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = end
	ev.relative = end - start
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(ev, true)


func _click(at: Vector2) -> void:
	_pointer(at, true)
	_pointer(at, false)
	await _redraw()


func _choose(id: String) -> void:
	if not game.hud.hits.has(id):
		_check(false, "missing action " + id)
		return
	var center: Vector2 = game.hud.hits[id].get_center()
	_check(game.hud.hit(center) == id, "clickable " + id)
	await _click(center)


func _snapshot() -> PackedByteArray:
	# Freeze the full arrays, including the shared course, cards and RNG state.
	return var_to_bytes(
		[
			game.story.pack(),
			Save._capture(game.v, Save.VOYAGE),
			Save._capture(game.chart, Save.CHART),
			Save._capture(game.nav, Save.NAV),
			game.chart.range_limit,
			game.chart.zoomed,
			game.chart.draft,
			game.desk.boat._stage,
			game.desk.boat.rotation.y,
			game.desk.scenery.cabin._stage,
			game.crew,
			game.sponsor,
			game.tool,
			FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
		]
	)


func _model(stage: int, can_upgrade := false) -> void:
	_check(
		game.modal == "ship" and game.yard.stage == stage and game.yard._cast._stage == stage,
		"display model %d" % stage
	)
	_check(game.hud.hits.has("upgrade") == can_upgrade, "upgrade availability on model %d" % stage)


func _rotate() -> void:
	var end := STAND + Vector2(140, 0)
	var angle: float = game.yard.angle
	_pointer(STAND, true)
	_motion(STAND, end, true)
	_check(
		(
			absf(angle_difference(angle, game.yard.angle)) > .05
			and is_equal_approx(game.yard.angle, game.yard._cast.rotation.y)
		),
		"drag turns the 3D model while held"
	)
	_pointer(end, false)
	angle = game.yard.angle
	_motion(end, STAND, false)
	_check(
		not game.yard.dragging and is_equal_approx(angle, game.yard.angle), "release ends rotation"
	)


func _village() -> void:
	var before := _snapshot()
	await _choose("fleet")
	_model(0)
	_rotate()
	for i in [2, 0, 1]:
		await _choose("model%d" % i)
		_model(i)
		_check(_snapshot() == before, "preview %d preserves the village" % i)
	await _key(KEY_LEFT)
	_model(0)
	await _key(KEY_LEFT)
	_model(2)
	await _key(KEY_RIGHT)
	_model(0)
	var angle: float = game.yard.angle
	await _key(KEY_A)
	_check(game.yard.angle < angle, "A turns the stand left")
	await _key(KEY_D)
	_check(is_equal_approx(angle, game.yard.angle), "D reverses the turn")
	await _choose("model2")
	await _choose("back")
	_check(game.modal == "" and game.hud.hits.has("fleet"), "return to the village")
	await _key(KEY_G)
	_model(0)
	_pointer(STAND, true)
	await _key(KEY_ESCAPE)
	_pointer(STAND, false)
	_check(game.modal == "" and not game.yard.dragging, "Escape cancels a held turntable")
	await _key(KEY_G, true)
	_check(game.modal == "ship", "holding G opens the shipyard only once")
	await _choose("practice")
	_check(game.modal == "exchange" and game.exchange.practice, "visit the practice table")
	await _choose("back")
	_check(game.modal == "" and _snapshot() == before, "practice restores the village")
	_check(not FileAccess.file_exists(path), "browsing creates no save")


func _river() -> void:
	# Complete the lessons with real paper input so the checkpoint also contains ink.
	for i in 3:
		if i == 0:
			await _choose("river")
			await _choose("agree")
		else:
			_check(
				game.story.briefed and game.desk.focused and game.tool == i,
				"next lesson ready on arrival"
			)
		game.desk.set_focus(true, false)
		var goal: Vector2 = game.desk.screen_for(game.chart.pixel(game.Chart.RIVER[i + 1]))
		if i > 0:
			var start: Vector2 = game.desk.screen_for(game.chart.pixel(game.Chart.RIVER[i]))
			var end := goal if i == 1 else start + Vector2(32, -12)
			_pointer(start, true)
			_motion(start, end, true)
			_pointer(end, false)
			await _redraw()
		if i != 1:
			await _click(goal)
		await _choose("river")
		await _choose("skip")
	await _choose("river")
	await _choose("agree")
	preload("res://tests/canal_fixture.gd").finish(game)
	game.desk.set_focus(false, false)
	_check(game.story.ship == 1 and game.chart.strokes.size() == 1, "take delivery at port")
	await _click(game.desk.screen_for(game.chart.pixel(GOAL)))
	_check(game.chart.route == [GOAL], "plan the first leg")


func _port() -> void:
	await _key(KEY_E)
	_model(1)
	await _key(KEY_ESCAPE)
	game.v.coins = 5
	var before := _snapshot()
	await _key(KEY_E)
	_model(1, true)
	for i in [2, 0]:
		await _choose("model%d" % i)
		_model(i)
		_check(_snapshot() == before, "preview %d leaves the planned route and funds intact" % i)
	await _choose("model1")
	_model(1, true)
	var capacity: int = game.v.capacity
	await _choose("upgrade")
	_check(game.v.level == 1 and game.v.coins == 0, "one upgrade costs five coins")
	_check(game.v.capacity == capacity + 2 and game.story.ship == 1, "refit the owned hull")
	if game.modal == "ship":
		_model(1)
		await _choose("back")
	game.queue_free()
	await process_frame
	await _open()
	_check(game.v.level == 1 and game.v.coins == 0 and game.story.ship == 1, "refit persists")
	_check(game.chart.route == [GOAL] and game.chart.strokes.size() == 1, "route and ink persist")


func _sailing() -> void:
	# Keep sufficient funds to isolate the at-sea restriction.
	game.v.coins = game.v.upgrade_cost()
	await _key(KEY_E)
	_model(1, true)
	await _choose("ship_plan")
	_check(game.modal == "" and game.desk.focused, "plan from the shipyard")
	for amount in [0., .5, 1.]:
		game.desk._pose(amount)
		var p: Vector3 = game.tray.to_global(Vector3(0, 355, 0))
		var cam: Vector3 = game.desk.camera.to_local(p)
		var y: float = 500. + cam.y * game.desk._focal_length() / cam.z
		_check(absf(y - 145.) < .1, "tray stays above tools during a camera tween")
	await _choose("crew1")
	await _choose("sponsor")
	await _key(KEY_G)
	_model(1, true)
	await _key(KEY_G)
	_check(game.modal == "" and game.desk.focused, "G returns to the chart")
	await _choose("begin")
	_check(game.v.phase == "sailing" and game.hand.visible, "launch with a live hand")
	_check(
		game.v.capacity == 16 and game.v.food == 10 and game.v.oars == 2,
		"launch applies the merchant crew, refit and sponsorship"
	)
	var before := _snapshot()
	await _choose("tray_coins")
	_model(1)
	_check(not game.hand.visible, "shipyard hides the hand")
	await _choose("model2")
	_model(2)
	_rotate()
	await _key(KEY_1)
	await _key(KEY_SPACE)
	_check(_snapshot() == before and not game.travelling, "preview blocks card play and sailing")
	await _choose("model1")
	_model(1)
	await _choose("stores")
	_check(game.modal == "exchange" and not game.exchange.practice, "open the live exchange")
	await _choose("back")
	_check(game.modal == "" and game.hand.visible, "return to the same hand")
	_check(_snapshot() == before and is_same(game.chart.route, game.nav.route), "preserve voyage")


func _run() -> void:
	await _open()
	await _village()
	await _river()
	await _port()
	await _sailing()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("shipyard: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)
