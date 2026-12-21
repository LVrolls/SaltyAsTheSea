extends SceneTree
## godot --headless --path . --script res://tests/freight_test.gd [-- 128]
## End-to-end river runs. Use only posted commissions, fares and prices.
## All changes to playable saves here go through the same commands as the UI.
const Canal = preload("res://game/canal.gd")
const Market = preload("res://game/canal_market.gd")
const Map = preload("res://game/waterways.gd")
const Story = preload("res://game/story.gd")
var rules := Canal.new()
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(label)


func _play(s: Dictionary, id: String) -> void:
	var n: int = s.receipts.size()
	var result: String = rules.dispatch(s, id)
	_check(
		not result.is_empty() and s.receipts.size() == n + 1,
		"seed %d step %d receipt for %s" % [s.seed, s.step, id]
	)
	_check(s.coins >= 0 and rules.used(s) <= Canal.CAPACITY, "cash and hold after " + id)


func _reject(s: Dictionary, id: String) -> void:
	var before := s.duplicate(true)
	_check(rules.dispatch(s, id) == "" and s == before, "reject without side effects: " + id)


func _start(seed_id: int) -> Dictionary:
	var s := Canal.fresh(seed_id)
	_play(s, "open")
	_check(
		s.step == 0 and s.river.leaf == 0 and s.river.clock == 0 and s.river.extra == 0,
		"opening sheet"
	)
	return s


func _resume(s: Dictionary) -> Dictionary:
	var story := Story.new()
	story.river = 3
	story.trading = true
	story.canal = s
	var saved: Dictionary = bytes_to_var(var_to_bytes(story.pack()))
	_check(Story.valid(saved), "story accepts the receipt book")
	var loaded := Story.new()
	loaded.restore(saved)
	_check(loaded.trading and loaded.canal == s, "resume a trading captain")
	return loaded.canal


func _sail(s: Dictionary, to: int) -> void:
	var leaf: int = s.river.leaf
	var arrival: int = s.river.clock + Map.cost(leaf, s.step % 10, to)
	var coins: int = s.coins
	var extra: int = s.river.extra
	_play(s, "go%d" % to)
	if to < 10:
		_check(s.step == 10 * leaf + to and s.river.clock == arrival, "charted sailing time")
		return
	var fee := mini(coins, 4 * maxi(0, arrival - 12))
	_check(s.coins == coins - fee, "outlet charges only late bells, limited to cash on hand")
	if extra or leaf == 7:
		_check(s.step == Canal.LEGS, "return to the shipyard")
	else:
		_check(
			s.step == 10 * (leaf + 1) and s.river.leaf == leaf + 1 and s.river.clock == 0,
			"next sheet starts at its first quay"
		)


func _legacy() -> void:
	# A checkpoint from v0.8. Keep it independent of future changes to fresh().
	var s := {
		"seed": 91,
		"step": 1,
		"coins": 7,
		"cargo": {"米": 0, "布": 0, "茶": 0, "盐": 1, "木": 0},
		"bought": 0,
		"reputation": 1,
		"flags": {"upper_scale": true},
		"piloted": "tow",
		"last": "替人带缆，得了2文纤钱。",
		"jobs": 0,
		"paid": false,
		"receipts": [["盐", 1], 1, "tow"],
	}
	s = _resume(s)
	var before := s.duplicate(true)
	_play(s, "open")
	for key in ["step", "coins", "cargo", "reputation", "flags"]:
		_check(s[key] == before[key], "migration keeps " + key)
	_check(s.receipts.slice(0, before.receipts.size()) == before.receipts, "old receipts retained")
	_check(s.river.leaf == 0 and s.river.clock == 0, "new clock starts at the old quay")
	_reject(s, "open")
	_reject(s, "work_tow")
	_play(s, "deal2")
	_play(s, "letter0")
	_reject(s, "letter0")
	_sail(s, 0)
	_reject(s, "deal1")
	_play(s, "fair_open")
	_reject(s, "fair_open")
	_check(Canal.valid(s), "mixed receipt book replays")
	s = _resume(s)
	_sail(s, 1)
	_reject(s, "work_tow")
	_reject(s, "deal2")
	_reject(s, "letter0")
	var copy := s.duplicate(true)
	_check(
		(
			rules.replay(s, 0) == ""
			and rules.replay(s, ["盐", 1]) == ""
			and rules.choose(s, 0) == ""
			and rules.trade(s, "盐", -1) == ""
			and s == copy
		),
		"legacy calls cannot bypass the new rules"
	)


