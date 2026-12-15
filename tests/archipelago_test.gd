extends SceneTree
## Headless: godot --headless --path . --script tests/archipelago_test.gd
const Atlas = preload("res://game/atlas.gd")
const Tales = preload("res://game/archipelago.gd")
const Voyage = preload("res://game/voyage.gd")

var _failures := 0
var _v := Voyage.new()
var _places := Atlas.sites()


func _initialize() -> void:
	_geography()
	_v.begin()
	_visits()
	_branches()
	_limits()
	print(
		(
			"archipelago: %d places, %d stories, %d failures"
			% [_places.size(), Tales._ROUTES.size(), _failures]
		)
	)
	quit(1 if _failures else 0)


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		_failures += 1


func _geography() -> void:
	var counts := {}
	var published := {}
	var ports := {}
	var index := {}
	for site in _places:
		var id := Atlas.page(site.at)
		counts[id] = counts.get(id, 0) + 1
		_check(Atlas.inside(site.at), site.name + " outside charts")
		_check(site.type in Voyage.EVENTS, site.name + " invalid event")
		_check(not index.has(site.name), site.name + " duplicate")
		index[site.name] = true
		_check(Atlas.site(site.name) == site, site.name + " lookup")
		if site.type == "port":
			ports[site.name] = site.at
	_check(counts.size() == 9, "nine sheets")
	for id in counts:
		_check(counts[id] >= (90 if id == Vector2i.ZERO else 30), "tenfold coverage")
		for site in Atlas.public_sites(id):
			_check(Atlas.page(site.at) == id, "correct edition")
			published[site.name] = true
	for name in ["漏沙礁", "青螺洲", "铁钟岛", "极夜礁", "银鳐湾", "锈锚礁", "蓝鳍岛", "泪珠礁", "龟背礁", "熔金岛"]:
		_check(index.has(name) and not published.has(name), name + " stays hidden")
	_check(Atlas.page(Vector2(30, 16)) == Vector2i.ONE, "southeast page owns seam")
	_check(Atlas.page(Vector2(-30, -16)) == Vector2i.ZERO, "home owns northwest seam")
	var reached := ["白帆港"]
	var i := 0
	while i < reached.size():
		for name in ports:
			if name not in reached and ports[name].distance_to(ports[reached[i]]) <= 17.5:
				reached.append(name)
		i += 1
	_check(reached.size() == ports.size(), "all ports connected")
	for site in _places:
		var gap := INF
		for pos in ports.values():
			gap = minf(gap, pos.distance_to(site.at))
		_check(gap < 12, site.name + " has nearby provisions")
	print(
		(
			"  %d ports, %d public, %d unmarked"
			% [ports.size(), published.size(), index.size() - published.size()]
		)
	)


func _provision() -> void:
	_v.hull = 3
	_v.food = 4
	_v.loot = 2
	_v.oars = 2
	_v.capacity = 8
	_v.coins = 5


func _visits() -> void:
	var openings := {}
	for site in _places:
		var name: String = site.name
		var before := {}
		var route: Array = Tales._ROUTES.get(Tales._story.get(name, ""), [])
		for stop in route:
			if stop == name:
				break
			before[stop] = 0
		for branch in 2:
			_provision()
			var state := before.duplicate()
			var card := Tales.inspect(name, state, _v)
			_check(card.get("choices", []).size() == 2, name + " missing options")
			if card.is_empty() or card.choices.is_empty():
				continue
			if branch == 0:
				_check(not openings.has(card.body), name + " duplicate opening")
				openings[card.body] = true
			_check(card.enabled[branch], name + " supplied option")
			var outcome := Tales.choose(name, branch, state, _v)
			_check(outcome != "" and not outcome.contains(".0里"), name + " outcome")
			_check(Tales.valid(state) and state.get(name) == branch, name + " saved choice")
			_check(Tales.inspect(name, state, _v).done, name + " recap")
			_check(Tales.choose(name, 1 - branch, state, _v) == "", name + " no double pay")
			_check(_v.free_slots() >= 0 and _v.food > 0 and _v.hull > 0, name + " balances")
			if route.is_empty() or name == route[-1]:
				_check(outcome.contains("\n") == (site.type != "port"), name + " port clue")


func _branches() -> void:
	for story in Tales._ROUTES:
		var route: Array = Tales._ROUTES[story]
		_check(Tales.inspect(route[-1], {}).choices.is_empty(), story + " late start")
		for mask in 1 << route.size():
			var state := {}
			for i in route.size():
				_provision()
				var result := Tales.choose(route[i], (mask >> i) & 1, state, _v)
				_check(result != "", story + " branch")
				state = bytes_to_var(var_to_bytes(state))
				_check(Tales.valid(state), story + " restored")
				var leads := Tales.leads(state)
				if i + 1 < route.size():
					_check(
						leads.size() == 1 and leads[0].contains(route[i + 1]), story + " next step"
					)
				else:
					_check(leads.is_empty(), story + " closed")


func _limits() -> void:
	_check(not Tales.valid({"灯塔港": 1}), "skip ahead")
	_check(not Tales.valid({"拾贝滩": true}), "boolean choice")
	_check(not Tales.valid({"拾贝滩": 2}), "unknown choice")
	_check(not Tales.valid({"旧水闸": 0}), "inland stop")
	_check(Tales.inspect("旧水闸", {}).is_empty(), "ignore inland stop")
	_provision()
	_v.hull = 1
	_v.food = 1
	_v.coins = 0
	_v.loot = 0
	for action in [["沉钟礁", 1], ["灰帽滩", 0], ["北星港", 0], ["盐票关", 0]]:
		_check(Tales.choose(action[0], action[1], {}, _v) == "", "unaffordable " + action[0])
	_check(_v.hull == 1 and _v.food == 1 and _v.coins == 0 and _v.loot == 0, "no failed costs")
	_check(_v.exchange(2), "reserve three slots")
	_v.loot = _v.capacity - _v.reserved()
	_check(Tales.choose("拾贝滩", 0, {}, _v) != "" and _v.free_slots() == 0, "reserve cargo")
	_v.capacity = 100000000
	_v.coins = 100000000
	_v.oars = 100000000
	Tales.choose("白帆港", 0, {}, _v)
	Tales.choose("白帆港", 1, {}, _v)
	Tales.choose("灯塔港", 0, {"拾贝滩": 0}, _v)
	_check(
		_v.coins == _v.capacity and _v.capacity == _v.oars and _v.oars == 100000000, "save limits"
	)
	_v.retire()
	_check(Tales.choose("拾贝滩", 0, {}, _v) == "", "no settlement after sinking")
