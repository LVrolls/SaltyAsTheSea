extends "res://tests/measure_test.gd"
## Inspect the real paper through the viewport, using a disposable captain's save.

const HOME := ["ship", "village", "harbor"]
const MARKED := ["ship", "village", "harbor", "pin", "mark"]
const CENTER := Vector2(800, 500)
var _captain_before: PackedByteArray
var _seat_before: PackedByteArray
var _light_before: PackedByteArray


func _captain() -> PackedByteArray:
	# _snapshot includes both RNG streams, the undo stack and the write counter.
	return var_to_bytes(
		[
			_snapshot(),
			FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "",
			game.action_result,
			game.chart.official,
			game.chart.passage,
			is_same(game.chart.route, game.nav.route),
			game.travelling,
			game.previewing,
			game._hour(),
			game._clock,
		]
	)


func _seat() -> PackedByteArray:
	var desk = game.desk
	return var_to_bytes(
		[
			desk.camera.global_transform,
			desk.camera.fov,
			desk.camera.near,
			desk.camera.far,
			desk._stationery.reading_glass.visible,
			desk.viewport.size,
			desk.viewport.oversampling_override,
			game.chart.scale,
			desk.scenery.sun.directional_shadow_max_distance,
			desk.focused,
			desk.inspecting,
			desk.boat.transform,
			desk.boat.visible,
			game.chart.visible,
			game.chart.planning,
			game.hidden_ui,
			game.hand.visible,
			game.hand.held,
			game.tray.visible,
		]
	)


func _lighting() -> PackedByteArray:
	var watch = game.desk.watch
	var sky = game.desk.scenery
	return var_to_bytes(
		[
			watch.hour,
			watch.night,
			watch.flash,
			watch.shadow,
			watch.soft,
			sky.sun.light_color,
			sky.sun.light_energy,
			sky.ambient.ambient_light_color,
			sky.ambient.ambient_light_energy,
			game.desk._materials.lit,
		]
	)


func _targets(expected: Array) -> void:
	var kinds := []
	for item in game.loupe.items:
		kinds.append(item.kind)
		_check(
			item.at.is_finite() and not item.title.strip_edges().is_empty(),
			"named, finite target for " + item.kind
		)
		var base: Vector3
		match item.kind:
			"ship":
				# Even while waiting for a fix, only the paper estimate is public.
				base = game.desk._on_table(game.chart.pixel(game.chart.marker))
			"village", "harbor":
				base = game.desk.get(item.kind).position
			"pin", "mark":
				var visible: Array = game.chart.get(item.kind + "s").filter(
					func(entry): return game.chart.contains(entry.pos)
				)
				_check(visible.size() == 1, "one visible " + item.kind)
				if visible.size() != 1:
					continue
				base = game.desk._on_table(game.chart.pixel(visible[0].pos))
				if item.kind == "mark":
					_check(item.title.contains(visible[0].name), "show the captain's own label")
			_:
				continue
		var delta: Vector3 = item.at - base
		_check(Vector2(delta.x, delta.z).length() < .01, "paper position of " + item.kind)
	_check(kinds == expected, "visible targets %s, got %s" % [expected, kinds])


func _selected(index: int) -> void:
	var lens = game.loupe
	_check(lens.index == index, "select target %d, got %d" % [index, lens.index])
	if index >= lens.items.size():
		return
	# Finish only the short pan between nearby targets before checking direction.
	if lens._browse and lens._browse.is_running():
		lens._browse.custom_step(1.)
	var camera := root.get_camera_3d()
	var toward := camera.global_position.direction_to(lens.items[index].at)
	_check(-camera.global_basis.z.dot(toward) > .9, "camera faces target %d" % index)


