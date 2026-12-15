extends "res://tests/measure_test.gd"
## Drive both card cases through the viewport on one disposable captain's save.


func _captain() -> PackedByteArray:
	# The inherited snapshot includes both RNGs, the undo stack and even
	# identical checkpoint rewrites. Also check the on-disk captain and UI.
	return var_to_bytes(
		[
			_snapshot(),
			FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "",
			game.action_result,
			game.chart.official,
			game.chart.passage,
			game.desk.focused,
			is_same(game.chart.route, game.nav.route),
		]
	)


func _tap(code: Key) -> void:
	# Consecutive events can arrive before the next HUD draw.
	var event := InputEventKey.new()
	event.keycode = code
	for down in [true, false]:
		event.pressed = down
		root.push_input(event, true)


func _rows(expected: Array) -> void:
	var indices := []
	for id in game.hud.hits:
		if id.begins_with("slip"):
			indices.append(int(id.substr(4)))
	indices.sort()
	_check(indices == expected, "visible discard indices %s, got %s" % [expected, indices])


func _review(index: int) -> void:
	var v = game.deck.v
	var slip: Dictionary = v.slips[index]
	var page: Dictionary = game.deck.record()
	_check(
		(
			game.deck.selected == index
			and page.card.title == v.discards[index]
			and page.event == slip.get("event", "")
			and page.turn == slip.get("turn", 0)
			and page.clue == slip.get("clue", "")
		),
		"review shows only the original evidence for discard %d" % index
	)
	_check(
		not game.hud.hits.has("try_play") and not game.hud.hits.has("try_pass"),
		"history is read-only"
	)


func _opening_hand() -> void:
	var v = game.deck.v
	_check(
		(
			game.modal == "decks"
			and game.deck.practice
			and v != game.v
			and game.deck.selected == -1
			and v.turn == 1
			and v.event_key == "start"
			and v.cards[2].key == "flotsam"
			and v.ap == 2
			and v.loot == 0
			and v.discards.is_empty()
			and v.slips.is_empty()
		),
		"practice starts with an independent, unspent first hand"
	)
	_rows([])


func _trial_turn(play: bool) -> void:
	var v = game.deck.v
	var turn: int = v.turn
	var key: String = v.cards[2].key
	var title: String = v.cards[2].title
	var source: String = v.event_key
	var clue: String = v.draw_clue
	var previous := var_to_bytes(v.slips)
	await _choose("try_play" if play else "try_pass")
	if turn == 1 and play and game.hud.hits.has("try_play"):
		# Second press of an OS double-click may arrive after the new hand draws.
		var second := InputEventMouseButton.new()
		second.position = game.hud.hits.try_play.get_center()
		second.button_index = MOUSE_BUTTON_LEFT
		second.double_click = true
		second.pressed = true
		root.push_input(second, true)
		_button(second.position, false)
		await _redraw()
	_check(
		v.turn == turn + 1 and v.ap == 2 and game.deck.selected == -1,
		"deal exactly one new hand after practice turn %d" % turn
	)
	_check(
		v.discards.size() == turn and v.slips.size() == turn and v.discards.back() == title,
		"one title and receipt per practice turn %d" % turn
	)
	if v.slips.size() != turn:
		return
	var slip: Dictionary = v.slips.back()
	_check(
		(
			slip.turn == turn
			and slip.key == key
			and slip.event == source
			and slip.played == play
			and slip.clue == clue
			and (slip.detail.begins_with(title) if play else slip.detail.is_empty())
			and var_to_bytes(v.slips.slice(0, turn - 1)) == previous
		),
		"record the outgoing card, its own clue and result on turn %d" % turn
	)


func _browse() -> void:
	_rows(range(1, 7))
	await _choose("older_cards")
	_rows([0])
	await _choose("slip0")
	_review(0)
	await _choose("newer_cards")
	_rows(range(1, 7))
	await _choose("slip6")
	_review(6)
	await _key(KEY_RIGHT, true)
	_check(game.deck.selected == -1, "right returns to the live hand")
	await _key(KEY_LEFT, true)
	_check(game.deck.selected == 6, "key echo does not skip a receipt")
	for i in 6:
		_tap(KEY_LEFT)
	await _redraw()
	_check(game.deck.selected == 0, "rapid navigation crosses the page boundary")
	_rows([0])
	await _key(KEY_RIGHT)
	_check(game.deck.selected == 1, "right crosses back to the newer page")
	_rows(range(1, 7))
	await _choose("current_hand")
	_check(game.deck.selected == -1, "current hand button returns to port")


