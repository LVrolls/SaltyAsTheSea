extends "res://tests/measure_test.gd"
## Run the drill and real crossings through the same viewport, with a private save.

const Nav = preload("res://game/navigation.gd")
const FIXES := [Vector2(2, 1), Vector2(4, 0), Vector2(4, -2)]
var _original: PackedByteArray
var _view: PackedByteArray


func _captain() -> PackedByteArray:
	# The inherited snapshot includes both RNGs, the undo stack and every save attempt.
	return var_to_bytes(
		[
			_snapshot(),
			FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null,
			game.nav.legs,
			is_same(game.nav.route, game.chart.route),
			game.chart.official,
			game.chart.passage,
			game.action_result,
			game.travelling,
			game.previewing,
			game._hour(),
			game._clock,
		]
	)


func _seat() -> PackedByteArray:
	var desk = game.desk
	return var_to_bytes(
		[
			desk.focused,
			desk.camera.transform,
			desk.camera.fov,
			desk.boat.transform,
			desk.boat.visible,
			desk.village.visible,
			desk.harbor.visible,
			desk.watch.hour,
			desk.watch.soft,
			desk.scenery.cabin._stage,
			game._thunder,
			game.chart.visible,
			game.chart.planning,
			game.hand.visible,
			game.hand.held,
			game.tray.visible,
			game.hidden_ui,
		]
	)


func _effects() -> Vector4:
	var squall = game.squall
	return Vector4(squall.rain, squall.impact, absf(squall.roll), squall.surge)


func _settled(label: String) -> void:
	var desk = game.desk
	_check(_effects() == Vector4.ZERO, label + " clears rain, impact, roll and surge")
	_check(desk.watch.flash == 0. and desk.watch.shadow == 0., label + " clears the strike")
	_check(
		not game.squall.spray.visible and not game.squall.creature.visible,
		label + " removes spray and arms"
	)
	_check(
		(
			desk.boat.get_node("Vessel").transform.is_equal_approx(Transform3D.IDENTITY)
			and desk._stationery.get_node("Coins").visible
			and desk._materials._swing == 0.
			and desk._materials._draught == 0.
		),
		label + " returns the ship, loose coins and instruments to rest"
	)


func _enter(source := "key") -> void:
	_view = _seat()
	if source == "help":
		await _choose("help")
		for id in ["preview", "soft_light", "back"]:
			var button: Rect2 = game.hud.hits.get(id, Rect2())
			_check(game.hud.hit(button.get_center()) == id, "manual still offers " + id)
	_original = _captain()
	if source == "key":
		await _key(KEY_B, true)
	else:
		await _choose("trial")
	var trial = game.trial
	_check(
		game.modal == "trial" and trial.running and trial.leg == 0 and not trial.passed,
		"start the first leg on entry"
	)
	_check(
		(
			trial.sheet != null
			and trial.sheet != game.chart
			and trial.sheet.visible
			and not game.chart.visible
			and trial.sheet.get_viewport() == game.desk.viewport
			and trial.sheet.scale == game.chart.scale
		),
		"only the independent trial sheet is visible on the paper"
	)
	_check(not game.hand.visible and not game.tray.visible, "stow the live hand and tray")
	for id in ["river", "begin", "step", "card2", "tool9", "atlas"]:
		_check(not game.hud.hits.has(id), "hide underlying action " + id)
	_check(_captain() == _original, "entry leaves the captain untouched")


func _returned(label: String) -> void:
	_check(
		game.modal == "" and not game.trial.running and game.trial.sheet == null,
		label + " closes the trial and discards its sheet"
	)
	_settled(label)
	_check(_seat() == _view, label + " restores the view, pieces, watch and hand")
	_check(_captain() == _original, label + " preserves voyage, ink, undo and save bytes")


func _trial_point(at: Vector2) -> Vector2:
	var sheet = game.trial.sheet
	var point: Vector2 = game.desk.screen_for(sheet.pixel(at))
	_check(sheet.contains(at) and game.hud.hit(point) == "", "trial paper free at %s" % at)
	return point


func _guess(at: Vector2) -> void:
	await _click(_trial_point(at))
	_check(
		game.trial.guess.distance_to(at) < .001 and game.trial.sheet.marker == game.trial.guess,
		"trial guess placed at %s" % at
	)


