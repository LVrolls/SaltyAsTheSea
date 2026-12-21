extends SceneTree
## godot --headless --path . --script res://tests/charters_test.gd
const Canal = preload("res://game/canal.gd")
const Market = preload("res://game/canal_market.gd")
const Fair = preload("res://game/canal_fair.gd")
const Charters = preload("res://game/charters.gd")
const REWARDS := [20, 20, 20, 26, 13, 23, 18, 29]
var rules := Canal.new()
var checks := 0
var failures := 0


func _check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 10:
			push_error(why)


func _play(s: Dictionary, line: String) -> void:
	for id in line.split(" ", false):
		var count: int = s.receipts.size()
		var result := rules.dispatch(s, id)
		_check(
			result != "" and s.receipts.size() == count + 1,
			"step %d, %s in %s" % [s.step, id, line]
		)


func _reject(s: Dictionary, id := "charter") -> void:
	var before := s.duplicate(true)
	if id == "charter":
		_check(
			not Charters.offer(s).get("ready", false),
			"the offer must also be closed at %d" % s.step
		)
	_check(rules.dispatch(s, id) == "" and s == before, "reject %s at %d" % [id, s.step])


func _reload(s: Dictionary) -> Dictionary:
	var restored: Dictionary = bytes_to_var(var_to_bytes(s))
	_check(restored == s and Canal.valid(restored), "replay at %d" % s.step)
	return restored


func _unload(s: Dictionary) -> void:
	for i in Canal.GOODS.size():
		for n in s.cargo[Canal.GOODS[i]]:
			_play(s, "sell%d" % i)


func _bid(s: Dictionary) -> void:
	_play(s, "fair_open")
	var lots := Fair.lots(s)
	var bids := [0, 0, 0, 0]
	for i in 2:
		bids[i] = lots[i].hi + 1 - int(Fair.priority(s))
		if i == 0:
			var one := s.duplicate(true)
			_play(one, Fair.claim("竞拍", bids))
			_reject(one)
	_play(s, Fair.claim("竞拍", bids))
	_unload(s)


func _rapids(s: Dictionary) -> void:
	_play(s, "fair_open")
	var deck := Fair.shoals(s)
	_play(s, "fair_flip%d" % deck.find(5))
	var short := s.duplicate(true)
	_play(short, "fair_bank")
	_reject(short)
	_play(s, "fair_flip%d" % deck.find(1))
	_reject(s)
	var lost := s.duplicate(true)
	_play(lost, "fair_flip%d fair_flip%d" % [deck.find(0), deck.rfind(0)])
	_reject(lost)
	_play(s, "fair_bank")


func _cook(s: Dictionary) -> void:
	_play(s, "fair_open")
	var shop := Fair.shop(s)
	for a in 5:
		for b in 5:
			for c in 5:
				if Fair.cook(s, shop, [a, b, c]).is_empty():
					continue
				var short := s.duplicate(true)
				_play(short, Fair.claim("开坊", [a, b]))
				_reject(short)
				_play(s, Fair.claim("开坊", [a, b, c]))
				_unload(s)
				return
	_check(false, "no kitchen route")


# Seed zero lets the skiff carry BOTH manifests to the ordinary buyer before
# the deadline on every map. Always leave enough for either one after paying
# the other. Thus neither shortages nor the clock can mask double settlement.
func _prepare(s: Dictionary, leaf: int) -> void:
	_check(not s.river.chartered and not Market.orders(s)[1].done, "new sheet, new choice")
	_reject(s)
	match leaf:
		0:
			_play(s, "fair_open")
			var short := s.duplicate(true)
			_play(short, "fair_load_9_11_-1_-1 go4 letter0")
			_reject(short)
			_play(s, "fair_load_9_11_22_-1")
			_reject(s)
			_play(s, "go4 letter0 go3 batch1 go5")
		1:
			_bid(s)
			_play(s, "go4 batch1 go7 letter0 go9")
		2:
			_play(s, "go3 letter0")
			_reject(s)
			_play(s, "go6 letter0 batch1 go9")
		3:
			_play(s, "go5 letter0")
			_reject(s)
			_play(s, "buy2 go3 batch1 buy2 go8")
		4:
			_play(s, "buy1 buy0 go1 sell1 buy2 go4 sell0 batch1 buy2 go5")
			_reject(s)
			_play(s, "sell2")
		5:
			_play(s, "go3 batch1 go4")
			_rapids(s)
		6:
			_cook(s)
			_play(s, "go3 batch1 go7")
		7:
			_play(s, "go2 buy0 go3 batch1 buy3 go6")
			_reject(s)
			_play(s, "letter0")
			for i in [0, 3]:
				var missing := s.duplicate(true)
				for n in missing.cargo[Canal.GOODS[i]]:
					_play(missing, "sell%d" % i)
				_reject(missing)
	_check(
		Market.orders(s)[1].available,
		"ordinary buyer ready on %d, time %d, cargo %s" % [leaf, s.river.clock, s.cargo]
	)


