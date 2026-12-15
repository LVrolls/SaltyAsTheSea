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
	root.add_child(g)
	await process_frame
	g.act("river")
	g.act("agree")
	if g.modal != "canal":
		print("Campaign not opened. ", g.modal)
		quit(1)
		return
	# Grabbing a tile is reversible, releasing over the destination trades once.
	key(KEY_E)
	var cheapest: Dictionary
	for item in g.canal.market(g.story.canal):
		if item.can_buy and (not cheapest or item.buy < cheapest.buy):
			cheapest = item
	var source := Vector2(206 + 257 * g.canal.GOODS.find(cheapest.good), 438)
	var hold := Vector2(803, 61)
	var snapshot: Dictionary = g.story.canal.duplicate(true)
	drag(source, Vector2(98, 611), MOUSE_BUTTON_LEFT)
	check(snapshot == g.story.canal, "drop outside cancels")
	drag(source, hold, MOUSE_BUTTON_LEFT)
	check(g.story.canal.cargo[cheapest.good] == 1, "load a commodity with the mouse")
	drag(hold, source, MOUSE_BUTTON_LEFT)
	check(
		(
			g.canal.used(g.story.canal) == 0
			and g.story.canal.coins == 8 - cheapest.buy + cheapest.sell
		),
		"sell at local price"
	)
	key(KEY_E)
	var jobs = 0
	for step in 80:
		var run = g.river_run
		var s = run.state
		check(step == s.step and s.step == run.stop.index, "step %d" % step)
		check(g.save_warning == "", "save ok step %d" % step)
		if g.canal.can_pilot(s):
			key(KEY_R)
			if run.page == "work":
				jobs += 1
				var good = run.puzzle.labels.find(run.puzzle.answer)
				check(
					good >= 0 and run.puzzle.labels.count(run.puzzle.answer) == 1,
					"one correct option"
				)
				var copy_before = s.duplicate(true)
				key(KEY_1 + ((good + 1) % 3))
				check(s == copy_before and run.page == "work", "wrong answer leaves puzzle")
				key(KEY_1 + good)
				check(run.page == "landing" and not g.canal.can_pilot(s), "task paid once")
				check(run.stop == g.canal.current(s), "fresh after pilot")
		key(KEY_E)
		check(run.page == "market", "market key")
		# Save contracted salt and rice. Else follow best positive public spread.
		if step > 5:
			var quotes = g.canal.market(s)
			for i in 5:
				var row = quotes[i]
				if row.can_sell and row.sell >= row.next:
					for j in row.count:
						g.act("sell%d" % i)
			for purchase in 2:
				var k = -1
				var delta = 0
				quotes = g.canal.market(s)
				for i in 5:
					if quotes[i].can_buy and quotes[i].next - quotes[i].buy > delta:
						k = i
						delta = quotes[i].next - quotes[i].buy
				if k < 0:
					break
				g.act("buy%d" % k)
		key(KEY_E)
		check(run.page == "landing" and run.stop == g.canal.current(s), "updated after market")
		var valid = []
		for i in run.stop.choices.size():
			var a = run.stop.choices[i]
			if a.available:
				valid.append(i)
			else:
				var old = s.duplicate(true)
				key(KEY_1 + i)
				check(s == old, "invalid option untouched")
		if valid.is_empty():
			print("stopped at ", step)
			quit(1)
			return
		var pick = [0, 0, 2, 0, 1, 1][step] if step < 6 else valid[(step * 7 + 1) % valid.size()]
		key(KEY_1 + pick)
		check(run.flying, "sails after action")
		check(s.step == step + 1 and s.step == run.stop.index + 1, "moves one")
		# Other letters during motion cannot trigger fresh decision or job.
		key(KEY_1)
		key(KEY_R)
		key(KEY_E)
		check(run.flying and run.page == "landing" and s.step == step + 1, "debounced")
		if step in [3, 20, 65]:
			await reload()
		else:
			key(KEY_SPACE)
		if step == 19:
			var before = g.story.canal.duplicate(true)
			key(KEY_J)
			check(
				run.page == "book" and run.accounts.size() == before.receipts.size(),
				"all trades and agreements logged"
			)
			key(KEY_LEFT)
			check(run.leaf == 1, "turn ledger")
			key(KEY_J)
			check(g.story.canal == before, "reading accounts preserves capital")
		if step in [5, 33, 49]:
			var copy = g.story.canal.duplicate(true)
			key(KEY_ESCAPE)
			check(g.modal == "" and g.story.inland(), "escape to desk")
			key(KEY_C)
			check(g.modal == "canal" and g.story.canal == copy, "precise resume")
	for i in 8:
		if g.modal != "canal":
			break
		key(KEY_1)
	check(g.story.ship == 1 and g.modal == "" and not g.story.inland(), "ship delivered")
	check(jobs == 24, "all 24 pilot jobs")
	await at_sea()
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Waterway: %d checks, %d failed" % [checks, fails])
	quit(int(fails > 0))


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
	key(KEY_1)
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