func _trial_ink() -> void:
	var sheet = game.trial.sheet
	var before := var_to_bytes(sheet.strokes)
	var count: int = sheet.strokes.size()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.shift_pressed = true
	press.position = _trial_point(A)
	root.push_input(press, true)
	var end := _trial_point(B)
	_move(press.position, end)
	await _key(KEY_SPACE)
	_check(not game.trial.passed and sheet.draft.size() == 2, "finish drawing before confirming")
	_button(end, false)
	await _redraw()
	_check(
		(
			sheet.strokes.size() == count + 1
			and sheet.strokes[-1][0].distance_to(A) < .001
			and sheet.strokes[-1][-1].distance_to(B) < .001
			and _captain() == _original
		),
		"Shift draws only on the trial chart"
	)
	await _click(end, MOUSE_BUTTON_RIGHT)
	await _click(end, MOUSE_BUTTON_RIGHT)
	_check(
		var_to_bytes(sheet.strokes) == before and _captain() == _original,
		"undo stops before the completed leg and the captain's ink"
	)


func _village() -> void:
	await _enter("button")
	var trial = game.trial
	game._process(.1)
	_check(
		is_equal_approx(trial.elapsed, .1) and _captain() == _original,
		"the game advances the trial clock independently"
	)
	var initial: Vector2 = trial.guess
	await _click(game.desk.screen_for(trial.sheet.pixel(FIXES[0])))
	_check(trial.running and trial.guess == initial, "ignore paper clicks while sailing")
	await _key(KEY_H, true)
	_check(game.hidden_ui and game.hud.hits.is_empty(), "hide controls during a trial crossing")
	await _key(KEY_SPACE, true)
	_check(
		not trial.running and not trial.passed and trial.leg == 0 and not game.hidden_ui,
		"skip stops at the fix and restores the controls"
	)
	_settled("trial skip")
	await _key(KEY_ENTER)
	_check(not trial.passed and trial.misses == 0, "confirmation needs a manual guess")
	await _guess(Vector2(-1, 1))
	await _key(KEY_ENTER)
	_check(
		not trial.passed and not trial.running and trial.leg == 0 and trial.misses == 1,
		"retry a missed fix"
	)
	await _guess(trial.sheet.last_target)
	await _key(KEY_ENTER)
	_check(
		not trial.passed and trial.reply.contains("船底") and trial.misses == 2,
		"a ship over the target receives a bearing relative to its base"
	)
	await _key(KEY_R)
	_check(
		(
			trial.running
			and trial.leg == 0
			and not trial.guess.is_finite()
			and trial.sheet.marker == Vector2.ZERO
		),
		"replay from the same origin without a stale guess"
	)
	await _choose("trial_next")
	await _guess(FIXES[0])
	await _key(KEY_SPACE, true)
	_check(trial.passed and trial.leg == 0, "a held Space cannot skip the result")
	await _key(KEY_SPACE, true)
	_check(trial.running and trial.leg == 1, "advance once")
	for frame in 100:
		trial.tick(.05)
		if game.squall.impact > .75:
			break
	_check(
		(
			trial.running
			and game.squall.spray.visible
			and game.squall.creature.visible
			and game.desk.watch.flash > 0.
			and game._thunder
		),
		"exit during a live monster strike"
	)
	await _key(KEY_B, true)
	_returned("B during the second leg")
	_check(not FileAccess.file_exists(path), "no village save created")


func _port() -> void:
	await _river()
	await _key(KEY_TAB)
	game.desk.set_focus(true, false)
	await _choose("tool2")
	var start := _paper(A)
	var end := _paper(B)
	_button(start, true)
	_move(start, end)
	var before := _captain()
	await _key(KEY_B)
	_check(
		game.modal == "" and game.chart.draft.size() == 2 and _captain() == before,
		"the pen retains an unfinished stroke"
	)
	await _key(KEY_ESCAPE)
	_button(end, false)
	await _choose("tool3")
	await _click(_paper(B))
	await _key(KEY_B)
	_check(game.modal == "mark" and game.hud.focus_text.text == "B", "B types in a label")
	await _choose("mark_ok")
	var box: Vector2 = game.hud.hits.tool11.get_center()
	_button(box, true)
	_move(box, _paper(A))
	await _key(KEY_B)
	_check(game.modal == "" and game.pieces._kind == 3, "a piece from the box keeps focus")
	await _key(KEY_ESCAPE)
	_button(box, false)
	await _redraw()
	await _choose("tool11")
	await _click(_paper(A))
	await _choose("tool0")
	var pin := _paper(A)
	_button(pin, true)
	await _key(KEY_B)
	_check(game.modal == "" and game._drag == 0, "a held counter owns the pointer")
	await _key(KEY_ESCAPE)
	_button(pin, false)
	await _redraw()
	_check(
		(
			game.chart.route == [GOAL]
			and game.chart.strokes.size() == 1
			and game.chart.marks.size() == 1
			and FileAccess.file_exists(path)
		),
		"planned course, river ink and label predate the drill"
	)
	await _enter()
	await _key(KEY_SPACE)
	await _guess(FIXES[0] + Vector2(.4, 0.))
	await _choose("trial_next")
	_check(not game.trial.passed and game.trial.misses == 1, "reject a fix outside tolerance")
	await _guess(FIXES[0])
	var point := _trial_point(A)
	_button(point, true)
	_move(point, _trial_point(B))
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_button(point, false)
	await _redraw()
	_check(
		game.trial.guess == FIXES[0] and game.trial.sheet.marker == FIXES[0],
		"focus loss cancels a drag and a late release"
	)
	await _choose("trial_next")
	_check(game.trial.passed, "correct the fix without replaying")
	await _key(KEY_SPACE)
	await _key(KEY_SPACE)
	_button(point, true)
	await _key(KEY_ESCAPE)
	_button(point, false)
	await _redraw()
	_returned("Escape over the focused port chart")


