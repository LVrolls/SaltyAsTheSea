extends "res://tests/measure_test.gd"
## Inspect the printed layer, then play through a deliberately wrong fix.
const Chart = preload("res://game/chart.gd")
const Atlas = preload("res://game/atlas.gd")
const Folio = preload("res://game/folio.gd")


class Proof:
	extends Chart
	var labels: Array[String] = []
	var seams := 0
	var edges := 0

	func _label(
		_at: Vector2,
		text: String,
		_size: int,
		_tint: Color,
		_width := 200.,
		_halo := false,
		_edge := PAPER
	) -> void:
		labels.append(text.replace(" ", ""))

	func _binding(_a: Vector2, _b: Vector2, _normal: Vector2) -> void:
		seams += 1

	func _deckle(_box: Rect2, _normal: Vector2) -> void:
		edges += 1

	func _draw() -> void:
		labels.clear()
		seams = 0
		edges = 0
		super._draw()


func _junction() -> void:
	var sheet := Proof.new()
	root.add_child(sheet)
	for i in 9:
		_check(sheet.known(Folio.sheet(i)), "independent charts are unrestricted")
	var sewn: Array[int] = [Folio.index(Vector2i.ZERO)]
	sheet.bound = sewn
	sheet.whole_page(Vector2i.RIGHT)
	_check(sheet.page == Vector2i.ZERO, "cannot select a missing sheet")
	sheet.official = true
	for scale in [.25, 1.37, 4.]:
		sheet.focus_on(Atlas.SIZE * .5, scale)
		await _redraw()
		var home := Rect2(Chart.AREA.position, Chart.AREA.size * .5)
		_check(sheet._winds._ruled == [home], "only one quadrant ruled at %s" % scale)
		_check(home.encloses(sheet._winds._rose_box()), "compass stays on the chart")
		_check(sheet.seams == 0 and sheet.edges == 2, "two torn edges, no imaginary joins")
		_check(sheet.page_title() == Chart.SCRAP, "unnamed corner under cursor")
		for id in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
			_check(not sheet.labels.has(Atlas.title(id)), "no unbound title on the paper")
	sheet.focus_on(Vector2(60, 16), Chart.MIN_ZOOM)
	await _redraw()
	_check(sheet._winds._ruled.is_empty() and sheet.seams + sheet.edges == 0, "one blank sheet")
	_check(not sheet._winds._rose_box().has_area(), "unruled paper has no compass")
	_check(sheet.labels.size() == 2 and Chart.SCRAP in sheet.labels, "no coordinates or edition")
	var seam := Vector2(31, 0)
	sheet.focus_on(seam, 1.)
	sheet.whole_page(sheet.page)
	_check(sheet.view_center == seam, "wide view keeps the estimate instead of finding a centre")
	var guess := Vector2(31.023, -.018)
	_check(sheet.snap_waypoint(guess) == guess, "no snap to a grid or a secret harbour")
	sheet.pins.append({"kind": 1, "pos": guess})
	_check(sheet.snap_waypoint(seam) == guess, "still snap to a personal pin")
	sheet.marks.append({"name": "自记", "pos": seam})
	sheet.strokes.append(PackedVector2Array([Vector2(29, 0), seam]))
	sheet.route.append(seam)
	await _redraw()
	_check("自记" in sheet.labels and sheet._ink_cache.size() == 1, "ink over a loose edge")
	var ink := var_to_bytes(Save._capture(sheet, Save.CHART))
	var pos := sheet.pixel(guess)
	sewn.append(Folio.index(Vector2i.RIGHT))
	sheet.queue_redraw()
	await _redraw()
	_check(sheet.page_title() == Atlas.title(Vector2i.RIGHT), "title after stitching")
	_check(sheet.seams == 1 and sheet.edges == 0, "newly sewn edge in the same view")
	_check(sheet._winds._ruled == [Chart.AREA], "ruling restored without a pan")
	_check(sheet.pixel(guess) == pos and "自记" in sheet.labels, "registered annotation")
	_check(ink == var_to_bytes(Save._capture(sheet, Save.CHART)), "preserve all draft ink")
	sheet.queue_free()
	await process_frame


func _cross_on_paper() -> void:
	await _open()
	await _river()
	await _choose("begin")
	await _choose("card0")
	await _key(KEY_TAB)
	game.desk.set_focus(true, false)
	await _key(KEY_0)
	var start := _paper(Vector2(16, 0))
	var end := _paper(Vector2(-15, 0))
	_button(start, true, MOUSE_BUTTON_RIGHT)
	_move(start, end, false)
	_button(end, false, MOUSE_BUTTON_RIGHT)
	await _redraw()
	_check(game.chart.page_title() == Chart.SCRAP, "pan onto a loose sheet")
	_check(not game.desk.boat.visible, "no substitute ship when the estimate leaves the view")
	var pointer := _paper(Vector2(31, 0))
	for i in 6:
		await _click(pointer, MOUSE_BUTTON_WHEEL_UP)
	_check(_paper(Vector2(31, 0)).distance_to(pointer) < .02, "wheel holds an unruled point")
	var a := Vector2(29.25, 0)
	var target := Vector2(31.2, -.25)
	await _choose("tool7")
	await _click(_paper(a))
	await _choose("tool2")
	await _drag(_paper(Vector2(29, 1.4)), _paper(Vector2(32, 1.3)))
	await _choose("tool8")
	await _click(_paper(Vector2(32, 2.2)))
	await _choose("tool0")
	await _click(_paper(target))
	_check(game.can_sail() and game.chart.strokes.size() == 2, "plan and draw across a torn edge")
	var marks := var_to_bytes([game.chart.strokes, game.chart.pins])
	game.act("step")
	game.act("skip")
	_check(game.story.pending and game.chart.marker.distance_to(a) < .001, "no automatic fix")
	_check(game.chart.last_target.distance_to(target) < .001, "cross at the intended point")
	await _reopen()
	await _key(KEY_TAB)
	game.desk.set_focus(true, false)
	await _click(_paper(target))
	_check(
		game.chart.marker.distance_to(target) < .001 and not game.story.pending, "place on scrap"
	)
	_check(game.nav._position.distance_to(target) > 25., "hidden voyage remains independent")
	_check(game.story.bound == [4] and game.story.oceans.is_empty(), "no geography from drawing")
	await _reopen()
	_check(game.chart.page_title() == Chart.SCRAP, "saved view remains unruled")
	_check(
		game.chart.marker.distance_to(target) < .001, "save only the captain's estimate on paper"
	)
	_check(marks == var_to_bytes([game.chart.strokes, game.chart.pins]), "permanent scratch marks")


func _run() -> void:
	await _junction()
	await _cross_on_paper()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("loose water: %d checks, %d failed" % [checks, failures])
	quit(int(failures > 0))