func _enter(expected: Array, stale := Vector2.INF, by_button := false) -> void:
	_check(
		game.hud.hits.has("loupe") and game.hud.hit(game.hud.hits.loupe.get_center()) == "loupe",
		"loupe tab clear of the tray and other controls"
	)
	_captain_before = _captain()
	_seat_before = _seat()
	_light_before = _lighting()
	if by_button:
		await _choose("loupe")
	elif stale.is_finite():
		# An old hit rectangle can receive a press before the new HUD draws.
		var event := InputEventKey.new()
		event.keycode = KEY_L
		for down in [true, false]:
			event.pressed = down
			root.push_input(event, true)
		await _click(stale)
	else:
		await _key(KEY_L, true)
	_check(
		game.modal == "loupe" and not game.loupe.quiet and game.loupe.light == 0,
		"L opens a framed view at the actual watch"
	)
	if game.modal != "loupe":
		return
	_check(root.get_camera_3d() == game.loupe.eye, "inspection owns the viewport camera")
	_check(not game.hand.visible and not game.tray.visible, "hide the hand and tray")
	for id in ["river", "begin", "step", "card2", "tool9", "atlas"]:
		_check(not game.hud.hits.has(id), "remove underlying action " + id)
	_targets(expected)
	_selected(0)
	_check(_lighting() == _light_before and _captain() == _captain_before, "read-only entry")


func _closed(label: String) -> void:
	_check(
		game.modal == "" and root.get_camera_3d() == game.desk.camera, label + " restores camera"
	)
	_check(_seat() == _seat_before, label + " restores view, pieces, hand and tray")
	_check(_lighting() == _light_before, label + " restores the watch and illumination")
	_check(_captain() == _captain_before, label + " preserves manuscript, voyage, RNGs and disk")


func _pan() -> void:
	var camera := root.get_camera_3d()
	var pose := camera.global_transform
	var press := InputEventMouseButton.new()
	press.position = CENTER
	press.button_index = MOUSE_BUTTON_LEFT
	press.shift_pressed = true
	press.pressed = true
	root.push_input(press, true)
	var end := CENTER + Vector2(85, -47)
	_move(CENTER, end)
	_button(end, false)
	await _redraw()
	_check(
		(
			pose.basis.is_equal_approx(camera.global_basis)
			and pose.origin.distance_to(camera.global_position) > 1.
		),
		"Shift-drag translates the camera without rotation"
	)
	await _key(KEY_R)
	_check(camera.global_transform.is_equal_approx(pose), "R restores the original framing")
	_button(CENTER, true)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_move(CENTER, end, false)
	_button(end, false)
	_check(camera.global_transform.is_equal_approx(pose), "focus loss cancels a held drag")


func _from_chart(expected: Array) -> void:
	await _key(KEY_TAB)
	game.desk.set_focus(true, false)
	await _enter(expected, Vector2.INF, true)
	await _key(KEY_SPACE)
	await _key(KEY_H)
	await _key(KEY_L)
	_closed("L from the frameless chart view")
	await _key(KEY_TAB)
	game.desk.set_focus(false, false)
	await _redraw()


func _glass() -> void:
	var desk = game.desk
	_captain_before = _captain()
	_seat_before = _seat()
	_light_before = _lighting()
	for x in [0., 151.]:
		var p: Vector3 = desk._stationery.reading_glass.to_global(Vector3.RIGHT * x)
		var local: Vector3 = desk.camera.to_local(p)
		var at: Vector2 = CENTER + Vector2(local.x, -local.y) * desk._focal_length() / -local.z
		_check(desk.prop_at(at) == "loupe", "glass and handle use table coordinates")
		await _click(at)
		_check(
			game.modal == "loupe" and not desk._stationery.reading_glass.visible,
			"pick up the glass before the first dialogue"
		)
		_check(
			game.chart.scale == Vector2(3, 3) and desk.viewport.oversampling_override == 3.,
			"magnify ink and type together"
		)
		await _key(KEY_ESCAPE)
		_closed("put the glass back")
	var pixel := Vector2(717, 313)
	await _click(desk.screen_for(pixel), MOUSE_BUTTON_MIDDLE)
	var lens = game.loupe
	_check(
		game.modal == "loupe" and lens.items[lens.index].kind == "paper",
		"middle button opens a local paper detail"
	)
	_check(lens._focus.distance_to(desk._on_table(pixel)) < .01, "focus is under the cursor")
	await _key(KEY_L)
	_closed("close a local paper detail")


