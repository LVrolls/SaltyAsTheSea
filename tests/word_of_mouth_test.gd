extends "res://tests/measure_test.gd"
## The shipwright's directions are portable. No inferred location can follow them.


func _take() -> void:
	await _key(KEY_S)
	await _key(KEY_Q)
	_check(game.shore.asking and game.shore.directions.size() > 0, "ask for local sailings")
	await _choose("take_course0")
	_check(game.modal == "measure" and game.ruler.slips.tab == 0, "open ruler with the slip")
	_check(
		game.ruler.slips.ticket.keys() == ["from", "lengths", "to", "line"],
		"only words, no coordinates"
	)
	_check(not game.ruler.a.is_finite(), "no automatic fix")


func _run() -> void:
	await _open()
	game.story.briefed = true
	game.story.river = 3
	game.chart.marker = game.Chart.RIVER[3]
	game.river_run.open(game)
	preload("res://tests/canal_fixture.gd").finish(game)
	game.chart.route.assign([Vector2(1, 0)])
	game.act("begin")
	await _redraw()
	var before: PackedByteArray
	await _take()
	var destination: String = game.ruler.slips.ticket.to
	await _choose("pilot_origin")
	_check(game.ruler.a == Vector2.ZERO, "the printed home harbour")
	await _choose("length6")
	_check(game.ruler.span == 6., "spoken six-mile notch")
	await _choose("bearing4")
	_check(game.ruler.b.is_equal_approx(Vector2(0, 6)), "zoom out to fit deliberate wrong turn")
	await _choose("rule_relay")
	_check(game.ruler.a.is_equal_approx(Vector2(0, 6)), "step off a second heading")
	await _choose("length2")
	await _choose("bearing6")
	await _choose("rule_label")
	_check(game.hud.focus_text.text == destination, "name offered, never written on its own")
	await _choose("back")
	_check(game.chart.marks.is_empty(), "cancel leaves paper clean")
	_check(game.ruler.slips.ticket.is_empty(), "the slip is a temporary aid")
	game.story.supplied.append("灯塔港")
	var guess := Vector2(1.3, -.7)
	game.chart.marks.append({"name": "灯塔港", "pos": guess})
	before = _snapshot()
	await _take()
	await _choose("pilot_origin")
	_check(game.ruler.a == guess, "honour an inaccurate handwritten port")
	await _key(KEY_ESCAPE)
	_check(before == _snapshot(), "no charge, course edit or save for reading")
	game.chart.marks.append({"name": "灯塔港", "pos": -guess})
	await _take()
	_check(not game.hud.hits.has("pilot_origin"), "never choose between two player guesses")
	await _choose("pilot_marks")
	await _choose("pilot_mark0")
	_check(game.ruler.a == -guess and game.ruler.slips.tab == 0, "choose one, return to directions")
	await _choose("length2")
	await _choose("bearing6")
	var pos: Vector2 = game.ruler.b
	var name: String = game.ruler.slips.ticket.to
	await _choose("rule_label")
	await _choose("mark_ok")
	_check(game.chart.marks[-1] == {"name": name, "pos": pos}, "ink only the chosen estimate")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Word of mouth: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
