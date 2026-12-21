extends SceneTree
## godot --headless --path . --script res://tests/network_test.gd [-- 128 pairs]
## Exercise both directions using the commands available at the captain's desk.
const Canal = preload("res://game/canal.gd")
const Market = preload("res://game/canal_market.gd")
const Water = preload("res://game/waterways.gd")
const Story = preload("res://game/story.gd")
var rules := Canal.new()
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 15:
			push_error(label)


func _act(s: Dictionary, id: String) -> void:
	var size: int = s.receipts.size()
	var result := rules.dispatch(s, id)
	_check(
		result != "" and s.receipts.size() == size + 1 and s.receipts[-1] == "~" + id,
		"seed %d quay %d receipt for %s" % [s.seed, s.step, id]
	)
	_check(s.coins >= 0 and rules.used(s) <= Market.capacity(s), "cash and hold after " + id)


func _reject(s: Dictionary, id: String) -> void:
	var before := s.duplicate(true)
	_check(rules.dispatch(s, id) == "" and s == before, "atomic rejection of " + id)


func _start(seed_id: int) -> Dictionary:
	var s := Canal.fresh(seed_id)
	_act(s, "network")
	_check(s.step == 0 and s.river.net.path == [0] and s.river.net.lap == 0, "first berth")
	return s


func _resume(s: Dictionary) -> Dictionary:
	var story := Story.new()
	story.river = 3
	story.trading = true
	story.canal = s
	var saved: Dictionary = bytes_to_var(var_to_bytes(story.pack()))
	_check(Story.valid(saved), "receipt book passes story validation")
	var restored := Story.new()
	restored.restore(saved)
	_check(restored.canal == s and restored.trading, "exact trading checkpoint")
	return restored.canal


func _legacy() -> void:
	# Actual v0.9.0 checkpoint. Keep this independent of current opening prices,
	# route initialization and message text so changes that break replay fail here.
	var s := {
		"seed": 0,
		"step": 3,
		"coins": 24,
		"cargo": {"米": 1, "布": 0, "茶": 0, "盐": 0, "木": 0},
		"bought": 0,
		"reputation": 3,
		"flags": {"upper_scale": true},
		"piloted": "",
		"last": "买进米一件，花了2文。",
		"jobs": 0,
		"paid": false,
		"receipts":
		[
			"~open",
			"~deal1",
			"~batch0",
			"~go1",
			"~work_tow",
			"~letter0",
			"~go2",
			"~fulfil0",
			"~go3",
			"~buy0"
		],
		"river":
		{
			"served": [0],
			"worked": [1],
			"story": {"host": "ge"},
			"extra": 0,
			"orders": 1,
			"stops": 3,
			"fees": 0,
			"last_reach": "",
			"leaf": 0,
			"clock": 3,
			"chartered": false,
			"origin": 8,
			"fair": {},
			"market": {"bought": {"0盐": 2, "3米": 1}, "sold": {}, "paid": [0]},
			"visited": [0, 1, 2, 3]
		}
	}
	s = _resume(s)
	var old := s.duplicate(true)
	_act(s, "network")
	for key in ["coins", "step", "cargo", "flags", "reputation"]:
		_check(old[key] == s[key], "keep old " + key)
	for key in ["clock", "visited", "worked", "served", "story", "market"]:
		_check(old.river[key] == s.river[key], "keep old river " + key)
	_check(Market.orders(s) == Market.orders(old), "preserve paid and outstanding bills")
	_reject(s, "network")
	_reject(s, "fulfil0")
	_act(s, "batch1")
	_act(s, "go5")
	_act(s, "fulfil1")
	_act(s, "plan7")
	_act(s, "go10")
	_check(s.step == 70 and Canal.valid(s), "migrated delivery takes direct crossing")

	# An old captain on a return charter keeps the promised premium until exit.
	var owing := Canal.fresh(17)
	_act(owing, "open")
	for leaf in 8:
		_act(owing, "go10")
	var yard := _resume(owing)
	_act(yard, "network")
	_check(yard.river.net.seen == range(8), "legacy yard has seen all eight regions")
	_reject(yard, "pay")
	_act(yard, "turn")
	_check(yard.step == 79 and Canal.valid(yard), "legacy yard can turn upstream")
	_act(owing, "extra4")
	var rates := Market.orders(owing)
	_act(owing, "network")
	_check(owing.step == 40 and Market.orders(owing) == rates, "honour legacy rates")
	_check(owing.river.net.seen == range(8), "return charter preserves earlier visits")
	_act(owing, "plan7")
	_act(owing, "go10")
	_check(owing.river.extra == 0 and Canal.valid(owing), "premium ends at the lock")


