extends SceneTree
const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
const Water = preload("res://game/waterways.gd")
## A fresh temporary captain. Input is routed through the same viewport as play.
var g
var path = "user://critic-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
var fails = 0
var checks := 0


func _initialize():
	call_deferred("run")


func check(x, msg):
	checks += 1
	if not x:
		push_error(msg)
		fails += 1


func key(k):
	var press = InputEventKey.new()
	press.pressed = true
	press.keycode = k
	root.push_input(press, true)
	press.pressed = false
	root.push_input(press, true)


func mouse(pos: Vector2, button: MouseButton, down: bool, shift := false):
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = down
	ev.position = pos
	ev.shift_pressed = shift
	root.push_input(ev, true)


func drag(from: Vector2, to: Vector2, button: MouseButton, shift := false):
	mouse(from, button, true, shift)
	var motion := InputEventMouseMotion.new()
	motion.relative = to - from
	motion.position = to
	motion.button_mask = (
		MOUSE_BUTTON_MASK_RIGHT if button == MOUSE_BUTTON_RIGHT else MOUSE_BUTTON_MASK_LEFT
	)
	motion.shift_pressed = shift
	root.push_input(motion, true)
	mouse(to, button, false, shift)


func restore_table():
	g.queue_free()
	await process_frame
	g = Table.instantiate()
	g.save = Save.new(path)
	root.add_child(g)
	await process_frame
	check(g.save_warning == "" and not g._protect_save, "checkpoint read")


func reload():
	var prior = g.story.canal.duplicate(true)
	await restore_table()
	check(g.modal == "canal" and g.story.canal == prior, "reload campaign")


func run():
	seed(7184)
	g = Table.instantiate()
	g.save = Save.new(path)
	g.story.river = 3
	# Use the same market across cold starts and the captain's return trip.
	g.v._rng.seed = 7187
	root.add_child(g)
	await process_frame
	g.act("river")
	g.act("agree")
	if g.modal != "canal":
		print("Campaign not opened. ", g.modal)
		quit(1)
		return
	_opening()
	# The checkpoint is written on departure. Restart before the boat lands.
	await reload()
	var r = g.river_run
	check(not r.flying and r.state.step == 1 and r.sheet.stop == 1, "resume at the right quay")
	check(r.state.cargo["盐"] == 2 and r.state.river.clock == 1, "cargo and time survive")
	check(r.state.river.net.plan == 1, "planned reach saved before departure")
	_tow()
	await _voyage([0, 1, 7], false)
	var s: Dictionary = r.state
	check(s.step == 80 and s.river.orders == 6 and not g.canal.ready(s), "first arrival at port")
	if not fails:
		await process_frame
		check(g.hud.hits.has("seals"), "physical seal collection on the receipt")
		var receipt: Dictionary = s.duplicate(true)
		g.act("seals")
		await process_frame
		check(r.page == "seals" and g.hud.hits.has("back"), "open stamp book at settlement")
		key(KEY_N)
		key(KEY_R)
		key(KEY_SPACE)
		check(
			r.page == "seals" and s == receipt, "no departure, upgrade or payment through the book"
		)
		key(KEY_ESCAPE)
		key(KEY_N)
		check(s.river.net.reverse and s.step == 79 and s.river.net.lap == 1, "turn at the port")
		_suggestion()
		await _voyage([7, 3, 0], true)
	check(s.river.net.seals == [0, 1, 7, 3], "one seal for each distinct trading region")
	check(s.river.orders == 12 and g.canal.ready(s), "return trade funds the ship")
	if g.canal.ready(s):
		var change: int = g.canal.capital(s) - g.canal.PRICE
		key(KEY_ENTER)
		check(s.paid and s.coins == change, "settle the posted price")
		check(g.story.ship == 1 and g.modal == "" and not g.story.inland(), "ship delivered")
		if g.story.ship == 1:
			await at_sea()
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Waterway: %d checks, %d failed" % [checks, fails])
	quit(int(fails > 0))


func _suggestion():
	var r = g.river_run
	var here: int = r.choice
	check(r.page == "network", "start with a choice of routes")
	check(
		here in range(1, 7) and r.network[here].open and here not in r.state.river.net.seen,
		"suggest an unvisited branch"
	)


