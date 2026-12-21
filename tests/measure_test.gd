extends SceneTree
## Drive the ruler through the viewport on a disposable captain's checkpoint.
const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
const GOAL := Vector2(2.5, 0)
const A := Vector2(-1.73, -.28)
const B := Vector2(-.93, .32)
const GUESS := Vector2(1.87, -.41)
const OUTSIDE := Vector2(8, 500)
var path := "user://measure-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
var game
var checks := 0
var failures := 0


# Count even identical rewrites. The real serializer still handles every save and load.
class TestSave:
	extends Save
	var writes := 0

	func write(voyage, nav, chart, preferences: Dictionary) -> bool:
		writes += 1
		return super.write(voyage, nav, chart, preferences)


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
	game.save = TestSave.new(path)
	root.add_child(game)
	await _redraw()
	_check(game.save_warning.is_empty() and not game._protect_save, "read isolated checkpoint")


func _reopen() -> void:
	_check(game.save_warning.is_empty() and FileAccess.file_exists(path), "checkpoint on disk")
	game.queue_free()
	await process_frame
	await _open()
	_check(game.modal == "", "ruler is transient")


func _key(code: Key, repeat := false, ctrl := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.ctrl_pressed = ctrl
	if not ctrl and code >= KEY_A and code <= KEY_Z:
		ev.unicode = code
	ev.pressed = true
	root.push_input(ev, true)
	if repeat:
		ev.echo = true
		root.push_input(ev, true)
		ev.echo = false
	ev.pressed = false
	root.push_input(ev, true)
	await _redraw()


func _button(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.position = at
	ev.pressed = down
	root.push_input(ev, true)


func _move(start: Vector2, end: Vector2, held := true) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = end
	ev.relative = end - start
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(ev, true)


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_button(at, true, button)
	_button(at, false, button)
	await _redraw()


func _choose(id: String) -> void:
	if not game.hud.hits.has(id):
		_check(false, "missing action " + id)
		return
	var at: Vector2 = game.hud.hits[id].get_center()
	_check(game.hud.hit(at) == id, "clickable " + id)
	await _click(at)


func _paper(miles: Vector2) -> Vector2:
	var sheet = game.ruler._sheet if game.modal == "measure" else game.chart
	var at: Vector2 = game.desk.screen_for(sheet.pixel(miles))
	_check(sheet.contains(miles) and game.hud.hit(at) == "", "paper free at %s" % miles)
	return at


func _drag(start: Vector2, end: Vector2) -> void:
	_button(start, true)
	_move(start, end)
	_button(end, false)
	await _redraw()


func _measure(by_key := false) -> void:
	if by_key:
		await _key(KEY_R, true)
	else:
		await _choose("measure")
	_check(game.modal == "measure" and game.desk.focused, "open ruler and lean over the chart")
	_check(
		not game.ruler.a.is_finite() and not game.ruler.b.is_finite(),
		"start without inferred or stale points"
	)
	_check(
		(
			game.ruler._sheet.scale == game.chart.scale
			and game.ruler._tracing.scale == game.chart.scale
			and game.ruler._sheet.get_viewport() == game.desk.viewport
			and game.ruler._tracing.get_viewport() == game.desk.viewport
		),
		"active sheet and needle overlay share the chart resolution"
	)
	# Finish only the camera tween before projecting precise paper positions.
	game.desk.set_focus(true, false)
	await _redraw()


func _span(a: Vector2, b: Vector2) -> void:
	_check(
		(
			game.ruler.locked()
			and game.ruler.a.distance_to(a) < .001
			and game.ruler.b.distance_to(b) < .001
		),
		"both ruler points match the manual positions %s and %s" % [a, b]
	)
	_check(absf(game.ruler.miles() - a.distance_to(b)) < .001, "distance in nautical miles")
	var model = game.ruler._instrument
	_check(model.visible and model._ends.size() == 2, "3D ruler visible across the locked span")
	if model._ends.size() != 2:
		return
	for i in 2:
		var expected: Vector3 = game.desk._on_table(game.ruler._sheet.pixel([a, b][i]))
		var tip: Vector3 = model._ends[i].global_position
		_check(tip.distance_to(expected) < .1, "3D needle %d aligns with the chart" % i)


func _snapshot() -> PackedByteArray:
	return var_to_bytes(
		[
			game.story.pack(),
			Save._capture(game.v, Save.VOYAGE),
			Save._capture(game.nav, Save.NAV),
			Save._capture(game.chart, Save.CHART),
			game.chart.zoomed,
			game.chart.draft,
			game.tool,
			game._undo,
			game.message,
			game.crew,
			game.sponsor,
			game.save.writes
		]
	)


func _simulation() -> PackedByteArray:
	# A manual fix may alter the paper estimate. Everything else, including
	# observations, motion, rewards and the two random streams, must stay put.
	var nav := Save._capture(game.nav, Save.NAV)
	nav.erase("estimated")
	nav.erase("route")
	var story: Dictionary = game.story.pack()
	story.erase("pending")
	return var_to_bytes([story, Save._capture(game.v, Save.VOYAGE), nav])


func _practice() -> void:
	var before := _snapshot()
	await _measure()
	await _drag(_paper(A), _paper(B))
	_span(A, B)
	_check(game.ruler.bearing() == 127, "southeast course measured clockwise from north")
	_check(not game.hud.hits.has("rule_place"), "no ship placement during practice")
	await _choose("rule_reset")
	_check(game.modal == "measure", "reset keeps practice open")
	await _click(_paper(B))
	await _click(_paper(A))
	_span(B, A)
	_check(game.ruler.bearing() == 307, "reversing the needles reverses the bearing")
	await _choose("rule_trial")
	_check(not game.ruler.passed and game.ruler.lesson == 0, "incorrect fix stays in the lesson")
	await _lessons()
	await _choose("back")
	_check(game.modal == "" and not game.desk.focused, "back restores village seat")
	_check(
		game.chart.visible and not game.ruler._instrument.visible, "remove practice sheet and ruler"
	)
	_check(_snapshot() == before and not FileAccess.file_exists(path), "practice leaves no trace")

	await _measure(true)
	var start := _paper(A)
	var end := _paper(B)
	_button(start, true)
	_move(start, end)
	await _key(KEY_ESCAPE)
	_button(end, false)
	await _redraw()
	_check(game.modal == "" and not game.desk.focused, "Escape cancels a held ruler")
	_check(_snapshot() == before and not FileAccess.file_exists(path), "no delayed release action")


func _lessons() -> void:
	await _choose("rule_base")
	await _choose("length4")
	await _choose("bearing2")
	_span(Vector2.ZERO, Vector2(2, 0))
	_check(game.ruler.bearing() == 90 and absf(game.ruler.miles() - 2.) < .001, "two miles east")
	await _choose("rule_trial")
	_check(game.ruler.passed and game.ruler._bottle.visible, "recover the bottle")
	_check(not game.desk.boat.visible, "do not substitute the boat for the bottle")
	await _choose("rule_next")
	_check(not game.ruler._bottle.visible, "remove the bottle before the next exercise")
	await _click(_paper(Vector2(3.02, -.02)))
	_check(game.ruler.a == Vector2(3, 0), "snap precisely to the printed reef")
	await _choose("rule_base")
	await _click(_paper(Vector2(3, -1)))
	_check(
		game.ruler.bearing() == 0 and game.ruler.heading(true).ends_with("180°"),
		"northbound line with a due south back bearing"
	)
	await _choose("rule_trial")
	_check(game.ruler.passed and game.ruler.lesson == 1, "pass reverse bearing exercise")
	await _choose("rule_next")
	var crossing := Vector2(4, 0)
	await _choose("rule_base")
	await _click(_paper(Vector2.ZERO))
	await _choose("rule_trial")
	_check(not game.ruler.passed, "reject the western intersection despite matching radii")
	for i in 2:
		var buoy := Vector2(2, -1.5 if i == 0 else 1.5)
		await _choose("rule_base" if i == 0 else "rule_target")
		await _choose("length5")
		await _choose("bearing2")
		_span(buoy, buoy + Vector2(2.5, 0))
		await _choose("rule_circle")
		_check(
			(
				game.ruler._sheet.strokes.size() == i + 1
				and _circle(game.ruler._sheet.strokes[-1], buoy, buoy + Vector2(2.5, 0))
			),
			"practice distance circle %d" % i
		)
	await _drag(_paper(Vector2(4.5, 1.5)), OUTSIDE)
	_span(Vector2(2, 1.5), Vector2(4.5, 1.5))
	_check(game.ruler.span == 2.5, "cancel keeps the buoy radius and the pending crossing")
	await _click(_paper(crossing))
	_span(Vector2(2, 1.5), crossing)
	_check(game.ruler.span == 0., "select the crossing without a preset length")
	await _choose("rule_trial")
	_check(game.ruler.passed and game.ruler.lesson == 2, "pass two-distance fix")
	_check(
		game.chart.strokes.is_empty() and not FileAccess.file_exists(path), "trial ink is private"
	)


func _river() -> void:
	# Reach the port via the lessons so a real river mark predates the ruler ink.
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
		var goal := _paper(game.Chart.RIVER[i + 1])
		if i > 0:
			var start := _paper(game.Chart.RIVER[i])
			await _drag(start, goal if i == 1 else start + Vector2(32, -12))
		if i != 1:
			await _click(goal)
		if i == 0:
			var before := _snapshot()
			await _measure(true)
			_check(
				game.chart.zoomed and not game.ruler._sheet.zoomed and not game.chart.visible,
				"practice covers the enlarged lesson with an independent sheet"
			)
			await _drag(_paper(A), _paper(B))
			_span(A, B)
			await _key(KEY_R)
			_check(
				game.desk.focused and game.chart.zoomed and _snapshot() == before,
				"return to the lesson with its plan, magnification and save intact"
			)
		await _choose("river")
		await _choose("skip")
	await _choose("river")
	await _choose("agree")
	preload("res://tests/canal_fixture.gd").finish(game)
	await _redraw()
	game.desk.set_focus(false, false)
	_check(game.story.ship == 1 and game.chart.strokes.size() == 1, "arrive with river ink")
	await _click(_paper(GOAL))
	_check(game.chart.route == [GOAL], "plan a leg before measuring")


func _circle(line: PackedVector2Array, a: Vector2, b: Vector2) -> bool:
	if line.size() < 12 or line[0].distance_to(line[-1]) > .001:
		return false
	var radius := a.distance_to(b)
	var sweep := 0.
	for i in line.size():
		if absf(a.distance_to(line[i]) - radius) > .001:
			return false
		if i > 0:
			sweep += (line[i - 1] - a).angle_to(line[i] - a)
	return absf(absf(sweep) - TAU) < .001


func _adjust_b() -> void:
	var before := _snapshot()
	await _measure(true)
	await _drag(_paper(A), _paper(B))
	await _drag(_paper(B) + Vector2(6, 1), _paper(GUESS))
	_span(A, GUESS)

	# Two clicks allow a line shorter than the handle's hit radius.
	var close := A + Vector2(.04, 0)
	await _click(_paper(A))
	await _click(_paper(close))
	_span(A, close)
	await _drag(_paper(close), _paper(B))
	_span(A, B)
	await _drag(_paper(B), _paper(close))
	await _click(_paper(A))
	_check(not game.ruler.b.is_finite(), "nearby A still starts a new measurement")
	await _choose("rule_reset")

	var center := Vector2(-6, 0)
	var east := center + Vector2(2, 0)
	await _click(_paper(center))
	await _choose("length4")
	await _choose("bearing2")
	_span(center, east)
	_check(_snapshot() == before, "editing B does not touch the plan or checkpoint")
	await _choose("rule_ink")
	await _choose("rule_circle")
	var saved := _snapshot()
	var reply: String = game.ruler.reply
	var tip := _paper(east)
	var ray := _paper(center + Vector2(0, .75))
	var south := center + Vector2(0, 2)
	for miss in [OUTSIDE, _paper(center - Vector2.RIGHT), _paper(center), tip]:
		_button(tip, true)
		_move(tip, ray)
		_check(
			not game.ruler.locked() and game.ruler.b.distance_to(south) < .001,
			"preview rotates B while keeping the two-mile preset"
		)
		_button(miss, false)
		await _redraw()
		_span(center, east)
		_check(
			(
				game.ruler.span == 2.
				and game.ruler.reply == reply
				and not game.hud.hits.has("rule_ink")
				and not game.hud.hits.has("rule_circle")
			),
			"invalid or unchanged drop restores both ink guards"
		)
	_button(tip, true)
	_move(tip, ray)
	await _key(KEY_Z, false, true)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_button(ray, false)
	await _redraw()
	_span(center, east)
	_check(
		game.ruler.span == 2. and game.ruler.reply == reply and _snapshot() == saved,
		"focus loss restores the locked ruler and ignores the late release"
	)
	await _drag(tip, ray)
	_span(center, south)
	_check(
		(
			game.hud.hits.has("rule_ink")
			and not game.hud.hits.has("rule_circle")
			and _snapshot() == saved
		),
		"fixed-length rotation changes the line while retaining the original circle"
	)
	await _drag(_paper(A), OUTSIDE)
	_span(center, south)
	await _drag(_paper(A), _paper(B))
	_span(A, B)
	_check(game.ruler.span == 0., "a distant drag starts a fresh measurement")
	await _choose("rule_undo")
	await _choose("rule_undo")
	await _choose("back")
	_check(game.chart.route == [GOAL] and game.chart.strokes.size() == 1, "preserve the river ink")


func _port() -> void:
	var before := _snapshot()
	await _measure(true)
	_check(not game.on_sheet(OUTSIDE), "miss point lies beyond the paper")
	await _drag(OUTSIDE, _paper(B))
	await _drag(_paper(A), OUTSIDE)
	_check(not game.hud.hits.has("rule_ink"), "a miss does not finish the measurement")
	await _click(_paper(A))
	await _click(_paper(A))
	_check(
		not game.ruler.valid_pair() and not game.hud.hits.has("rule_circle"), "zero radius rejected"
	)
	await _key(KEY_Z, false, true)
	await _key(KEY_SPACE)
	await _key(KEY_TAB)
	_check(game.modal == "measure" and game.desk.focused, "no launch or view change")
	await _key(KEY_R)
	_check(game.modal == "" and not game.desk.focused, "R returns to port seat")
	_check(_snapshot() == before, "misses and shortcuts preserve the plan and checkpoint")

	await _measure(true)
	await _drag(_paper(A), _paper(B))
	await _click(_paper(B), MOUSE_BUTTON_RIGHT)
	_check(
		game.modal == "measure" and not game.hud.hits.has("rule_ink"), "right-click clears points"
	)
	await _click(_paper(A), MOUSE_BUTTON_RIGHT)
	_check(
		game.modal == "" and not game.desk.focused and _snapshot() == before,
		"second right-click exits without undoing the plan"
	)

	await _key(KEY_TAB)
	await _measure()
	_button(_paper(A), true)
	_move(_paper(A), _paper(Vector2(-1, 0)))
	_button(_paper(B), false)
	await _redraw()
	_span(A, B)
	_check(not game.hud.hits.has("rule_place"), "no placement at port")
	_check(_snapshot() == before, "measuring makes no edits or writes")
	await _choose("rule_ink")
	_check(
		(
			game.modal == "measure"
			and game.chart.strokes.size() == 2
			and not game.hud.hits.has("rule_ink")
		),
		"add one straight stroke and prevent double inking"
	)
	_span(A, B)
	var line: PackedVector2Array = game.chart.strokes[-1]
	_check(
		line.size() == 2 and line[0].distance_to(A) < .001 and line[1].distance_to(B) < .001,
		"straight stroke uses the two selected endpoints"
	)
	await _choose("rule_circle")
	_check(
		(
			game.chart.strokes.size() == 3
			and _circle(game.chart.strokes[-1], A, B)
			and not game.hud.hits.has("rule_circle")
		),
		"circle around A through B"
	)
	await _key(KEY_Z, false, true)
	_check(
		game.modal == "measure" and game.chart.strokes.size() == 2, "Ctrl+Z removes only ruler ink"
	)
	await _drag(_paper(A), _paper(B))
	await _choose("rule_circle")
	await _choose("back")
	_check(game.modal == "" and game.desk.focused, "return to the chart when already leaning")
	await _choose("tool4")
	_check(game.chart.strokes.size() == 2 and game.chart.strokes[-1] == line, "undo circle only")
	await _click(_paper(A), MOUSE_BUTTON_RIGHT)
	_check(
		game.chart.strokes.size() == 1 and game.chart.route == [GOAL],
		"right-click undoes line only"
	)


func _scales() -> void:
	await _choose("scroll4")
	await _choose("estuary")
	_check(game.chart.zoomed, "estuary detail selected")
	await _measure(true)
	await _click(_paper(A))
	await _click(_paper(B))
	_span(A, B)
	await _choose("rule_ink")
	await _choose("rule_label")
	_check(game.modal == "mark" and game.hud.focus_text.visible, "enter a chart label at B")
	await _key(KEY_N)
	await _choose("mark_ok")
	_check(
		(
			game.chart.marks.size() == 1
			and game.chart.marks[0].pos.distance_to(B) < .001
			and game.chart.marks[0].name == "N"
		),
		"name the measured point"
	)
	_check(game.desk.focused and game.chart.zoomed, "restore the detail view")
	game.chart.focus_on(game.Atlas.center(Vector2i.RIGHT), game.Chart.MIN_ZOOM)
	game._refresh(false)
	await _redraw()
	var east: Vector2 = game.Atlas.center(Vector2i.RIGHT)
	await _measure(true)
	_check(not game.hud.hits.has("rule_base"), "cannot select an off-page boat")
	await _drag(_paper(east + A), _paper(east + B))
	_span(east + A, east + B)
	await _choose("rule_circle")
	var ink := var_to_bytes(game.chart.strokes)
	await _reopen()
	_check(
		game.chart.page == Vector2i.RIGHT and game.chart.route == [GOAL], "restore page and plan"
	)
	_check(
		game.chart.strokes.size() == 3 and ink == var_to_bytes(game.chart.strokes),
		"restore all ink"
	)
	_check(_circle(game.chart.strokes[-1], east + A, east + B), "circle in global miles")
	_check(
		game.chart.marks.size() == 1 and game.chart.marks[0].pos.distance_to(B) < .001,
		"restore the measured label at its original scale"
	)
	await _key(KEY_M)
	await _click(game.manuscript.sheet_rect(4).get_center())


func _moving_window() -> void:
	# Turn a full page into a close-up straddling the east seam by using
	# only the gestures available at the desk. A page change is never needed.
	var simulation := _simulation()
	game.desk.set_focus(true, false)
	var start := _paper(Vector2(18, 0))
	var end := _paper(Vector2(-14, 0))
	_button(start, true, MOUSE_BUTTON_RIGHT)
	_move(start, end, false)
	_button(end, false, MOUSE_BUTTON_RIGHT)
	await _redraw()
	_check(game.chart.page == Vector2i.RIGHT, "right-drag continuously across the page edge")
	var seam := Vector2(game.Atlas.SIZE.x * .5, .4)
	var pointer := _paper(seam)
	for i in 13:
		await _click(pointer, MOUSE_BUTTON_WHEEL_UP)
	_check(game.chart.magnification == 4., "wheel reaches a fourfold close-up")
	_check(_paper(seam).distance_to(pointer) < .02, "wheel preserves the seam under the cursor")
	var center: Vector2 = game.chart.view_center
	var a := seam + Vector2.LEFT * .5
	var b := seam + Vector2.RIGHT * .5
	await _measure(true)
	await _drag(_paper(a), _paper(b))
	_span(a, b)
	await _choose("rule_ink")
	var line: PackedVector2Array = game.chart.strokes[-1]
	_check(
		line.size() == 2 and line[0].distance_to(a) < .001 and line[1].distance_to(b) < .001,
		"one measured stroke across two sheets"
	)
	await _choose("rule_undo")
	await _key(KEY_R)
	await _reopen()
	_check(
		game.chart.view_center == center and game.chart.magnification == 4.,
		"remember a seam close-up without moving the voyage"
	)
	await _key(KEY_HOME)
	_check(game.chart.view_center == game.chart.marker, "return to the captain's own estimate")
	for i in 5:
		await _key(KEY_EQUAL)
	await _measure(true)
	var close := Vector2(.03, 0)
	var free := Vector2(.08, 0)
	_check(game.ruler._at(_paper(close)) == Vector2.ZERO, "snap to a visible pawn at 4x")
	_check(game.ruler._at(_paper(free)).distance_to(free) < .001, "free aim outside pawn at 4x")
	await _key(KEY_R)
	await _key(KEY_0)
	_check(game.chart.magnification == .25, "open the full page")
	_check(game.chart.route == [GOAL] and _simulation() == simulation, "preserve voyage and plan")


func _sailing() -> void:
	await _choose("begin")
	_check(game.v.phase == "sailing" and game.hand.visible, "launch with a live hand")
	await _choose("card0")
	await _choose("help")
	var from_help := _snapshot()
	await _choose("rule_lesson")
	_check(game.ruler.practice and not game.chart.visible, "lessons accessible from a live voyage")
	await _choose("rule_base")
	await _choose("length4")
	await _choose("bearing2")
	await _choose("rule_circle")
	await _key(KEY_ESCAPE)
	_check(
		game.chart.visible and game.hand.visible and _snapshot() == from_help,
		"practice restores the real chart, voyage and hand"
	)
	var before := _snapshot()
	await _measure()
	_check(not game.hand.visible, "ruler hides the hand")
	await _drag(_paper(A), _paper(B + Vector2(.12, 0)))
	_span(A, B)
	await _key(KEY_2)
	await _key(KEY_SPACE)
	await _key(KEY_ESCAPE)
	_check(
		game.hand.visible and not game.travelling and _snapshot() == before,
		"no card or sailing input leaks"
	)
	var simulation := _simulation()
	await _measure(true)
	await _drag(_paper(A), _paper(GUESS))
	await _choose("rule_place")
	_check(
		game.chart.route.is_empty() and game.chart.marker.distance_to(GUESS) < .001,
		"moving the origin clears the obsolete plan"
	)
	await _click(Vector2(800, 500), MOUSE_BUTTON_RIGHT)
	_check(
		(
			game.chart.route == [GOAL]
			and is_same(game.chart.route, game.nav.route)
			and game.chart.marker == Vector2.ZERO
			and _simulation() == simulation
		),
		"undo restores the shared plan and leaves the voyage intact"
	)
	await _choose("step")
	await _key(KEY_R)
	_check(game.travelling and game.modal == "", "ruler unavailable during passage")
	await _choose("skip")


func _pending() -> void:
	_check(game.story.pending and game.chart.last_target == GOAL, "await a manual fix")
	var marker: Vector2 = game.chart.marker
	var before := _snapshot()
	var simulation := _simulation()
	await _measure(true)
	await _drag(_paper(marker + Vector2(.08, 0)), _paper(GOAL - Vector2(.08, 0)))
	_span(marker, GOAL)
	await _choose("rule_target")
	_check(
		game.ruler.a == GOAL and not game.ruler.b.is_finite(), "start manually at the old target"
	)
	await _choose("rule_base")
	_check(game.ruler.a == marker, "start manually at the paper estimate")
	_move(_paper(marker), _paper(GUESS), false)
	await _redraw()
	_check(not game.hud.hits.has("rule_place"), "hover alone cannot place")
	await _click(_paper(GUESS))
	_span(marker, GUESS)
	_check(game.story.pending and _snapshot() == before, "measuring never resolves a pending fix")
	await _choose("rule_circle")
	_check(
		game.chart.strokes.size() == 4 and _circle(game.chart.strokes[-1], marker, GUESS),
		"draw a distance circle at sea"
	)
	await _choose("rule_undo")
	_check(
		(
			game.story.pending
			and game.chart.strokes.size() == 3
			and not game.hud.hits.has("rule_undo")
		),
		"ruler undo stops at the previous session's ink"
	)
	await _drag(_paper(marker), _paper(GUESS))
	await _choose("rule_ink")
	_check(
		game.chart.strokes.size() == 4 and game.story.pending, "ink at sea preserves pending fix"
	)
	await _choose("rule_place")
	_check(game.modal == "" and not game.story.pending, "explicit placement closes the ruler")
	_check(
		game.chart.marker.distance_to(GUESS) < .001 and game.nav.estimated == game.chart.marker,
		"place at B"
	)
	_check(
		_simulation() == simulation and game.chart.last_target == GOAL, "only the estimate moved"
	)
	await _click(Vector2(800, 500), MOUSE_BUTTON_RIGHT)
	_check(
		game.story.pending and game.chart.marker == marker and game.tool == 7,
		"undo restores pending fix"
	)
	_check(game.chart.strokes.size() == 4, "undo placement preserves ruler ink")
	await _reopen()
	_check(
		game.story.pending and game.chart.marker == marker and game.chart.strokes.size() == 4,
		"reload the pending fix and the independently saved line"
	)
	await _measure(true)
	await _drag(_paper(A), _paper(GUESS))
	await _choose("rule_place")
	await _reopen()
	_check(
		not game.story.pending and game.chart.marker.distance_to(GUESS) < .001, "reload manual fix"
	)
	_check(
		game.nav.estimated == game.chart.marker and is_same(game.chart.route, game.nav.route),
		"restore shared route and estimate"
	)
	_check(
		_simulation() == simulation and game.chart.strokes.size() == 4,
		"reload same voyage and strokes"
	)


func _run() -> void:
	await _open()
	await _practice()
	await _river()
	await _adjust_b()
	await _port()
	await _scales()
	await _moving_window()
	await _sailing()
	await _pending()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("measure: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)