func _village() -> void:
	var before := _captain()
	await _key(KEY_D, true)
	_opening_hand()
	await _trial_turn(true)
	var v = game.deck.v
	_check(
		(
			v.event_key == "fish"
			and v.loot == 1
			and v.food == v.max_food - 1
			and v.slips[0].detail.contains("货物 +1")
		),
		"collect the crate, spend one ration and encounter fish"
	)
	for i in 6:
		await _trial_turn(false)
	_check(v.turn == 8 and v.event_key == "port" and v.loot == 1, "reach port by surveying")
	var history := var_to_bytes(Save._capture(v, Save.VOYAGE))
	await _browse()
	_check(history == var_to_bytes(Save._capture(v, Save.VOYAGE)), "browsing never replays cards")
	await _choose("try_reset")
	_opening_hand()
	await _trial_turn(false)
	_check(
		game.deck.v.event_key == "fish" and game.deck.v.loot == 0,
		"survey instead of collecting the crate"
	)
	await _choose("slip0")
	await _key(KEY_ESCAPE)
	_check(game.modal == "", "Escape closes directly from history")
	await _choose("try_decks")
	_opening_hand()
	await _click(OUTSIDE, MOUSE_BUTTON_RIGHT)
	_check(game.modal == "", "right click closes the trial")
	_tap(KEY_D)
	_tap(KEY_D)
	await _redraw()
	_check(
		game.modal == "" and _captain() == before and not FileAccess.file_exists(path),
		"practice and rapid toggles leave the village and disk untouched"
	)


func _launch() -> void:
	await _river()
	await _key(KEY_TAB)
	game.desk.set_focus(true, false)
	await _choose("tool3")
	await _click(_paper(B))
	await _key(KEY_D)
	_check(game.modal == "mark" and game.hud.focus_text.text == "D", "D types in a chart label")
	await _choose("mark_ok")
	await _choose("tool9")
	await _click(_paper(A))
	await _choose("tool0")
	await _key(KEY_SPACE)
	game.desk.set_focus(false, false)
	await _redraw()
	_check(
		(
			game.hand.visible
			and game.v.turn == 1
			and game.v.slips.is_empty()
			and game.chart.route == [GOAL]
			and is_same(game.chart.route, game.nav.route)
			and game.chart.marks[0].name == "D"
			and game.chart.pins.size() == 1
			and game.chart.strokes.size() == 1
		),
		"launch a fresh voyage with the planned leg and marked chart"
	)


func _live_case() -> void:
	_check(
		(
			game.modal == "decks"
			and not game.deck.practice
			and game.deck.v == game.v
			and game.deck.selected == -1
			and not game.hand.visible
			and not game.tray.visible
		),
		"show the actual hand without exposing the controls underneath"
	)
	for id in ["try_play", "try_pass", "try_reset", "card2", "step"]:
		_check(not game.hud.hits.has(id), "no live action " + id)
	var page: Dictionary = game.deck.record()
	_check(
		(
			page.turn == game.v.turn
			and page.event == game.v.event_key
			and page.clue == game.nav.hint
			and page.card == game.v.cards[2]
			and not is_same(page.card, game.v.cards[2])
		),
		"show a copy of the dealt opportunity and the current lookout"
	)
	_rows(range(game.v.discards.size()))


func _capture_input() -> void:
	var before := _captain()
	var at: Vector2 = game.hud.hits.card2.get_center()
	_button(at, true)
	_tap(KEY_D)
	_check(game.hand.held == 2 and game.modal == "", "held card owns keyboard input")
	_tap(KEY_ESCAPE)
	_button(at, false)
	_tap(KEY_D)
	_button(at, true)
	_button(at, false)
	await _redraw()
	_live_case()
	for action in ["try_play", "try_pass", "try_reset"]:
		game.act(action)
	for key in [KEY_LEFT, KEY_RIGHT, KEY_1, KEY_3, KEY_SPACE, KEY_F, KEY_TAB, KEY_M, KEY_E]:
		_tap(key)
	await _key(KEY_Z, false, true)
	_check(game.deck.selected == -1 and game.modal == "decks", "no future card or shortcut leak")
	await _key(KEY_D)
	_check(
		game.hand.visible and game.hand.held == -1 and game.modal == "" and before == _captain(),
		"stale card hit and shortcuts cannot spend resources, move, undo or write"
	)


