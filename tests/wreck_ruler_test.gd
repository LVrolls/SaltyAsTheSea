extends "res://tests/measure_test.gd"
## Work from the letter, including a blank sheet and a pair of wrong names.


func _letter(i: int) -> void:
	await _key(KEY_W)
	await _choose("wreck_%d" % i)
	await _key(KEY_R)
	_check(game.modal == "measure" and game.ruler.slips.ticket.get("wreck") == i, "pinned letter")
	_check(not game.ruler.a.is_finite() and not game.ruler.b.is_finite(), "no supplied bearings")
	game.desk.set_focus(true, false)
	await _redraw()


func _blank() -> void:
	var before := _snapshot()
	await _letter(1)
	_check(
		not game.hud.hits.has("pilot_origin") and not game.hud.hits.has("pilot_other"),
		"no inferred landmarks"
	)
	await _choose("pilot_home")
	for i in [1, 2]:
		await _choose("length6")
		await _choose("bearing2")
		await _choose("pilot_try")
		_check(game.ruler.dividers.back().is_equal_approx(Vector2(3 * i, 0)), "step east by hand")
		_check(
			not game.hud.hits.has("pilot_try") and not game.ruler.b.is_finite(), "no automatic B"
		)
	await _click(_paper(Vector2(4.55, 1.96)))
	_span(Vector2(6, 0), Vector2(4.55, 1.96))
	await _choose("pilot_pick")
	await _click(_paper(Vector2(4.46, -2.03)))
	_span(Vector2(6, 0), Vector2(4.46, -2.03))
	await _choose("pilot_wipe")
	_check(game.ruler.dividers.is_empty() and not game.ruler.a.is_finite(), "clear the overlay")
	await _choose("pilot_home")
	await _choose("pilot_try")
	await _click(_paper(Vector2(6, 0)))
	await _choose("pilot_try")
	_check(game.ruler.rings_apart() and not game.hud.hits.has("pilot_pick"), "disjoint circles")
	await _key(KEY_ESCAPE)
	_check(_snapshot() == before, "trial circles, either crossing and erasure leave no trace")


func _notes() -> void:
	var one := Vector2(3.2, .6)
	var two := Vector2(5.8, -.25)
	game.chart.marks.append({"name": "拾贝滩", "pos": one})
	game.chart.marks.append({"name": "灯塔港", "pos": two})
	var before := _snapshot()
	await _letter(1)
	await _choose("pilot_origin")
	await _choose("pilot_try")
	await _choose("pilot_other")
	await _choose("pilot_try")
	_check(game.ruler.dividers == [one, two], "use the captain's own positions")
	await _click(_paper(Vector2(4.1, -.8)))
	_check(_snapshot() == before, "no ink, travel or checkpoint before editing")
	var chart := Save._capture(game.chart, Save.CHART).duplicate(true)
	await _choose("rule_label")
	_check(
		game.hud.focus_text.text == "白鲸号" and game.ruler.dividers.is_empty(),
		"offer name, lift tracing"
	)
	await _choose("back")
	_check(Save._capture(game.chart, Save.CHART) == chart, "no mark or stamp on cancel")
	game.chart.marks.append({"name": "拾贝滩", "pos": two})
	await _letter(1)
	_check(not game.hud.hits.has("pilot_origin"), "two identical names require a decision")
	await _choose("pilot_marks")
	await _choose("pilot_mark2")
	_check(game.ruler.a == one and game.ruler.slips.tab == 0, "return to the pinned slip")
	await _key(KEY_R)


func _run() -> void:
	await _open()
	game.story.briefed = true
	game.story.river = 3
	game.chart.marker = game.Chart.RIVER[3]
	game.river_run.open(game)
	preload("res://tests/canal_fixture.gd").finish(game)
	await _redraw()
	await _blank()
	await _notes()
	await _letter(0)
	await _choose("pilot_origin")
	await _choose("length4")
	await _choose("bearing2")
	await _choose("rule_relay")
	await _choose("length3")
	await _choose("bearing0")
	_span(Vector2(2, 0), Vector2(2, -1.5))
	await _choose("rule_label")
	await _choose("mark_ok")
	_check(game.chart.marks.back().name == "报晓号", "only the confirmed label gets ink")
	await _letter(4)
	_check(game.ruler.notch(5) == 5. and game.ruler.notch(6) == 7., "long notches on distant clues")
	await _key(KEY_R)
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Wreck ruler: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
