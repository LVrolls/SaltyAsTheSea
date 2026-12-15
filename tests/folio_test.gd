extends "res://tests/measure_test.gd"
## Turn the nine leaves through the viewport using a disposable captain's save.


func _checkpoint_state() -> PackedByteArray:
	return var_to_bytes(
		[
			game.story.pack(),
			Save._capture(game.v, Save.VOYAGE),
			Save._capture(game.nav, Save.NAV),
			Save._capture(game.chart, Save.CHART)
		]
	)


func _village() -> void:
	var before := _snapshot()
	await _key(KEY_M, true)
	_check(
		(
			game.modal == "atlas"
			and not game.hud.hits.has("find")
			and not game.hud.hits.has("estuary")
		),
		"village index offers read-only previews"
	)
	await _choose("page0")
	_check(game.modal == "print" and game.folio.selected == _page(0), "preview a distant sea")
	for id in ["leaf_save", "leaf_all"]:
		var button: Rect2 = game.hud.hits.get(id, Rect2())
		_check(game.hud.hit(button.get_center()) == id, "available print control " + id)
	_check(not game.hud.hits.has("leaf_folder"), "no folder shortcut before the first export")
	await _key(KEY_LEFT, true)
	_check(game.folio.selected == _page(8), "left arrow wraps once despite key repeat")
	await _key(KEY_RIGHT, true)
	_check(game.folio.selected == _page(0), "right arrow wraps once despite key repeat")
	await _key(KEY_M)
	_check(game.modal == "atlas" and game.folio.selected == Vector2i.ZERO, "return to home leaf")
	await _choose("page6")
	await _choose("leaf_open")
	_check(
		game.modal == "" and not game.desk.focused and _snapshot() == before,
		"return to the village without changing sheet or starting the river lesson"
	)


func _journal_tools() -> void:
	for key in [KEY_R, KEY_P]:
		await _key(KEY_J)
		_check(game.modal == "journal", "open the captain's log")
		var before := _snapshot()
		await _key(key, true)
		var tool := "measure" if key == KEY_R else "stamp"
		_check(game.modal == tool and game.desk.focused, "take the %s from the log" % tool)
		await _key(KEY_ESCAPE)
		_check(
			game.modal == "" and not game.desk.focused and _snapshot() == before,
			"put away the %s without disturbing the plan" % tool
		)


func _notes() -> void:
	await _key(KEY_TAB)
	game.desk.set_focus(true, false)
	await _choose("tool3")
	await _click(_paper(B))
	await _key(KEY_M)
	_check(game.modal == "mark" and game.hud.focus_text.text == "M", "M types in a label")
	await _choose("mark_ok")
	await _key(KEY_P)
	await _choose("cut3")
	await _choose("dye2")
	await _choose("stamp_turn")
	await _click(_paper(A))
	await _choose("back")
	await _choose("tool9")
	await _click(_paper(GUESS))
	await _choose("tool0")
	_check(
		(
			game.chart.strokes.size() == 1
			and game.chart.marks.size() == 2
			and game.chart.marks[0].name == "M"
			and game.chart.marks[1].get("cut") == 3
			and game.chart.pins.size() == 1
			and game.chart.route == [GOAL]
		),
		"prepare river ink, a label, a stamp, a pin and a departure plan"
	)


func _clean_paper() -> void:
	# Legacy charts can still contain automatic sightings and a wake.
	game.chart.landmarks["old sight"] = game.nav._position
	game.chart.wake.append(game.nav._position)
	var before := _snapshot()
	var sheet = game.folio.paper(Vector2i.ZERO)
	_check(
		sheet.page == Vector2i.ZERO and not sheet.zoomed and not sheet.planning,
		"compose the full central sheet without a planning circle"
	)
	_check(
		sheet.marks == game.chart.marks and sheet.strokes == game.chart.strokes,
		"preserve ink, labels and stamp appearance in chart miles"
	)
	_check(
		(
			not sheet.marker.is_finite()
			and not sheet.last_target.is_finite()
			and not sheet.official
			and sheet.pins.is_empty()
			and sheet.route.is_empty()
			and sheet.passage.is_empty()
			and sheet.draft.is_empty()
			and sheet.wake.is_empty()
			and sheet.landmarks.is_empty()
		),
		"exclude positions, course, pins, observations and licensed coastline"
	)
	sheet.free()
	_check(_snapshot() == before, "composing a clean sheet leaves the manuscript intact")
	game.chart.landmarks.erase("old sight")
	game.chart.wake.pop_back()


