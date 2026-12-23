extends "res://tests/sea_flow_test.gd"
## On the first leg a player can close the rule, correct a southerly drift
## and drop a flag half a mile east without waiting for a camera animation.


func _flow() -> void:
	g = Table.instantiate()
	g.save = Save.new(slot)
	g.story.river = 4
	g.story.briefed = true
	g.story.ship = 1
	g.chart.route.append(Vector2(2.5, 0))
	root.add_child(g)
	await _redraw()
	_key(KEY_SPACE)
	g.nav._rng.seed = 1
	g.v._rng.seed = 1
	await _redraw()
	_key(KEY_3)
	_key(KEY_1)
	_key(KEY_SPACE)
	await _finish_leg()
	_key(KEY_1)
	await _redraw()
	var guess := Vector2(2.5, .2)
	var flag := guess + Vector2(.5, 0)
	var ship_point: Vector2 = g.desk.screen_for(g.chart.pixel(guess))
	var flag_point: Vector2 = g.desk.screen_for(g.chart.pixel(flag))
	var frame: Vector2 = g.chart.view_center
	_key(KEY_R)
	g.desk.set_focus(true, false)
	await _redraw()
	_check(g.modal == "measure", "ruler opened")
	_key(KEY_ESCAPE)
	_check(g.modal == "" and not g.desk.focused, "back to table")
	_check(g.desk.screen_for(g.chart.pixel(guess)).distance_to(ship_point) < .5, "no residual lean")
	await process_frame
	_click(ship_point)
	_check(g.chart.marker.distance_to(guess) < .01 and not g.story.pending, "immediate correction")
	_check(g.chart.view_center == frame, "no spurious pan")
	await _redraw()
	_press(Vector2(1477.5, 582.5), true)
	_move(flag_point)
	_press(flag_point, false)
	await _redraw()
	_check(g.chart.pins.size() == 1, "flag on the paper")
	if g.chart.pins:
		_check(g.chart.pins.back().pos.distance_to(flag) < .01, "flag half a mile east")
	_check(g.chart.marker.distance_to(guess) < .01, "flag leaves the pawn still")
	await _finish()
	print("Ruler return: %d failures" % failures)
	quit(int(failures > 0))