func _hand() -> void:
	await _key(KEY_SPACE)
	game.desk.set_focus(false, false)
	await _redraw()
	var before := _captain()
	var card: Vector2 = game.hud.hits.card2.get_center()
	_button(card, true)
	await _key(KEY_B)
	_check(game.modal == "" and game.hand.held == 2, "a held card owns the pointer")
	await _key(KEY_ESCAPE)
	_button(card, false)
	await _redraw()
	_check(_captain() == before, "cancel without playing the card")
	await _choose("card0")
	_check(game.can_sail(), "ready to sail before trial")
	await _enter("button")
	for key in [KEY_1, KEY_2, KEY_3, KEY_TAB, KEY_F, KEY_D, KEY_M, KEY_R, KEY_L, KEY_P, KEY_G]:
		await _key(key)
	await _key(KEY_Z, false, true)
	await _click(card)
	_check(
		game.modal == "trial" and game.trial.running and _captain() == _original,
		"block live shortcuts and cards"
	)
	await _key(KEY_ESCAPE)
	_returned("Escape at sea")


func _seed_for(kind: String) -> void:
	# Choose a reproducible roll from the actual departure state, without dealing
	# an encounter by hand or advancing the live navigator during the search.
	var state := Save._capture(game.nav, Save.NAV)
	var nav := Nav.new()
	for roll in range(1, 1000):
		Save._restore(state.duplicate(true), nav, Save.NAV)
		nav._rng.seed = roll
		if nav.step().type == kind:
			game.nav._rng.seed = roll
			return
	_check(false, "no reachable " + kind + " on this leg")


func _cross(kind: String, target: Vector2, skip: bool) -> void:
	if game.story.pending:
		await _click(_paper(game.chart.last_target))
		await _click(_paper(target))
		await _choose("card0")
	_check(game.can_sail() and game.chart.route == [target], "ready for " + kind)
	_seed_for(kind)
	var marker: Vector2 = game.chart.marker
	var turn: int = game.v.turn
	await _choose("step" if skip else "cruise")
	await _key(KEY_B)
	_check(
		(
			game.modal == ""
			and game.travelling
			and game.cruising == (not skip)
			and game.v.event_key == kind
		),
		kind + " in transit"
	)
	if not game.travelling:
		return
	var resolved := _snapshot()
	var peak := Vector4.ZERO
	var flash := 0.
	var shadow := 0.
	var bank := 0.
	# Sample the approach and stop while the wave or the arms are over the desk.
	for frame in 65:
		game._process(game._duration * .01)
		peak = peak.max(_effects())
		flash = maxf(flash, game.desk.watch.flash)
		shadow = maxf(shadow, game.desk.watch.shadow)
		bank = maxf(bank, absf(game.desk.camera.rotation_degrees.z))
	_check(
		(
			peak.z > 0.
			and game.squall.spray.visible
			and not game.desk._stationery.get_node("Coins").visible
			and not game.desk.boat.get_node("Vessel").transform.is_equal_approx(
				Transform3D.IDENTITY
			)
		),
		kind + " wets the table and rocks the casting"
	)
	_check(is_zero_approx(bank) == game.desk.watch.soft, "soft light disables camera roll")
	_check(game.squall.creature.visible == (kind == "beast"), "arms only during a beast encounter")
	if kind == "storm":
		_check(peak.x > .5 and peak.w == 0. and shadow == 0., "storm rain without a monster")
	else:
		_check(peak.w > .45 and peak.y > 0. and shadow > .9, "creature, spray and shadow")
		_check((flash == 0.) if game.desk.watch.soft else (flash > .9), "respect reduced flash")
	_check(
		game.chart.passage == [target] and _snapshot() == resolved,
		"only the planned line is shown and animation does not resolve another turn"
	)
	if skip:
		await _choose("skip")
	else:
		for frame in 40:
			if not game.travelling:
				break
			game._process(game._duration * .01)
		await _redraw()
	_settled(kind + " arrival")
	_check(
		not game.travelling and not game.cruising and game.chart.passage.is_empty(),
		"clear passage on arrival"
	)
	_check(
		(
			game.story.pending
			and game.chart.marker == marker
			and game.nav.estimated == marker
			and game.nav._position != marker
			and game.chart.last_target == target
			and game.v.turn == turn + 1
			and _snapshot() == resolved
		),
		"the captain must still place the ship after " + kind
	)


