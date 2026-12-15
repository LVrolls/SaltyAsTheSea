extends RefCounted
## The dispatch book, cargo and bargains are persistent. The paper and
## the little ship moving between wharves are a disposable view of that book.
const Sheet = preload("res://game/canal_sheet.gd")
const Face = preload("res://ui/canal_case.gd")
const Canal = preload("res://game/canal.gd")
var sheet: Sheet
var stop: Dictionary
var state: Dictionary
var rules
var page := "landing"
var notice := ""
var puzzle := {}
var flying := false
var sailed := 0.
var before := 0
var accounts: Array[Dictionary] = []
var leaf := 0
var holding := ""
var grabbed := -1
var pointer := Vector2.ZERO
var _g
var _focused := false
var _basis: Basis


func open(g, restoring := false) -> void:
	if g.modal not in ["", "help", "talk"] or g.travelling or g.previewing or g.story.river < 3:
		return
	if (
		g.hand.held >= 0
		or g._drag != -1
		or g._right_down
		or not g.chart.draft.is_empty()
		or g.pieces._kind >= 0
	):
		return
	_g = g
	_focused = g.desk.focused
	_basis = g.desk.boat.basis
	rules = g.canal
	if g.story.canal.is_empty() or rules.done(g.story.canal):
		var market_seed := hash([g.v._rng.seed, g.story.canal.get("seed", 0), "market"])
		g.story.canal = Canal.fresh(market_seed)
	state = g.story.canal
	g.story.trading = true
	g.modal = "canal"
	g.flight.stop()
	g.hand.update_cards(false)
	g.tray.hide()
	g.desk.set_focus(false, false)
	g.chart.hide()
	g.desk.counters.hide()
	g.desk.village.hide()
	g.desk.harbor.hide()
	g.desk.boat.set_stage(0)
	g.desk.boat.show()
	g.desk.boat.scale = Vector3.ONE * 1.15
	sheet = Sheet.new()
	sheet.scale = g.chart.scale
	g.desk.viewport.add_child(sheet)
	_arrive(not restoring)


func _refresh(save := false) -> void:
	_g.hud.hits.clear()
	_g.hud.clear_hover()
	_g.hud.queue_redraw()
	if save:
		_g._checkpoint()


func _arrive(persist := true) -> void:
	flying = false
	stop = rules.current(state)
	sheet.build(rules.places(state), state.step, stop.chapter)
	_g.desk.redraw()
	_g.desk.place(sheet.nodes[sheet.stop], false)
	_g.desk.face(Vector2.RIGHT if sheet.stop < 5 else Vector2.LEFT)
	_g.desk.watch.show_hour(7. + (state.step % 10) * .95)
	page = "landing"
	notice = state.last
	if state.step == 0 and notice.is_empty():
		notice = "先逛集市，再选一件事。选好就开船。"
	_refresh(persist)


func close(purchased := false) -> void:
	flying = false
	sheet.hide()
	sheet.queue_free()
	sheet = null
	_g.chart.show()
	_g.desk.counters.show()
	_g.modal = ""
	_g.story.trading = false
	_g.desk.set_focus(_focused, false)
	var deliver: bool = purchased and _g.story.inland()
	if deliver:
		_g.take_ship(rules.bonus(state))
	elif purchased:
		_g.message = "运河重游结束。"
	elif _g.story.inland():
		_g.message = "按 C 续跑 · " + rules.current(state).place
	_g._resting_view()
	_g._refresh()
	if not deliver:
		_g.desk.boat.basis = _basis
	_g.sound.play("dock" if purchased else "draw")


func tick(dt: float) -> void:
	if not flying:
		return
	sailed = minf(sailed + dt * .75, 1.)
	var t := smoothstep(0., 1., sailed)
	var p := sheet.along(before, t)
	_g.desk.place(p, false)
	_g.desk.face(sheet.along(before, minf(1., t + .02)) - sheet.along(before, maxf(0., t - .02)))
	if sailed >= 1.:
		_arrive()


func _choose(i: int) -> void:
	if page != "landing" or i < 0 or i >= stop.choices.size():
		return
	var old: int = state.step
	var result: String = rules.choose(state, i)
	if result.is_empty():
		notice = stop.choices[i].reason
	elif rules.done(state):
		close(true)
		return
	elif old == state.step:
		_arrive()
		_g.sound.play("coin")
		return
	else:
		notice = result
		flying = true
		before = sheet.stop
		sailed = 0.
		_g.sound.play("sail")
	_refresh(true)