func _legacy_yard() -> void:
	var s := Canal.fresh(0)
	for step in Canal.LEGS:
		for i in rules.current(s).choices.size():
			if rules.choose(s, i) != "":
				break
		if step == 46:
			var mid := s.duplicate(true)
			_play(mid, "open")
			_check(mid.river.leaf == 4 and mid.step == 47, "keep a lower river berth")
			_sail(mid, 6)
			_reject(mid, "deal0")
			_check(Canal.valid(mid), "late migration replays")
	_check(s.step == 80 and not rules.ready(s), "unpaid legacy captain")
	var owing := _resume(s)
	_play(owing, "open")
	_reject(owing, "pay")
	_play(owing, "extra7")
	_sail(owing, 10)
	_check(Canal.valid(owing), "unfinished legacy captain can earn the balance")
	for i in Canal.WORK.size() + 1:
		if rules.done(s):
			break
		_check(rules.choose(s, 0) != "", "legacy dockside work")
	_check(rules.done(s) and Canal.valid(s), "old paid deed remains valid")
	_reject(s, "open")


func _deadlines() -> void:
	# Same two bags, same destination. One detour reaches the very last
	# bell and the other arrives one bell late.
	var s := _start(31)
	for id in [
		"",
		"open",
		"go0",
		"go11",
		"go-1",
		"go1x",
		"buy5",
		"sell0",
		"deal3",
		"fulfil0",
		"extra0",
		"pay"
	]:
		_reject(s, id)
	_play(s, "deal0")
	_check(s.step == 0 and s.cargo["盐"] == 2, "a local bargain does not sail")
	_reject(s, "deal2")
	_sail(s, 1)
	_check(rules.pilot(s, "tow") == "", "no legacy pilot receipts after migration")
	_play(s, "work_tow")
	_reject(s, "work_tow")
	s = _resume(s)
	var late := s.duplicate(true)
	var revisit := s.duplicate(true)
	_sail(revisit, 0)
	_sail(revisit, 1)
	_reject(revisit, "work_tow")
	_sail(s, 3)
	_sail(s, 2)
	var order: Dictionary = Market.orders(s)[0]
	_check(s.river.clock == order.time and order.available, "last bell is inclusive")
	var cash: int = s.coins
	_play(s, "fulfil0")
	_check(s.coins == cash + order.pay and s.cargo["盐"] == 0, "settle the whole manifest")
	_reject(s, "fulfil0")
	_check(Market.orders(_resume(s))[0].done, "paid order survives reloading")
	_sail(late, 0)
	_reject(late, "deal0")
	_sail(late, 2)
	_check(late.river.clock == order.time + 1 and Market.orders(late)[0].late, "missed by one")
	_reject(late, "fulfil0")
	_check(late.cargo["盐"] == 2, "expired order leaves cargo aboard")
	# Hold plenty of cash and deliberately leave one bell late.
	var night := s.duplicate(true)
	for target in [1, 2, 1, 2, 1, 2]:
		_sail(night, target)
	_sail(night, 10)
	_check(night.river.fees == 4 and Canal.valid(night), "single late bell is debited once")
	for key in ["clock", "leaf", "extra"]:
		var bad := s.duplicate(true)
		bad.river[key] += 1
		_check(not Canal.valid(bad), "cannot edit " + key)
	for entry in [s.receipts.back(), 0, ["米", 1], "tow", "pay", {}, null]:
		var forged := s.duplicate(true)
		forged.receipts.append(entry)
		_check(not Canal.valid(forged), "reject unearned or malformed receipt")
	var unearned := s.duplicate(true)
	unearned.receipts.pop_back()
	_check(not Canal.valid(unearned), "payment requires its receipt")


func _batches() -> void:
	var s := _start(71)
	_play(s, "buy3")
	_play(s, "batch0")
	_check(s.coins == 4 and s.cargo["盐"] == 2, "load only the missing bag")
	_reject(s, "batch0")
	_sail(s, 3)
	_reject(s, "batch1")
	_sail(s, 2)
	_play(s, "fulfil0")
	_reject(s, "batch0")
	_sail(s, 3)
	var single := s.duplicate(true)
	for id in ["buy0", "buy0", "buy1"]:
		_play(single, id)
	_play(s, "batch1")
	_check(
		(
			s.coins == single.coins
			and s.cargo == single.cargo
			and s.river.market == single.river.market
		),
		"a batch uses the same prices and stock as individual purchases"
	)
	s = _resume(s)
	_sail(s, 5)
	_play(s, "fulfil1")
	_check(Canal.valid(s), "mixed batch, sale and order receipts replay")


