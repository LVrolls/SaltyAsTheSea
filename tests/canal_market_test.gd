extends SceneTree
## godot --headless --path . --script res://tests/canal_market_test.gd
## These cases isolate the market. freight_test.gd sails between the actual
## suppliers and customers and verifies the receipts in a captain's save.
const Market = preload("res://game/canal_market.gd")
var checks := 0
var failures := 0


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _start(seed_id: int, leaf: int, extra := 0) -> Dictionary:
	var s := {
		"seed": seed_id,
		"step": leaf * 10,
		"coins": 8,
		"paid": false,
		"cargo": {"米": 0, "布": 0, "茶": 0, "盐": 0, "木": 0},
		"reputation": 0,
		"river": {"leaf": leaf, "clock": 0, "extra": extra},
	}
	Market.init(s)
	return s


func _reject(s: Dictionary, id: String) -> void:
	var prior := s.duplicate(true)
	_check(Market.act(s, id).is_empty() and s == prior, "atomic rejection " + id)


func _inventory() -> void:
	var s := _start(19, 0)
	for id in ["", "buy", "buy-1", "buy01", "buy5", "sell3", "sell-1", "fulfil2", "fulfil0"]:
		_reject(s, id)
	for invalid in [-2, 10, 80]:
		_check(Market.market(s, invalid).is_empty(), "invalid preview")
	var opening := Market.market(s)
	_check(opening[3].buy == 2 and opening[3].stock >= 2, "salt run on an eight-wen purse")
	for unit in opening[3].stock:
		var cash: int = s.coins
		_check(Market.act(s, "buy3") != "" and s.coins == cash - 2, "buy at posted price")
		_check(Market.act(s, "sell3") != "" and s.coins < cash, "round trip costs money")
	_check(Market.market(s)[1].stock == opening[1].stock, "other lots independent")
	s.step = 1
	_check(Market.market(s, 0)[3].stock == 0, "stock stays depleted from afar")
	s.step = 0
	_reject(s, "buy3")
	s.coins = 0
	_reject(s, "buy1")
	s.coins = 100
	s.cargo["木"] = 5
	_reject(s, "buy1")
	s.step = 80
	_reject(s, "sell4")
	_check(Market.market(s).is_empty() and Market.orders(s).is_empty(), "closed at shipyard")


func _high_bid(s: Dictionary, i: int, q: Dictionary) -> void:
	_check(q.demand in [1, 2, 3] and q.stock == 0, "scarce goods only arrive by boat")
	_check(q.sell > q.base_sell, "high bid beats regular rate")
	s.cargo[q.good] = q.demand + 1
	var start: int = s.coins
	for unit in q.demand:
		_check(Market.act(s, "sell%d" % i) != "", "sell against open bid")
		var after := Market.market(s)[i]
		_check(after.demand == q.demand - unit - 1, "one unit of demand used")
		_check(after.high == (after.demand > 0), "remove high bid mark when filled")
		_check(s.coins == start + (unit + 1) * q.sell, "exact quoted payment")
	var restored: Dictionary = bytes_to_var(var_to_bytes(s))
	var quay: int = restored.step % 10
	restored.step = restored.river.leaf * 10 + (quay + 1) % 10
	var view := Market.market(restored, quay)[i]
	_check(view.sell == q.base_sell and view.stock == 0, "no reset or restock on return")
	restored.step = s.step
	_check(Market.act(restored, "sell%d" % i) != "", "still possible to unload")
	_check(restored.coins == s.coins + q.base_sell, "excess fetches the regular rate")


func _quotes() -> void:
	for leaf in 8:
		var big_buyers := {}
		for seed_id in [0, 1, 2, 9, 31, 255, 0xffffffff]:
			var s := _start(seed_id, leaf)
			var before := s.duplicate(true)
			var wholesale := 0
			for at in 10:
				var preview := Market.market(s, at)
				var visit := s.duplicate(true)
				visit.step += at
				var here := Market.market(visit)
				var low := 0
				var high := 0
				for i in here.size():
					var q := here[i]
					_check(q.good == Market.GOODS[i] and q.buy > q.sell and q.sell > 0, "spread")
					_check(q.stock == preview[i].stock and q.sell == preview[i].sell, "firm quote")
					if at > 0:
						_check(not preview[i].can_buy and not preview[i].can_sell, "preview only")
					if q.low:
						low += 1
						_check(q.stock >= 2, "specialties have multiple lots")
					if q.high:
						high += 1
						_high_bid(visit, i, q)
					if q.demand == 3:
						wholesale += 1
						big_buyers[at] = true
				_check(low == 1 and high == 1, "one specialty and one shortage")
			_check(s == before and wholesale == 1, "read-only, one wholesale buyer")
		_check(big_buyers.size() > 1, "wholesale route varies by voyage")


func _orders() -> void:
	var seen := {}
	for seed_id in 16:
		for leaf in 8:
			for i in 2:
				var s := _start(seed_id, leaf)
				var o := Market.orders(s)[i]
				if seen.has(o.title):
					continue
				seen[o.title] = true
				var action := "fulfil%d" % i
				for good in o.need:
					s.cargo[good] = o.need[good]
				_reject(s, action)
				s.step += o.to
				s.river.clock = o.time
				var expired := s.duplicate(true)
				expired.river.clock += 1
				_check(Market.orders(expired)[i].late, "one bell late")
				_reject(expired, action)
				for good in o.need:
					s.cargo[good] -= 1
					_check(Market.orders(s)[i].missing == {good: 1}, "exact shortage")
					_reject(s, action)
					s.cargo[good] += 1
				var posted := Market.market(s)
				_check(Market.act(s, action) != "", "deadline included " + o.title)
				_check(s.coins == 8 + o.pay and s.reputation == o.rep, "honour commission")
				var after := Market.market(s)
				for j in Market.GOODS.size():
					_check(s.cargo[Market.GOODS[j]] == 0, "complete delivery")
					_check(after[j].demand == posted[j].demand, "independent spot bid")
				s.river.clock += 1
				var paid := Market.orders(s)[i]
				_check(paid.done and not paid.late and paid.missing.is_empty(), "closed bill")
				s.river.clock = o.time
				for good in o.need:
					s.cargo[good] = o.need[good]
				_reject(s, action)
	_check(seen.size() == 30, "all commissioned manifests")
	var extra := _start(99, 0, 1)
	extra.cargo["盐"] = 2
	extra.step = 2
	var fee: int = Market.orders(_start(99, 0))[0].pay + 20
	_check(Market.act(extra, "fulfil0") != "" and extra.coins == 8 + fee, "return premium")


func _initialize() -> void:
	_inventory()
	_quotes()
	_orders()
	print("canal market: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
