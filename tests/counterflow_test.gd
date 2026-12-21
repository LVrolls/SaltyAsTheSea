extends SceneTree
## godot --headless --path . --script res://tests/counterflow_test.gd
## Run the posted supplier routes with the same one-unit transactions as
## the live shop. No fairs, passengers, favours or charter money are needed.
const Market = preload("res://game/canal_market.gd")
const Water = preload("res://game/waterways.gd")
const SEEDS := 128
var checks := 0
var failures := 0
var names := [{}, {}]


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 8:
			push_error(label)


func _start(seed_id: int, leaf: int, lap: int) -> Dictionary:
	var upstream := lap % 2 == 1
	var s := {
		"seed": seed_id,
		"step": leaf * 10 + (9 if upstream else 0),
		"paid": false,
		"coins": 8,
		"reputation": 0,
		"cargo": {"米": 0, "布": 0, "茶": 0, "盐": 0, "木": 0},
		"river":
		{
			"leaf": leaf,
			"clock": 0,
			"extra": 0,
			"net": {"lap": lap, "reverse": upstream, "rig": 0, "guest": {}}
		}
	}
	Market.init(s)
	return s


func _move(s: Dictionary, at: int) -> void:
	var cost := Water.cost(s.river.leaf, s.step % 10, at, s.river.net.reverse)
	s.river.clock += cost
	s.step = s.river.leaf * 10 + at


func _fill(s: Dictionary, bill: Dictionary) -> void:
	for source in bill.sources:
		_move(s, source)
		var items := Market.market(s)
		for i in items.size():
			var q := items[i]
			var need: int = bill.need.get(q.good, 0) - q.count
			for unit in mini(need, q.stock):
				_check(Market.act(s, "buy%d" % i) != "", "funds and room for " + bill.title)
	_move(s, bill.to)


func _run(seed_id: int, leaf: int, lap: int) -> Vector2i:
	var s := _start(seed_id, leaf, lap)
	# Every upstream run can even start from an empty hold and eight wen.
	# The downstream interior reaches use proceeds from the opening orders.
	if not s.river.net.reverse and leaf > 0:
		s.coins = 32
	var purse: int = s.coins
	var orders := Market.orders(s)
	var bid := preload("res://game/river_routes.gd").estimate(s, orders[0])
	for i in 2:
		var bill: Dictionary = orders[i]
		names[lap % 2][bill.title] = true
		_fill(s, bill)
		if i == 0:
			_check(
				(
					bid.time == s.river.clock
					and bid.cost == purse - s.coins
					and bid.profit == s.coins + bill.pay - purse
				),
				"posted cost, margin and duration"
			)
		_check(s.river.clock <= bill.time, "catch " + bill.title)
		_check(Market.orders(s)[i].available, "complete manifest " + bill.title)
		var cash: int = s.coins
		var rep: int = s.reputation
		var action := "fulfil%d" % i
		_check(Market.act(s, action) != "", "accept " + bill.title)
		_check(s.coins == cash + bill.pay and s.reputation == rep + bill.rep, "exact price")
		_check(Market.act(s, action).is_empty(), "no second payment")
		_check(s.cargo.values().max() == 0, "no other income or leftover goods")
	var here: int = s.step % 10
	var exit_cost := Water.cost(leaf, here, 10, s.river.net.reverse)
	if s.river.net.reverse:
		_check(exit_cost == Water.cost(leaf, here, 0) + 1, "leave beyond quay zero")
	var time: int = s.river.clock + exit_cost
	_check(time <= 12, "no night charge")
	return Vector2i(s.coins + s.reputation * 2 - purse, time)


func _routes() -> void:
	for lap in 4:
		var low := 999
		var high := 0
		var longest := 0
		var total := 0
		for leaf in 8:
			var earnings := 0
			for seed_id in SEEDS:
				var run := _run(seed_id, leaf, lap)
				low = mini(low, run.x)
				high = maxi(high, run.x)
				longest = maxi(longest, run.y)
				earnings += run.x
			var mean := earnings / float(SEEDS)
			if lap > 0 or leaf > 0:
				_check(mean >= 38. and mean <= 47., "commercial margin on reach %d" % leaf)
			total += earnings
		print(
			(
				"lap %d: %d–%d wen, average %.1f, latest exit %d"
				% [lap, low, high, total / float(8 * SEEDS), longest]
			)
		)
	_check(names[1].size() == 32, "two different return pairs per reach")
	for title in names[1]:
		_check(not names[0].has(title), "distinct return order " + title)


func _capacity() -> void:
	for rig in [0, 1]:
		for guest in [{}, {"id": 1}]:
			var s := _start(42, 0, 0)
			s.river.net.rig = rig
			s.river.net.guest = guest
			var slots: int = 5 + rig - int(not guest.is_empty())
			_check(Market.capacity(s) == slots, "passenger reserves one place")
			s.cargo["米"] = slots - 1
			_check(Market.act(s, "buy3") != "", "use last open place")
			var before := s.duplicate(true)
			_check(Market.act(s, "buy3") == "" and before == s, "never overfill")
			_check(Market.act(s, "sell3") != "", "sell from a full hold")
	_check(Market.capacity({}) == 5, "legacy hold")


func _preview() -> void:
	for leaf in 8:
		for lap in 4:
			var s := _start(11, leaf, lap)
			var next := _start(11, leaf, lap + 2)
			var initial := s.duplicate(true)
			var tip := Market.outlook(s)
			var preview := Market.outlook(next, leaf, s.river.net.reverse, lap)
			var back := _start(11, leaf, lap + 1)
			_check(Market.outlook(back).get_slice("收", 0) != tip.get_slice("收", 0), "new buyer")
			_check(preview == tip and tip.length() in range(1, 17), "truthful short forecast")
			_check(Market.orders(s)[0].title != Market.orders(next)[0].title, "rotate orders")
			_check(Market.outlook(next) != tip and s == initial, "rotate buyers without mutation")
			for at in 10:
				var board := Market.market(s, at)
				for i in board.size():
					var q := board[i]
					_check(q.buy > q.sell and q.sell > 0, "strict bid / ask spread")
					if q.demand == 3:
						_check(
							tip.contains(q.good) and tip.contains(str(q.sell)), "price and cargo"
						)
						_move(s, at)
						s.cargo[q.good] = 3
						for unit in 3:
							_check(Market.act(s, "sell%d" % i) != "", "fill the advertised bid")
							var fresh := Market.outlook(s, leaf, s.river.net.reverse, lap)
							_check(fresh == Market.outlook(s), "same live demand on route map")
							if unit < 2:
								_check(fresh.contains("%d件" % (2 - unit)), "remaining quota")
						_check(Market.outlook(s).ends_with("已收足"), "do not advertise stale bids")


func _legacy() -> void:
	for leaf in 8:
		for extra in [0, 1, 4]:
			var s := _start(79, leaf, 0)
			s.river.extra = extra
			s.step += 4
			s.river.clock = 5
			var old := s.duplicate(true)
			old.river.erase("net")
			for at in 10:
				_check(Market.market(old, at) == Market.market(s, at), "old rates at enrollment")
			_check(Market.orders(old) == Market.orders(s), "honour current bills and extra pay")


func _initialize() -> void:
	_capacity()
	_preview()
	_legacy()
	_routes()
	print("counterflow: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