func _deliver(s: Dictionary, i: int, batch := false) -> void:
	var order: Dictionary = Market.orders(s)[i]
	for source in order.sources:
		if source != s.step % 10:
			_sail(s, source)
		for row in Market.market(s):
			var missing: int = order.need.get(row.good, 0) - row.count
			if missing <= 0 or not row.stock:
				continue
			if batch:
				_play(s, "batch%d" % i)
				break
			for unit in mini(missing, row.stock):
				_play(s, "buy%d" % Canal.GOODS.find(row.good))
	if s.step % 10 != order.to:
		_sail(s, order.to)
	_check(Market.orders(s)[i].available, "can fill " + order.title)
	var prior: int = s.coins
	_play(s, "fulfil%d" % i)
	_check(s.coins == prior + order.pay and rules.used(s) == 0, "posted payment " + order.title)


func _pay(s: Dictionary) -> void:
	var surplus := rules.capital(s) - Canal.PRICE
	var award := mini(3, int(s.river.extra == 0) + surplus / Canal.SILVER)
	_check(rules.ready(s) and rules.bonus(s) == 0, "ship requires a signature")
	_reject(s, "extra0")
	_play(s, "pay")
	_check(s.coins == surplus and rules.done(s) and rules.used(s) == 0, "settled in full")
	_check(rules.bonus(s) == award, "timely and surplus bonuses")
	_reject(s, "pay")
	_reject(s, "extra1")
	_check(Canal.valid(s), "paid book replays")


func _return_trip() -> void:
	# Reach the twelfth bell by sailing back and forth. The lock cannot
	# strand the crew even when they cannot afford the night charge.
	var s := _start(19)
	var regular := Market.orders(s)[0]
	for i in 12:
		_sail(s, 1 - i % 2)
	_check(s.river.clock == 12, "last bell at the starting quay")
	_reject(s, "go1")
	for leaf in 8:
		_sail(s, 10)
	_check(s.step == Canal.LEGS and s.coins == 0 and not rules.ready(s), "broke at the yard")
	for id in ["go1", "go10", "buy0", "pay", "extra8", "extra-1", "open"]:
		_reject(s, id)
	s = _resume(s)
	for leaf in 8:
		var day := s.duplicate(true)
		_play(day, "extra%d" % leaf)
		_check(day.step == leaf * 10 and day.river.extra == 1, "choose any return sheet")
		_sail(day, 10)
		_check(not rules.ready(day) and Canal.valid(day), "no free ship by returning empty")
	for day in 8:
		if rules.ready(s):
			break
		_play(s, "extra0")
		_reject(s, "extra0")
		_check(Market.orders(s)[0].pay == regular.pay + 20, "return premium")
		# Sell consigned working stock and take a single local fare if
		# needed. Subsequent trips have their own operating capital.
		for row in Market.market(s):
			for unit in row.count:
				_play(s, "sell%d" % Canal.GOODS.find(row.good))
		if day == 0:
			_play(s, "deal2")
		else:
			_reject(s, "deal2")
		_deliver(s, 0)
		_deliver(s, 1)
		_sail(s, 10)
		s = _resume(s)
	_check(rules.ready(s), "an insolvent captain can recover by actually trading")
	if rules.ready(s):
		_pay(s)


func _orders(seed_id: int, batch := false) -> int:
	var s := _start(seed_id)
	for leaf in 8:
		_deliver(s, 0, batch)
		_deliver(s, 1, batch)
		_check(
			s.river.clock + Map.cost(leaf, s.step % 10, 10) <= 12,
			"room to leave after both orders on sheet %d" % leaf
		)
		var before := s.duplicate(true)
		var paper := Canal.Freight.forecast(s)
		_check(
			s == before and paper.is_empty() == (leaf == 7), "read the next order without trading"
		)
		_sail(s, 10)
		if leaf < 7:
			var first := Market.orders(s)[0]
			_check(paper.contains("给 %d 文" % first.pay), "promise matches downstream rate")
			for good in first.need:
				_check(paper.contains("%s%d" % [good, first.need[good]]), "promised cargo")
		if leaf == 3:
			s = _resume(s)
	var capital := rules.capital(s)
	_check(s.river.orders == 16 and rules.ready(s), "order route can purchase at seed %d" % seed_id)
	if rules.ready(s):
		_pay(s)
	return capital


