extends SceneTree
## A disposable captain. Push pointer and key events through the gameplay viewport.
const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
const Navigation = preload("res://game/navigation.gd")
const GOAL := Vector2(2.5, 0.0)
const OUTSIDE := Vector2(50, 500)

var path := "user://exchange-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
var g
var checks := 0
var failures := 0


# Count identical rewrites as well as changes to the real checkpoint.
class TestSave:
	extends Save
	var writes := 0

	func write(voyage, nav, chart, preferences: Dictionary) -> bool:
		writes += 1
		return super.write(voyage, nav, chart, preferences)


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _redraw() -> void:
	await process_frame
	await process_frame


func _open() -> void:
	g = Table.instantiate()
	g.save = TestSave.new(path)
	root.add_child(g)
	g.set_process(false)
	await _redraw()
	_check(g.save_warning.is_empty(), "read isolated checkpoint")


func _load_again() -> void:
	_check(g.save_warning.is_empty() and FileAccess.file_exists(path), "write isolated checkpoint")
	g.queue_free()
	await process_frame
	await _open()


func _snapshot() -> PackedByteArray:
	return var_to_bytes(
		[
			g.story.pack(),
			Save._capture(g.v, Save.VOYAGE),
			Save._capture(g.nav, Save.NAV),
			Save._capture(g.chart, Save.CHART),
			g.message,
			g.save.writes,
			FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
		]
	)


func _hit(id: String) -> Vector2:
	if not g.hud.hits.has(id):
		_check(false, "missing mouse target " + id)
		return Vector2.ZERO
	var at: Vector2 = g.hud.hits[id].get_center()
	_check(g.hud.hit(at) == id, "clickable " + id)
	return at


func _button(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.position = at
	ev.pressed = down
	root.push_input(ev, true)


func _click(id: String) -> void:
	var point := _hit(id)
	_button(point, true)
	_button(point, false)


func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)


func _move(start: Vector2, end: Vector2) -> void:
	for i in range(1, 5):
		var motion := InputEventMouseMotion.new()
		motion.position = start.lerp(end, i / 4.0)
		motion.relative = (end - start) / 4.0
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)


func _stack_size(stack) -> int:
	var total := 0
	if stack.visible:
		for chip in stack._coins:
			if chip.visible:
				total += 1
	return total


func _chips() -> int:
	var total := 0
	for stack in g.exchange._stacks:
		total += _stack_size(stack)
	return total


# Check the physical tray after each animation, including non-empty trays with no offers.
func _tray(free: int) -> void:
	var v = g.exchange.v
	var available := false
	for i in 3:
		available = available or v.can_exchange(i)
		_check(not g.hud.hits.has("stack%d" % i), "no separate payment stack %d" % i)
		_check(
			g.hud.hits.has("store%d" % i) == (v.can_exchange(i) or v.can_use_store(i)),
			"only affordable offers and usable cards are active in column %d" % i
		)
	_check(g.hud.hits.has("purse") == available, "one purse while a purchase is possible")
	_check(v.free_slots() == free and _chips() == free, "show exactly %d vacant berths" % free)


func _settle(free: int) -> void:
	g.exchange._process(1.0)
	await _redraw()
	_check(g.exchange.dealing == -1 and g.exchange.dragging == -1, "exchange at rest")
	_tray(free)


func _buy(target: int) -> void:
	var start := _hit("purse")
	var end := _hit("store%d" % target)
	var v = g.exchange.v
	var free: int = v.free_slots()
	var before := _snapshot()
	_button(start, true)
	_move(start, end)
	_check(g.exchange.dragging == target and _chips() == free, "move chips from the shared tray")
	_check(v.free_slots() == free and before == _snapshot(), "hold until mouse up")
	_button(end, false)
	_check(g.exchange.dragging == -1 and g.modal == "exchange", "release on trading table")
	_check(
		(
			g.exchange.dealing == target
			and v.stores[target] == 1
			and v.free_slots() == free - target - 1
		),
		"reserve %d berths on release" % (target + 1)
	)


