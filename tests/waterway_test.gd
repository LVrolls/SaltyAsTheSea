extends SceneTree
const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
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
	# The private voyage generator sets the market seed. This captain
	# encounters all three commissions with more than one supplier.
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
	_tow()
	for leaf in 8:
		check(r.state.river.leaf == leaf and r.bills.size() == 2, "sheet %d" % leaf)
		if fails:
			break
		for i in 2:
			_deliver(i)
			check(r.state.river.orders == leaf * 2 + i + 1, "one order paid")
			if fails:
				break
		if fails:
			break
		if leaf == 0:
			_ledger()
		if leaf == 3:
			var prior: Dictionary = r.state.duplicate(true)
			key(KEY_ESCAPE)
			check(g.modal == "" and g.story.inland(), "escape to desk")
			key(KEY_C)
			check(g.modal == "canal" and r.state == prior, "precise resume")
		key(KEY_G)
		check(r.dest == 10 and r.route.allowed, "select outlet")
		_sail()
		check(r.state.step == (leaf + 1) * 10, "pass lock %d" % leaf)
		check(g.save_warning == "" and r.state.river.fees == 0, "punctual passage saved")
	var s: Dictionary = r.state
	check(s.river.orders == 16 and g.canal.ready(s), "sixteen deliveries fund the ship")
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


func _opening():
	var r = g.river_run
	var s: Dictionary = r.state
	var prior := s.duplicate(true)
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
	for code in [KEY_1, KEY_R, KEY_E, KEY_T, KEY_L, KEY_J, KEY_G]:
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


func _sail():
	var r = g.river_run
	var target: int = r.dest
	var step: int = r.state.river.leaf * 10 + target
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