func _legacy_charters() -> void:
	# Both captains met the twins and were paid before taking the next lock.
	# One started in v0.8 and switched to freight in the middle of region two.
	for old_book in [false, true]:
		var s := Canal.fresh(91)
		if old_book:
			for entry in [["盐", 1], 1, "tow"]:
				_check(rules.replay(s, entry) != "", "pre-freight receipt")
			for step in range(1, 22):
				for i in rules.current(s).choices.size():
					if rules.choose(s, i) != "":
						break
			_check(s.step == 22, "two regions and two quays before freight")
		_act(s, "open")
		if not old_book:
			_act(s, "go10")
			_act(s, "go10")
		for id in ["go3", "letter0", "go6", "letter0", "charter", "go10"]:
			_act(s, id)
		s = _resume(s)
		_act(s, "network")
		_check(s.river.net.seen == range(4), "all old regions visited through this berth")
		_check(s.river.net.taken == [2], "carry the paid charter to the new book")
		for id in ["plan7", "go10", "go10", "turn", "plan2", "go10"]:
			_act(s, id)
		s = _resume(s)
		_check(s.step == 29 and s.river.story.ink and s.river.story.blue, "still knows the twins")
		_reject(s, "charter")


func _legacy_rig() -> void:
	# The old yard offered six jobs. Lose the spread by reselling locally
	# so this captain needs all six, then spend part of the savings on a rig.
	var s := Canal.fresh(161)
	for step in Canal.LEGS:
		for good in Canal.GOODS:
			if rules.trade(s, good, 1) != "":
				rules.trade(s, good, -1)
		for i in [2, 1, 0]:
			if rules.choose(s, i) != "":
				break
	for job in Canal.WORK.size():
		_check(rules.choose(s, 0) != "", "complete old dock job")
	_check(s.jobs == Canal.WORK.size() and rules.ready(s), "last job pays the exact balance")
	s = _resume(s)
	_act(s, "network")
	_act(s, "rig")
	s = _resume(s)
	var yard := rules.current(s)
	_check(not rules.ready(s) and yard.get("place") == Canal.DOCK, "no seventh dock job")
	_reject(s, "pay")
	_act(s, "turn")
	_check(s.step == 79 and Canal.valid(s), "trade upstream after investing the ship money")


func _routes() -> Array:
	var paths := [[0, 7]]
	for pair in [[1, 2], [3, 4], [5, 6]]:
		for i in 2:
			paths.append([0, pair[i], 7])
			paths.append([0, pair[i], pair[1 - i], 7])
	return paths


