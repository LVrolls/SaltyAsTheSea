extends "res://tests/measure_test.gd"
## Drive the stamp box with real viewport input on an isolated chart.
const Art = preload("res://game/seal_art.gd")


func _except_marks() -> PackedByteArray:
	# Include both RNG streams, the true position, the paper fix and both plans.
	var chart := Save._capture(game.chart, Save.CHART)
	chart.erase("marks")
	return var_to_bytes(
		[
			game.story.pack(),
			Save._capture(game.v, Save.VOYAGE),
			Save._capture(game.nav, Save.NAV),
			chart,
			game.chart.zoomed,
			game.tool
		]
	)


func _box(by_key := false) -> void:
	if by_key:
		await _key(KEY_P, true)
	else:
		await _choose("stamp")
	_check(game.modal == "stamp" and game.desk.focused, "open the box over the current sheet")
	_check(not game.hand.visible and not game.tray.visible, "clear the deck for stamping")
	game.desk.set_focus(true, false)
	await _redraw()


func _village() -> void:
	var before := _snapshot()
	await _box()
	var start := _paper(A)
	var end := _paper(B)
	_move(start, end, false)
	await _redraw()
	_check(not game.on_sheet(OUTSIDE), "miss point outside the paper")
	await _drag(start, OUTSIDE)
	await _drag(OUTSIDE, end)
	await _drag(start, game.printshop.label.get_global_rect().get_center())
	_button(start, true)
	_move(start, end)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_button(end, false)
	await _redraw()
	_check(game.modal == "stamp" and _snapshot() == before, "misses and focus loss cancel")
	_button(start, true)
	_move(start, end)
	await _key(KEY_ESCAPE)
	_button(end, false)
	await _redraw()
	_check(game.modal == "" and not game.desk.focused, "Escape restores the village seat")
	_check(_snapshot() == before and not FileAccess.file_exists(path), "no delayed impression")

	await _measure(true)
	await _drag(_paper(A), _paper(B))
	await _key(KEY_P)
	_check(
		game.modal == "measure" and game.ruler.locked() and not game.hud.hits.has("rule_stamp"),
		"a practice B cannot be printed on the real chart"
	)
	await _key(KEY_R)
	await _box(true)
	await _choose("cut7")
	await _choose("dye2")
	await _choose("scale2")
	await _choose("stamp_left")
	var label: LineEdit = game.printshop.label
	await _click(label.get_global_rect().get_center())
	await _key(KEY_P)
	await _key(KEY_E)
	_check(game.modal == "stamp" and label.text == "PE", "shortcut keys type in the caption")
	await _key(KEY_ESCAPE)
	_check(game.modal == "stamp" and not label.has_focus(), "first Escape leaves the caption field")
	_button(start, true)
	_move(start, _paper(GUESS))
	await _redraw()
	_check(_snapshot() == before, "selecting and positioning a stamp leaves the save untouched")
	var handle: Node3D = game.printshop._handle
	var target: Vector3 = game.desk._on_table(game.chart.pixel(GUESS))
	_check(handle.visible and handle.position.y > target.y, "raise the handle for preview")
	target.y = handle.position.y
	_check(handle.position.distance_to(target) < .1, "centre the 3D die over the preview")
	# Release may arrive without a final motion event.
	_button(end, false)
	await _redraw()
	_check(label.text.is_empty(), "clear the caption after printing")
	_check(game.chart.marks.size() == 1 and game.save.writes == 1, "one drop, one checkpoint")
	if game.chart.marks.size() == 1:
		var mark: Dictionary = game.chart.marks[0]
		_check(mark.pos.distance_to(B) < .001, "use the release position in chart miles")
		_check(
			mark.get("cut") == 7 and mark.get("dye") == 2 and mark.get("size_id") == 2,
			"selected impression"
		)
		_check(
			mark.get("turn") == 23 and mark.get("caption") == true and mark.name == "PE",
			"counterclockwise wrap and custom caption"
		)
	var saved := var_to_bytes(game.chart.marks)
	await _choose("back")
	_check(game.modal == "" and not game.desk.focused, "back restores the village seat")
	_check(not handle.visible and not label.visible, "put the stamp and caption field away")
	await _reopen()
	_check(
		game.story.inland() and var_to_bytes(game.chart.marks) == saved,
		"village stamp survives restart"
	)