# Compare to a mechanical player who ignores the order book. Always
# advance one quay at a time and turn for the lock before nightfall.
func _routine(seed_id: int, specials: bool) -> int:
	var s := _start(seed_id)
	for leaf in 8:
		for landing in 10:
			if landing != 0:
				var time: int = s.river.clock + Map.cost(leaf, landing - 1, landing)
				if time + Map.cost(leaf, landing, 10) > 12:
					break
				_sail(s, landing)
			for row in Market.market(s):
				var i := Canal.GOODS.find(row.good)
				for unit in row.count:
					var quote := Market.market(s)[i]
					if not (quote.high if specials else quote.sell >= 5):
						break
					_play(s, "sell%d" % i)
			for row in Market.market(s):
				if not (row.low if specials else row.buy <= 3):
					continue
				for unit in row.stock:
					if rules.used(s) == Canal.CAPACITY or s.coins < row.buy:
						break
					_play(s, "buy%d" % Canal.GOODS.find(row.good))
		_sail(s, 10)
	_check(Canal.valid(s), "spot trades survive a checkpoint")
	return rules.capital(s)


# A player who ignores every order can still make the purchase. Compare
# present posted spreads only. Respect the buyer's high-price quota and
# reserve enough time to get through the lock before taking the next job.
func _basket(s: Dictionary, here: Array, to: int) -> Dictionary:
	var there := Market.market(s, to)
	var margins := []
	for i in here.size():
		var buy: Dictionary = here[i]
		var bid: Dictionary = there[i]
		if not buy.can_buy:
			continue
		for n in buy.stock:
			var price: int = bid.sell if n < bid.demand else bid.base_sell
			if price > buy.buy:
				margins.append({"item": i, "gain": price - buy.buy, "cost": buy.buy})
	margins.sort_custom(func(a, b): return a.gain > b.gain)
	var cash: int = s.coins
	var profit := 0
	var items := []
	for x in margins:
		if cash >= x.cost and items.size() < Canal.CAPACITY:
			cash -= x.cost
			profit += x.gain
			items.append(x.item)
	return {"to": to, "profit": profit, "items": items}


func _spread(seed_id: int) -> int:
	var s := _start(seed_id)
	for leaf in 8:
		for leg in 9:
			var best := {"profit": 0, "time": 1}
			var here := Market.market(s)
			for to in 10:
				var route := Canal.Freight.trip(s, to)
				if route.is_empty() or route.late:
					continue
				var lot := _basket(s, here, to)
				lot.time = route.cost
				var diff: int = lot.profit * best.time - best.profit * lot.time
				if diff > 0 or (diff == 0 and lot.profit > best.profit):
					best = lot
			if not best.profit:
				break
			var initial: int = s.coins
			for i in best.items:
				_play(s, "buy%d" % i)
			_sail(s, best.to)
			for i in best.items:
				_play(s, "sell%d" % i)
			_check(s.coins - initial == best.profit, "price and quota match the trip")
		_sail(s, 10)
	_check(s.river.orders == 0 and not s.river.fees and Canal.valid(s), "only spot sales")
	return rules.capital(s)


func _initialize() -> void:
	_legacy()
	_legacy_yard()
	_deadlines()
	_batches()
	_return_trip()
	var args := OS.get_cmdline_user_args()
	var seeds := 16
	if args and args[0].is_valid_int():
		seeds = maxi(seeds, args[0].to_int())
	if not failures:
		var contracts := []
		var spots := []
		var tags := []
		var thresholds := []
		for seed_id in seeds:
			contracts.append(_orders(seed_id, seed_id % 2 == 1))
			spots.append(_spread(seed_id))
			tags.append(_routine(seed_id, true))
			thresholds.append(_routine(seed_id, false))
		# Before the commission adjustment this particular combination
		# left a punctual crew exactly one coin short after 16 deliveries.
		_check(_orders(1006, true) == _orders(1006), "same total for both loading controls")
		for series in [contracts, spots, tags, thresholds]:
			series.sort()
		_check(spots[spots.size() / 2] >= Canal.PRICE, "spot trading is viable")
		print(
			(
				"spot trading %d–%d, %d/%d ready"
				% [
					spots[0],
					spots[-1],
					spots.filter(func(money): return money >= Canal.PRICE).size(),
					seeds
				]
			)
		)
		_check(
			thresholds[thresholds.size() / 2] < Canal.PRICE, "fixed price routine needs more work"
		)
		_check(tags[tags.size() / 2] < Canal.PRICE + Canal.SILVER, "no automatic second silver")
		print(
			(
				"freight: %d seeds, two orders %d–%d, specialties %d–%d, buy 3 sell 5 %d–%d"
				% [
					seeds,
					contracts[0],
					contracts[-1],
					tags[0],
					tags[-1],
					thresholds[0],
					thresholds[-1]
				]
			)
		)
	print("freight: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
