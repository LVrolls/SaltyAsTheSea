extends SceneTree
## End-to-end interaction test. The viewport receives real mouse events in
## project coordinates. A fresh temporary slot keeps player progress separate.
const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
var game
var errors := 0
var path := "user://table-test-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]


func _initialize() -> void:
	call_deferred("_flow")


func _check(condition: bool, text: String) -> void:
	if not condition:
		errors += 1
		push_error(text)


func _open() -> void:
	game = Table.instantiate()
	game.save = Save.new(path)
	root.add_child(game)
	await process_frame
	await process_frame


func _pointer(at: Vector2, down: bool, shift := false) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = at
	ev.shift_pressed = shift
	root.push_input(ev, true)


func _click(at: Vector2, shift := false) -> void:
	_pointer(at, true, shift)
	_pointer(at, false, shift)
	await process_frame
	await process_frame


func _choose(id: String) -> void:
	if not game.hud.hits.has(id):
		_check(false, "Missing action " + id)
		return
	await _click(game.hud.hits[id].get_center())


func _drag(start: Vector2, end: Vector2) -> void:
	_pointer(start, true)
	for i in range(1, 12):
		var ev := InputEventMouseMotion.new()
		ev.position = start.lerp(end, i / 11.)
		root.push_input(ev, true)
	_pointer(end, false)
	await process_frame
	await process_frame


func _flow() -> void:
	await _open()
	await _choose("help")
	_check(game.modal == "help" and game.hud.hits.size() == 1, "help modal")
	await _choose("back")
	await _choose("tool2")
	await _drag(Vector2(522, 323), Vector2(671, 306))
	_check(game.chart.strokes.size() == 1, "ink saved")
	await _choose("tool6")
	await _click(Vector2(520, 324))
	_check(game.chart.strokes.is_empty(), "erase ink")
	await _choose("tool4")
	_check(game.chart.strokes.size() == 1, "undo eraser")
	await _choose("tool3")
	await _click(Vector2(640, 290))
	game.hud.focus_text.text = "蓝湾"
	await _choose("mark_ok")
	_check(game.chart.marks.size() == 1, "name a point")
	await _choose("tool1")
	await _drag(Vector2(384, 418), Vector2(744, 418))
	_check(game.ends_at_light() and game.chart.route.size() > 4, "freehand snap to harbour")
	await _choose("tool5")
	await _choose("crew1")
	await _choose("sponsor")
	_check(game.bonus() == 0, "contract pending")
	await _click(Vector2(744, 418))
	await _click(Vector2(480, 334), true)
	_check(game.chart.route.size() == 2 and game.ends_at_light(), "insert waypoint")
	await _choose("tool4")
	_check(is_equal_approx(game.remaining(), 6.0) and game.bonus() == 2, "straight route")
	await _choose("begin")
	_check(
		game.v.food == 10 and game.v.build_id == 1 and game.v.cards.size() == 5,
		"crew and sponsor applied"
	)
	game.nav._rng.seed = 12
	game.v._rng.seed = 132
	await _choose("card4")
	await _choose("card1")
	_check(game.v.loot == 3, "permanent item and trade")
	await _choose("step")
	await _choose("card0")
	_check(game.v.ap == 1 and game.nav.estimated == game.chart.marker, "observed location")
	var progress: Vector2 = game.chart.marker
	_check(game.save_warning == "", "mid-turn save")
	game.queue_free()
	await process_frame
	await _open()
	_check(
		game.chart.marker == progress and game.v.ap == 1 and game.v.loot == 3 and game.v.turn == 2,
		"restart mid turn"
	)
	await _choose("step")
	for i in range(6):
		if game.v.phase != "sailing" or game.nav.port != "":
			break
		await _choose("card2")
		await _choose("step")
	_check(game.chart.landmarks.has("拾贝滩"), "coastal sighting")
	_check(game.nav.port == "灯塔港", "estimated route to port")
	await _choose("dock")
	var earned: int = game.v.coins
	_check(earned >= 5 and game.v.phase == "banked", "bank cargo")
	await _choose("home")
	await _choose("upgrade")
	_check(game.v.coins == earned - 5 and game.v.level == 1, "upgrade")
	await _choose("light")
	await _choose("begin")
	await _choose("card2")
	await _choose("retire")
	await _choose("confirm")
	_check(game.v.phase == "lost" and game.v.loot == 0, "abandoned cargo")
	await _choose("home")
	_check(
		game.v.runs == 2 and game.chart.marks.size() == 1 and game.chart.strokes.size() == 1,
		"knowledge stays"
	)
	_check(game.save_warning == "", "end save")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("table: %d failures" % errors)
	quit(1 if errors else 0)