func _undo_and_erase() -> void:
	await _key(KEY_J)
	var log_state := _snapshot()
	await _choose("log_stamp")
	_check(game.modal == "stamp" and game.desk.focused, "take the box from the logbook")
	await _key(KEY_Z, false, true)
	await _click(Vector2(800, 500), MOUSE_BUTTON_RIGHT)
	await _choose("back")
	_check(
		game.modal == "" and not game.desk.focused and _snapshot() == log_state,
		"empty box undo cannot remove the departure plan or the village stamp"
	)
	await _key(KEY_TAB)
	game.desk.set_focus(true, false)
	await _choose("tool3")
	await _click(_paper(GUESS))
	await _key(KEY_P)
	_check(game.modal == "mark" and game.hud.focus_text.text == "P", "typing P writes a label")
	await _choose("mark_ok")
	_check(
		game.chart.marks.size() == 2 and game.chart.marks[-1].name == "P",
		"stamp and plain label coexist"
	)
	var previous := var_to_bytes(game.chart.marks)
	var before := _except_marks()
	await _box()
	await _choose("stamp_turn")
	for p in [A, Vector2(2, 1), Vector2(-3, 1)]:
		await _click(_paper(p))
	_check(
		game.chart.marks.size() == 5 and game.chart.marks[-1].get("turn") == 1,
		"repeated impressions rotate clockwise"
	)
	var down := _snapshot()
	_button(_paper(B), true)
	await _click(_paper(B), MOUSE_BUTTON_RIGHT)
	_button(_paper(B), false)
	_check(_snapshot() == down, "right-click during a drag cancels without undoing")
	await _choose("stamp_undo")
	_check(game.chart.marks.size() == 4, "button lifts the last impression")
	await _key(KEY_Z, false, true)
	_check(game.chart.marks.size() == 3, "Ctrl+Z lifts one impression")
	await _click(_paper(B), MOUSE_BUTTON_RIGHT)
	_check(
		game.modal == "stamp" and var_to_bytes(game.chart.marks) == previous,
		"right-click lifts the first impression"
	)
	await _key(KEY_Z, false, true)
	_check(var_to_bytes(game.chart.marks) == previous, "undo cannot cross the old label")
	await _click(_paper(A))
	await _key(KEY_P)
	_check(
		game.modal == "" and game.desk.focused and _except_marks() == before,
		"P restores the chart, tool and plan"
	)
	var marks: Array = game.chart.marks.duplicate(true)
	await _box(true)
	await _key(KEY_Z, false, true)
	_check(game.chart.marks == marks, "a new session cannot undo a previous stamp")
	await _choose("back")
	await _choose("tool6")
	# Reach the edge of the large stamp, beyond an ordinary label's hit radius.
	await _click(_paper(B + Vector2(.65, 0)))
	_check(game.chart.marks == marks.slice(1), "erase the earlier stamp only")
	await _choose("tool4")
	_check(game.chart.marks == marks, "restore the erased stamp with its appearance and order")
	await _choose("tool4")
	_check(var_to_bytes(game.chart.marks) == previous, "ordinary chart undo reaches the last stamp")