func _practice() -> void:
	var before := _snapshot()
	_click("practice")
	await _redraw()
	_check(g.exchange.practice and g.exchange.v != g.v, "separate practice table")
	_tray(4)
	var timber := _hit("store1")
	_buy(2)
	await _settle(1)
	_check(not g.hud.hits.has("store1"), "limited trial hold")
	var start := _hit("purse")
	_button(start, true)
	_move(start, timber)
	_check(g.exchange.dragging == -1, "cannot target an unaffordable offer")
	_button(timber, false)
	await _settle(1)
	_click("resize_sample")
	await _settle(5)
	_check(
		g.exchange.v.large_hull and g.exchange.v.loot == 4 and g.exchange.v.stores == [0, 0, 1],
		"trial refit preserves cargo and held cards"
	)
	_click("store2")
	await _settle(8)
	_check(g.exchange.v.guard, "practice using a card")
	_buy(1)
	await _settle(6)
	_buy(0)
	await _settle(5)
	_check(not g.hud.hits.has("purse"), "no offers even with spare capacity")
	_click("resize_sample")
	await _settle(4)
	_check(not g.exchange.v.large_hull and g.exchange.v.reserved() == 0, "reset practice")
	await _capacity_limits()
	_click("back")
	await _redraw()
	_check(
		g.exchange.v == g.v and g.v.runs == 0 and not g.v.guard and _snapshot() == before,
		"practice did not change voyage"
	)
	_check(not FileAccess.file_exists(path), "practice leaves no save")


func _capacity_limits() -> void:
	# Only the disposable sample is modified. Reuse the previous hit positions
	# to try spending chips after the last free berth has been filled with cargo.
	var trial = g.exchange.v
	var purse := _hit("purse")
	var offer := _hit("store0")
	trial.loot = trial.capacity
	g.exchange._update()
	await _redraw()
	_tray(0)
	_button(purse, true)
	_move(purse, offer)
	_button(offer, false)
	_key(KEY_1)
	_key(KEY_ENTER)
	_check(
		g.exchange.selected == -1 and trial.stores == [0, 0, 0] and trial.loot == trial.capacity,
		"full hold blocks both pointer and keyboard purchases"
	)

	# Grow and shrink the same set of meshes across six-chip stack and row limits.
	for free in [1, 2, 3, 6, 18, 19, 21, 24, 25, 48, 49, 72, 25]:
		trial.capacity = trial.loot + free
		g.exchange._update()
		_check(_chips() == free, "show all %d chips after resizing" % free)
		var price := mini(free, 3)
		_key(KEY_1 + price - 1)
		_check(
			_chips() == free and _stack_size(g.exchange._stacks.back()) == price,
			"set aside %d of %d chips" % [price, free]
		)
		_key(KEY_ESCAPE)
		_check(
			g.modal == "exchange" and g.exchange.selected == -1 and _chips() == free,
			"return the selection to %d free berths" % free
		)
	await _redraw()
	_tray(25)
	_buy(2)
	await _settle(22)
	_click("store2")
	_check(_chips() == 25, "released chips still count in flight")
	await _settle(25)
	_check(trial.guard and trial.reserved() == 0, "restore the extra row after play")

	# An unusually large legacy capacity should bound the meshes, not the balance.
	trial.capacity = trial.loot + 125
	g.exchange._update()
	await _redraw()
	_check(_chips() == 72 and trial.free_slots() == 125, "bound the physical pool only")
	_button(purse, true)
	_move(purse, _hit("store1"))
	_button(offer, false)
	g.exchange._process(1.0)
	await _redraw()
	_check(
		trial.stores == [1, 0, 2] and trial.free_slots() == 124 and _chips() == 72,
		"charge the release position even if the final motion event was skipped"
	)


func _launch() -> void:
	g.act("river")
	g.act("agree")
	g.story.river = 3
	g.act("river")
	g.act("agree")
	preload("res://tests/canal_fixture.gd").finish(g)
	g.act("page4")
	g.act("tool0")
	g._on_paper(g.chart.pixel(GOAL))
	g.act("begin")
	g.desk.set_focus(false, false)
	await _redraw()
	_check(g.v.phase == "sailing" and g.v.turn == 1, "first hand ready")


