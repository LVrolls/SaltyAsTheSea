extends "res://tests/measure_test.gd"
## Follow the oral directions, then work backwards from a handwritten landmark.
const SHOAL := Vector2(3, 0)
const LIGHTHOUSE := Vector2(6, 0)
const EAST := Vector2(preload("res://game/atlas.gd").SIZE.x, 0)
const WRONG_SHOAL := Vector2(3, 1)


func _write_label(title: String, point: Vector2, keep_measuring := false) -> void:
	var count: int = game.chart.marks.size()
	await _choose("rule_label")
	var box: LineEdit = game.hud.focus_text
	_check(game.modal == "mark" and box.visible and box.has_focus(), "focus the label editor")
	_check(game.chart.marks.size() == count, "opening the editor creates no mark")
	if game.v.phase == "port":
		_check(box.text.is_empty(), "the oral directions never fill in a place name")
	box.select_all()
	if keep_measuring:
		var before := _snapshot()
		await _key(KEY_BACKSPACE)
		await _choose("mark_continue")
		_check(
			game.modal == "mark" and box.has_focus() and _snapshot() == before,
			"an empty label leaves the editor open without saving"
		)
	for ch in title:
		var key := InputEventKey.new()
		key.unicode = ch.unicode_at(0)
		key.pressed = true
		root.push_input(key, true)
		key.pressed = false
		root.push_input(key, true)
	_check(box.text == title, "type the captain's own label " + title)
	await _choose("mark_continue" if keep_measuring else "mark_ok")
	_check(
		(
			game.chart.marks.size() == count + 1
			and game.chart.marks[-1].name == title
			and game.chart.marks[-1].pos.distance_to(point) < .001
		),
		"one handwritten label at B, %s at %s" % [title, point]
	)


func _rows(count: int, prev := false, more := false) -> void:
	_check(game.ruler.slips.tab == 2, "show the captain's index")
	for i in 4:
		_check(game.hud.hits.has("pilot_mark%d" % i) == (i < count), "index row %d" % i)
	_check(game.hud.hits.has("pilot_prev") == prev, "previous index page available: %s" % prev)
	_check(game.hud.hits.has("pilot_next") == more, "next index page available: %s" % more)


func _start_from(id: String, point: Vector2) -> void:
	var before := _snapshot()
	await _choose(id)
	_check(
		game.ruler.a.distance_to(point) < .001 and not game.ruler.b.is_finite(),
		"%s starts a new measurement at %s" % [id, point]
	)
	_check(_snapshot() == before, "choosing A leaves the ship, plan and checkpoint untouched")
	if id.begins_with("pilot_mark") and game.v.phase == "sailing":
		_check(game.ruler.slips.tab == 1, "return to the lookout report at sea")


func _east_three(start: Vector2) -> void:
	await _choose("length6")
	await _choose("bearing2")
	_span(start, start + Vector2(3, 0))


func _directions() -> void:
	await _measure(true)
	_check(game.ruler.slips.tab == 0, "the pilot speaks first in port")
	await _choose("pilot_marks")
	_rows(0)
	await _choose("pilot_guide")
	await _start_from("pilot_home", Vector2.ZERO)
	await _east_three(Vector2.ZERO)
	_check(not game.hud.hits.has("rule_place"), "no placement in port")
	await _choose("rule_ink")
	await _choose("rule_circle")
	var before := _snapshot()
	var tabs := ["pilot_guide", "pilot_watch", "pilot_marks"]
	for i in [1, 2, 0]:
		var tab: String = tabs[i]
		await _choose(tab)
		_check(game.ruler.slips.tab == i, "show " + tab)
		_span(Vector2.ZERO, SHOAL)
		_check(
			(
				game.ruler.span == 3.
				and game.hud.hits.has("rule_undo")
				and not game.hud.hits.has("rule_ink")
				and not game.hud.hits.has("rule_circle")
			),
			"turning to %s keeps the locked distance and both ink actions" % tab
		)
		_check(_snapshot() == before, "reading %s preserves all ink and the voyage" % tab)
	await _write_label("拾贝滩", SHOAL)
	await _measure(true)
	await _choose("pilot_marks")
	_rows(1)
	await _start_from("pilot_mark0", SHOAL)
	await _east_three(SHOAL)
	await _write_label("灯塔港", LIGHTHOUSE)


func _other_sheets() -> void:
	game.chart.focus_on(EAST, game.Chart.MIN_ZOOM)
	game._refresh(false)
	await _redraw()
	await _measure(true)
	_check(not game.hud.hits.has("pilot_home"), "no home port shortcut on the eastern sheet")
	game.act("pilot_home")
	_check(not game.ruler.a.is_finite(), "ignore stale home shortcut outside the home sheet")
	await _choose("pilot_marks")
	_rows(0)
	await _drag(_paper(EAST + A), _paper(EAST + B))
	await _write_label("东礁", EAST + B)
	await _reopen()
	await _measure(true)
	await _choose("pilot_marks")
	_rows(1)
	await _start_from("pilot_mark0", EAST + B)
	await _key(KEY_R)
	await _key(KEY_M)
	await _choose("estuary")
	await _measure(true)
	await _choose("pilot_marks")
	_rows(0)
	await _drag(_paper(A), _paper(B))
	await _write_label("旧河口", B)
	await _key(KEY_M)
	await _click(game.manuscript.sheet_rect(4).get_center())
	_check(game.chart.route == [GOAL], "the original departure plan survived every page change")