func _empty_runs() -> void:
	for path in _routes():
		var s := _start(45)
		var purse: int = s.coins
		for reverse in [false, true]:
			if reverse:
				_act(s, "turn")
				path.reverse()
			for i in path.size():
				var leaf: int = path[i]
				var entry := 9 if reverse else 0
				var net: Dictionary = s.river.net
				_check(
					(
						s.step == leaf * 10 + entry
						and s.river.clock == 0
						and net.reverse == reverse
						and net.path == path.slice(0, i + 1)
						and net.plan == -1
					),
					"correct berth on %s" % [path]
				)
				for at in 10:
					var plan := Canal.Freight.trip(s, at)
					if at == entry:
						_check(plan.is_empty(), "cannot sail in place")
					else:
						var mouth := 0 if reverse else 9
						_check(
							(
								plan.cost == Water.cost(leaf, entry, at)
								and plan.exit == Water.cost(leaf, at, mouth) + 1
							),
							"time to active lock"
						)
				var before := s.duplicate(true)
				var options := Canal.Freight.Routes.options(rules, s)
				_check(s == before and options.size() == 8, "inspect the network for free")
				if options.size() != 8:
					return
				_reject(s, "plan%d" % leaf)
				if i + 1 < path.size():
					_reject(s, "go10")
					_act(s, "plan%d" % path[i + 1])
					_check(net.plan == path[i + 1] and s.step / 10 == leaf, "plan before sailing")
				else:
					_reject(s, "plan3")
				_act(s, "go10")
				if i + 1 < path.size():
					var quote: Dictionary = options[path[i + 1]]
					var bill := Market.orders(s)[0]
					_check(
						(
							quote.open
							and quote.place == Canal.STOPS[s.step][1]
							and quote.outlook == Market.outlook(s)
							and quote.order.contains("%d文" % bill.pay)
						),
						"advertised market on arrival"
					)
			_check(
				(
					s.step == 80
					and s.coins == purse
					and rules.capital(s) == purse
					and s.river.net.seals.is_empty()
				),
				"no profit from crossing empty"
			)
			_reject(s, "pay")
			_reject(s, "rig")
			_reject(s, "extra0")
			s = _resume(s)


func _plans_and_fees() -> void:
	var s := _start(10)
	for id in ["plan", "plan8", "plan-1", "plan01", "network", "turn", "open", "pay", "rig"]:
		_reject(s, id)
	_act(s, "plan1")
	_act(s, "plan3")
	s = _resume(s)
	_act(s, "go10")
	_check(s.step == 30, "last plan wins")
	for id in ["plan0", "plan1", "plan2", "plan5", "plan6"]:
		_reject(s, id)
	_act(s, "plan4")
	_act(s, "go10")
	_reject(s, "plan3")
	_act(s, "plan7")
	_act(s, "go10")
	_act(s, "go10")
	_act(s, "turn")
	for i in 6:
		_act(s, "go7")
		_act(s, "go9")
	_check(s.river.clock == 12, "last bell on the return route")
	_reject(s, "go7")
	_act(s, "plan0")
	var bill := Canal.Freight.trip(s, 10)
	_check(bill.fee == s.coins and bill.fee < bill.late, "late fee capped by cash")
	_act(s, "go10")
	_check(s.step == 9 and s.river.fees == bill.fee and s.coins == 0, "escape even when broke")
	s = _resume(s)
	for key in ["rig", "lap", "plan"]:
		var bad := s.duplicate(true)
		bad.river.net[key] += 1
		_check(not Canal.valid(bad), "reject edits to " + key)
	var forged := s.duplicate(true)
	forged.river.net.seals.append(0)
	_check(not Canal.valid(forged), "seal requires a transaction")

	# A broke captain can salvage stock and sell it without taking a loan.
	_act(s, "go8")
	var catch_index := Canal.GOODS.find(rules.pilot_good(s))
	_act(s, "work_fish")
	_act(s, "sell%d" % catch_index)
	_check(s.coins > 0 and Canal.valid(s), "working cash after an unaffordable late fee")


func _spot() -> void:
	# Same loading dock. A wholesale order and a split load both qualify,
	# but selling the surplus at a saturated stall earns only its base price.
	for seed_id in [0, 14]:
		var s := _start(seed_id)
		for i in 3:
			_act(s, "buy3")
		_reject(s, "buy3")
		_act(s, "go1")
		var bid := Market.market(s)[3]
		var initial: int = s.coins
		_act(s, "sell3")
		_act(s, "sell3")
		var split := s.duplicate(true)
		_act(split, "go2")
		_act(split, "sell3")
		_act(s, "sell3")
		var cleared: int = initial + bid.demand * bid.sell + (3 - bid.demand) * bid.base_sell
		_check(s.coins == cleared, "only sell at premium up to posted demand")
		for book in [s, split]:
			var credit: int = rules.capital(book)
			var earns: bool = book.river.market.sold.size() == 2 or bid.demand == 3
			_act(book, "plan7")
			_act(book, "go10")
			_check(
				(
					book.river.net.seals.has(0) == earns
					and rules.capital(book) == credit + (15 if earns else 0)
				),
				"seal follows real demand"
			)
			_check(
				book.river.orders == 0 and Canal.valid(book), "no orders required for spot sales"
			)