func _at_sea() -> void:
	await _capture_input()
	await _choose("card2")
	_check(game.v.ap == 1 and game.v.loot == 1 and game.v.slips.size() == 1, "live play once")
	var first: Dictionary = game.v.slips[0].duplicate()
	_check(first.played and first.detail == game.v.note, "capture the actual play feedback")
	var before := _captain()
	# A private copy predicts the next encounter and card from the pre-browse state.
	var nav = game.Navigation.new()
	var v = game.Voyage.new()
	Save._restore(Save._capture(game.nav, Save.NAV).duplicate(true), nav, Save.NAV)
	Save._restore(Save._capture(game.v, Save.VOYAGE).duplicate(true), v, Save.VOYAGE)
	v.advance(nav.step())
	await _choose("decks")
	_live_case()
	await _choose("slip0")
	_review(0)
	await _key(KEY_ESCAPE)
	await _choose("card2")
	_live_case()
	await _key(KEY_D)
	await _choose("tray_ap")
	_live_case()
	await _key(KEY_LEFT)
	await _choose("current_hand")
	await _choose("back")
	_check(before == _captain() and game.can_sail(), "all three entry points preserve the plan")
	await _choose("help")
	before = _captain()
	await _choose("try_decks")
	_opening_hand()
	await _trial_turn(false)
	await _key(KEY_D)
	_check(
		game.hand.visible and game.can_sail() and before == _captain(),
		"manual rehearsal at sea restores the spent hand, shared route and checkpoint"
	)
	await _choose("step")
	await _key(KEY_D)
	_check(game.modal == "" and game.travelling, "D cannot reveal the next hand during transit")
	await _choose("skip")
	_check(
		(
			game.story.pending
			and game.v.slips == [first]
			and game.v.cards == v.cards
			and game.nav.hint == nav.hint
			and game.v.event_key == v.event_key
			and game.v._rng.state == v._rng.state
			and game.nav._rng.state == nav._rng.state
		),
		"same next encounter and hand as an uninspected voyage, without duplicate discard"
	)
	before = _captain()
	await _key(KEY_D)
	_live_case()
	await _key(KEY_LEFT)
	_review(0)
	await _key(KEY_D)
	_check(game.story.pending and _captain() == before, "reading leaves manual placement pending")
	await _key(KEY_D)
	await _choose("slip0")
	await _reopen()
	var clue: String = game.v.draw_clue
	var source: String = game.v.event_key
	_check(game.v.slips == [first] and clue == nav.hint, "reload the first slip and current clue")
	await _click(_paper(GOAL))
	await _click(_paper(Vector2.ZERO))
	await _key(KEY_1)
	await _choose("step")
	await _choose("skip")
	var passed: Dictionary = game.v.slips[1]
	_check(
		(
			game.v.event_key == "port"
			and game.v.slips[0] == first
			and not passed.played
			and passed.turn == 2
			and passed.event == source
			and passed.detail.is_empty()
			and passed.clue == clue
			and passed.clue != game.nav.hint
		),
		"survey discards the outgoing card with its original clue on the return leg"
	)


func _legacy() -> void:
	# Recreate a title-only checkpoint in the same envelope the game reads.
	var data := Save._read_checked(path, Save.VERSION)
	data.voyage.erase("slips")
	data.voyage.erase("draw_clue")
	var bytes := var_to_bytes(data)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_32(Save.MAGIC)
	file.store_32(Save.VERSION)
	file.store_buffer(Save._digest(bytes))
	file.store_buffer(bytes)
	file.close()
	var digest := FileAccess.get_sha256(path)
	await _reopen()
	_check(
		game.v.slips == [{}, {}] and game.v.discards == data.voyage.discards,
		"older titles remain readable without fabricating outcomes or clues"
	)
	await _key(KEY_D)
	_live_case()
	await _choose("slip0")
	_review(0)
	await _key(KEY_RIGHT)
	_review(1)
	await _key(KEY_ESCAPE)
	_check(game.save.writes == 0 and FileAccess.get_sha256(path) == digest, "no migration write")
	await _key(KEY_3)
	await _reopen()
	_check(
		(
			game.v.slips.slice(0, 2) == [{}, {}]
			and game.v.slips.size() == 3
			and game.v.slips[2].played
			and game.v.slips[2].event == "port"
		),
		"new play persists beside title-only history"
	)
	await _choose("dock")
	_check(game.v.phase == "banked" and game.v.slips.is_empty(), "settlement clears history")


func _run() -> void:
	path = "user://deck-case-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	await _open()
	await _village()
	await _launch()
	await _at_sea()
	await _legacy()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("deck case: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)