func _erase_in_case() -> void:
	var original: Array = game.chart.marks.duplicate(true)
	var before := _except_marks()
	await _box()
	await _choose("stamp_erase")
	var box = game.printshop
	var start := _paper(B)
	var plain := _paper(GUESS)
	var untouched := _snapshot()
	await _click(plain)
	await _drag(plain, start)
	await _drag(start, OUTSIDE)
	_button(start, true)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_button(start, false)
	_move(plain, start, false)
	await _redraw()
	_check(box.erase_index == 0 and not box._handle.visible, "highlight only the old stamp")
	_button(start, true)
	_move(start, plain)
	_check(box.erase_index == -1, "drag away from the stamp to cancel")
	_button(plain, false)
	_button(start, true)
	await _redraw()
	_check(box.held and _snapshot() == untouched, "wait for release and ignore plain labels")
	_button(start, false)
	await _redraw()
	_check(game.chart.marks == original.slice(1), "lift only the old impression")
	await _choose("stamp_undo")
	_check(
		game.chart.marks == original and not game.hud.hits.has("stamp_undo"),
		"restore original order"
	)
	await _choose("cut4")
	_check(not box.erasing, "choosing a block returns to printing")
	await _click(start)
	var stacked: Array = game.chart.marks.duplicate(true)
	await _choose("stamp_erase")
	await _click(start)
	_check(game.chart.marks == original, "lift the top of two coincident stamps first")
	await _click(start)
	_check(game.chart.marks == original.slice(1), "lift the lower stamp next")
	await _click(start, MOUSE_BUTTON_RIGHT)
	await _key(KEY_Z, false, true)
	_check(game.chart.marks == stacked, "undo both erasures in reverse order")
	await _choose("stamp_undo")
	await _choose("stamp_erase")
	_check(not box.erasing and game.chart.marks == original, "undo the new print and switch tools")
	await _choose("stamp_erase")
	await _click(start)
	await _choose("back")
	await _choose("tool4")
	_check(
		game.chart.marks == original and _except_marks() == before,
		"chart undo restores a box erasure"
	)


func _ruler_stamp() -> void:
	await _choose("scroll4")
	await _choose("estuary")
	await _box(true)
	_check(game.chart.zoomed, "keep the fourfold estuary view")
	await _drag(_paper(B), _paper(A))
	await _choose("back")
	await _measure(true)
	await _choose("pilot_marks")
	await _choose("pilot_mark0")
	await _choose("length1")
	await _choose("bearing2")
	var target := A + Vector2(.5, 0)
	_span(A, target)
	var before := _snapshot()
	await _choose("rule_stamp")
	_check(game.modal == "stamp" and _snapshot() == before, "pass B to the box without printing")
	await _choose("stamp_erase")
	_check(not game.hud.hits.has("stamp_anchor"), "hide the B action while erasing")
	await _key(KEY_8)
	_check(game.hud.hits.has("stamp_anchor"), "preserve B through an eraser toggle")
	await _key(KEY_Q)
	await _key(KEY_Q)
	await _key(KEY_E)
	await _choose("scale0")
	await _click(_paper(A), MOUSE_BUTTON_WHEEL_UP)
	await _choose("stamp_anchor")
	_check(game.chart.marks.size() == 4 and not game.hud.hits.has("stamp_anchor"), "print B once")
	if game.chart.marks.size() == 4:
		var mark: Dictionary = game.chart.marks[-1]
		_check(mark.pos.distance_to(target) < .001, "print exactly at measured B")
		_check(
			mark.get("cut") == 7 and mark.get("size_id") == 1 and mark.get("turn") == 23,
			"number, scroll and Q/E shortcuts"
		)
	await _choose("stamp_undo")
	await _choose("back")
	_check(game.chart.zoomed and game.desk.focused, "return to the enlarged sheet")