func _controls() -> void:
	await _enter(HOME)
	await _key(KEY_RIGHT, true)
	_selected(1)
	await _choose("lens_next")
	_selected(2)
	await _key(KEY_RIGHT)
	_selected(0)
	await _key(KEY_LEFT, true)
	_selected(2)
	await _choose("lens_prev")
	_selected(1)
	await _pan()

	var lens = game.loupe
	var initial := Vector3(lens.yaw, lens.pitch, lens.zoom)
	var camera := root.get_camera_3d()
	var pose := camera.global_transform
	await _key(KEY_Q, true)
	_check(
		(
			is_equal_approx(absf(wrapf(lens.yaw - initial.x, -180., 180.)), 22.5)
			and not camera.global_transform.is_equal_approx(pose)
		),
		"Q rotates the camera once per physical press"
	)
	await _key(KEY_E, true)
	_check(is_zero_approx(wrapf(lens.yaw - initial.x, -180., 180.)), "E reverses one step")
	await _click(CENTER, MOUSE_BUTTON_WHEEL_UP)
	var closer: float = lens.zoom
	await _click(CENTER, MOUSE_BUTTON_WHEEL_DOWN)
	_check((closer - initial.z) * (lens.zoom - closer) < 0., "wheel changes zoom both ways")
	await _click(CENTER, MOUSE_BUTTON_WHEEL_UP)
	await _drag(CENTER, CENTER + Vector2(127, 68))
	_check(
		not is_equal_approx(initial.x, lens.yaw) and not is_equal_approx(initial.y, lens.pitch),
		"horizontal and vertical drag adjust the orbit"
	)
	_selected(1)

	await _choose("lens_light")
	var day: Color = game.desk.scenery.sun.light_color
	_check(lens.light == 1 and game.desk.watch.night < .01, "try daylight")
	await _key(KEY_SPACE, true)
	var dusk: Color = game.desk.scenery.sun.light_color
	_check(lens.light == 2 and dusk != day, "Space tries dusk once")
	await _key(KEY_SPACE)
	_check(
		(
			lens.light == 3
			and game.desk.watch.night > .99
			and game.desk.scenery.sun.light_color != dusk
		),
		"try night"
	)
	_check(_captain() == _captain_before, "trial lighting never advances the actual watch")
	await _key(KEY_SPACE)
	_check(lens.light == 0 and _lighting() == _light_before, "cycle back to actual light")
	await _choose("lens_light")
	await _choose("lens_reset")
	_check(
		(
			Vector3(lens.yaw, lens.pitch, lens.zoom).is_equal_approx(initial)
			and lens.light == 0
			and _lighting() == _light_before
		),
		"reset the orbit, zoom and lighting"
	)
	_selected(1)
	var next: Vector2 = game.hud.hits.lens_next.get_center()
	await _key(KEY_H, true)
	_check(lens.quiet and game.hud.hit(next) == "", "hide the frame and its buttons")
	await _click(next)
	_selected(1)
	await _key(KEY_H)
	_check(not lens.quiet and game.hud.hit(next) == "lens_next", "show the frame again")
	await _choose("back")
	_closed("village back button")
	await _from_chart(HOME)
	_check(not FileAccess.file_exists(path), "inspection creates no village save")


func _prepare_chart() -> void:
	await _river()
	await _enter(HOME, game.hud.hits.begin.get_center())
	await _key(KEY_SPACE)
	await _key(KEY_L, true)
	_closed("port L toggle")
	await _key(KEY_TAB)
	game.desk.set_focus(true, false)
	await _choose("tool2")
	var start := _paper(A)
	var end := _paper(B)
	_button(start, true)
	_move(start, end)
	var draft := _captain()
	await _key(KEY_L)
	_check(
		game.modal == "" and game.chart.draft.size() == 2 and _captain() == draft,
		"an unfinished ink stroke owns the pointer"
	)
	await _key(KEY_ESCAPE)
	_button(end, false)
	await _choose("tool3")
	await _click(_paper(B))
	await _key(KEY_L)
	_check(game.modal == "mark" and game.hud.focus_text.text == "L", "L types in a label")
	await _choose("mark_ok")
	await _choose("tool9")
	await _click(_paper(A))
	await _choose("tool0")
	var pin := _paper(A)
	_button(pin, true)
	await _key(KEY_L)
	_check(game.modal == "" and game._drag == 0, "cannot open while holding a pin")
	await _key(KEY_ESCAPE)
	_button(pin, false)
	await _redraw()
	_check(
		(
			game.chart.strokes.size() == 1
			and game.chart.route == [GOAL]
			and FileAccess.file_exists(path)
		),
		"the river ink and planned leg predate inspection"
	)
	await _enter(MARKED)
	# Project the actual ink onto the logical canvas independently of the item list.
	await _click(CENTER, MOUSE_BUTTON_WHEEL_DOWN)
	await _click(CENTER, MOUSE_BUTTON_WHEEL_DOWN)
	var camera := root.get_camera_3d()
	var mark: Vector3 = game.desk._on_table(game.chart.pixel(game.chart.marks[0].pos))
	var local := camera.to_local(mark)
	var scale := CENTER.y / (-local.z * tan(deg_to_rad(camera.fov) * .5))
	var at := CENTER + Vector2(local.x, -local.y) * scale
	_check(game.hud.hit(at) == "" and Rect2(Vector2.ZERO, CENTER * 2).has_point(at), "visible ink")
	await _click(at)
	_selected(4)
	await _key(KEY_LEFT)
	_selected(3)
	await _key(KEY_ESCAPE)
	_closed("Tab view Escape")


