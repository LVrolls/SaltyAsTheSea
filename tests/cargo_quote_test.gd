extends "res://tests/canal_flow_test.gd"
## A real bill, sealed tea bid, voluntary sale and spare bag, through the
## same controls as the painted tickets. The quote-only sweep uses disposable ledgers.
const Quotes = preload("res://game/river_quotes.gd")
const Fair = preload("res://game/canal_fair.gd")
const Canal = preload("res://game/canal.gd")


func _quotes() -> void:
	var rules := Canal.new()
	for i in 60:
		var s := Canal.fresh(hash([i, 0, "market"]))
		for entry in ["network", "batch0", "go2", "fulfil0"]:
			check(not rules.dispatch(s, entry).is_empty(), "valid setup")
		var before := s.duplicate(true)
		var quotes := Quotes.auction(s)
		check(s == before and quotes.size() == 4, "reading prices cannot open the auction")
		for n in quotes.size():
			var q: Dictionary = quotes[n]
			check(not q.aboard and q.sure == Fair.lots(s)[n].hi, "one step cheaper on ties")
			var copy := s.duplicate(true)
			if q.cost:
				check(rules.dispatch(copy, "go%d" % q.at) != "", "reachable")
			copy.cargo[q.good] = q.count
			for j in q.count:
				check(not Quotes.Market.act(copy, "sell%d" % q.index).is_empty(), "sell one")
			check(copy.coins - s.coins == q.total, "entire stack at the actual stepped prices")
		s.river.clock = 11
		for q in Quotes.auction(s):
			check(q.cost <= 1, "never send a bidder to an unreachable dock")
			check(q.late > 0, "show the risk of travelling too late")
	var newcomer := Canal.fresh(hash([7187, 0, "market"]))
	rules.dispatch(newcomer, "network")
	rules.dispatch(newcomer, "go2")
	check(Quotes.auction(newcomer)[1].sure == 5, "same lot costs more without priority")
	newcomer.river.clock = 12
	for q in Quotes.auction(newcomer):
		check(q.cost == 0 and q.at == 2 and q.total == q.home, "market at closing bell")
	var rice: Dictionary = Quotes.Market.market(newcomer, 5)[0]
	check(rice.demand == 1 and Quotes.proceeds(rice, 2) == 9, "one at 7 and the other at 2")


func _deliver_tea() -> void:
	var r = g.river_run
	var s: Dictionary = r.state
	key(KEY_1)
	check(r.salt_buyers() == "葛嫂1包7文，货栈每包12文限3包", "both buyers before sailing")
	await _click("spare_salt")
	_sail(1)
	check(Quotes.sale(r).count == 1, "quick sale protects both promised packages")
	await _click("read_note")
	key(KEY_1)
	check(Quotes.sale(r).is_empty(), "cannot quick-sell the two packages on the bill")
	await _click("resume0")
	_sail(2)
	check(s.coins == 27 and s.reputation == 1 and s.river.clock == 2, "earned priority")
	await _click("view_bids")
	var q: Dictionary = r.bid_quotes[1]
	check(q.good == "茶" and q.count == 2 and q.total == 16 and q.sure == 4, "price for two")
	check(q.at == 3 and q.home == 8 and q.cost == 1, "tea buyer on the rice run")
	check(Quotes.outstanding(r) == "石斗街缺米2 布1，限第7刻", "open cargo reminder")
	var original := s.duplicate(true)
	await _click("fair_ui_price_1_4")
	await _click("fair_ui_price_1_4")
	r.action("bid_route1")
	check(s == original and r.page == "fair", "unsealed bids and stale clicks cannot commit")
	await _click("fair_ui_price_1_4")
	await _click("fair_bid_0_4_0_0")
	check(s.coins == 23 and s.cargo["茶"] == 2, "paid the bid just once")
	await reload()
	r = g.river_run
	s = r.state
	key(KEY_T)
	var prior := s.duplicate(true)
	r.action("bid_route0")
	check(r.page == "fair", "no path from a lot not won")
	await _click("bid_route1")
	check(r.page == "landing" and r.dest == 3 and not r.flying and s == prior, "view, not sell")
	_sail(3)
	await _click("quay_sale2")
	r.action("quay_sale2")
	check(s.coins == 39 and not s.cargo["茶"], "sell both packages at the posted rate")
	key(KEY_2)
	check(s.coins == 31 and s.cargo["米"] == 2 and s.cargo["布"] == 1, "only the ticket")
	await _click("ship_extra0")
	r.action("ship_extra0")
	check(
		s.coins == 29 and s.cargo["米"] == 3 and r.express == 1 and r.dest == 5,
		"one extra bag, route intact"
	)
	_sail(5)
	check(s.coins == 58 and s.cargo["米"] == 1 and s.reputation == 2, "buyer leaves the spare")
	await _click("quay_sale0")
	check(s.coins == 65 and s.river.clock == 4 and Canal.valid(s), "replay to sixty-five")
	await reload()


func run():
	_quotes()
	g = Table.instantiate()
	g.save = Save.new(path)
	seed(7184)
	g.story.river = 3
	g.v._rng.seed = 7187
	root.add_child(g)
	await process_frame
	key(KEY_SPACE)
	key(KEY_SPACE)
	await _deliver_tea()
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Cargo quotes: %d checks, %d failed" % [checks, fails])
	quit(int(fails > 0))
