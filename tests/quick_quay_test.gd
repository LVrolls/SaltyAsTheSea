extends "res://tests/waterway_test.gd"
## Exercise the same round trip and controls as the normal-speed captain.


func _sail(arrival := -1):
	var r = g.river_run
	var s: Dictionary = r.state
	# Approach the final lock from the near bank in both directions.
	if arrival == 80 and r.route.cost > 1:
		r.action("goto0" if r.sheet.reverse else "goto9")
		_sail()
		key(KEY_G)
		check(r.route.cost == 1, "one bell from the final lock")
	if r.route.cost > 1:
		super._sail(arrival)
		return
	var step: int = s.river.leaf * 10 + r.dest if arrival < 0 else arrival
	var ticket: int = r.express
	var prior := s.duplicate(true)
	key(KEY_SPACE)
	check(not r.flying and s.step == step and r.stop.index == step, "dock immediately at %d" % step)
	check(r.dest == -1 and r.express == -1 and r.stocking == -1, "clear the previous preview")
	if arrival < 0:
		check(s.river.clock == prior.river.clock + 1, "charge one bell")
		if ticket < 0:
			check(s.coins == prior.coins and s.cargo == prior.cargo, "no automatic trade")
		else:
			check(s.receipts.back() == "~fulfil%d" % ticket, "only the selected contract")
	var docked := s.duplicate(true)
	key(KEY_SPACE)
	key(KEY_SPACE)
	check(g.modal == "canal" and not r.flying and s == docked, "stray skips have no effect")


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
	_opening()
	check(not g.fast_passages and g.river_run.flying, "normal speed animates one bell")
	key(KEY_SPACE)
	_tow()
	g.fast_passages = true
	await _voyage([0, 1, 7], false)
	if not fails:
		key(KEY_N)
		await _voyage([7, 3, 0], true)
	if not fails:
		check(g.canal.ready(g.river_run.state), "ship still for sale after repeated Space")
		await reload()
		g.fast_passages = true
		key(KEY_ENTER)
		check(g.story.ship == 1 and g.modal == "", "Enter still confirms purchase")
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Quick quay: %d checks, %d failed" % [checks, fails])
	quit(int(fails > 0))