func _deliver(s: Dictionary) -> void:
	for i in 2:
		var order := Market.orders(s)[i]
		for source in order.sources:
			if s.step % 10 != source:
				_act(s, "go%d" % source)
			if Canal.Freight.bundle(s, Market.orders(s)[i]):
				_act(s, "batch%d" % i)
		if s.step % 10 != order.to:
			_act(s, "go%d" % order.to)
		var initial: int = s.coins
		_check(Market.orders(s)[i].available, "arrive by the deadline for " + order.title)
		_act(s, "fulfil%d" % i)
		_check(s.coins == initial + order.pay and rules.used(s) == 0, "payment for " + order.title)
	_check(
		s.river.clock + Water.cost(s.river.leaf, s.step % 10, 10, s.river.net.reverse) <= 12,
		"time left to clear the lock"
	)


func _order_run(seed_id: int, paths: Array) -> int:
	var s := _start(seed_id)
	var visited := []
	var regions := 0
	for lap in 4:
		if lap > 0:
			_act(s, "turn")
		var path: Array = paths[(seed_id + 3 * lap) % paths.size()].duplicate()
		if lap % 2:
			path.reverse()
		for i in path.size():
			var leaf: int = path[i]
			if i + 1 < path.size():
				_act(s, "plan%d" % path[i + 1])
			_deliver(s)
			var capital := rules.capital(s)
			var bonus := 0 if leaf in visited else 15
			if leaf not in visited:
				visited.append(leaf)
			_act(s, "go10")
			regions += 1
			_check(
				s.river.net.seals.size() == visited.size() and rules.capital(s) == capital + bonus,
				"one credit per distinct trading region"
			)
		_check(
			s.step == 80 and not s.river.fees and s.river.orders == 2 * regions,
			"reach the yard with two deliveries per region and no fees"
		)
		if rules.ready(s):
			var surplus := rules.capital(s) - Canal.PRICE
			var silver := mini(3, int(visited.size() >= 4) + surplus / Canal.SILVER)
			_check(
				rules.bonus(s) == 0 and rules.projected_bonus(s) == silver, "quote before purchase"
			)
			_act(s, "pay")
			_check(rules.bonus(s) == silver, "carry projected bonus into ocean chapter")
			_check(s.paid and s.coins == surplus and Canal.valid(s), "replay purchase")
			_reject(s, "pay")
			_reject(s, "turn")
			return regions
	_check(false, "order route cannot finance ship on seed %d" % seed_id)
	return regions