func _split(s: Dictionary, leaf: int) -> void:
	var regular := _reload(s)
	var job := Charters.offer(regular)
	_check(job.ready and job.pay == REWARDS[leaf], "ready on %d" % leaf)
	_play(regular, "fulfil1")
	for good in job.goods:
		_check(regular.cargo[good] >= job.goods[good], "still enough for " + job.name)
	_reject(regular)
	_check(
		not regular.river.chartered and regular.river.orders == leaf + 1 and Canal.valid(regular),
		"regular branch %d" % leaf
	)
	var expected: Dictionary = s.cargo.duplicate()
	if leaf == 3:
		expected["茶"] -= 1
	if leaf == 7:
		expected["米"] -= 1
		expected["盐"] -= 1
	var money: int = s.coins
	_play(s, "charter")
	_check(s.coins == money + REWARDS[leaf] and s.cargo == expected, "terms for %d" % leaf)
	var bills := Market.orders(s)
	for good in bills[1].need:
		_check(s.cargo[good] >= bills[1].need[good], "still enough for " + bills[1].title)
	_check(not bills[0].done and bills[1].done and not bills[1].available, "replace only order two")
	_check(s.river.chartered and s.river.orders == leaf + 1, "count one charter")
	_reject(s, "fulfil1")
	_reject(s, "batch1")
	_reject(s)
	var saved := _reload(s)
	_reject(saved)
	_reject(saved, "fulfil1")
	saved.receipts.append("~charter")
	_check(not Canal.valid(saved), "reject a duplicate receipt")
	saved.receipts.pop_back()
	saved.river.chartered = false
	_check(not Canal.valid(saved), "reject an edited receipt")


func _late_and_return() -> void:
	var s := Canal.fresh(0)
	_reject(s)
	_play(s, "open fair_open fair_load_9_11_22_-1 batch0 go2 fulfil0 go4 letter0")
	for i in 12 - s.river.clock:
		_play(s, "go0" if s.step == 4 else "go4")
	_check(s.river.clock == 12 and Market.orders(s)[1].late, "the ordinary buyer has left")
	_play(s, "charter")
	_check(s.river.orders == 2 and Market.orders(s)[0].done, "first and alternate can both pay")
	_reject(s)
	_play(s, "go10 go10 go3 letter0 go6 letter0")
	_check(Charters.offer(s).ready, "the twins' identification qualifies")
	_play(s, "go10 go10 go10 go10 go10 go10")
	_check(s.step == 80 and not rules.ready(s), "eligible for a return contract")
	_reject(s)
	for leaf in 8:
		var day := _reload(s)
		_play(day, "extra%d" % leaf)
		if leaf == 2:
			_check(
				day.river.story.has("ink") and day.river.story.has("blue"),
				"the evidence is still aboard"
			)
		_check(Charters.offer(day).is_empty(), "no return offer")
		_reject(day)
		_reject(_reload(day))


func _initialize() -> void:
	var s := Canal.fresh(0)
	_play(s, "open")
	for leaf in 8:
		_prepare(s, leaf)
		_split(s, leaf)
		_unload(s)
		if leaf == 5:
			_play(s, "buy0 buy1 go6 buy2 buy4 go8 buy3")
		_play(s, "go10")
		s = _reload(s)
	_check(s.step == 80 and s.river.orders == 8, "eight charters and no regular deliveries")
	_reject(s)
	print(
		(
			"charters: seed 0, eight alternative jobs, %d capital, %d night fees"
			% [rules.capital(s), s.river.fees]
		)
	)
	_late_and_return()
	print("charters: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