func _complete() -> void:
	await _enter()
	var trial = game.trial
	var flash := 0.
	for i in FIXES.size():
		var origin: Vector2 = Vector2.ZERO if i == 0 else FIXES[i - 1]
		var target: Vector2 = origin + trial.LEGS[i]
		_check(
			(
				trial.running
				and trial.leg == i
				and not trial.passed
				and not trial.guess.is_finite()
				and trial.sheet.marker == origin
				and trial.sheet.route == [target]
			),
			"new leg %d" % i
		)
		var peak := Vector4.ZERO
		for frame in 400:
			if not trial.running:
				break
			trial.tick(.05)
			peak = peak.max(_effects())
			flash = maxf(flash, game.desk.watch.flash)
		await _redraw()
		_check(
			(
				not trial.running
				and not trial.passed
				and trial.sheet.marker == origin
				and trial.sheet.last_target == target
				and trial.sheet.route.is_empty()
			),
			"wait for the player's fix %d" % i
		)
		_check((peak.x > .5) == (i < 2) and peak.z > 0., "rain and swell on leg %d" % i)
		_check(
			(peak.y > .9) == (i == 1) and (peak.w > .5) == (i == 1),
			"only the middle leg has a creature"
		)
		_settled("trial arrival %d" % i)
		await _guess(FIXES[i])
		if i == 1:
			await _trial_ink()
		await _key(KEY_ENTER if i != 1 else KEY_SPACE, true)
		_check(trial.passed and trial.leg == i, "accept fix %d and wait" % i)
		_check(game.hud.hits.has("trial_print") == (i == 2), "print only after the last fix")
		if i == 2:
			var print_button: Rect2 = game.hud.hits.get("trial_print", Rect2())
			_check(game.hud.hit(print_button.get_center()) == "trial_print", "print is reachable")
		_check(
			(
				trial.sheet.strokes.size() == i + 1
				and trial.sheet.strokes[-1] == PackedVector2Array([origin, FIXES[i]])
				and trial.sheet.marks.size() == i + 2
			),
			"record the leg and one seal"
		)
		_check(trial.sheet.marks[-1].pos == FIXES[i], "seal goes on the accepted fix")
		_check(_captain() == _original, "trial fix %d leaves the pending voyage untouched" % i)
		await _key(KEY_SPACE, true)
	_check(flash == 0., "soft light prevents flashes throughout the drill")
	_returned("third successful fix")


func _print_margin() -> void:
	var proof := preload("res://game/trial_sheet.gd").new()
	var margin := Rect2(125, 98, 242, 147)
	proof.strokes.append(PackedVector2Array(FIXES))
	_check(not proof._has_notes(margin), "the route leaves the certificate area free")
	proof.strokes.append(PackedVector2Array([Vector2(-7.25, -2.), Vector2(-2., -2.)]))
	_check(proof._has_notes(margin), "protect even a line crossing between two outside points")
	proof.free()


func _run() -> void:
	_print_margin()
	path = "user://squall-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	await _open()
	# Advance crossings and trials explicitly so frame rate cannot move a checkpoint.
	game.set_process(false)
	await _village()
	await _port()
	await _hand()
	await _cross("storm", GOAL, true)
	await _cross("beast", Vector2(4.5, 0), false)
	await _enter("help")
	await _choose("back")
	_returned("manual trial button")
	await _choose("help")
	await _choose("soft_light")
	await _choose("back")
	_check(game.desk.watch.soft, "enable soft light")
	await _cross("beast", Vector2(4.5, -2), true)
	await _complete()
	var saved := _simulation()
	var ink := var_to_bytes(Save._capture(game.chart, Save.CHART))
	await _reopen()
	_check(
		game.story.pending and game.desk.watch.soft and _simulation() == saved,
		"reload the real pending voyage with soft light"
	)
	_check(
		(
			var_to_bytes(Save._capture(game.chart, Save.CHART)) == ink
			and game.nav.estimated == game.chart.marker
			and is_same(game.nav.route, game.chart.route)
		),
		"reload the same ink, pieces, unconfirmed position and shared course"
	)
	_settled("reload")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("squall: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)