# One optional piece of work per eligible landing. Puzzles use the local
# manifest, lock boards and currents, and never read the seagoing vessel.
func _job() -> void:
	puzzle = preload("res://game/canal_jobs.gd").build(rules, state, sheet)
	if puzzle.is_empty():
		notice = "捞货得先腾一格舱。"
		return
	notice = "看河图和舱单，选好再动手。"
	page = "work"


func _answer(i: int) -> void:
	if i < 0 or i >= 3:
		return
	if puzzle.labels[i] != puzzle.answer:
		notice = puzzle.tip
		return
	notice = rules.pilot(state, puzzle.job)
	stop = rules.current(state)
	_g.sound.play("coin")
	page = "landing"


# Rebuild the player's own receipts, never future opportunities. History
# stays available even when new business has replaced the last response.
func _ledger() -> void:
	accounts.clear()
	var sample := Canal.fresh(state.seed)
	for entry in state.receipts:
		var day: Dictionary = rules.current(sample)
		var name: String = day.speaker
		var line := ""
		var prev: int = sample.coins
		if entry is int:
			name += " · " + day.choices[entry].label
			line = rules.choose(sample, entry)
		elif entry is Array:
			name = "集市"
			line = rules.trade(sample, entry[0], entry[1])
		else:
			name = "船工"
			line = rules.pilot(sample, entry)
		accounts.append(
			{
				"place": day.place,
				"who": name,
				"text": line,
				"change": sample.coins - prev,
				"money": sample.coins
			}
		)
	accounts.reverse()
	leaf = 0
	page = "book"


func _release_chip(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		pointer = e.position
		_g.hud.queue_redraw()
	elif e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var id := holding
		holding = ""
		grabbed = -1
		if Face.drop(id, e.position):
			action(id)
		else:
			_refresh()
	elif (
		(e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE)
		or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT)
	):
		cancel_chip()


func cancel_chip() -> void:
	holding = ""
	grabbed = -1
	_refresh()


func action(id: String) -> void:
	if id == "menu":
		_g.act("menu")
		return
	if id in ["back", "canal_close"]:
		if page != "landing":
			page = "landing"
			_refresh()
		else:
			close()
		return
	if flying:
		if id == "canal_skip":
			tick(2.)
		return
	if id == "ledger":
		if page == "book":
			page = "landing"
		else:
			_ledger()
		_g.sound.play("draw")
		_refresh()
		return
	if page == "book" and id in ["older", "newer"]:
		leaf = clampi(
			leaf + (1 if id == "older" else -1), 0, maxi(0, ceili(accounts.size() / 6.) - 1)
		)
		_refresh()
		return
	if id.begins_with("pick"):
		var i := int(id[-1])
		if page == "work":
			_answer(i)
			_refresh(true)
		elif page == "landing":
			_choose(i)
		return
	if id == "market" and state.step < Canal.LEGS:
		page = "landing" if page == "market" else "market"
		_g.sound.play("draw")
	elif id == "pilot" and page == "landing" and rules.can_pilot(state):
		_job()
	elif page == "market" and (id.begins_with("buy") or id.begins_with("sell")):
		var delta := 1 if id.begins_with("buy") else -1
		var result: String = rules.trade(state, Canal.GOODS[int(id[-1])], delta)
		if not result.is_empty():
			notice = result
			stop = rules.current(state)
			_g.sound.play("coin")
			_refresh(true)
			return
	_refresh()


func input(e: InputEvent) -> void:
	if not holding.is_empty():
		_release_chip(e)
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE, KEY_C:
				action("back")
			KEY_J:
				action("ledger")
			KEY_LEFT:
				action("older")
			KEY_RIGHT:
				action("newer")
			KEY_E:
				action("market")
			KEY_R:
				action("pilot")
			KEY_SPACE:
				action("canal_skip")
			KEY_1, KEY_2, KEY_3:
				action("pick%d" % (e.keycode - KEY_1))
	elif e is InputEventMouseMotion:
		_g.hud.point(e.position)
	elif e is InputEventMouseButton and e.pressed and not e.double_click:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			action("back")
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if page == "market" and Face.pick(self, e.position):
				pointer = e.position
				_refresh()
				return
			action(_g.hud.hit(e.position))
