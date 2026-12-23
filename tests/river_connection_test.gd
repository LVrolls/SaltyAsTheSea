extends "res://tests/canal_flow_test.gd"
## Use the same money, stocks and input as play. Preview, purchase, sailing,
## selling and replying are separate choices, including after a reload.
const Runner = preload("res://game/canal_run.gd")
const Canal = preload("res://game/canal.gd")
const Freight = preload("res://game/freight.gd")
const Market = preload("res://game/canal_market.gd")
const Pair = preload("res://game/river_connection.gd")
const FreeTime = preload("res://game/river_afternoon.gd")
const FIRST := "network batch0 go2 fulfil0 go3 batch1 go5 fulfil1 "


func _market(base: int, after: String) -> RefCounted:
	var r := Runner.new()
	r.rules = Canal.new()
	r.state = Canal.fresh(hash([base, 0, "market"]))
	for id in (FIRST + after).split(" ", false):
		check(not r.rules.dispatch(r.state, id).is_empty(), "before quote " + id)
	r.bills = Market.orders(r.state)
	r.letter = r.Letters.note(r.state)
	r.express = 0
	r.dest = r.bills[0].to
	r.route = Freight.trip(r.state, r.dest)
	return r


func _offers() -> void:
	for base in [7187, 0, 2]:
		var r = _market(base, "plan2 go10 batch0")
		var prior: Dictionary = r.state.duplicate(true)
		var quote := Pair.offer(r)
		check(not quote.is_empty() and r.state == prior, "reading the two bills is free")
		if quote:
			check(quote.time == 3 and quote.skip == 4 and quote.arrival == 5, "skip one quay")
			check(quote.saving == {7187: 1, 0: -1, 2: 0}[base], "both sides and parity")
			check(r.Quotes.spare(r).is_empty(), "reserved cloth is not a profit")
		r.state.coins = 0
		check(Pair.offer(r).is_empty(), "do not suggest goods beyond budget")
	var back = _market(7187, "plan7 go10 go10 turn plan2 go10 batch0")
	var deal := Pair.offer(back)
	check(
		deal and deal.saving == 3 and deal.time == 0, "return trip skips a quay but saves no time"
	)
	for route in [
		"buy2 buy2 plan2 go10 batch0",
		"plan2 go10 batch0 buy1 sell1",
		"plan7 go10 go10 turn board1 go10 batch0"
	]:
		var r = _market(7187, route)
		check(Pair.offer(r).is_empty(), "full hold, sold out or berth occupied")
	var reports := 0
	for base in 24:
		var r = _market(base, "")
		var s: Dictionary = r.state
		var before := s.duplicate(true)
		var opt := FreeTime.sheet(r)
		check(s == before and opt.free >= 0, "free time uses no receipts")
		for stop in [opt.news, opt.sale]:
			if stop:
				check(stop.extra >= 0 and stop.extra <= opt.free, "leave enough time for lock")
		if opt.sale:
			var trade: Dictionary = opt.sale
			var act := "buy%d" % trade.index
			for unit in trade.n:
				check(not r.rules.dispatch(s, act).is_empty(), "local stock")
			check(s.coins == before.coins - trade.cost, "quoted cost")
			r.rules.dispatch(s, "go%d" % trade.at)
			for unit in trade.n:
				r.rules.dispatch(s, "sell%d" % trade.index)
			check(s.coins == before.coins - trade.cost + trade.total, "whole batch pays")
			check(not Freight.trip(s, 10).late and Canal.valid(s), "back before the bell")
			reports += 1
		s.river.clock = 12
		check(not FreeTime.sheet(r), "no last-minute offers after dark")
	check(reports > 0, "market samples")


func _play() -> void:
	g = Table.instantiate()
	g.save = Save.new(path)
	seed(7184)
	g.story.river = 3
	g.v._rng.seed = 7187
	root.add_child(g)
	await process_frame
	key(KEY_SPACE)
	key(KEY_SPACE)
	for i in [KEY_1, KEY_2, KEY_2]:
		key(i)
		_sail()
	key(KEY_G)
	await _click("region2")
	await _click("set_region")
	_sail(20)
	key(KEY_1)
	var r = g.river_run
	var s: Dictionary = r.state
	var id := "pack_next_20_1_3"
	check(s.coins == 32 and s.cargo["布"] == 2, "first bill alone")
	key(KEY_ESCAPE)
	r.action(id)
	check(s.coins == 32 and r.dest == -1, "cancel and ignore stale purchase")
	key(KEY_1)
	await _click(id)
	r.action(id)
	check(s.coins == 29 and s.cargo["布"] == 3 and r.express == 0, "one advance parcel")
	_sail(22)
	check(s.coins == 60 and r.Quotes.sale(r).is_empty(), "save one cloth")
	key(KEY_2)
	check(r.dest == 8 and r.express == 1, "no silk alley")
	_sail(28)
	check(s.coins == 82 and s.river.clock == 5 and r.afternoon.free == 5, "two paid bills")
	await reload()
	r = g.river_run
	s = r.state
	check(r.afternoon.sale.total == 16 and r.afternoon.news.at == 6, "rebuild both slips")
	check(r.afternoon.news.effect == "+2文 信义+1", "reward on the invitation")
	var before := s.duplicate(true)
	for gate in ["goto10", "gate", "G"]:
		if gate == "G":
			key(KEY_G)
		else:
			await _click(gate)
		check(
			r.page == "network" and s == before and not r.flying, "choose without departing " + gate
		)
		key(KEY_ESCAPE)
		check(r.page == "landing" and r.dest < 0 and s == before, "keep trading after a look")
	await _click("last_call")
	check(s == before and r.dest == 6, "read a route for free")
	key(KEY_ESCAPE)
	key(KEY_2)
	check(s == before and r.dest == 6 and not r.flying, "look at price without buying")
	key(KEY_ESCAPE)
	await _click("last_join3")
	r.action("last_join3")
	r.action("last_buy3")
	check(s.coins == 76 and s.cargo["盐"] == 2, "buy once")
	check(r.dest == 6 and not r.flying and s.river.clock == 5, "purchase alone cannot sail")
	_sail(26)
	await _click("quay_sale3")
	check(s.coins == 92 and s.cargo["盐"] == 0, "sell two")
	await _click("last_call")
	check(r.page == "letter" and not s.river.story.has("blue"), "open without committing")
	key(KEY_1)
	check(s.river.story.has("blue") and s.coins == 94, "the dyer's clue")
	key(KEY_ESCAPE)
	check(not Freight.trip(s, 10).late and Canal.valid(s), "still time to exit")
	await reload()
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func run():
	_offers()
	await _play()
	print("River connection: %d checks, %d failed" % [checks, fails])
	quit(int(fails > 0))