func _cancel_payment() -> void:
	var before := _snapshot()
	var free: int = g.v.free_slots()
	var purse := _hit("purse")
	var timber := _hit("store1")
	_key(KEY_2)
	_key(KEY_2)
	_check(g.exchange.selected == 1 and _snapshot() == before, "repeating the hotkey only selects")
	_key(KEY_ESCAPE)
	_key(KEY_ENTER)
	_check(
		g.modal == "exchange" and g.exchange.selected == -1 and _snapshot() == before,
		"Enter after cancelling the offer cannot buy it"
	)
	_click("purse")
	_key(KEY_ESCAPE)
	_click("store0")
	_check(g.exchange.selected == 0 and _snapshot() == before, "cancel purse before selecting")
	_button(purse, true)
	_move(purse, timber)
	_button(timber, false)
	await _settle(free)
	_check(g.exchange.selected == -1 and _snapshot() == before, "wrong column refunds chips")

	# One gesture may visit several cards before leaving the row entirely.
	_button(purse, true)
	var previous := purse
	for i in [0, 2, 1]:
		var at := _hit("store%d" % i)
		_move(previous, at)
		_check(
			g.exchange.dragging == i and _stack_size(g.exchange._stacks.back()) == i + 1,
			"preview the current price of %d chips" % (i + 1)
		)
		_check(_chips() == free and _snapshot() == before, "preview conserves chips and save")
		if i == 2:
			var chip = g.exchange._stacks.back()._coins[2]
			var source: Vector3 = chip.position
			g.exchange._process(.12)
			var rising: Vector3 = chip.position
			g.exchange._process(.20)
			_check(
				source != rising and chip.position != rising,
				"additional chips travel from the rack"
			)
			_check(g.exchange.dragging == 2 and _chips() == free, "lifting does not buy")
		previous = at
	_move(previous, OUTSIDE)
	_check(g.exchange.dragging == -1, "leaving the row clears the offer")
	_button(OUTSIDE, false)
	await _settle(free)
	_check(_snapshot() == before, "release outside refunds all chips")
	_button(purse, true)
	_move(purse, timber)
	_button(OUTSIDE, false)
	await _settle(free)
	_check(_snapshot() == before, "release outside overrides the last hovered offer")

	for cancel in ["escape", "right", "focus", "window", "os"]:
		_button(purse, true)
		_move(purse, timber)
		_check(g.exchange.dragging == 1, "preview timber before " + cancel)
		match cancel:
			"escape":
				_key(KEY_ESCAPE)
			"right":
				_button(timber, true, MOUSE_BUTTON_RIGHT)
				_button(timber, false, MOUSE_BUTTON_RIGHT)
			"focus":
				g.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			"window":
				g.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			"os":
				var drop := InputEventMouseButton.new()
				drop.button_index = MOUSE_BUTTON_LEFT
				drop.position = timber
				drop.canceled = true
				root.push_input(drop, true)
		_button(timber, false)
		await _settle(free)
		_check(
			g.modal == "exchange" and g.exchange.selected == -1 and _snapshot() == before,
			cancel + " cancels even when the late release lands on a valid offer"
		)


func _play_fender(target: Vector2) -> void:
	var held := _hit("store2")
	var before := _snapshot()
	var free: int = g.v.free_slots()
	for cancel in ["drag back", "escape"]:
		_button(held, true)
		_move(held, target)
		_check(_snapshot() == before, "lifting the held card does not equip it")
		if cancel == "drag back":
			_move(target, held)
			_button(held, false)
		else:
			_key(KEY_ESCAPE)
			_button(target, false)
		await _settle(free)
		_check(g.modal == "exchange" and _snapshot() == before, cancel + " keeps fender in hand")

	var writes: int = g.save.writes
	_button(held, true)
	_move(held, target)
	_check(_snapshot() == before, "no advance payment on play")
	_button(target, false)
	_check(g.v.guard and g.v.reserved() == 0 and g.save.writes == writes + 1, "equip fender once")
	await _settle(free + 3)
	_check(not g.hud.hits.has("store2"), "played fender cannot be reused")


func _trade() -> void:
	g.act("tray_cargo")
	await _redraw()
	_check(g.modal == "exchange" and not g.hand.visible, "exchange replaces hand")
	var free: int = g.v.free_slots()
	_tray(free)
	await _cancel_payment()
	var writes: int = g.save.writes
	var target := _hit("store2")
	var purse := _hit("purse")
	_buy(2)
	_button(purse, true)
	_button(purse, false)
	_key(KEY_1)
	_key(KEY_ENTER)
	_check(g.exchange.dragging == -1 and g.exchange.selected == -1, "locked during deal")
	await _settle(free - 3)
	_check(g.save.writes == writes + 1 and g.v.stores == [0, 0, 1], "release buys fender once")
	await _play_fender(target)
	_click("store0")
	_check(g.exchange.selected == 0 and g.v.reserved() == 0, "select without spending")
	_click("purse")
	_check(g.exchange.dealing == 0 and g.v.stores == [1, 0, 2], "click-to-exchange")
	_check(g.v.ap == 2 and g.v.loot == 0, "trade costs no AP or loot")

	# Even if the table closes during the animation, payment is final, once.
	_key(KEY_E)
	await _redraw()
	_check(g.modal == "" and g.exchange.dealing == -1, "close safely during deal")
	_check(g.save.writes == writes + 3 and not g.exchange.is_processing(), "no delayed payment")
	var opportunity := _hit("card2")
	_button(opportunity, true)
	_check(g.v.discards.is_empty() and g.v.ap == 2, "lifting opportunity does not play it")
	_button(opportunity, false)
	await _redraw()
	_check(g.v.discards == ["捞起浮箱"], "played opportunity discarded")
	_click("decks")
	await _redraw()
	_check(g.modal == "decks" and not g.hand.visible, "inspect discard stack")
	g.act("back")
	await _redraw()


