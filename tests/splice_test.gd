extends "res://tests/measure_test.gd"
## Move real paper through the table's input path. Give each scroll its
## own signed pilot's receipt so a subsequent cold load also verifies it.
const Folio = preload("res://game/folio.gd")
const Letters = preload("res://game/pilotage.gd")
const ORDER := [0, 8, 2, 6, 3, 1, 5, 7]


func _earn(i: int) -> void:
	var s = game.story
	s.reach(Folio.sheet(i))
	for bearing in Letters.route(i):
		_check(Letters.light(s, i, bearing), "light the chosen beacon")
	_check(Letters.trade(s, i), "trade for the rolled paper")
	_check(i not in s.bound, "trade never lays paper")


func _first() -> void:
	game.story.river = 4
	game.story.ship = 1
	game.chart.marker = Vector2.ZERO
	game.chart.route.assign([GOAL])
	game.chart.strokes.append(PackedVector2Array([Vector2(-33, 6), Vector2(32, 6)]))
	game.chart.marks.append({"pos": Vector2(60, 32), "name": "晚潮"})
	game.chart.pins.append({"pos": Vector2(0, -30), "kind": 0})
	game._refresh()
	var writes: int = game.save.writes
	await _key(KEY_M)
	var desk = game.manuscript
	_check(game.modal == "atlas" and desk.bound == [4], "a single working manuscript")
	_check(desk.sheet_rect(4).size.x > 1000., "first paper fills the table")
	_check(desk.papers.keys() == [4] and desk.rolls.is_empty(), "no imaginary scrolls")
	_check(desk.notes.size() == 1, "do not index notes outside the available paper")
	_check(not game.hud.hits.has("official") and game.hud.hits.has("find"), "sea tools")
	for id in ["unroll_5", "heirloom_page5", "page5", "heirloom_next"]:
		game.act(id)
	for key in [KEY_1, KEY_9, KEY_RIGHT, KEY_LEFT]:
		await _key(key)
	_check(desk.papers.keys() == [4] and desk.loose < 0, "no shortcuts to unknown water")
	await _key(KEY_M)
	_check(game.save.writes == writes and game.folio.get_child_count() == 0, "fold without writing")


func _wrong_edge() -> void:
	var desk = game.manuscript
	var writes: int = game.save.writes
	game.act("scroll0")
	await _redraw()
	_check(desk.loose == 0 and desk.papers.keys() == [4, 0], "chosen new roll comes loose")
	await _drag(desk.loose_at, desk.sheet_rect(8).get_center())
	_check(desk.loose == 0 and game.story.bound == [4], "wrong corner can be retried")
	var a: Vector2 = desk.loose_at
	var b: Vector2 = desk.seam(0)
	_button(a, true)
	_move(a, b)
	_check(desk.ready_to_join and game.story.bound == [4], "alignment alone is not consent")
	desk.cancel()
	_check(desk.loose_at == a, "restore the previous resting place")
	_button(b, false)
	await _redraw()
	_check(game.story.bound == [4], "losing focus drops no ink")
	await _click(Vector2(800, 400), MOUSE_BUTTON_RIGHT)
	_check(game.modal == "" and game.save.writes == writes, "put the loose sheet back unwritten")


func _bind(i: int, click: bool) -> void:
	var desk = game.manuscript
	var before: Array = game.story.bound.duplicate()
	var writes: int = game.save.writes
	var roll: Rect2 = desk.roll_rect(i)
	_check(
		roll.has_area() and game.hud.hit(roll.get_center()) == "unroll_%d" % i, "real roll %s" % i
	)
	if click:
		await _click(roll.get_center())
		_check(desk.loose == i and game.story.bound == before, "break the tie by hand")
		await _click(desk.seam(i))
	else:
		_button(roll.get_center(), true)
		var dest: Vector2 = desk.sheet_rect(i).get_center()
		_move(roll.get_center(), dest)
		_check(desk.ready_to_join and game.story.bound == before, "match edges on the drag")
		_button(dest, false)
		await _redraw()
	before.append(i)
	_check(desk.bound == before and game.story.bound == before, "join %d by hand" % i)
	_check(game.save.writes == writes + 1, "one checkpoint per join")
	_check(game.modal == "atlas" and desk.use_id == -1, "stitching keeps the manuscript open")
	_check(desk.loose < 0 and not desk.roll_rect(i).has_area(), "remove its tie from the rack")
	_check(not game.story.stitch(i), "do not duplicate a bound page")


func _assembly() -> void:
	var plan := var_to_bytes(Save._capture(game.chart, Save.CHART))
	var marker: Vector2 = game.chart.marker
	var desk = game.manuscript
	await _key(KEY_M)
	for i in ORDER:
		await _bind(i, i in [0, 2, 1, 7])
		if failures:
			return
	_check(desk.rolls.is_empty() and desk.notes.size() == 3, "all visible ink is indexed")
	var center: Rect2 = desk.sheet_rect(4)
	for i in ORDER:
		var r: Rect2 = desk.sheet_rect(i)
		_check(r.size.is_equal_approx(center.size), "one scale across the join")
		var delta := Vector2(Folio.sheet(i)) * center.size
		_check(r.position.is_equal_approx(center.position + delta), "navigable fields touch")
	var start: Vector2 = center.get_center()
	await _drag(start, start + Vector2(35, -24))
	_check(game.modal == "atlas", "panning is not a request to switch charts")
	_check(var_to_bytes(Save._capture(game.chart, Save.CHART)) == plan, "reference only")
	await _click(desk.sheet_rect(8).get_center())
	_check(game.modal == "" and game.chart.page == Folio.sheet(8), "use the clicked paper")
	_check(game.chart.marker == marker and game.chart.route == [GOAL], "preserve pawn and route")
	_check(game.folio.get_child_count() == 0, "all temporary paper released")
	await _reopen()
	_check(game.story.bound == [4] + ORDER, "all sewn edges survive restart")
	_check(game.story.rolls == [4] + ORDER, "keep original receipts")
	game.act("scroll8")
	await _redraw()
	_check(game.manuscript.loose == -1 and game.manuscript.selected == 8, "reopen the sewn leaf")
	await _drag(
		game.hud.hits.heirloom_print.get_center(), game.manuscript.sheet_rect(8).get_center()
	)
	_check(
		game.modal == "print" and game.folio.selected == Folio.sheet(8),
		"drag a seal to order a proof"
	)
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)


func _run() -> void:
	path = "user://splice-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	await _open()
	await _first()
	for i in ORDER:
		_earn(i)
	game._checkpoint()
	if not failures:
		await _wrong_edge()
	if not failures:
		await _assembly()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Splice: %d checks, %d failed" % [checks, failures])
	quit(int(failures > 0))
