extends SceneTree
## godot --headless --path . --script res://tests/waterways_test.gd
const Water = preload("res://game/waterways.gd")
const Jobs = preload("res://game/canal_jobs.gd")
const Market = preload("res://game/canal_market.gd")
const Canal = preload("res://game/canal.gd")
const ANSWERS := {
	1: "鱼鲞街",
	14: "三声闸",
	21: "栀子埠",
	28: "西边",
	41: "隔河茶楼",
	51: "5 刻",
	64: "倒流汊",
	68: "避潮亭",
}
var checks := 0
var failures := 0
var sheet := Water.new()
var rules := Canal.new()
var places := rules.places(Canal.fresh(49))


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 20:
			push_error(msg)


func _initialize() -> void:
	_check(Water.path(0, 4, -1).is_empty(), "no route to an unset destination")
	var views := []
	for page in 8:
		_network(page)
		_check(not views.has(sheet.nodes), "different geography on leaf %d" % page)
		views.append(sheet.nodes.duplicate())
		_jobs(page)
	_prices()
	_settlement()
	sheet.free()
	print("Waterways: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _network(page: int) -> void:
	var title: String = Canal.CHAPTERS[page]
	var badges := []
	for i in 10:
		badges.append(
			{
				"buy": "茶",
				"sell": "布",
				"fair": "配载",
				"tale": true,
				"order": true,
				"visited": false,
				"done": false
			}
		)
	sheet.chart(places, page * 10, title, -1, badges)
	_check(sheet.nodes.size() == 11 and sheet.stop == 0, "eleven landings")
	_check(sheet.route.is_empty() and sheet.quay_at(Vector2.ZERO) == -1, "no false selection")
	_check(Water.cost(page, 0, 10) in range(5, 8), "half the day to reach the outlet")
	var fares := {}
	for edge in Water.REACHES[page]:
		var a: int = edge[0]
		var b: int = edge[1]
		_check(edge[2] in range(1, 4) and not fares.has(Vector2i(a, b)), "distinct reaches")
		fares[Vector2i(a, b)] = edge[2]
		fares[Vector2i(b, a)] = edge[2]
	for i in 11:
		var box := sheet._name_box(i)
		_check(sheet.quay_at(sheet.nodes[i]) == i, "landing %d on leaf %d" % [i, page])
		_check(sheet.quay_at(box.get_center()) == i, "clickable label")
		if i < 10:
			_check(sheet.quay_at(sheet._post(i) + Vector2(20, -27)) == i, "clickable flag")
			_check(sheet.quay_at(sheet._envelope(i)) == i, "clickable order")
			_check(sheet.quay_at(sheet.nodes[i] + Vector2(18, 44)) == i, "clickable fair")
		_check(Rect2(32, 70, 1032, 468).encloses(box), "label inside the frame")
		for j in i:
			_check(not box.intersects(sheet._name_box(j)), "separate names")
		for stream in sheet._rivers:
			for p in stream:
				if p.distance_to(p.clamp(box.position, box.end)) < 18.:
					_check(false, "label %d covers a channel on leaf %d" % [i, page])
					break
		for j in 11:
			_crossing(page, i, j, fares)


func _crossing(page: int, a: int, b: int, fares: Dictionary) -> void:
	var path := Water.path(page, a, b)
	var cost := Water.cost(page, a, b)
	var where := "leaf %d route %d to %d" % [page, a, b]
	_check(path.front() == a and path.back() == b and path.size() <= 11, where)
	var total := 0
	for k in range(1, path.size()):
		total += fares.get(Vector2i(path[k - 1], path[k]), 999)
	_check(total == cost and cost == Water.cost(page, b, a), "printed fares " + where)
	for k in 11:
		_check(cost <= Water.cost(page, a, k) + Water.cost(page, k, b), "shortest " + where)
	_check(sheet.cruise(a, b, 0.) == sheet.nodes[a], "departure " + where)
	_check(sheet.cruise(a, b, 1.) == sheet.nodes[b], "arrival " + where)
	if a == b:
		return
	for i in 8:
		var p := sheet.cruise(a, b, (i + .5) / 8.)
		_check(_on_ink(p), "no shortcut through land " + where)


func _on_ink(p: Vector2) -> bool:
	for stream in sheet._rivers:
		for i in range(1, stream.size()):
			var pin := Geometry2D.get_closest_point_to_segment(p, stream[i - 1], stream[i])
			if pin.distance_to(p) < .01:
				return true
	return false


func _state(step: int, seed_id := 13) -> Dictionary:
	var s := Canal.fresh(seed_id)
	s.step = step
	rules.dispatch(s, "open")
	sheet.chart(places, step, Canal.CHAPTERS[step / 10], -1, [])
	return s


func _jobs(page: int) -> void:
	for slot in [1, 4, 8]:
		var s := _state(page * 10 + slot)
		var initial := s.duplicate(true)
		var task := Jobs.build(rules, s, sheet)
		_check(not task.is_empty() and task.labels.count(task.answer) == 1, "one solution")
		if ANSWERS.has(s.step):
			_check(task.answer == ANSWERS[s.step], "new chart answer %d" % s.step)
		sheet.chart(places, s.step, sheet.chapter, 10, [])
		_check(
			task == Jobs.build(rules, s, sheet) and s == initial, "preview doesn't change puzzle"
		)
		_check(sheet.along(slot, 1.) == sheet.nodes[10], "selected passage")
		_check(not rules.dispatch(s, "work_" + task.job).is_empty(), "pay the pilot")
		_check(Jobs.build(rules, s, sheet).is_empty(), "paid once")


func _prices() -> void:
	for i in 15:
		var s := _state(18, i)
		var good := Canal.GOODS.find(rules.pilot_good(s))
		var a: int = Market.market(s, 8)[good].sell
		var b: int = Market.market(s, 9)[good].sell
		var expected := "两处一样" if a == b else ("在穿针口卖" if a > b else "到圆桌洲卖")
		_check(Jobs.build(rules, s, sheet).answer == expected, "published bids")
	var s := _state(48)
	s.coins = 999
	for row in Market.market(s):
		var good := Market.GOODS.find(row.good)
		for item in row.stock:
			rules.dispatch(s, "buy%d" % good)
			rules.dispatch(s, "sell%d" % good)
	_check(Jobs.build(rules, s, sheet).answer == "0 件", "empty shops stay empty after salvage")


func _settlement() -> void:
	for extra in [0, 1]:
		for delta in [-1, 0, 69, 70, 139, 140, 210]:
			var s := _state(78)
			s.river.extra = extra
			s.coins = Canal.PRICE - Canal.SALVAGE + delta
			var task := Jobs.build(rules, s, sheet)
			rules.dispatch(s, "work_fish")
			rules.dispatch(s, "go10")
			rules.dispatch(s, "pay")
			_check(task.answer == "%d 枚" % rules.bonus(s), "first run vs extra run, %d" % delta)