func _plan(leaf: int, from_gate := false):
	var r = g.river_run
	var s: Dictionary = r.state
	var prior := s.duplicate(true)
	if from_gate:
		key(KEY_G)
		check(r.route_pending and r.dest == -1, "an unplanned crossing asks for a region")
	elif r.page != "network":
		key(KEY_N)
	check(r.page == "network" and r.network[leaf].open, "reachable region %d" % leaf)
	g.act("region%d" % leaf)
	check(r.choice == leaf and s == prior, "previewing a region is free")
	if from_gate:
		key(KEY_SPACE)
		check(r.dest == 10 and r.sheet.next == 10 and not r.flying, "preview the pending lock")
		key(KEY_ESCAPE)
	else:
		g.act("set_region")
	check(r.page == "landing" and s.river.net.plan == leaf, "commit route to %d" % leaf)
	check(s.step == prior.step and r.dest == -1 and not r.flying, "plan before departure")


func _voyage(legs: Array, upstream: bool):
	var r = g.river_run
	var s: Dictionary = r.state
	var paid: int = s.river.orders
	for k in legs.size():
		if fails:
			return
		var leaf: int = legs[k]
		var next: int = legs[k + 1] if k + 1 < legs.size() else -1
		check(s.river.leaf == leaf and r.bills.size() == 2, "sheet %d" % leaf)
		check(s.river.net.path == legs.slice(0, k + 1), "sailed itinerary")
		check(r.sheet.reverse == upstream, "matching chart direction")
		var label := "出闸" if next >= 0 else ("回村" if upstream else "到港")
		check(r.sheet.outlet_label == label and not r.sheet.itinerary.is_empty(), "local itinerary")
		if next >= 0 and s.river.net.plan != next:
			_plan(next, leaf == 1)
		elif r.page == "network":
			key(KEY_ESCAPE)
		for i in 2:
			_deliver(i)
			paid += 1
			check(s.river.orders == paid, "one order paid")
			if fails:
				return
		if leaf == 0 and not upstream:
			_ledger()
		if leaf == 3 and upstream:
			var prior := s.duplicate(true)
			key(KEY_ESCAPE)
			check(g.modal == "" and g.story.inland(), "escape to desk")
			key(KEY_C)
			check(g.modal == "canal" and r.state == prior, "precise resume")
		if upstream:
			# Let the control buttons redraw above the physical chart before
			# picking the western ferry through the normal mouse event path.
			await process_frame
			var quay: Vector2 = g.desk.screen_for(r.sheet.nodes[10])
			mouse(quay, MOUSE_BUTTON_LEFT, true)
			mouse(quay, MOUSE_BUTTON_LEFT, false)
		else:
			key(KEY_G)
		check(r.dest == 10 and r.route.allowed, "select outlet")
		if fails:
			return
		var cost := Water.cost(leaf, s.step % 10, 10, upstream)
		check(r.route.cost == cost and r.sheet.next == 10, "printed route matches the quote")
		var entry := 9 if upstream else 0
		_sail(80 if next < 0 else next * 10 + entry)
		check(g.save_warning == "" and s.river.fees == 0, "punctual passage saved")