func _cross_sheet_ink() -> void:
	# Legacy strokes can cross a whole page with neither endpoint on it.
	var line := PackedVector2Array([Vector2(-32, 1), Vector2(32, 1)])
	var caption := {"pos": Vector2(58, 1), "name": "E"}
	game.chart.strokes.append(line)
	game.chart.marks.append(caption)
	var center = game.folio.paper(Vector2i.ZERO)
	var east = game.folio.paper(Vector2i.RIGHT)
	var north = game.folio.paper(Vector2i.UP)
	_check(center.strokes.has(line) and not center.marks.has(caption), "keep the crossing stroke")
	_check(east.strokes == [line] and east.marks == [caption], "keep only the eastern notes")
	_check(north.strokes.is_empty() and north.marks.is_empty(), "leave an empty sheet clean")
	center.free()
	east.free()
	north.free()
	game.chart.strokes.pop_back()
	game.chart.marks.pop_back()


func _page(i: int) -> Vector2i:
	return Vector2i(i % 3 - 1, floori(i / 3.) - 1)


func _index() -> void:
	var before := _checkpoint_state()
	await _key(KEY_M, true)
	_check(game.modal == "atlas" and not game.hud.hits.has("official"), "unlicensed index")
	_check(
		game.folio.pages.size() == 9 and game.folio.stats[4] == Vector3i(1, 2, 1),
		"index counts ink, notes and pins on the home sheet"
	)
	await _key(KEY_M, true)
	_check(game.modal == "" and _checkpoint_state() == before, "M closes the index")
	for i in 9:
		await _choose("atlas")
		await _choose("page%d" % i)
		_check(
			game.modal == "" and game.desk.focused and game.chart.page == _page(i),
			"open chart %d from the index" % i
		)
	await _key(KEY_M)
	await _choose("find")
	_check(_checkpoint_state() == before, "find the boat without changing the voyage or ink")
	await _key(KEY_M)
	await _choose("estuary")
	_check(game.chart.zoomed and game.modal == "", "open the enlarged estuary")
	await _key(KEY_M)
	await _choose("folio_view")
	_clean_paper()
	await _choose("leaf_prev")
	await _key(KEY_ESCAPE)
	_check(game.modal == "atlas", "Escape returns to the index")
	await _key(KEY_ESCAPE)
	_check(
		game.modal == "" and game.chart.zoomed and _checkpoint_state() == before,
		"restore the enlarged estuary after browsing"
	)
	game.story.licensed = true
	await _key(KEY_M)
	await _choose("official")
	_check(game.chart.official and not game.chart.zoomed, "unfold the licensed chart")
	_clean_paper()
	await _key(KEY_M)
	await _choose("official")
	_check(not game.chart.official, "return to the manuscript")


