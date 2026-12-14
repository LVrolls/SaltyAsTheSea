extends SceneTree
## A disposable captain. Push mouse events through the same viewport as gameplay.
const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
const Navigation = preload("res://game/navigation.gd")
const GOAL := Vector2(2.5, 0.0)

var path := "user://exchange-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
var g
var checks := 0
var failures := 0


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
	g.save = Save.new(path)
	root.add_child(g)
	g.set_process(false)
	await _redraw()
	_check(g.save_warning.is_empty(), "read isolated checkpoint")


func _load_again() -> void:
	_check(g.save_warning.is_empty(), "write isolated checkpoint")
	g.queue_free()
	await process_frame
	await _open()


func _hit(id: String) -> Vector2:
	if not g.hud.hits.has(id):
		_check(false, "missing mouse target " + id)
		return Vector2.ZERO
	return g.hud.hits[id].get_center()


func _button(at: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = at
	ev.pressed = down
	root.push_input(ev, true)


func _click(id: String) -> void:
	var point := _hit(id)
	_button(point, true)
	_button(point, false)


func _drag(stack: int, target: int, cancel := false) -> void:
	var start := _hit("stack%d" % stack)
	var end := _hit("store%d" % target)
	var reserve: int = g.v.reserved()
	_button(start, true)
	for i in range(1, 5):
		var motion := InputEventMouseMotion.new()
		motion.position = start.lerp(end, i / 4.0)
		motion.relative = (end - start) / 4.0
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
	_check(g.exchange.dragging == stack and g.v.reserved() == reserve, "hold until mouse up")
	if cancel:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.pressed = true
		root.push_input(key, true)
		key.pressed = false
		root.push_input(key, true)
	_button(end, false)
	_check(g.exchange.dragging == -1 and g.modal == "exchange", "release on trading table")


func _practice() -> void:
	var before: String = g.message
	_click("practice")
	await _redraw()
	_check(g.exchange.practice and g.exchange.v != g.v, "separate practice table")
	_drag(2, 2)
	g.exchange._process(1.0)
	await _redraw()
	_check(g.exchange.v.free_slots() == 1 and not g.hud.hits.has("stack1"), "limited trial hold")
	_click("resize_sample")
	await _redraw()
	_check(
		g.exchange.v.free_slots() == 5 and g.hud.hits.has("stack1"), "trial refit preserves cargo"
	)
	_click("store2")
	await _redraw()
	_check(g.exchange.v.free_slots() == 8 and g.exchange.v.guard, "practice using a card")
	_click("back")
	await _redraw()
	_check(
		g.exchange.v == g.v and g.v.runs == 0 and not g.v.guard and g.message == before,
		"practice did not change voyage"
	)
	_check(not FileAccess.file_exists(path), "practice leaves no save")


func _launch() -> void:
	g.act("river")
	g.act("agree")
	g.story.river = 3
	g.act("river")
	g.act("agree")
	g.act("page4")
	g.act("tool0")
	g._on_paper(g.chart.pixel(GOAL))
	g.act("begin")
	g.desk.set_focus(false, false)
	await _redraw()
	_check(g.v.phase == "sailing" and g.v.turn == 1, "first hand ready")


func _trade() -> void:
	g.act("tray_cargo")
	await _redraw()
	_check(g.modal == "exchange" and not g.hand.visible, "exchange replaces hand")
	var free: int = g.v.free_slots()
	_drag(0, 1)
	_check(g.v.free_slots() == free and g.exchange.dealing < 0, "wrong column refunds chips")
	_drag(1, 1, true)
	_check(g.v.stores == [0, 0, 0] and g.exchange.dealing < 0, "Escape cancels before release")

	_drag(2, 2)
	_check(g.exchange.dealing == 2 and g.v.free_slots() == free - 3, "release buys fender")
	_click("stack0")
	_check(g.exchange.dragging == -1 and g.exchange.selected == -1, "locked during deal")
	g.exchange._process(1.0)
	await _redraw()
	_check(g.exchange.dealing < 0 and not g.hud.hits.has("stack2"), "purchased stack gone")
	_click("store2")
	await _redraw()
	_check(g.v.guard and g.v.reserved() == 0 and not g.hud.hits.has("store2"), "equip fender")
	_click("store0")
	_check(g.exchange.selected == 0 and g.v.reserved() == 0, "select without spending")
	_click("stack0")
	_check(g.exchange.dealing == 0 and g.v.stores == [1, 0, 2], "click-to-exchange")
	_check(g.v.ap == 2 and g.v.loot == 0, "trade costs no AP or loot")

	# Even if the table closes during the animation, payment is final, once.
	g.act("back")
	await _redraw()
	_check(g.modal == "" and g.exchange.dealing == -1, "close safely during deal")
	_click("card2")
	await _redraw()
	_check(g.v.discards == ["捞起浮箱"], "played opportunity discarded")
	_click("decks")
	await _redraw()
	_check(g.modal == "decks" and not g.hand.visible, "inspect discard stack")
	g.act("back")
	await _redraw()


func _resume_and_play() -> void:
	await _load_again()
	_check(g.v.stores == [1, 0, 2] and g.v.guard and g.v.reserved() == 1, "trade survives reload")
	_check(g.v.discards == ["捞起浮箱"] and g.v.loot == 1 and g.v.ap == 1, "restore play once")
	g.act("tray_cargo")
	await _redraw()
	_check(not g.hud.hits.has("store0") and not g.hud.hits.has("stack0"), "no waste or rebuy")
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
	_click("store0")
	await _redraw()
	_check(g.v.food == g.v.max_food and g.v.free_slots() == g.v.capacity - 1, "use ration")
	_check(g.v.stores == [2, 0, 2] and not g.hud.hits.has("store0"), "ration cannot be reused")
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