func _opening():
	var r = g.river_run
	var s: Dictionary = r.state
	var prior := s.duplicate(true)
	check(r.page == "landing" and r.next_region == -1, "local freight before planning")
	key(KEY_N)
	_suggestion()
	var offered: int = r.choice
	key(KEY_RIGHT)
	var selected: int = r.choice
	check(selected != offered and r.network[selected].open and s == prior, "cycle through routes")
	key(KEY_P)
	check(r.page == "manifest" and r.can_board, "passengers at departure")
	key(KEY_ESCAPE)
	check(r.page == "network" and r.choice == selected and s == prior, "return to the same route")
	g.act("back")
	check(r.page == "landing" and s == prior, "explore the landing before choosing")
	_plan(1)
	prior = s.duplicate(true)
	key(KEY_L)
	check(r.page == "letter" and 1 in r.letter.targets, "letter names a reachable correspondent")
	key(KEY_ESCAPE)
	check(r.page == "landing" and s == prior, "reading does not commit a choice")
	key(KEY_T)
	check(r.page == "fair" and r.Fair.started(s), "open packing table")
	key(KEY_ESCAPE)
	prior = s.duplicate(true)
	key(KEY_T)
	check(r.page == "fair" and s == prior, "same deal after reopening")
	key(KEY_ESCAPE)
	key(KEY_E)
	check(r.page == "market", "market key")
	var salt := Vector2(1008, 316)
	var hold := Vector2(803, 61)
	var quote: Dictionary = r.Market.market(s)[3]
	drag(salt, Vector2(98, 611), MOUSE_BUTTON_LEFT)
	check(prior == s and r.holding == "", "drop outside cancels")
	drag(salt, hold, MOUSE_BUTTON_LEFT)
	check(s.cargo["盐"] == 1 and s.coins == prior.coins - quote.buy, "buy one bag")
	drag(hold, salt, MOUSE_BUTTON_LEFT)
	check(g.canal.used(s) == 0 and s.coins == prior.coins - quote.buy + quote.sell, "sell one bag")
	drag(salt, hold, MOUSE_BUTTON_LEFT)
	key(KEY_E)
	key(KEY_1)
	check(s.cargo["盐"] == 2 and r.bills[0].missing.is_empty(), "load only the missing bag")
	# Pick a real map node instead of accepting the direct delivery route.
	var boat: Vector2 = g.desk.screen_for(r.sheet.nodes[0])
	var quay: Vector2 = g.desk.screen_for(r.sheet.nodes[1])
	prior = s.duplicate(true)
	drag(boat, quay, MOUSE_BUTTON_LEFT)
	check(r.dest == 1 and r.express == -1 and r.holding == "", "drag to the first fork")
	check(r.sheet.next == 1 and s == prior, "drawing a route is free")
	key(KEY_SPACE)
	check(r.flying and s.step == 1, "departure commits destination")
	prior = s.duplicate(true)
	for code in [KEY_1, KEY_R, KEY_E, KEY_T, KEY_L, KEY_J, KEY_G, KEY_N, KEY_P]:
		key(code)
	mouse(boat, MOUSE_BUTTON_LEFT, true)
	mouse(boat, MOUSE_BUTTON_LEFT, false)
	check(r.flying and r.page == "landing" and r.dest == 1 and s == prior, "locked in transit")


func _tow():
	var r = g.river_run
	key(KEY_R)
	check(r.page == "work", "pilot at first fork")
	if r.page != "work":
		return
	var solution: int = r.puzzle.labels.find(r.puzzle.answer)
	check(solution >= 0 and r.puzzle.labels.count(r.puzzle.answer) == 1, "one correct answer")
	var prior: Dictionary = r.state.duplicate(true)
	key(KEY_1 + ((solution + 1) % 3))
	check(r.page == "work" and r.state == prior, "retry without a charge")
	key(KEY_1 + solution)
	check(r.page == "landing" and not g.canal.can_pilot(r.state), "tow paid once")


func _sail(arrival := -1):
	var r = g.river_run
	var step: int = r.state.river.leaf * 10 + r.dest if arrival < 0 else arrival
	key(KEY_SPACE)
	check(r.flying and r.state.step == step, "set off for %d" % step)
	key(KEY_SPACE)
	check(not r.flying and r.stop.index == step and r.dest == -1, "land at %d" % step)


func _deliver(i: int):
	var r = g.river_run
	var s: Dictionary = r.state
	var order: Dictionary = r.bills[i]
	# Each supplier may require one selection and one purchase. Loading
	# the last lot may also preview the destination, without setting sail.
	for attempt in range(order.sources.size() * 2 + 2):
		if r.bills[i].done:
			break
		var before: int = s.receipts.size()
		key(KEY_1 + i)
		if r.dest >= 0:
			if r.bills[i].missing.is_empty():
				check(r.express == i and r.dest == order.to, "preview " + order.title)
				var packed := s.duplicate(true)
				key(KEY_1 + i)
				check(
					not r.flying and r.dest == order.to and s == packed,
					"repeat selection preserves cargo"
				)
			else:
				check(r.dest in order.sources, "go to a supplier for " + order.title)
			_sail()
		check(s.receipts.size() > before, "purchase, sail or hand over " + order.title)
		if fails:
			return
	check(r.bills[i].done and s.river.clock <= order.time, "on time: " + order.title)
	check(g.canal.used(s) == 0 and s.receipts.back() == "~fulfil%d" % i, "whole order delivered")