func _pages() -> void:
	await _choose("scroll4")
	await _key(KEY_L)
	_check(game.modal == "atlas", "loupe cannot replace another open case")
	await _choose("estuary")
	game.desk.set_focus(true, false)
	await _enter(["ship", "pin", "mark"], Vector2.INF, true)
	await _click(CENTER, MOUSE_BUTTON_RIGHT)
	_closed("estuary inset")
	game.chart.focus_on(game.Atlas.center(Vector2i.RIGHT), game.Chart.MIN_ZOOM)
	game._refresh(false)
	await _redraw()
	game.desk.set_focus(true, false)
	await _enter(["paper"])
	await _key(KEY_RIGHT)
	_selected(0)
	await _key(KEY_ESCAPE)
	_closed("blank east sheet")
	await _choose("tool11")
	await _click(_paper(game.Atlas.center(Vector2i.RIGHT) + B))
	await _enter(["pin"])
	await _key(KEY_L)
	_closed("east sheet with one counter")
	await _choose("scroll4")
	await _click(game.manuscript.sheet_rect(4).get_center())
	game.desk.set_focus(true, false)
	await _choose("tool0")


func _at_sea() -> void:
	await _key(KEY_SPACE)
	game.desk.set_focus(false, false)
	await _redraw()
	var card: Vector2 = game.hud.hits.card2.get_center()
	var before := _captain()
	_button(card, true)
	await _key(KEY_L)
	_check(game.hand.held == 2 and game.modal == "", "held card keeps keyboard focus")
	await _key(KEY_ESCAPE)
	_button(card, false)
	await _redraw()
	_check(_captain() == before, "card cancellation does not play it")
	await _choose("card0")
	_check(game.can_sail() and game.v.turn == 1, "departure and card shortcuts are live")
	await _enter(MARKED, card)
	for key in [KEY_1, KEY_3, KEY_F, KEY_TAB, KEY_D, KEY_M, KEY_R, KEY_P, KEY_G, KEY_J]:
		await _key(key)
	await _key(KEY_Z, false, true)
	await _key(KEY_SPACE)
	_check(game.modal == "loupe" and _captain() == _captain_before, "no live shortcut leaks")
	await _key(KEY_ESCAPE)
	_closed("live hand")
	await _from_chart(MARKED)
	await _choose("step")
	await _key(KEY_L)
	_check(game.travelling and game.modal == "", "no inspection during transit")
	await _choose("skip")
	_check(
		game.story.pending and game.chart.marker != game.nav._position and game.v.turn == 2,
		"the captain still needs to place the ship"
	)
	await _enter(MARKED)
	await _key(KEY_SPACE)
	await _key(KEY_H)
	_button(CENTER, true)
	_move(CENTER, CENTER + Vector2(-71, 28))
	await _key(KEY_ESCAPE)
	_button(CENTER + Vector2(-71, 28), false)
	await _redraw()
	_closed("Escape during a frameless drag")
	_check(game.story.pending and game.tool == 7, "late release never resolves a pending fix")


func _run() -> void:
	path = "user://loupe-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	await _open()
	await _glass()
	await _controls()
	await _prepare_chart()
	await _pages()
	await _at_sea()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("loupe: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)