func _atlas() -> void:
	var start_count: int = game.chart.marks.size()
	for cut in 8:
		var page := cut if cut < 4 else cut + 1
		var point: Vector2 = game.Atlas.center(game.folio.sheet(page)) + B
		game.chart.focus_on(game.Atlas.center(game.folio.sheet(page)), game.Chart.MIN_ZOOM)
		game._refresh(false)
		await _redraw()
		await _box(true)
		await _choose("dye%d" % (cut % 3))
		await _choose("scale%d" % ((cut + 1) % 3))
		var id := "cut%d" % cut
		var block: Rect2 = game.hud.hits.get(id, Rect2())
		_check(game.hud.hit(block.get_center()) == id, "pick up " + id)
		await _drag(block.get_center(), _paper(point))
		_check(
			game.chart.marks.size() == start_count + 1 + cut, "one impression on sheet %d" % page
		)
		if game.chart.marks.size() == start_count + 1 + cut:
			var mark: Dictionary = game.chart.marks[-1]
			_check(mark.pos.distance_to(point) < .001, "global coordinates on sheet %d" % page)
			_check(
				(
					mark.get("cut") == cut
					and mark.get("dye") == cut % 3
					and mark.get("size_id") == (cut + 1) % 3
				),
				"settings for cut %d" % cut
			)
			_check(
				(
					mark.name == Art.NAMES[cut]
					and mark.get("caption") == false
					and mark.get("turn") == 0
				),
				"unrotated default for cut %d" % cut
			)
		await _key(KEY_ESCAPE)
	var marks := var_to_bytes(game.chart.marks)
	await _reopen()
	_check(
		var_to_bytes(game.chart.marks) == marks and game.chart.page == Vector2i.ONE,
		"reload mixed notes and stamps on the last page"
	)
	await _measure(true)
	await _choose("pilot_marks")
	_check(not game.hud.hits.has("pilot_mark1"), "ignore stamps on other sheets")
	await _choose("pilot_mark0")
	_check(
		game.ruler.a.distance_to(game.Atlas.center(Vector2i.ONE) + B) < .001,
		"start at a reloaded stamp"
	)
	await _key(KEY_R)
	await _key(KEY_M)
	await _click(game.manuscript.sheet_rect(4).get_center())
	_check(game.chart.route == [GOAL], "all nine sheets preserve the departure plan")


func _voyage() -> void:
	var start_count: int = game.chart.marks.size()
	await _choose("begin")
	await _choose("card0")
	var before := _except_marks()
	await _box()
	await _drag(_paper(Vector2.ZERO), _paper(GUESS))
	await _key(KEY_2)
	await _key(KEY_SPACE)
	await _key(KEY_TAB)
	_check(game.modal == "stamp" and not game.travelling, "box captures deck shortcuts")
	await _key(KEY_P)
	_check(
		(
			game.hand.visible
			and is_same(game.chart.route, game.nav.route)
			and _except_marks() == before
		),
		"restore the hand without moving the boat or changing course"
	)
	await _choose("step")
	await _key(KEY_P)
	_check(game.travelling and game.modal == "", "cannot stamp during passage")
	await _choose("skip")
	_check(game.story.pending and game.tool == 7, "arrive awaiting the captain's fix")
	before = _except_marks()
	await _box(true)
	await _click(_paper(GOAL))
	_check(
		game.chart.marks.size() == start_count + 2 and _except_marks() == before,
		"stamping the target cannot resolve a fix"
	)
	var marks := var_to_bytes(game.chart.marks)
	await _reopen()
	_check(
		_except_marks() == before and var_to_bytes(game.chart.marks) == marks,
		"reload pending fix and stamps independently"
	)
	await _key(KEY_TAB)
	game.desk.set_focus(true, false)
	await _click(_paper(GOAL))
	await _click(_paper(Vector2.ZERO))
	await _choose("card0")
	await _choose("step")
	await _choose("skip")
	await _choose("dock")
	await _choose("home")
	_check(
		game.v.phase == "port" and var_to_bytes(game.chart.marks) == marks,
		"all stamps survive docking and return"
	)


func _saved_erase() -> void:
	var expected: Array = game.chart.marks.slice(1)
	await _box()
	await _choose("stamp_erase")
	await _click(_paper(B))
	await _reopen()
	_check(game.chart.marks == expected, "reload a saved erasure across voyages and pages")
	await _box(true)
	await _key(KEY_Z, false, true)
	_check(
		not game.printshop.erasing and game.chart.marks == expected,
		"no stale eraser or undo after restart"
	)
	await _choose("back")


func _run() -> void:
	path = "user://stamp-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	await _open()
	await _village()
	await _river()
	await _undo_and_erase()
	await _erase_in_case()
	await _ruler_stamp()
	await _atlas()
	await _voyage()
	await _saved_erase()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("stamp: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)