func _guests_and_rig() -> void:
	var s := _start(7)
	_reject(s, "visit")
	_act(s, "board0")
	var preview := Canal.Freight.Routes.options(rules, s)
	_check(
		preview.size() == 8 and preview[1].guest == s.river.net.guest.name,
		"route names its passenger"
	)
	_check(s.river.net.plan == 1 and Market.capacity(s) == 4, "kiln passenger reserves a place")
	_reject(s, "board1")
	_deliver(s)
	_act(s, "go10")
	_act(s, "buy4")
	_act(s, "go3")
	_act(s, "sell4")
	s = _resume(s)
	var purse: int = s.coins
	var trust: int = s.reputation
	_act(s, "visit")
	_check(
		s.coins == purse + 9 and s.reputation == trust + 1 and Market.capacity(s) == 5,
		"wood sale earns trust and the kiln stop frees the seat"
	)
	_reject(s, "visit")
	_reject(s, "board1")
	for id in ["plan7", "go10", "go10"]:
		_act(s, id)
	purse = s.coins
	_act(s, "rig")
	_reject(s, "rig")
	s = _resume(s)
	_check(s.coins == purse - 16 and Market.capacity(s) == 6, "one paid hold upgrade")
	_act(s, "turn")
	_act(s, "board1")
	_check(
		s.river.net.plan == 5 and Market.capacity(s) == 5 and s.river.net.guest.fee == 16,
		"kiln customer refers a return passenger"
	)
	_act(s, "go10")
	_act(s, "go6")
	purse = s.coins
	trust = s.reputation
	_act(s, "visit")
	s = _resume(s)
	_check(
		s.coins == purse and s.reputation == trust + 1 and Market.capacity(s) == 5,
		"guest stays aboard until the village"
	)
	_reject(s, "visit")
	for id in ["plan0", "go10", "go10"]:
		_act(s, id)
	_check(
		s.coins == purse + 16 and s.step == 80 and Market.capacity(s) == 6,
		"deferred fare paid once at destination"
	)
	_reject(s, "rig")
	_act(s, "turn")
	var full := s.duplicate(true)
	for q in Market.market(full):
		for n in q.stock:
			_act(full, "buy%d" % Market.GOODS.find(q.good))
	_check(rules.used(full) == 5, "load all five lots at the starting quay")
	_act(full, "go3")
	_act(full, "buy0")
	_check(rules.used(full) == 6, "can use the extra berth")
	_reject(full, "buy0")
	_check(Canal.valid(full), "six-slot hold replays")
	_act(s, "board1")
	_act(s, "plan7")
	purse = s.coins
	_act(s, "go10")
	_act(s, "go10")
	_check(
		s.coins == purse + 4 and s.river.net.guest.is_empty() and Canal.valid(s),
		"short crossing settles only the direct fare"
	)


# Optional balance sweep. Reuse each departure up to the returning fork.
# No passengers, side jobs or extra purchases, just the recommended suppliers.
func _pairs(seeds: int) -> void:
	var same := []
	var different := []
	for seed_id in seeds:
		for outward in range(1, 7):
			var s := _start(seed_id)
			for at in [outward, 7, -1]:
				if at >= 0:
					_act(s, "plan%d" % at)
				_deliver(s)
				_act(s, "go10")
			_act(s, "turn")
			_deliver(s)
			for inbound in range(1, 7):
				var home := s.duplicate(true)
				_act(home, "plan%d" % inbound)
				_act(home, "go10")
				_act(home, "plan0")
				_deliver(home)
				_act(home, "go10")
				_deliver(home)
				_act(home, "go10")
				var prices: Array = same if outward == inbound else different
				prices.append(rules.capital(home))
				_check(
					home.step == 80 and home.river.orders == 12 and not home.river.fees,
					"round trip completed"
				)
				_check(
					home.river.net.seals.size() == (3 if outward == inbound else 4),
					"no duplicate seal"
				)
	for result in [["same", same], ["different", different]]:
		var values: Array = result[1]
		var short := values.filter(func(amount): return amount < Canal.PRICE)
		print(
			(
				"%s branch: %d trips, %d–%d wen, %d short"
				% [result[0], values.size(), values.min(), values.max(), short.size()]
			)
		)


func _initialize() -> void:
	_legacy()
	_legacy_charters()
	_legacy_rig()
	_empty_runs()
	_plans_and_fees()
	_spot()
	_guests_and_rig()
	var args := OS.get_cmdline_user_args()
	var seeds := maxi(args[0].to_int(), 26) if args else 26
	var totals := []
	if not failures:
		var paths := _routes()
		for seed_id in seeds:
			totals.append(_order_run(seed_id, paths))
			if failures:
				break
		totals.sort()
		var median: int = totals[totals.size() / 2]
		_check(median >= 5 and median <= 7, "typical run needs five to seven regions")
		print(
			(
				"network: %d order runs, %d–%d regions to buy, median %d"
				% [totals.size(), totals[0], totals[-1], median]
			)
		)
	if not failures and "pairs" in args:
		_pairs(seeds)
	print("network: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
