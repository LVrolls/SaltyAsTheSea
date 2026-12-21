extends "res://tests/waterway_test.gd"
## A pilot's first two contracts through the same controls as the printed slips.


func _click(id: String) -> void:
	await process_frame
	check(g.hud.hits.has(id), "control is visible: " + id)
	if not g.hud.hits.has(id):
		return
	var point: Vector2 = g.hud.hits[id].get_center()
	check(g.hud.hit(point) == id, "unobstructed: " + id)
	mouse(point, MOUSE_BUTTON_LEFT, true)
	mouse(point, MOUSE_BUTTON_LEFT, false)


func _salt() -> void:
	var r = g.river_run
	var s: Dictionary = r.state
	check(r.page == "landing" and r.next_region == -1, "local work comes first")
	var original := s.duplicate(true)
	key(KEY_N)
	check(r.page == "network" and s == original, "route choice remains available")
	key(KEY_ESCAPE)
	await _click("bill0")
	check(s.cargo["盐"] == 2 and s.coins == 4 and r.express == 0, "pay only for salt")
	check(r.Shop._needed_for(r, "盐") == 0, "both salt bags are for the first customer")
	var aboard := s.duplicate(true)
	await _click("detour")
	check(
		r.dest == 1 and r.express == -1 and s == aboard, "inspect a stop without handing over salt"
	)
	key(KEY_ESCAPE)
	check(r.dest == -1 and s == aboard, "cancel the stop for free")
	key(KEY_E)
	await _click("goto2")
	check(r.dest == 2 and r.express == -1 and s == aboard, "a market place name is only a route")
	key(KEY_E)
	await _click("bill0")
	check(r.page == "landing" and r.express == 0 and s == aboard, "explicit delivery preview")
	await _click("sail")
	if r.flying:
		key(KEY_SPACE)
	check(s.step == 2 and s.river.clock == 2 and s.coins == 22, "cash profit fourteen")
	check(s.river.orders == 1 and r.rules.used(s) == 0, "one handover")
	await reload()


func _jars() -> void:
	var r = g.river_run
	var s: Dictionary = r.state
	var prior := s.duplicate(true)
	key(KEY_E)
	await _click("bill1")
	check(r.dest == 3 and r.stocking == 1 and s == prior, "quote supplier, not recipient")
	key(KEY_ESCAPE)
	check(r.stocking == -1 and r.dest == -1 and s == prior, "cancel supplier without spending")
	key(KEY_2)
	_sail(3)
	check(s.coins == prior.coins and r.rules.used(s) == 0, "buying needs another decision")
	var lot: Dictionary = r.supplies[1]
	var cost: int = lot.cost
	key(KEY_E)
	await _click("buy0")
	check(s.cargo["米"] == 1 and r.supplies[1].items.size() == 2, "only quote the shortfall")
	await _click("bill1")
	check(s.coins == prior.coins - cost and r.rules.used(s) == 3, "exact published price")
	check(r.dest == 5 and r.express == 1 and not r.flying, "return to map with a preview")
	_sail(5)
	check(s.river.orders == 2 and s.coins == 22 - cost + 29, "second order paid once")
	prior = s.duplicate(true)
	await _click("gate")
	check(r.page == "network" and r.route_pending and s == prior, "choose next reach when ready")
	await _click("region2")
	await _click("set_region")
	check(r.dest == 10 and s.step == 5 and not r.flying, "separate confirmation at the lock")
	key(KEY_ESCAPE)
	check(r.dest == -1 and r.next_region == 2, "can keep trading after choosing")
	await _click("gate")
	_sail(20)
	check(r.next_region == -1 and r.stocking == -1 and r.express == -1, "fresh waybills")
	check(s.river.net.seals == [0] and r.supplies[0].at == 0, "new supplier and original seal")
	await reload()


func _two_suppliers() -> void:
	var r = g.river_run
	var s: Dictionary = r.state
	key(KEY_1)
	key(KEY_E)
	var quote: Dictionary = r.Market.market(s)[1]
	check(r.Shop._needed_for(r, "布") == 0, "sale would break the ready order")
	var packed: int = s.coins
	await _click("sell1")
	check(s.coins == packed + quote.sell and s.cargo["布"] == 1, "sell in one click anyway")
	check(r.express == -1 and r.page == "market", "selling revokes only the delivery")
	await _click("bill0")
	check(s.coins == packed + quote.sell - quote.buy and r.express == 0, "replace just one bolt")
	_sail(22)
	check(r.Shop._needed_for(r, "木") == -1, "a settled order needs no more stock")
	check(r.bills[1].sources == [2, 4], "two suppliers, first alongside")
	var cash: int = s.coins
	var price: int = r.supplies[1].cost
	key(KEY_E)
	key(KEY_2)
	check(s.coins == cash - price and s.cargo["布"] == 0, "pay the first vendor only")
	check(r.page == "landing" and r.stocking == 1 and r.dest == 4, "preview next supplier")
	check(not r.flying and r.express == -1, "no unattended departure")
	var aboard := s.duplicate(true)
	key(KEY_ESCAPE)
	key(KEY_2)
	check(r.dest == 4 and s == aboard, "redraw with no purchase")
	_sail(24)
	check(s.coins == aboard.coins and s.cargo == aboard.cargo, "wait for the second purchase")
	key(KEY_2)
	check(r.express == 1 and r.dest == 8 and not r.flying, "ready for the customer")
	_sail(28)
	check(s.river.orders == 4 and s.receipts.back() == "~fulfil1", "hand over the complete order")
	await reload()


func run():
	g = Table.instantiate()
	g.save = Save.new(path)
	g.story.river = 3
	g.v._rng.seed = 7187
	root.add_child(g)
	await process_frame
	g.act("river")
	g.act("agree")
	await _salt()
	if not fails:
		await _jars()
	if not fails:
		await _two_suppliers()
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Canal flow: %d checks, %d failed" % [checks, fails])
	quit(int(fails > 0))
