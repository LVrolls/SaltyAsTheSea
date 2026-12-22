extends "res://tests/sea_flow_test.gd"
## Recovering a course, picking up overlapping pieces and skipping a passage.
## godot --headless --path . --script res://tests/pickup_test.gd


# The real renderer bypasses card flights in headless mode. Preserve the
# observable start of a deal so an unintended arrival cannot silently pass.
class FlightProbe:
	extends "res://game/card_flight.gd"

	func _show(kind: String, data: Dictionary) -> void:
		if kind != "arrive" or DisplayServer.get_name() != "headless":
			super._show(kind, data)
			return
		mode = kind
		_g.hand.cards[2].visible = false


func _eastbound() -> void:
	g = Table.instantiate()
	g.hud.free()
	g.hud = DeckHud.new()
	g.flight.free()
	g.flight = FlightProbe.new()
	g.save = Save.new(slot)
	g.story.river = 4
	g.story.briefed = true
	g.story.ship = 1
	g.chart.route.append(Vector2(2.5, 0))
	g.v._rng.seed = 12345
	root.add_child(g)
	await _redraw()
	_key(KEY_SPACE)
	g.nav._rng.seed = 1
	await _redraw()
	_check(g.v.turn == 1 and g.hand.visible and g.v.loot == 0, "fresh eastbound hand")


func _recover() -> void:
	var course: Array = g.chart.route.duplicate()
	var marker: Vector2 = g.chart.marker
	_drag(0, 2.5)
	await _redraw()
	_check(
		g.chart.marker.distance_to(Vector2(2.5, 0)) < .01 and g.chart.route.is_empty(),
		"dragging onto the target lifts the plan"
	)
	_check(
		g.hud.shows("尚未开船") and g.v.turn == 1 and g.nav.distance == 0,
		"the helm explains that moving the pawn did not sail"
	)
	_button("restore_course")
	await _redraw()
	_check(
		(
			g.chart.marker == marker
			and g.nav.estimated == marker
			and g.chart.route == course
			and g.nav.route == course
			and not g.story.pending
		),
		"one click restores the pawn, navigator and exact opening course"
	)
	_check(not g.hud.hits.has("restore_course"), "recovery is offered only once")


func _overlap() -> void:
	_press(g.hud.hits["tool8"].get_center(), true)
	_move(_at(2.5))
	_press(_at(2.5), false)
	await _redraw()
	_check(g.chart.pins.size() == 1 and g.chart.pins[0].kind == 0, "drop a flag from the tray")
	_drag(0, 2.5)
	_check(
		g.chart.pins.size() == 1 and g.chart.marker.distance_to(g.chart.pins[0].pos) < .01,
		"ship covers the flag"
	)
	_drag(2.5, 0)
	_check(
		(
			g.chart.marker.length() < .01
			and g.chart.pins.size() == 1
			and g.chart.pins[0].pos.distance_to(Vector2(2.5, 0)) < .01
		),
		"dragging the visible ship leaves the hidden flag in place"
	)
	_drag(2.5, 4)
	_check(
		(
			g.chart.marker.length() < .01
			and g.chart.pins.size() == 1
			and g.chart.pins[0].pos.distance_to(Vector2(4, 0)) < .01
		),
		"the uncovered flag is still movable"
	)


func _cancel_retirement() -> void:
	_click(_at(2.5))
	_key(KEY_3)
	await _redraw()
	_check(g.can_sail() and g.v.loot == 1 and g.hud.shows("放弃航次"), "paid hand with cargo")
	var before := _snapshot()
	_button("retire")
	await _redraw()
	_check(g.modal == "retire" and g.hud.shows("失去 1 份货物"), "confirm the actual cargo loss")
	_button("back")
	await _redraw()
	_check(
		g.modal == "" and g.can_sail() and _snapshot() == before,
		"cancel preserves the cards, cargo, course and remaining action"
	)


func _sell_cargo() -> void:
	for leg in [Vector2(0, 2.5), Vector2(2.5, 5), Vector2(5, 6)]:
		if leg.x > 0:
			_drag(leg.x, leg.y)
		_key(KEY_3)
		_check(g.can_sail(), "play the opportunity before sailing to %s east" % leg.y)
		_key(KEY_SPACE)
		await _finish_leg()
		_check(
			g.flight.mode.is_empty() and g.hand.cards[2].visible and not g.v.cards[2].used,
			"Space seats the new opportunity immediately after each leg"
		)
	_check(g.nav.port == "灯塔港" and g.v.turn == 4, "three eastbound legs reach Lighthouse Port")
	var cargo: int = g.v.loot
	var coins: int = g.v.coins
	_button("dock")
	await _redraw()
	_check(
		cargo > 0 and g.v.phase == "banked" and g.v.loot == 0 and g.v.coins == coins + cargo,
		"unload the entire hold for silver"
	)


func _flow() -> void:
	await _eastbound()
	await _recover()
	await _overlap()
	await _cancel_retirement()
	await _finish()
	await _eastbound()
	await _sell_cargo()
	await _finish()
	print("pickup: %d failures" % failures)
	quit(1 if failures else 0)
