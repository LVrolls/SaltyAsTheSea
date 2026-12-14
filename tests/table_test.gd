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


func _open(probe_seat := false) -> void:
	game = Table.instantiate()
	game.save = Save.new(path)
	root.add_child(game)
	await process_frame
	await process_frame
	_check(
		(
			root.get_camera_3d() == game.desk.camera
			and game.desk.camera.projection == Camera3D.PROJECTION_PERSPECTIVE
		),
		"active camera starts in perspective"
	)
	var sample := Vector2(120, 110)
	var initial: Vector2 = game.desk.screen_for(sample)
	if probe_seat:
		await _check_cabin()
		await _check_view(false)
		game.act("tool4")
		_check(game.chart.strokes.is_empty(), "undo seated ink")
	game.desk.set_focus(true, false)
	game._refresh(false)
	await process_frame
	await process_frame
	_check(initial.distance_to(game.desk.screen_for(sample)) > 1.0, "focus changes projection")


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


func _click_paper(local: Vector2, shift := false) -> void:
	await _click(game.desk.screen_for(local), shift)


func _drag_paper(start: Vector2, end: Vector2) -> void:
	_pointer(game.desk.screen_for(start), true)
	for i in range(1, 12):
		var ev := InputEventMouseMotion.new()
		ev.position = game.desk.screen_for(start.lerp(end, i / 11.))
		root.push_input(ev, true)
	_pointer(game.desk.screen_for(end), false)
	await process_frame
	await process_frame


func _tool(id: String, focused: bool) -> void:
	# The seated panorama does not show the full set of chart tools.
	if focused:
		await _choose(id)
	else:
		game.act(id)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _mouse(button: MouseButton, pressed: bool, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = at
	root.push_input(event, true)


func _check_cabin() -> void:
	var center := Vector2(800, 500)
	var start: Transform3D = game.desk.camera.global_transform
	_mouse(MOUSE_BUTTON_RIGHT, true, center)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(-110, -45)
	motion.position = center + motion.relative
	root.push_input(motion, true)
	await process_frame
	await process_frame
	_check(game.desk.inspecting and game.hud.hits.is_empty(), "looking hides the controls")
	_check(game.desk.camera.global_transform != start, "drag turns the camera")
	_mouse(MOUSE_BUTTON_RIGHT, false, motion.position)
	await create_timer(.5).timeout
	_check(game.desk.camera.global_transform.is_equal_approx(start), "release returns to seat")
	_key(KEY_H)
	await process_frame
	await process_frame
	_check(game.hidden_ui and game.hud.hits.is_empty(), "hide controls in cabin")
	_key(KEY_H)
	await process_frame
	await process_frame
	_check(not game.hidden_ui and game.hud.hits.has("view"), "restore controls in cabin")
	await _click(Vector2(374, 461))
	_check(not game.desk._materials.lit, "click extinguishes the lantern")
	await _click(Vector2(374, 461))
	_check(game.desk._materials.lit, "click relights the lantern")
	await _click(Vector2(1225, 522))
	_check(game.modal == "help", "book opens manual")
	_key(KEY_ESCAPE)
	await _click(Vector2(239, 656))
	_check(game.desk.focused and game.tool == 0, "compass selects waypoint planning")
	_key(KEY_TAB)
	_check(not game.desk.focused, "Tab changes view")
	game.desk.set_focus(false, false)
	await _click(Vector2(1336, 640))
	_check(game.desk.focused and game.tool == 2, "inkwell selects ink")
	_mouse(MOUSE_BUTTON_WHEEL_DOWN, true, center)
	_check(not game.desk.focused, "wheel sits back")
	_mouse(MOUSE_BUTTON_WHEEL_UP, true, center)
	_check(game.desk.focused, "wheel leans in")
	_key(KEY_ESCAPE)
	game.desk.set_focus(false, false)
	await process_frame
	await process_frame


func _check_view(focused: bool) -> void:
	var view := "focused" if focused else "seated"
	for local: Vector2 in [Vector2(120, 110), Vector2(548, 302), Vector2(965, 495)]:
		var screen: Vector2 = game.desk.screen_for(local)
		var reverse: Vector2 = game.desk.paper_at(screen)
		_check(reverse.distance_to(local) < 0.5, "%s projection round trip at %s" % [view, local])

	var waypoint := Vector2(3, -1.5)
	await _tool("tool0", focused)
	await _click_paper(game.chart.pixel(waypoint))
	_check(
		game.chart.route.size() == 1 and game.chart.route[0].distance_to(waypoint) < 0.001,
		view + " waypoint under pointer"
	)
	await _tool("tool4", focused)
	_check(game.chart.route.is_empty(), view + " undo waypoint")

	var start := Vector2(474, 211)
	var end := Vector2(623, 194)
	await _tool("tool2", focused)
	await _drag_paper(start, end)
	_check(game.chart.strokes.size() == 1, view + " ink saved")
	if not game.chart.strokes.is_empty():
		var stroke: PackedVector2Array = game.chart.strokes[0]
		_check(
			(
				stroke.size() >= 2
				and stroke[0].distance_to(start) < 0.5
				and stroke[-1].distance_to(end) < 0.5
			),
			view + " ink endpoints under pointer"
		)


func _flow() -> void:
	await _open(true)
	await _choose("help")
	_check(game.modal == "help" and game.hud.hits.size() == 1, "help modal")
	await _choose("back")
	await _check_view(true)
	await _choose("tool6")
	await _click_paper(Vector2(472, 212))
	_check(game.chart.strokes.is_empty(), "erase ink")
	await _choose("tool4")
	_check(game.chart.strokes.size() == 1, "undo eraser")
	await _choose("tool3")
	var pin := Vector2(592, 178)
	await _click_paper(pin)
	game.hud.focus_text.text = "蓝湾"
	await _choose("mark_ok")
	_check(
		(
			game.chart.marks.size() == 1
			and game.chart.pixel(game.chart.marks[0].pos).distance_to(pin) < 0.5
		),
		"name a point under pointer"
	)
	await _choose("tool1")
	var lighthouse: Vector2 = game.chart.pixel(game.chart.LIGHT)
	await _drag_paper(game.chart.pixel(Vector2.ZERO), lighthouse)
	_check(game.ends_at_light() and game.chart.route.size() > 4, "freehand snap to harbour")
	await _choose("tool5")
	await _choose("crew1")
	await _choose("sponsor")
	_check(game.bonus() == 0, "contract pending")
	await _click_paper(lighthouse)
	await _click_paper(Vector2(432, 222), true)
	_check(game.chart.route.size() == 2 and game.ends_at_light(), "insert waypoint")
	await _choose("tool4")
	_check(is_equal_approx(game.remaining(), 6.0) and game.bonus() == 2, "straight route")
	await _choose("begin")
	_check(
		game.v.food == 10 and game.v.build_id == 1 and game.v.cards.size() == 5,
		"crew and sponsor applied"
	)
	_check(
		not game.desk.focused and game.hand.visible and game.hand.cards.size() == 5,
		"launch shows the 3D hand"
	)
	game.hud.point(game.hand.card_rect(1).get_center())
	await create_timer(.32).timeout
	_check(game.hud.hit(Vector2(644, 760)) == "card1", "raised card stays clickable")
	game.hud.clear_hover()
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
