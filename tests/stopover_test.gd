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
	_sail(5)
	check(s.coins == 55 and s.river.orders == 1 and s.river.clock == 3, "spot sale and delivery")
	await reload()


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
	print("Stopover: %d checks, %d failed" % [checks, fails])
	quit(int(fails > 0))