func _at_sea() -> void:
	await _key(KEY_SPACE)
	await _choose("card0")
	await _choose("step")
	await _choose("skip")
	_check(game.story.pending and "拾贝滩" in game.nav.hint, "lookout sighting awaits a fix")
	var before := _snapshot()
	await _measure(true)
	_check(game.ruler.slips.tab == 1, "the lookout speaks first at sea")
	await _choose("pilot_guide")
	await _start_from("pilot_home", Vector2.ZERO)
	await _east_three(Vector2.ZERO)
	_check(_snapshot() == before, "checking the pilot's directions does not resolve a fix")
	# Give two different positions the same name. The most recent one is wrong.
	await _drag(_paper(A), _paper(WRONG_SHOAL))
	await _write_label("拾贝滩", WRONG_SHOAL)
	var marks := var_to_bytes(game.chart.marks)
	await _reopen()
	_check(
		(
			game.story.pending
			and game.chart.marker == Vector2.ZERO
			and game.chart.marks.size() == 5
			and var_to_bytes(game.chart.marks) == marks
		),
		"reload the pending fix and both same-name entries in their original order"
	)


func _fix_from_notes() -> void:
	var before := _snapshot()
	var simulation := _simulation()
	await _measure(true)
	await _choose("pilot_marks")
	_rows(3, false, true)
	await _choose("pilot_next")
	_rows(1, true)
	await _start_from("pilot_mark0", SHOAL)
	await _choose("pilot_marks")
	await _choose("pilot_prev")
	_rows(3, false, true)
	for i in [2, 1, 0]:
		if i != 2:
			await _choose("pilot_marks")
		await _start_from("pilot_mark%d" % i, [WRONG_SHOAL, B, LIGHTHOUSE][i])
	await _choose("length1")
	await _choose("bearing6")
	var guess := WRONG_SHOAL + Vector2.LEFT * .5
	_span(WRONG_SHOAL, guess)
	_check(_snapshot() == before, "reading and measuring never commits a ship position")
	await _choose("rule_place")
	_check(
		(
			not game.story.pending
			and game.chart.marker.distance_to(guess) < .001
			and game.nav.estimated == game.chart.marker
			and _simulation() == simulation
		),
		"only the paper estimate moves to the captain's own back bearing"
	)
	await _reopen()
	_check(game.chart.marker.distance_to(guess) < .001, "reload the captain's estimate")
	await _measure(true)
	await _choose("pilot_guide")
	await _start_from("pilot_home", Vector2.ZERO)
	await _key(KEY_R)


func _private_lesson() -> void:
	await _choose("help")
	var before := _snapshot()
	await _choose("rule_lesson")
	_check(game.ruler.practice and game.ruler._sheet != game.chart, "separate practice chart")
	var actions: Array = game.hud.hits.keys()
	_check(
		not actions.any(func(id): return id.begins_with("pilot_")),
		"no live pilot control in practice"
	)
	# Even a stale action from the previous sheet must not reach a real mark.
	for id in ["pilot_guide", "pilot_home", "pilot_marks", "pilot_mark0", "pilot_watch"]:
		game.act(id)
		_check(not game.ruler.a.is_finite(), "ignore " + id + " during practice")
	await _key(KEY_ESCAPE)
	_check(_snapshot() == before, "practice leaves the voyage and checkpoint intact")


func _continue_from_label() -> void:
	var marker: Vector2 = game.chart.marker
	await _measure(true)
	await _choose("pilot_guide")
	await _start_from("pilot_home", Vector2.ZERO)
	await _choose("length2")
	await _choose("bearing0")
	await _write_label("北标", Vector2.UP, true)
	_check(
		(
			game.modal == "measure"
			and game.desk.focused
			and not game.hud.focus_text.visible
			and game.ruler.a.distance_to(Vector2.UP) < .001
			and not game.ruler.b.is_finite()
		),
		"continue at the newly written B as the next A"
	)
	await _east_three(Vector2.UP)
	await _choose("pilot_marks")
	await _start_from("pilot_mark0", Vector2.UP)
	await _reopen()
	_check(
		(
			game.chart.marker == marker
			and game.chart.marks.size() == 6
			and game.chart.marks[-1].name == "北标"
			and game.chart.marks[-1].pos.distance_to(Vector2.UP) < .001
		),
		"continue saves the new mark without changing the ship estimate"
	)


func _run() -> void:
	path = "user://pilot-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	await _open()
	await _river()
	await _directions()
	await _other_sheets()
	await _at_sea()
	await _fix_from_notes()
	await _private_lesson()
	await _continue_from_label()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("pilot: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)
