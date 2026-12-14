extends SceneTree

const Nav := preload("res://game/navigation.gd")
var _failures := 0


func _initialize() -> void:
	_trade_lane()
	_waypoints()
	_measurements()
	_hex_crossings()
	print("navigation: %d failures" % _failures)
	quit(1 if _failures else 0)


func _check(result: bool, label: String) -> void:
	if not result:
		push_error(label)
		_failures += 1


func _trade_lane() -> void:
	var nav := Nav.new()
	var plan: Array[Vector2] = [Vector2(6, 0)]
	for seed_value in range(40):
		nav.begin(plan, seed_value)
		_check(nav.port.is_empty() and nav.sightings.is_empty(), "no docking at departure")
		_check(nav.distance == 0.0 and nav.estimated == Vector2.ZERO, "navigation reset")
		for turn in range(1, 7):
			var event := nav.step()
			_check(nav.estimated == Vector2(turn, 0), "undisturbed marker follows chart")
			_check(nav.hint.length() <= 28, "short lookout message")
			if turn == 2:
				_check(event.name == "拾贝滩", "first landfall")
			if turn == 5:
				_check(nav.sightings.size() == 1, "lighthouse visible only when close")
				_check(nav.sightings[0].pos != Vector2(6, 0), "sighting uses dead reckoning")
			if turn == 6:
				_check(nav.port == "灯塔港" and event.type == "port", "safe trade lane")
				_check(nav.distance == 6.0 and nav.route.is_empty(), "end of route")
			else:
				_check(nav.port == "" and event.type != "port", "no premature docking")
	_check(plan.size() == 1, "the plan itself was not consumed")
	var traced: Array[Vector2] = []
	for mark in range(1, 49):
		traced.append(Vector2(mark / 8.0, 0))
	nav.begin(traced, 48)
	for turn in range(6):
		nav.step()
	_check(nav.port == "灯塔港" and nav.estimated == Vector2(6, 0), "freehand and precise routes agree")


func _waypoints() -> void:
	var nav := Nav.new()
	var a := Vector2(0.25, 0.0)
	var b := Vector2(0.25, 0.25)
	nav.begin([Vector2.ZERO, a, a, b, Vector2(2, 0.25)], 77)
	nav.step()
	_check(nav.estimated == Vector2(0.75, 0.25), "short legs consume one combined move")
	_check(nav.route.size() == 1, "repeated and completed points removed")
	nav.route = [Vector2(1, 0.25)]
	nav.step()
	_check(nav.route.is_empty() and nav.distance == 1.25, "short last leg stops at target")
	nav.step()
	_check(nav.distance == 1.25, "empty route does nothing")
	nav.route.append(Vector2.ZERO)
	_check(nav.step().type == "port" and nav.port == "白帆港", "manual return")


func _measurements() -> void:
	var nav := Nav.new()
	nav.begin([Vector2(0, -4)], 15)
	for turn in range(3):
		nav.step()
	var offset := nav.estimated - nav._position
	_check(offset.length() > 0.2 and nav.sightings.is_empty(), "offshore drift")
	nav.weather_clear = false
	nav.survey(true)
	_check(nav.estimated == Vector2(0, -3), "no fix in offshore storm")
	nav.weather_clear = true
	nav.survey(true)
	_check(nav.estimated.x == 0 and absf(nav.estimated.y - nav._position.y) <= 0.0626, "latitude only")
	_check(nav.route == [Vector2(0, -4)], "survey keeps destination")
	nav.begin([Vector2(6, 0)], 20)
	nav.step()
	nav.step()
	nav.weather_clear = true
	nav.survey(false)
	_check(nav.estimated.y != 0 and nav.estimated.x == 2, "coastal fix moves marker")
	nav.step()
	_check(absf(nav.estimated.y) < 0.25, "next heading steers back to plan")
	nav.begin([Vector2(6, 0)], 20)
	for turn in range(5):
		nav.step()
	nav.weather_clear = false
	nav.survey(true)
	_check(nav.estimated.x != 5 and nav.estimated.y == 0, "cloudy coastal fix measures longitude only")


func _hex_crossings() -> void:
	_check(Nav._hex_at(Vector2(0.5, 0.866)) == Vector2i(0, 1), "positive odd row")
	_check(Nav._hex_at(Vector2(0.5, -0.866)) == Vector2i(1, -1), "negative odd row")
	var nav := Nav.new()
	nav.begin([], 106)
	nav._position = Vector2(0.41, 0.29)
	var expected := RandomNumberGenerator.new()
	expected.seed = 106
	expected.randf()
	expected.randf()
	# The segment clips a very narrow wedge of (0,1) before entering (1,0).
	nav._cross(Vector2(0.19, 0), {"type": "calm"})
	_check(nav._cell == Vector2i(1, 0) and nav._rng.state == expected.state, "one roll per entered cell")