func _practice_at_sea() -> void:
	g.act("help")
	await _redraw()
	var before := _snapshot()
	_click("practice")
	await _redraw()
	_tray(4)
	var trial = g.exchange.v
	for i in 3:
		_key(KEY_1 + i)
		_check(g.exchange.selected == i and trial.reserved() == 0, "select offer %d by key" % i)
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_key(KEY_1)
	_key(KEY_KP_ENTER)
	await _settle(1)
	_check(trial.stores == [0, 0, 1], "rapid confirmations pay for one offer")
	for key in [KEY_2, KEY_3]:
		_key(key)
		_key(KEY_ENTER)
		_check(
			g.exchange.selected == -1 and trial.stores == [0, 0, 1] and not trial.guard,
			"keyboard skips unavailable offers and held cards"
		)
	_click("purse")
	_check(trial.reserved() == 3, "clicking the purse first does not spend")
	_click("store0")
	await _settle(0)
	_check(trial.stores == [1, 0, 1] and not g.hud.hits.has("purse"), "last berth spent")
	_click("store2")
	await _settle(3)
	_check(trial.guard and g.hud.hits.has("store1"), "returned chips unlock an offer")
	_click("back")
	await _redraw()
	_check(
		g.modal == "" and g.exchange.v == g.v and _snapshot() == before,
		"practice preserves the live hand, log, course and existing checkpoint"
	)


func _resume_and_play() -> void:
	await _load_again()
	_check(g.v.stores == [1, 0, 2] and g.v.guard and g.v.reserved() == 1, "trade survives reload")
	_check(g.v.discards == ["捞起浮箱"] and g.v.loot == 1 and g.v.ap == 1, "restore play once")
	await _practice_at_sea()
	g.act("tray_cargo")
	await _redraw()
	_tray(g.v.capacity - 2)
	_check(not g.hud.hits.has("store0"), "no waste or rebuy")
	var before := _snapshot()
	var held: Vector2 = g.exchange._hand(0).get_center()
	var row := _hit("store1")
	_button(held, true)
	_button(held, false)
	_button(held, true)
	_move(held, row)
	_button(row, false)
	_check(_snapshot() == before, "cannot click or drag a ration while food is full")
	_click("back")
	await _redraw()

	# Resolve a real encounter, then use the held ration once food has fallen.
	var probe := Navigation.new()
	for roll in range(1, 1000):
		probe.begin([GOAL], roll)
		if probe.step().type == "beast":
			g.nav._rng.seed = roll
			break
	g.act("step")
	g.act("skip")
	await _redraw()
	_check(
		g.v.event_key == "beast" and not g.v.guard and g.v.hull == g.v.max_hull, "fender protects"
	)
	_check(g.v.food == g.v.max_food - 1 and g.v.discards.size() == 1, "one turn and one discard")
	g.act("tray_cargo")
	await _redraw()
	var writes: int = g.save.writes
	held = _hit("store0")
	_button(held, true)
	_check(g.v.food == g.v.max_food - 1 and g.save.writes == writes, "hold ration until release")
	_button(held, false)
	_check(g.v.food == g.v.max_food and g.v.free_slots() == g.v.capacity - 1, "use ration")
	_check(g.exchange.is_processing() and g.save.writes == writes + 1, "save before chip return")
	_key(KEY_E)
	await _redraw()
	_check(g.modal == "" and not g.exchange.is_processing(), "close safely during chip return")
	_key(KEY_E)
	await _redraw()
	_tray(g.v.capacity - 1)
	_check(g.v.stores == [2, 0, 2] and not g.hud.hits.has("store0"), "ration cannot be reused")
	_check(g.save.writes == writes + 1, "reopening does not replay a return")
	await _load_again()
	_check(g.modal == "" and g.v.stores == [2, 0, 2] and not g.v.guard, "save while table open")


func _run() -> void:
	await _open()
	await _practice()
	await _launch()
	await _trade()
	await _resume_and_play()
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("exchange: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)
