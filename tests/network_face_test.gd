extends SceneTree
## godot --headless --path . --script res://tests/network_face_test.gd
const Face = preload("res://ui/river_network.gd")
const Routes = preload("res://game/river_routes.gd")
const Canal = preload("res://game/canal.gd")
const Token = preload("res://ui/heirloom.gd")


class Bench:
	extends "res://ui/hud.gd"
	var run := {}

	func _draw() -> void:
		hits.clear()
		if run:
			Face.draw(self, run)


var checks := 0
var failures := 0
var h := Bench.new()
var rules := Canal.new()


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _view(s: Dictionary, focus: int, pending := false) -> void:
	var original := s.duplicate(true)
	var offers := Routes.choices(s)
	var here: int = s.river.leaf
	h.hover = "region%d" % focus
	h.run = {
		"state": s,
		"choice": focus,
		"stop": rules.current(s),
		"network": Routes.options(rules, s),
		"can_board": Routes.boarding(s),
		"next_region": s.river.net.plan,
		"route_pending": pending,
	}
	h.queue_redraw()
	await process_frame
	await process_frame
	_check(original == s, "network preview cannot change fares, cargo, quotes or itinerary")
	_check(h.hits.has("set_region") and h.hits.has("back"), "confirm and cancel")
	_check(
		h.hits.has("manifest") == (Routes.boarding(s) or not s.river.net.guest.is_empty()),
		"passenger book"
	)
	for i in Face.BERTHS.size():
		var id := "region%d" % i
		_check(h.hits.has(id) == (i in offers), "only legal river links are selectable")
		if i in offers and h.hits.has(id):
			var at: Vector2 = Face.BERTHS[i]
			for dy in [-64, 0, 43]:
				_check(
					h.hits[id].has_point(at + Vector2(0, dy)),
					"the painting, caption and order are clickable"
				)
			var links := 0
			for channel in Face.CHANNELS:
				if [channel[0], channel[1]] in [[here, i], [i, here]]:
					links += 1
			_check(links == 1, "a unique printed route for each selectable destination")
	for id in h.hits:
		var area: Rect2 = h.hits[id]
		_check(Rect2(0, 128, 1600, 872).encloses(area), "header stays clear")
		_check(not area.intersects(Token.TOKEN), "folded chart stays clear")
		for other in h.hits:
			if id != other:
				_check(not area.intersects(h.hits[other]), "separate targets %s, %s" % [id, other])


func _sail(s: Dictionary, target: int) -> void:
	_check(not rules.dispatch(s, "plan%d" % target).is_empty(), "plan a route")
	_check(not rules.dispatch(s, "go10").is_empty(), "pass the lock")


func _fares(start: Dictionary, end: int) -> void:
	var preview := start.duplicate(true)
	preview.reputation = 1
	_check(Face._auction_terms(preview, 1).contains("差1信义"), "next auction shows the shortfall")
	preview.reputation += 1
	_check(Face._auction_terms(preview, 1) == "同价优先", "next auction can use the second delivery")
	var rows := Routes.options(rules, start)
	for id in 2:
		var s := start.duplicate(true)
		rules.dispatch(s, "board%d" % id)
		var rider: Dictionary = s.river.net.guest
		var at: int = rider.leaf
		var crossing: int = Routes.CROSS[at]
		var quay: String = Canal.STOPS[at * 10 + rider.quay][1]
		_check(rows[at].fare == rider.fee, "honour the advertised fare")
		var direct: String = "%d文" % Routes.Guests.prompt(s).direct
		_check(
			Face._passage(start, at, rows[at]).contains(direct),
			"display direct fare before boarding"
		)
		_check(
			Face._passage(s, end, rows[end]).contains(direct),
			"warn about income before skipping the stop"
		)
		_check(Face._passage(start, at, rows[at]).contains(rider.name), "passenger named")
		_check(
			Face._passage(s, end, rows[end]).contains(quay),
			"tell the player which call would be missed"
		)
		_check(
			Face._passage(s, crossing, rows[crossing]).contains("横渡"), "still possible by crossing"
		)
		await _view(s, at)
		await _view(s, end)
		rules.dispatch(s, "go10")
		_check(
			Face._passage(s, end, rows[end]).contains(quay),
			"warn before leaving the passenger's reach"
		)


func _run() -> void:
	h.size = Vector2(1600, 1000)
	root.add_child(h)
	var start := Canal.fresh(1006)
	rules.dispatch(start, "network")
	for direction in 2:
		var end := Routes.endpoint(start)
		await _view(start, end)
		for reach in range(1, 7):
			var s := start.duplicate(true)
			await _view(s, reach)
			_sail(s, reach)
			var crossing: int = Routes.CROSS[reach]
			await _view(s, crossing, true)
			_sail(s, crossing)
			await _view(s, end, true)
		await _fares(start, end)
		_sail(start, end)
		await _view(start, -1, true)
		if direction == 0:
			rules.dispatch(start, "go10")
			rules.dispatch(start, "turn")
			_check(start.river.net.reverse, "turn for home")
	h.queue_free()
	await process_frame
	print("River network face: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
