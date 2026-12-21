extends SceneTree
## godot --headless --path . --script res://tests/reverse_waterways_test.gd
const Water = preload("res://game/waterways.gd")
const Upper = preload("res://game/canal_upper.gd")
const Lower = preload("res://game/canal_lower.gd")
const TITLES := Upper.CHAPTERS + Lower.CHAPTERS
const BADGE := {
	"buy": "茶",
	"sell": "布",
	"fair": "配载",
	"tale": true,
	"order": true,
	"visited": false,
	"done": false
}
var sheet := Water.new()
var names: Array[String] = []
var badges := []
var checks := 0
var failures := 0


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 20:
			push_error("Sheet %d: %s" % [sheet.leaf, msg])


func _initialize() -> void:
	for stop in Upper.STOPS + Lower.STOPS:
		names.append(stop[1])
	for i in 10:
		badges.append(BADGE)
	_check(Water.cost(-1, 9, 10, true) == -1, "outside atlas")
	_check(Water.path(0, 9, -1, true).is_empty(), "no stop selected")
	for book in TITLES.size():
		_turn(book)
		_trips(book)
	sheet.free()
	print("Reverse waterways: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _turn(book: int) -> void:
	var step := book * 10
	sheet.chart(names, step, TITLES[book], 10, badges)
	var east := sheet.nodes.duplicate()
	var passage := sheet.route.duplicate()
	_check(sheet._outlet_name() == ("入船坞" if book == 7 else "下游"), "legacy landing")
	sheet.reverse = true
	sheet.chart(names, step + 9, TITLES[book], -1, badges)
	_check(sheet.stop == 9 and sheet.route.is_empty(), "new departure")
	_check(sheet.nodes.slice(0, 10) == east.slice(0, 10), "familiar quay positions")
	_check(sheet.nodes[10].x < sheet.nodes[0].x, "west bank ferry")
	_check(sheet.quay_at(east[10]) == -1, "east bank ferry removed")
	_check(sheet.along(9, 1.) == sheet.nodes[8], "upstream leg")
	_check(sheet.along(0, 1.) == sheet.nodes[10], "last leg")
	_check(sheet._outlet_name() == "上游", "upstream landing")
	_artwork()
	sheet.outlet_label = "回村"
	sheet.itinerary = "白帆  ·  木排  ·  芦灯"
	sheet.chart(names, step + 9, TITLES[book], 10, badges)
	_check(sheet._outlet_name() == "回村", "selected landing")
	_check(sheet.along(9, 1.) == sheet.nodes[10], "selected passage")
	_check(sheet.nodes[0] in sheet.route, "call at west bank before crossing")
	sheet.reverse = false
	sheet.itinerary = ""
	sheet.outlet_label = ""
	sheet.returning = true
	sheet.chart(names, step, TITLES[book], 10, badges)
	_check(sheet._outlet_name() == "入船坞", "legacy return")
	_check(sheet.nodes == east and sheet.route == passage, "downstream plate restored")
	sheet.returning = false


func _artwork() -> void:
	for i in 11:
		var box := sheet._name_box(i)
		_check(sheet.quay_at(sheet.nodes[i]) == i, "tap stop %d" % i)
		_check(sheet.quay_at(box.get_center()) == i, "tap label %d" % i)
		_check(Rect2(32, 70, 1032, 468).encloses(box), "label %d inside border" % i)
		for j in i:
			_check(not box.intersects(sheet._name_box(j)), "separate labels %d %d" % [i, j])
		for stream in sheet._rivers:
			for p in stream:
				if p.distance_to(p.clamp(box.position, box.end)) < 18.:
					_check(false, "channel under label %d" % i)
					break
		if i < 10:
			_check(sheet.quay_at(sheet._post(i) + Vector2(20, -27)) == i, "story %d" % i)
			_check(sheet.quay_at(sheet._envelope(i)) == i, "order %d" % i)
			_check(sheet.quay_at(sheet.nodes[i] + Vector2(18, 44)) == i, "fair %d" % i)


func _trips(book: int) -> void:
	sheet.reverse = true
	sheet.chart(names, book * 10 + 9, TITLES[book], 10, badges)
	for a in 11:
		for b in 11:
			var origin := 0 if a == 10 else a
			var end := 0 if b == 10 else b
			var turns := Water.path(book, origin, end)
			var ticks := Water.cost(book, origin, end)
			if a == 10 and b == 10:
				turns = [10]
			elif a == 10:
				turns.push_front(10)
				ticks += 1
			elif b == 10:
				turns.append(10)
				ticks += 1
			var trip := "%d to %d" % [a, b]
			_check(Water.cost(book, a, b, true) == ticks, "upstream time " + trip)
			_check(Water.path(book, a, b, true) == turns, "upstream path " + trip)
			_check(sheet.cruise(a, b, 0.) == sheet.nodes[a], "departure " + trip)
			_check(sheet.cruise(a, b, 1.) == sheet.nodes[b], "arrival " + trip)
			if a == b:
				continue
			# Match each animated section against its full printed polyline.
			var ink := PackedVector2Array([sheet.nodes[a]])
			var printed := 0
			for edge in sheet._directions:
				var line := sheet._rivers[edge].duplicate()
				if sheet._directions[edge] < 0:
					line.reverse()
				_check(ink[-1] == line[0], "continuous channel " + trip)
				ink.append_array(line.slice(1))
				printed += sheet._reaches[edge][2]
			_check(printed == ticks, "printed ticks " + trip)
			_check(sheet.route == ink, "ink under ship " + trip)
	sheet.reverse = false
	_check(Water.path(book, 9, 10) == [9, 10], "unchanged original crossing")
