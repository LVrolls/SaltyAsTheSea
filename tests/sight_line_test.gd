extends "res://tests/sea_flow_test.gd"
## The lookout can carry a name to the ruler, but never either coordinate.
## A second pass deliberately measures from the captain's inaccurate first sketch.


func _world() -> PackedByteArray:
	var nav := Save._capture(g.nav, Save.NAV)
	nav.erase("estimated")
	nav.erase("route")
	return var_to_bytes([Save._capture(g.v, Save.VOYAGE), nav])


func _start() -> void:
	g = Table.instantiate()
	g.hud.free()
	g.hud = DeckHud.new()
	g.save = Save.new(slot)
	if not FileAccess.file_exists(slot):
		g.story.river = 4
		g.story.briefed = true
		g.story.ship = 1
		g.chart.route.append(Vector2(2.5, 0))
	root.add_child(g)
	await _redraw()


func _flow() -> void:
	await _start()
	_key(KEY_SPACE)
	g.nav._rng.seed = 1
	g.v._rng.seed = 1
	await _redraw()
	_key(KEY_3)
	_key(KEY_SPACE)
	await _finish_leg()
	var slips = g.ruler.slips
	_check(g.nav.hint.contains("拾贝滩") and slips.sight_line(g).is_empty(), "estimate first")
	_key(KEY_1)
	var guess := Vector2(2.5, .35)
	_click(g.desk.screen_for(g.chart.pixel(guess)))
	await _redraw()
	_check(g.hud.shows("量尺标注拾贝滩"), "use lookout strip after placing the pawn")
	var before := _snapshot()
	_key(KEY_R)
	await _redraw()
	_check(not g.ruler.a.is_finite(), "ordinary ruler still starts free")
	_button("pilot_sight")
	await _redraw()
	_check(g.ruler.a == g.chart.marker and not g.ruler.b.is_finite(), "only the player's A")
	_key(KEY_ESCAPE)
	await _redraw()
	_check(_snapshot() == before and g.desk.boat.visible, "back from the lookout without writing")
	_key(KEY_TAB)
	await _redraw()
	_check(g.hud.shows("落笔不改航线"), "same shortcut in the drawing box")
	_button("measure_card")
	await _redraw()
	_check(
		g.ruler.a == g.chart.marker and not g.desk.boat.visible, "miniature does not hide needles"
	)
	_key(KEY_ESCAPE)
	await _redraw()
	_check(g.desk.focused and g.desk.boat.visible, "back to the drawing box")
	_key(KEY_TAB)
	g.desk.set_focus(false, false)
	await _redraw()
	_click(_at(3.25))
	await _redraw()
	var planned: Array = g.chart.route.duplicate()
	var sim := _world()
	_button("measure_card")
	await _redraw()
	_check(g.ruler.a.distance_to(guess) < .01 and g.ruler.span == 0., "no distance chosen")
	_check(not g.hud.hits.has("rule_label") and not g.hud.hits.has("rule_place"), "must choose B")
	_button("length1")
	await _redraw()
	_button("bearing2")
	await _redraw()
	var ink: Vector2 = g.ruler.b
	_check(ink.distance_to(guess + Vector2(.5, 0)) < .01, "captain's half-mile east")
	_button("rule_label")
	await _redraw()
	_check(
		g.modal == "mark" and g.hud.focus_text.text == "拾贝滩" and g.chart.marks.is_empty(),
		"editable"
	)
	_button("mark_ok")
	await _redraw()
	_check(
		g.chart.marks.size() == 1 and g.chart.marks[0].pos == ink and _world() == sim, "handwritten"
	)
	_check(slips.sight_line(g).is_empty(), "do not relabel the same spot")
	_check(
		not planned.is_empty() and g.chart.route == planned and g.nav.route == planned,
		"ink preserves the sailing plan"
	)
	_key(KEY_2)
	_key(KEY_SPACE)
	await _finish_leg()
	_check(g.hud.shows("从拾贝滩反推船位"), "recognized name")
	g.queue_free()
	await process_frame
	await _start()
	slips = g.ruler.slips
	_check(g.story.pending and g.hud.shows("从拾贝滩反推船位"), "read back the older drawing")
	var origin: Vector2 = g.chart.marks[0].pos
	_check(origin.distance_to(ink) < .01, "load preserves error")
	g.chart.marks.append({"name": "拾贝滩", "pos": Vector2(4, .4)})
	_check(slips.sight_line(g).is_empty(), "never choose between two notes")
	g.chart.marks.pop_back()
	g.chart.marks[0].pos = Vector2(22, 0)
	_check(slips.sight_line(g).is_empty(), "leave hidden notes alone")
	g.chart.marks[0].pos = origin
	var hint: String = g.nav.hint
	var clue: String = g.nav.sightings[0].clue
	g.nav.sightings[0].clue = "途中见" + clue
	g.nav.hint = "南缓流 · 途中见" + clue
	_check(slips.sight_line(g).is_empty(), "passed shore cannot give a current fix")
	g.nav.sightings[0].clue = clue
	_check(slips.sight_line(g).is_empty(), "no unprinted bearings")
	g.nav.hint = hint
	before = _snapshot()
	sim = _world()
	_button("measure_card")
	await _redraw()
	_check(g.ruler.a == origin and not g.ruler.b.is_finite(), "reverse from own note after load")
	_check(g.hud.shows("B → A 是从船上看去的方位"), "use the reciprocal reading")
	_button("length2")
	await _redraw()
	_button("bearing4")
	await _redraw()
	_check(_snapshot() == before and g.story.pending, "testing a bearing spends nothing")
	_button("rule_place")
	await _redraw()
	_check(
		not g.story.pending and g.chart.marker.is_equal_approx(origin + Vector2.DOWN),
		"keep a bad guess"
	)
	_check(
		_world() == sim and g.chart.marks[0].pos == origin, "no concealed coordinate or correction"
	)
	_undo()
	await _redraw()
	_check(g.story.pending and g.hud.shows("从拾贝滩反推船位"), "undo placement restores shortcut")
	await _finish()
	print("Sight line: %d failures" % failures)
	quit(int(failures > 0))
