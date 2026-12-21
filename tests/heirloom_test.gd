extends "res://tests/harbor_test.gd"
## Exercise the paper, the reader and slot isolation through real HUD hits.
const Fold = preload("res://ui/heirloom.gd")
const Fixture = preload("res://tests/canal_fixture.gd")


func _canal(name: String) -> void:
	await _click("new", "create")
	harbor.face.entry.text = name
	await _click("start", "play")
	var g = harbor.game
	g.story.river = 3
	g.story.briefed = true
	g.chart.marker = g.Chart.RIVER[3]
	g.river_run.open(g)
	await _settle("play")
	_check(g.modal == "canal" and g.save_warning == "", "enter the canal with a clean save")
	if g.river_run.page == "network":
		var choice: int = g.river_run.choice
		await _click("heirloom")
		_check(g.river_run.page == "heirloom", "open from the eight reaches")
		await _key(KEY_ESCAPE)
		_check(
			g.river_run.page == "network" and g.river_run.choice == choice,
			"preserve the proposed reach"
		)
		await _key(KEY_ESCAPE)
	_check(g.river_run.page == "landing", "moor at the first stop")


func _button(point: Vector2, button: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = point
	ev.button_index = button
	ev.pressed = true
	root.push_input(ev, true)
	ev.pressed = false
	root.push_input(ev, true)


func _browse() -> void:
	var g = harbor.game
	var r = g.river_run
	var reader = r.heirloom
	_check(g.hud.hit(Fold.TOKEN.get_center()) == "heirloom", "paper itself is clickable")
	_check(g.hud.hit(Fold.TOKEN.end - Vector2(80, 25)) == "heirloom", "caption is clickable")
	g.act("goto2")
	await _settle("play")
	g.chart.strokes.append(PackedVector2Array([Vector2(-32, 1), Vector2(32, 1)]))
	g.chart.marks.append({"pos": Vector2(.4, 1.2), "name": "小船岛"})
	g.chart.marks.append(
		{
			"pos": Vector2(63, 31),
			"name": "远帆",
			"cut": 1,
			"dye": 1,
			"turn": 5,
			"size_id": 1,
			"caption": true
		}
	)
	g.chart.pins.append({"pos": Vector2(-60, -32), "kind": 3})
	g.chart.wake.append(Vector2(21, 0))
	g.chart.landmarks["old"] = Vector2(21, 0)
	g.chart.last_target = Vector2(11, 12)
	g._checkpoint()
	var snapshot := _snapshot()
	var bytes := FileAccess.get_file_as_bytes(g.save._path)
	var route: Dictionary = r.route.duplicate(true)
	await _click("heirloom")
	_check(r.page == "heirloom" and reader.captain == SIGNATURE, "unfold the signed manuscript")
	if failures:
		return
	var page = reader.leaf
	_check(page != g.chart and page != r.sheet and not page.zoomed, "independent ocean camera")
	_check(
		(
			page.marks == g.chart.marks
			and page.pins == g.chart.pins
			and page.strokes == g.chart.strokes
		),
		"show genuine ink, stamps and pins"
	)
	_check(
		(
			page.landmarks.is_empty()
			and page.wake.is_empty()
			and not page.official
			and not page.marker.is_finite()
			and not page.last_target.is_finite()
			and page.route.is_empty()
		),
		"no fixes, printed secrets or transitory course"
	)
	for i in 9:
		await _click("heirloom_page%d" % i)
		_check(page.page == Fold.Folio.sheet(i), "open sea %d" % i)
	await _key(KEY_RIGHT)
	_check(page.page == Vector2i(-1, -1), "wrap past the last sea")
	await _key(KEY_LEFT)
	_check(page.page == Vector2i.ONE, "wrap back")
	await _key(KEY_5)
	_check(
		page.page == Vector2i.ZERO and page.magnification == page.MIN_ZOOM,
		"open the whole central sheet"
	)
	await _click("heirloom_note")
	_check(page.view_center == page.marks[0].pos, "locate a place name")
	await _click("heirloom_note")
	_check(page.view_center == page.marks[1].pos, "locate a stamp")
	await _click("heirloom_note")
	_check(page.view_center == page.pins[0].pos, "locate an ocean piece")
	await _click("heirloom_note")
	_check(page.view_center == Vector2(0, 1), "centre a crossing stroke between both samples")
	await _click("heirloom_prior")
	_check(page.view_center == page.pins[0].pos, "walk back through the captain's own notes")
	await _click("heirloom_home")
	var point := Fold.MAP.get_center() + Vector2(120, 30)
	var local := (point - Fold.SHEET.position) / Fold.SCALE
	var anchor: Vector2 = page.point(local)
	var zoom: float = page.magnification
	_button(point, MOUSE_BUTTON_WHEEL_UP)
	_check(
		page.magnification > zoom and page.point(local).is_equal_approx(anchor),
		"zoom under the pointer"
	)
	g.invert_zoom = true
	_button(point, MOUSE_BUTTON_WHEEL_UP)
	g.invert_zoom = false
	_check(is_equal_approx(page.magnification, zoom), "honour inverted zoom")
	_mouse(point, true)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.relative = Vector2(35, 36)
	motion.position = point + motion.relative
	root.push_input(motion, true)
	_mouse(motion.position, false)
	_check(
		page.point(local + motion.relative / Fold.SCALE).is_equal_approx(anchor),
		"drag the sheet in paper coordinates"
	)
	await _key(KEY_SPACE)
	await _key(KEY_G)
	await _key(KEY_E)
	_check(r.page == "heirloom" and not r.flying, "block canal shortcuts while reading")
	await _key(KEY_F10, "pause")
	await _key(KEY_F10)
	_check(r.page == "heirloom" and reader.leaf == page, "pause preserves the reading copy")
	await _click("back")
	_check(
		r.page == "landing" and r.dest == 2 and r.route == route, "preserve selected destination"
	)
	_check(reader.leaf == null and g.folio.get_child_count() == 0, "release the reading copy")
	_check(
		_snapshot() == snapshot and FileAccess.get_file_as_bytes(g.save._path) == bytes,
		"browsing never writes a save or alters a plan"
	)
	await _key(KEY_M)
	_button(point, MOUSE_BUTTON_RIGHT)
	await _settle("play")
	_check(r.page == "landing" and r.dest == 2, "right click returns to the selected trip")
	await _key(KEY_M)
	await _key(KEY_ESCAPE)
	_check(r.page == "landing" and r.dest == 2, "Escape folds up without cancelling the trip")
	await _key(KEY_E)
	await _key(KEY_M)
	await _key(KEY_ESCAPE)
	_check(
		r.page == "market" and _snapshot() == snapshot,
		"reading at the stall leaves the manifest and stock intact"
	)
	await _key(KEY_E)
	first = snapshot


func _inheritance() -> void:
	var g = harbor.game
	Fixture.finish(g)
	_check(
		not g.story.inland() and g.modal == "" and g.story.canal.paid,
		"buy the ship with river earnings"
	)
	if failures:
		return
	g.chart.route.assign([Vector2(1, 0)])
	for id in ["begin", "retire", "confirm", "home", "canal"]:
		g.act(id)
	await _settle("play")
	_check(
		g.v.runs == 1 and g.v.phase == "port" and g.modal == "canal",
		"return to the river after losing a voyage"
	)
	await _key(KEY_M)
	_check(
		(
			g.river_run.heirloom.leaf.marks == first.marks
			and g.river_run.heirloom.leaf.pins == first.pins
			and g.river_run.heirloom.leaf.strokes == first.ink
		),
		"the sea manuscript survives losing a ship"
	)
	await _start()
	await _click("continue", "play")
	await _key(KEY_M)
	var recovered = harbor.game.river_run.heirloom
	_check(
		(
			recovered.captain == SIGNATURE
			and recovered.leaf.marks == first.marks
			and recovered.leaf.strokes == first.ink
			and recovered.leaf.pins == first.pins
		),
		"cold start returns this captain's ink"
	)
	await _key(KEY_F10, "pause")
	await _click("title", "title")
	await _canal("另一位船长")
	await _key(KEY_M)
	var fresh = harbor.game.river_run.heirloom
	_check(fresh.captain == "另一位船长" and fresh.notes.is_empty(), "another slot has its own paper")
	await _key(KEY_M)
	_check(harbor.game.river_run.page == "landing", "M closes the new chart")


func _run() -> void:
	if DirAccess.make_dir_absolute(folder) != OK:
		quit(1)
		return
	await _start()
	await _canal(SIGNATURE)
	if not failures:
		await _browse()
	if not failures:
		await _inheritance()
	harbor.queue_free()
	await process_frame
	for filename in DirAccess.get_files_at(folder):
		_check(DirAccess.remove_absolute(folder.path_join(filename)) == OK, "remove test file")
	_check(DirAccess.remove_absolute(folder) == OK, "remove isolated directory")
	print("Heirloom: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