func _ledger():
	var r = g.river_run
	var prior: Dictionary = r.state.duplicate(true)
	key(KEY_J)
	check(r.page == "book" and r.accounts.size() == prior.receipts.size(), "all receipts logged")
	check(
		(
			not r.accounts.is_empty()
			and r.accounts[0].change == r.bills[1].pay
			and r.accounts[0].money == prior.coins
		),
		"posted pay"
	)
	key(KEY_LEFT)
	check(r.leaf == 1, "older entries")
	key(KEY_RIGHT)
	check(r.leaf == 0, "newer entries")
	key(KEY_J)
	check(r.page == "landing" and r.state == prior, "ledger leaves cargo and capital intact")


func at_sea():
	var paid = g.v.coins
	var ports := 0
	for site in g.Atlas.sites():
		if site.type == "port":
			ports += 1
			check(not g.shore.sailings(site.name).is_empty(), "pilot routes from " + site.name)
	check(ports >= 90, "supply network")
	key(KEY_C)
	check(g.modal == "canal" and g.story.canal.step == 0, "return to canal")
	check(g.river_run.page == "network", "new journey opens the river map")
	key(KEY_ESCAPE)
	g.act("goto1")
	key(KEY_SPACE)
	key(KEY_SPACE)
	key(KEY_ESCAPE)
	check(
		g.story.ship == 1 and g.v.coins == paid and not g.story.inland(),
		"replay does not charge the ocean captain"
	)
	key(KEY_HOME)
	g.desk.set_focus(true, false)
	await process_frame
	await process_frame
	var origin = g.Chart.ORIGIN
	var a = g.desk.screen_for(origin + Vector2(185, 80))
	var b = g.desk.screen_for(origin + Vector2(60, 15))
	var anchor = g.chart.point(g.desk.paper_at(a))
	mouse(a, MOUSE_BUTTON_WHEEL_UP, true)
	check(is_equal_approx(g.chart.magnification, 1.25), "zoom on chart")
	check(anchor.distance_to(g.chart.point(g.desk.paper_at(a))) < .001, "cursor remains anchored")
	drag(a, b, MOUSE_BUTTON_RIGHT)
	check(anchor.distance_to(g.chart.point(g.desk.paper_at(b))) < .001, "right drag moves paper")
	drag(b, a, MOUSE_BUTTON_LEFT, true)
	check(anchor.distance_to(g.chart.point(g.desk.paper_at(a))) < .001, "shift drag moves paper")
	g.act("tool2")
	drag(a, b, MOUSE_BUTTON_LEFT)
	var ink = g.chart.strokes.duplicate(true)
	check(ink.size() == 1, "pen on enlarged view")
	var focus = g.chart.view_center
	await restore_table()
	check(
		g.chart.strokes == ink and g.chart.view_center == focus and g.chart.magnification == 1.25,
		"ink and scale survive"
	)
	key(KEY_0)
	check(g.chart.magnification == .25, "overview")
	key(KEY_HOME)
	g.act("tool0")
	g._on_paper(g.chart.pixel(Vector2(2.5, 0)))
	g.act("begin")
	g.act("card2")
	g.act("step")
	g.act("skip")
	key(KEY_S)
	check(g.modal == "shore" and "拾贝滩" in g.shore.names, "shore notebook opens at strand")
	key(KEY_Q)
	check(g.shore.asking and g.shore.directions[0].contains("灯塔港"), "port-to-port directions")
	key(KEY_1)
	var book = g.story.islands.duplicate(true)
	var cargo = g.v.loot
	check(book.has("拾贝滩") and g.shore.response.contains("灯塔港"), "direction to next place")
	key(KEY_1)
	key(KEY_S)
	key(KEY_S)
	key(KEY_2)
	check(g.story.islands == book and g.v.loot == cargo, "no repeat rewards")
	key(KEY_S)
	await restore_table()
	check(
		g.story.pending and g.story.islands == book and g.chart.strokes == ink,
		"saved without moving ship"
	)
	var turn = g.v.turn
	key(KEY_C)
	check(g.modal == "canal" and g.story.canal.step == 1, "resume in a watch")
	await restore_table()
	key(KEY_ESCAPE)
	check(
		g.v.turn == turn and g.story.pending and g.v.loot == cargo and g.chart.strokes == ink,
		"return to watch after cold restart"
	)
