extends "res://tests/waterway_test.gd"
## Compare the register opened with G to the money, time and ship credit
## actually left by playing 1, Space, 2, Space with no side trips.


func _cross(leaf: int) -> Dictionary:
	var r = g.river_run
	var before: Dictionary = r.state.duplicate(true)
	key(KEY_G)
	var forecast := {}
	var step := 80
	if leaf >= 0:
		check(r.page == "network" and r.network[leaf].open, "route offered to %d" % leaf)
		if fails:
			return {}
		forecast = r.network[leaf].get("forecast", {}).duplicate(true)
		check(forecast.has_all(["gain", "free", "capital"]), "quote for reach %d" % leaf)
		r.action("region%d" % leaf)
		check(r.choice == leaf and r.state == before, "preview leaves hold and book untouched")
		key(KEY_SPACE)
		step = leaf * 10 + (9 if before.river.net.reverse else 0)
	check(r.dest == 10 and not r.flying, "a separate decision to leave")
	if not fails:
		_sail(step)
	return forecast


func _passage(leaf: int, end: int) -> void:
	var r = g.river_run
	var s: Dictionary = r.state
	var route := "via %d to %d with %d aboard" % [leaf, end, r.rules.used(s)]
	var forecast := _cross(leaf)
	if fails:
		return
	var opening: int = s.coins
	_deliver(0)
	_deliver(1)
	if fails:
		return
	var to_lock := Water.cost(leaf, s.step % 10, 10, s.river.net.reverse)
	var free: int = Water.BELLS - s.river.clock - to_lock
	check(forecast.free == free, "time after the exit " + route)
	var last := _cross(-1 if leaf == end else end)
	if fails:
		return
	check(forecast.gain == s.coins - opening, "cash after both deliveries and the lock " + route)
	if leaf != end:
		_deliver(0)
		_deliver(1)
		_cross(-1)
		check(last.capital == r.rules.capital(s), "direct quote at the second fork " + route)
	check(s.step == 80 and r.Canal.valid(s), "receipts replay at the shipyard " + route)
	check(forecast.capital == r.rules.capital(s), "ship credit at the yard " + route)


func _fork(end: int) -> void:
	var r = g.river_run
	_deliver(0)
	_deliver(1)
	var fork: Dictionary = r.state.duplicate(true)
	if end == 7:
		# Buy the sailmaker's timber at this quay. Only the two bolts of
		# cloth will need paying for at the next supplier.
		key(KEY_E)
		r.action("buy4")
		key(KEY_E)
		check(r.state.cargo["木"] == 1, "one timber already on board")
		_passage(2, end)
	# Finish via reach 2 before turning so a return trip through it
	# exercises an already collected seal as well as new ones.
	for leaf in [end, 1, 3, 4, 5, 6, 2]:
		if fails:
			return
		g.story.canal = fork.duplicate(true)
		r.state = g.story.canal
		r._arrive(false)
		_passage(leaf, end)


func run():
	seed(7184)
	g = Table.instantiate()
	g.save = Save.new(path)
	g.story.river = 3
	g.v._rng.seed = 7187
	root.add_child(g)
	await process_frame
	g.act("river")
	g.act("agree")
	check(g.modal == "canal", "open the canal")
	if not fails:
		_fork(7)
	if not fails:
		key(KEY_N)
		if g.river_run.page == "network":
			key(KEY_ESCAPE)
		_fork(0)
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("River forecast: %d checks, %d failed" % [checks, fails])
	quit(int(fails > 0))