func _leaves() -> void:
	await _key(KEY_M)
	await _choose("page8")
	var state := _checkpoint_state()
	await _key(KEY_M)
	await _choose("folio_view")
	_check(game.modal == "print" and game.folio.selected == Vector2i.ONE, "start on desk page")
	var before := _snapshot()
	for direction in [1, -1]:
		for turn in range(1, 10):
			var expected := _page(posmod(8 + direction * turn, 9))
			await _choose("leaf_next" if direction == 1 else "leaf_prev")
			_check(
				game.modal == "print" and game.folio.selected == expected,
				"turn to %s in reading order" % expected
			)
			_check(_snapshot() == before, "browsing %s leaves the captain's save alone" % expected)
	await _choose("leaf_next")
	await _choose("back")
	_check(game.modal == "atlas", "back from the print returns to the index")
	_check(game.folio.details == null, "release the enlarged preview")
	await _choose("back")
	_check(game.modal == "" and _checkpoint_state() == state, "discard preview selection")
	_check(game.folio.get_child_count() == 0, "release all temporary sheets after repeated turns")
	await _key(KEY_M)
	await _choose("folio_view")
	await _choose("leaf_next")
	await _choose("leaf_open")
	_check(
		game.modal == "" and game.desk.focused and game.chart.page == _page(0),
		"take the chosen sheet back to the table"
	)
	state = _checkpoint_state()
	await _reopen()
	_check(_checkpoint_state() == state, "reload the chosen chart, plan and manuscript")
	await _key(KEY_M)
	await _choose("find")
	_check(game.chart.page == Vector2i.ZERO and game.chart.route == [GOAL], "find port again")


func _at_sea() -> void:
	await _choose("begin")
	await _choose("card0")
	var before := _checkpoint_state()
	await _key(KEY_M)
	await _choose("folio_view")
	await _key(KEY_2)
	await _key(KEY_SPACE)
	await _key(KEY_TAB)
	await _key(KEY_Z, false, true)
	_check(
		game.modal == "print" and not game.travelling and not game.hand.visible,
		"preview captures deck shortcuts"
	)
	await _choose("back")
	await _key(KEY_M)
	_check(
		(
			game.hand.visible
			and is_same(game.nav.route, game.chart.route)
			and _checkpoint_state() == before
		),
		"return the hand and preserve the shared route"
	)
	await _choose("step")
	await _key(KEY_M)
	_check(game.travelling and game.modal == "", "no atlas during passage")
	await _choose("skip")
	_check(game.story.pending and game.chart.last_target == GOAL, "await the captain's fix")
	before = _checkpoint_state()
	await _key(KEY_M)
	await _choose("folio_view")
	_clean_paper()
	await _choose("leaf_prev")
	_check(_checkpoint_state() == before, "turning a leaf cannot make a fix")
	await _reopen()
	_check(
		_checkpoint_state() == before and game.story.pending and game.tool == 7,
		"restart during preview restores the original sheet and pending fix"
	)
	# Deliberately guess outside the actual sea. Find must follow the player's pawn.
	await _key(KEY_M)
	await _choose("page8")
	game.desk.set_focus(true, false)
	await _click(_paper(game.Atlas.center(Vector2i.ONE)))
	_check(game.Atlas.page(game.nav._position) != Vector2i.ONE, "the vessel is elsewhere")
	await _key(KEY_M)
	await _choose("page4")
	await _key(KEY_M)
	await _choose("find")
	_check(game.chart.page == Vector2i.ONE, "find follows only the estimated position")


func _file_output() -> void:
	const Folio = preload("res://game/folio.gd")
	var folder := ProjectSettings.globalize_path(path + "-test")
	_check(DirAccess.make_dir_recursive_absolute(folder) == OK, "isolate print output")
	var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var files: Array[String] = []
	for color in [Color.RED, Color.GREEN, Color.BLUE]:
		image.fill(color)
		var file := Folio._write_image(image, "白帆海", folder)
		_check(not file.is_empty() and not files.has(file), "successive prints use different paths")
		files.append(file)
	for i in files.size():
		if not files[i].is_empty():
			var loaded := Image.load_from_file(files[i])
			_check(
				loaded.get_pixel(1, 1) == [Color.RED, Color.GREEN, Color.BLUE][i],
				"earlier PNG remains intact"
			)
			DirAccess.remove_absolute(files[i])
	_check(Folio._write_image(null, "无图", folder).is_empty(), "skip missing texture")
	DirAccess.remove_absolute(folder)


func _run() -> void:
	path = "user://folio-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	await _open()
	_file_output()
	await _village()
	await _river()
	await _journal_tools()
	await _notes()
	_cross_sheet_ink()
	await _index()
	await _leaves()
	await _at_sea()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("folio: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)
