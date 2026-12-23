extends "res://tests/canal_flow_test.gd"
## Play the first fork through the real dock, letters and market. No ledger edits.


func _start() -> void:
	g = Table.instantiate()
	g.save = Save.new(path)
	seed(7184)
	g.story.river = 3
	g.v._rng.seed = 7187
	root.add_child(g)
	await process_frame
	key(KEY_SPACE)
	key(KEY_SPACE)
	key(KEY_1)
	var r = g.river_run
	var s: Dictionary = r.state
	await _click("spare_salt")
	check(s.coins == 2 and s.cargo["盐"] == 3 and r.dest == 1, "one spare and a route")
	r.action("spare_salt")
	check(s.coins == 2 and s.cargo["盐"] == 3 and not r.flying, "no accidental fourth bag")


func _letter() -> void:
	await _start()
	var r = g.river_run
	var s: Dictionary = r.state
	_sail(1)
	await _click("read_note")
	key(KEY_1)
	check(s.coins == 9 and s.cargo["盐"] == 2, "sell just the spare to the neighbour")
	await _click("resume0")
	check(r.dest == 2 and r.express == 0 and s.coins == 9, "prepare to finish the order")
	_sail(2)
	check(s.coins == 27 and s.river.orders == 1 and s.river.clock == 2, "no extra travel")
	await reload()


func _exchange() -> void:
	await _start()
	var r = g.river_run
	var s: Dictionary = r.state
	key(KEY_SPACE)
	check(r.flying, "on the way")
	key(KEY_E)
	check(not r.flying and r.page == "market" and s.step == 1 and s.coins == 2, "E docks only")
	for i in 3:
		await _click("sell3")
	check(s.coins == 38 and s.cargo["盐"] == 0 and s.river.orders == 0, "spot buyer, no delivery")
	var prior := s.duplicate(true)
	check(r.supplies[1].at == 3 and r.supplies[1].cost == 8, "cheaper away quote")
	check(r.local_lots[1].cost == 12, "exact local quote")
	await _click("bill1")
	check(s == prior and r.dest == 3 and not r.flying, "route preview is free")
	key(KEY_ESCAPE)
	key(KEY_E)
	await _click("local1")
	check(s.coins == 26 and s.cargo["米"] == 2 and s.cargo["布"] == 1, "pay local prices once")
	r.action("local1")
	check(s.coins == 26 and r.express == 1 and not r.flying, "stale quote cannot rebuy")
	check(r.page == "landing" and r.dest == 5, "local purchase previews delivery")
	await _click("ship_extra0")
	check(s.coins == 23 and s.cargo["米"] == 3 and r.express == 1, "add rice without E")
	_sail(5)
	check(s.coins == 52 and s.river.orders == 1 and s.river.clock == 3, "spot sale and delivery")
	await _click("quay_sale0")
	check(s.coins == 59 and s.cargo["米"] == 0 and r.Canal.valid(s), "sell the spare locally")
	await reload()


func _clear_hold() -> void:
	await _start()
	var r = g.river_run
	var s: Dictionary = r.state
	_sail(1)
	key(KEY_E)
	await _click("sell3")
	for i in 3:
		await _click("buy0")
	key(KEY_E)
	r.action("goto2")
	_sail(2)
	key(KEY_1)
	key(KEY_T)
	await _click("fair_ui_price_1_4")
	await _click("bid_market")
	check(r.page == "market" and s.cargo["米"] == 3, "open market without leaving the draft")
	await _click("sell0")
	await _click("fair")
	check(r.page == "fair" and r.fair_draft.values == [0, 4, 0, 0], "tea bid survived sale")
	await _click("fair_ui_price_0_3")
	await _click("fair_bid_3_4_0_0")
	check(s.coins == 19 and s.cargo["布"] == 1 and s.cargo["茶"] == 2, "full hold")
	check(s.cargo["米"] == 2 and r.Canal.valid(s), "both rice packages saved for the ticket")


func run():
	await _letter()
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not fails:
		path += ".market"
		await _exchange()
		g.queue_free()
		await process_frame
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not fails:
		path += ".auction"
		await _clear_hold()
		g.queue_free()
		await process_frame
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Stopover: %d checks, %d failed" % [checks, fails])
	quit(int(fails > 0))
