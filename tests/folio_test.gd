extends "res://tests/measure_test.gd"
## Run the real press and route all PNGs into the disposable captain's directory.
const Folio = preload("res://game/folio.gd")
var prints: Array[String] = []


class TestPress:
	extends Folio
	var folder := ""

	func _directory() -> String:
		return folder


func _open() -> void:
	game = Table.instantiate()
	game.save = TestSave.new(path)
	game.folio.free()
	game.folio = TestPress.new()
	game.folio.folder = ProjectSettings.globalize_path(path + "-test")
	root.add_child(game)
	await _redraw()
	_check(game.save_warning.is_empty() and not game._protect_save, "read isolated checkpoint")


func _checkpoint_state() -> PackedByteArray:
	return var_to_bytes(
		[
			game.story.pack(),
			Save._capture(game.v, Save.VOYAGE),
			Save._capture(game.nav, Save.NAV),
			Save._capture(game.chart, Save.CHART)
		]
	)


func _press(n := 4) -> void:
	await _key(KEY_M, true)
	_check(game.modal == "atlas" and game.folio.details == null, "open the table, not the press")
	await _choose("heirloom_print")
	_check(game.modal == "atlas" and game.manuscript.printing, "wait for a sheet to print")
	await _click(game.manuscript.sheet_rect(n).get_center())
	_check(
		game.modal == "print" and game.folio.selected == Folio.sheet(n), "proof the chosen sheet"
	)
	_check(game.folio.get_child_count() == 1, "keep just the chosen proof")
	_check(game.hud.hits.has("leaf_save"), "single sheet is printable")
	_check(
		game.hud.hits.has("leaf_all") == (game.story.bound.size() > 1), "joined print availability"
	)
	for id in ["leaf_prev", "leaf_next", "leaf_open", "page0", "page4", "page8"]:
		_check(not game.hud.hits.has(id), "no sheet switching by " + id)


func _village() -> void:
	var before := _snapshot()
	_check(game.folio.paper(Vector2i.RIGHT) == null, "do not make paper for an undiscovered sea")
	for n in [-1, 0, 5, 8, 9]:
		_check(not game.folio.open_print(n), "reject an unavailable roll %d" % n)
	_check(game.folio.get_child_count() == 0, "invalid requests allocate no paper")
	await _press()
	_check(not game.hud.hits.has("leaf_folder"), "no folder shortcut before the first export")
	game.act("leaf_all")
	_check(not game.folio.busy and game.folio.last_file.is_empty(), "ignore a forged joined order")
	for code in [KEY_LEFT, KEY_RIGHT, KEY_1, KEY_9]:
		await _key(code, true)
		_check(game.modal == "print" and game.folio.selected == Vector2i.ZERO, "no paging shortcut")
	await _key(KEY_M, true)
	_check(game.modal == "atlas" and game.folio.details == null, "M returns to the same table")
	await _choose("back")
	_check(
		game.modal == "" and not game.desk.focused and _snapshot() == before,
		"return to the village without starting the river lesson"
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
	var official: bool = game.chart.official
	game.chart.official = true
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
	game.chart.official = official


func _cross_sheet_ink() -> void:
	# Legacy strokes can cross a whole page with neither endpoint on it.
	var line := PackedVector2Array([Vector2(-32, 1), Vector2(32, 1)])
	var caption := {"pos": Vector2(58, 1), "name": "E"}
	game.chart.strokes.append(line)
	game.chart.marks.append(caption)
	game.story.rolls.append_array([5, 1])
	var center = game.folio.paper(Vector2i.ZERO)
	var east = game.folio.paper(Vector2i.RIGHT)
	var north = game.folio.paper(Vector2i.UP)
	_check(center.strokes.has(line) and not center.marks.has(caption), "keep the crossing stroke")
	_check(east.strokes == [line] and east.marks == [caption], "keep only the eastern notes")
	_check(north.strokes.is_empty() and north.marks.is_empty(), "leave an empty sheet clean")
	center.free()
	east.free()
	north.free()
	game.story.rolls.resize(1)
	game.chart.strokes.pop_back()
	game.chart.marks.pop_back()


func _save(id: String) -> Image:
	var press = game.folio
	var previous: String = press.last_file
	await _choose(id)
	if DisplayServer.get_name() == "headless":
		_check(
			not press.busy and press.last_file == previous and press.notice != "",
			"headless refusal"
		)
		return null
	for i in 12:
		if not press.busy:
			break
		await process_frame
	await _redraw()
	var saved: String = press.last_file
	_check(not press.busy and saved != previous and FileAccess.file_exists(saved), "write " + id)
	_check(saved.get_base_dir() == press.folder, "route output to the test folder")
	_check(game.hud.hits.has("leaf_folder"), "offer to locate the new print")
	_check(press.get_child_count() == 1, "release the extra plates")
	if (
		saved == previous
		or saved.get_base_dir() != press.folder
		or not FileAccess.file_exists(saved)
	):
		return null
	prints.append(saved)
	var image := Image.load_from_file(saved)
	_check(image != null and not image.is_empty(), "read back PNG")
	return image


func _dark_ink(image: Image, center: Vector2i) -> int:
	var count := 0
	for y in range(center.y - 24, center.y + 24):
		for x in range(center.x - 24, center.x + 24):
			if image.get_pixel(x, y).r < .5:
				count += 1
	return count


func _prints() -> void:
	var before := _snapshot()
	# A loose sheet must be printable only after it is bound.
	game.story.rolls.append_array([5, 1, 2])
	_check(not game.folio.open_print(5), "a loose eastern roll cannot enter the press")
	_check(game.folio.laid() == [Vector2i.ZERO], "ignore rolls on the rack")
	_check(game.story.stitch(1) and game.story.stitch(5), "prepare an L-shaped spread")
	var seam := PackedVector2Array([Vector2(28, 6), Vector2(32, 6)])
	game.chart.strokes.append(seam)
	game.chart.marks.append({"pos": Vector2(60, 3), "name": "E"})
	game.chart.marks.append({"pos": Vector2(60, -32), "name": "loose"})
	# Both the movable pieces and the licensed sites must stay on the desk.
	game.chart.official = true
	var state := _snapshot()
	await _press(5)
	_check(not game.folio.open_print(1), "cannot swap the proof while the press is open")
	var single := await _save("leaf_save")
	if single:
		_check(single.get_size() == Vector2i(2192, 1210), "preserve the full frame at 2x")
		_check(game.folio.last_file.get_file().begins_with("朝风海_"), "name only the chosen sea")
		var proof: Image = game.folio.details.get_texture().get_image()
		single.convert(proof.get_format())
		_check(single.get_data() == proof.get_data(), "export the exact clean proof")
	var joined := await _save("leaf_all")
	if joined and single:
		_check(joined.get_size() == Vector2i(3600, 1920), "crop to the laid fields")
		var gap := joined.get_region(Rect2i(1800, 0, 1800, 960))
		_check(
			not gap.get_used_rect().has_area(), "every pixel of the missing corner is transparent"
		)
		for p in [Vector2i.ZERO, Vector2i(0, 1919), Vector2i(3599, 1919)]:
			_check(joined.get_pixelv(p).a == 1., "opaque paper to the edge at %s" % p)
		var east := Vector2i(1800, 960)
		var rose := Vector2i(1694, 106)
		_check(_dark_ink(single, rose + Folio.FIELD.position) > 150, "single print has a rose")
		_check(_dark_ink(joined, Vector2i(0, 960) + rose) > 150, "keep the home rose")
		_check(_dark_ink(joined, east + rose) == 0, "no second rose on the chosen sheet")
		_check(_dark_ink(joined, rose) == 0, "no second rose on another sheet")
		_check(_dark_ink(joined, east + Vector2i(900, 570)) > 100, "preserve eastern notes")
		_check(
			game.folio.details.get_texture().get_image().get_data() == single.get_data(),
			"joined print leaves the standalone proof intact"
		)
		for x in range(1796, 1804):
			_check(joined.get_pixel(x, 1620).r < .55, "the pen line crosses the seam")
		var file: String = game.folio.last_file
		game.act("leaf_all")
		_check(game.folio.busy, "draw the other sheets one at a time")
		game.act("back")
		await _redraw()
		_check(not game.folio.busy and game.folio.last_file == file, "cancel unfinished impression")
	else:
		await _choose("back")
	_check(game.modal == "atlas" and game.manuscript.selected == 5, "return to the same sheet")
	await _key(KEY_ESCAPE)
	_check(game.modal == "" and _snapshot() == state, "proofs leave the voyage and ink untouched")
	_check(game.folio.get_child_count() == 0, "release all temporary paper")
	game.story.rolls.resize(1)
	game.story.bound.resize(1)
	game.chart.strokes.pop_back()
	game.chart.marks.pop_back()
	game.chart.marks.pop_back()
	game.chart.official = false
	_check(_snapshot() == before, "restore the untouched checkpoint")


func _at_sea() -> void:
	await _choose("begin")
	await _choose("card0")
	var before := _checkpoint_state()
	await _press()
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
	await _press()
	_clean_paper()
	await _key(KEY_RIGHT)
	_check(_checkpoint_state() == before, "a print preview cannot make a fix")
	await _reopen()
	_check(
		_checkpoint_state() == before and game.story.pending and game.tool == 7,
		"restart during preview restores the original sheet and pending fix"
	)
	_check(game.folio.details == null, "the press is transient")


func _file_output() -> void:
	var folder: String = game.folio.folder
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


func _run() -> void:
	# Draw the real 2D proofs and interface without rendering the ocean behind them.
	root.disable_3d = true
	path = "user://folio-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	await _open()
	_file_output()
	await _village()
	await _river()
	await _journal_tools()
	await _notes()
	_cross_sheet_ink()
	_clean_paper()
	await _prints()
	await _at_sea()
	var folder: String = game.folio.folder
	for file in prints:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(folder)
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("folio: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)
