extends "res://tests/resume_test.gd"
## A captain can leave the case, practise, and come back to the same live dive.
const Wrecks = preload("res://game/wrecks.gd")
const FIRST := Vector2(2, -1.5)


func _boundaries() -> void:
	var n = g.Navigation.new()
	n.estimated = FIRST
	_check(n.wreck_here() == -1, "a paper estimate cannot unlock a wreck")
	for i in Wrecks.SITES.size():
		n._position = Wrecks.SITES[i] + Vector2(.869, 0)
		_check(n.wreck_here() == i, "inside wreck %d" % i)
		n._position = Wrecks.SITES[i] + Vector2(.871, 0)
		_check(n.wreck_here() == -1, "outside wreck %d" % i)
	var old: Dictionary = g.story.pack()
	old.erase("salvage")
	old.river = 1
	var restored = g.Story.new()
	restored.salvage.found.append(4)
	restored.restore(old)
	_check(restored.river == 1 and restored.salvage == Wrecks.empty(), "pre-salvage captain")


func _press(id: String) -> void:
	await process_frame
	await process_frame
	var rect: Rect2 = g.hud.hits.get(id, Rect2())
	var point := rect.get_center()
	var ready: bool = rect.has_area() and g.hud.hit(point) == id
	_check(ready, "clickable " + id)
	if not ready:
		return
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _practice() -> void:
	var before := _models()
	var writes: int = g.save.writes
	await _press("wreck")
	_check(g.modal == "wreck", "open wreck letters")
	for i in 6:
		await _press("wreck_%d" % i)
		_check(g.salvage.book(g).index == i, "read letter %d" % i)
	g.act("wreck_start")
	_check(g.modal == "wreck" and not g.salvage.book(g).can_dive, "village is practice only")
	await _press("wreck_practice")
	var d = g.salvage.dive
	_check(g.modal == "dive" and d.profile == 5, "practice selected wreck")
	if failures:
		return
	await _press("dive_lamp")
	var chest: int = d.cards.find_custom(func(c): return c.kind == "chest")
	await _press("dive_%d" % chest)
	await _press("dive_surface")
	_check(d.done and not d.lost and d.loot > 0, "surface with practice silver")
	await _press("dive_retry")
	_check(not g.salvage.dive.done and g.salvage.dive.actions.is_empty(), "fresh practice")
	await _press("dive_back")
	_check(g.modal == "wreck", "return to letters")
	await _press("back")
	_check(g.modal == "" and _models() == before and g.save.writes == writes, "isolated practice")


func _ship() -> void:
	g.story.river = 3
	g.chart.marker = g.Chart.RIVER[3]
	g.act("river")
	g.act("agree")
	CanalFixture.finish(g)
	_check(g.story.canal.paid and not g.story.inland(), "take the brig to sea")
	g.act("wreck")
	g.act("wreck_0")
	g.act("wreck_plot")
	var ticket: Dictionary = g.ruler.slips.ticket
	_check(g.modal == "measure" and ticket.get("line") == Wrecks.ITEMS[0].clue, "measure clue")
	_check(not g.ruler.b.is_finite() and FIRST not in ticket.values(), "no automatic destination")
	g.act("back")


func _launch() -> void:
	g.act("find")
	g._on_paper(g.chart.pixel(FIRST))
	g.act("begin")
	g.nav._rng.seed = 1
	g.v._rng.seed = 1
	g.act("card4")
	g.act("card1")
	for i in 3:
		g.v.exchange(i)
	g.act("card2")
	_check(g.v.free_slots() == 0 and g.v.cards[2].used, "full hold and first opportunity played")
	g.act("step")
	g.act("wreck")
	_check(g.travelling and g.modal == "", "cannot dive during passage")
	g.act("skip")
	_check(g.story.pending and g.v.ap == 2 and not g.v.cards[2].used, "fresh hand before the fix")
	g.act("wreck")
	var book: Dictionary = g.salvage.book(g)
	_check(book.near == 0 and book.index == 0 and book.can_dive, "detect wreck before the fix")


func _reject_bad_records() -> void:
	var data: Dictionary = g.story.pack()
	var live: Dictionary = data.salvage.live[0]
	for bad in [["surface"], ["lamp", "lamp"], ["tool"], ["3"], [1]]:
		live.steps = bad
		_check(not g.Story.valid(data), "impossible live steps %s" % [bad])
	live.steps = []
	for change in [{"spent": []}, {"spent": [0, 0]}, {"found": [6]}, {"live": [live, live]}]:
		var bad: Dictionary = data.salvage.duplicate(true)
		bad.merge(change, true)
		_check(not Wrecks.valid(bad), "invalid salvage %s" % [change])


func _descent() -> void:
	# This opening reaches two seals and the cabin, then offers a risky chest.
	g.v._rng.seed = 0
	g.act("wreck_start")
	_check(g.modal == "dive" and g.v.ap == 1, "previous turn's opportunity gives no discount")
	for id in ["1", "2", "2", "tool", "2"]:
		g.act("dive_" + id)
	var d = g.salvage.dive
	_check(d.relic and d.loot > 0 and not d.done, "relic and silver at stake")
	_check(g.story.salvage.found.is_empty() and g.v.coins == 0, "nothing banked underwater")
	_check(g.story.salvage.live.size() == 1 and g.save_warning == "", "live checkpoint")
	if failures:
		return
	_reject_bad_records()
	var bookmark := FileAccess.get_file_as_bytes(path)
	var cards: Array = d.cards.duplicate(true)
	var actions: Array = d.actions.duplicate()
	var air: int = d.oxygen
	g.act("dive_back")
	g.act("back")
	var before := _models()
	var writes: int = g.save.writes
	await _press("wreck")
	g.act("wreck_1")
	g.act("wreck_start")
	_check(g.modal == "wreck" and not g.salvage.book(g).can_dive, "cannot dive at another wreck")
	for id in ["wreck_0", "wreck_practice", "dive_lamp", "dive_0", "dive_back"]:
		g.act(id)
	_check(
		g.modal == "wreck" and _models() == before and g.save.writes == writes,
		"practice during live dive"
	)
	g.act("wreck_start")
	d = g.salvage.dive
	_check(g.v.ap == 1 and d.actions == actions and d.cards == cards, "resume free after practice")
	writes = g.save.writes
	g.act("dive_0")
	_check(d.actions == actions and g.save.writes == writes, "blocked cabin never saved")
	g.act("dive_2")
	_check(d.done and d.lost and g.v.coins == 0 and g.story.salvage.found.is_empty(), "lose both")
	g.act("dive_back")
	g.act("wreck_start")
	_check(g.modal == "wreck" and not g.salvage.book(g).can_dive, "failed attempt spent")
	await _reload(bookmark)
	g.act("wreck")
	g.act("wreck_start")
	d = g.salvage.dive
	_check(g.modal == "dive" and g.v.ap == 1, "no second charge after cold start")
	_check(d.relic and d.oxygen == air and d.cards == cards and d.actions == actions, "replay")
	var silver: int = d.loot
	await _press("dive_surface")
	g.act("dive_surface")
	g.act("dive_retry")
	_check(d.done and silver > 0 and g.v.coins == silver, "direct payment exactly once")
	_check(g.v.loot == 2 and g.v.free_slots() == 0 and g.v.reserved() == 6, "full hold intact")
	_check(g.story.salvage.live.is_empty() and g.story.salvage.found == [0], "collect one relic")
	await _reload()
	g.act("wreck")
	g.act("wreck_start")
	_check(g.modal == "wreck" and g.v.coins == silver, "settled dive stays closed after restart")
	_check(g.story.pending and g.chart.marker == Vector2.ZERO, "diving does not place the ship")
	g.act("back")


func _my_mark() -> void:
	var guess := Vector2(1.18, -.38)
	var before := _models()
	g.act("wreck")
	await _press("wreck_ink")
	var ink = g.printshop
	_check(not g.desk.boat.visible, "lift boat off the ink")
	_check(g.modal == "stamp" and ink.cut == 6 and ink.label.text == "报晓号", "ready carved name")
	_check(
		not ink.anchor.is_finite() and g.chart.marks.is_empty(),
		"no true position or prefilled anchor"
	)
	g.act("back")
	_check(g.desk.boat.visible and _models() == before, "return boat without printing")
	g.act("wreck")
	g.act("wreck_ink")
	ink._print(guess)
	_check(
		g.chart.marks.back().pos == guess and g.chart.marks.back().caption,
		"stamp captain's estimate"
	)
	g.act("stamp_undo")
	_check(not g.salvage.old_mark(g.chart).is_finite(), "undo removes the index")
	ink.label.text = "报晓号"
	ink._print(guess)
	g.act("back")
	await _reload()
	g.chart.focus_on(Vector2(3, 1))
	g.act("wreck")
	_check(g.salvage.book(g).marked, "own ink survives restart")
	await _press("wreck_ink")
	_check(
		g.modal == "" and g.desk.focused and g.chart.view_center == guess,
		"find last handwritten mark"
	)
	_check(
		g.story.pending and g.chart.marker == Vector2.ZERO and g.nav.wreck_here() == 0,
		"no fix or pawn movement"
	)
	g.set_view(false)
	g.act("find")


func _second_wreck() -> void:
	g._on_paper(g.chart.pixel(FIRST))
	g._on_paper(g.chart.pixel(Vector2(4.4, -2)))
	g.act("step")
	g.act("skip")
	g.act("card2")
	_check(g.v.ap == 0 and g.v.cards[2].used, "spend both points on the opportunity")
	g.act("wreck")
	_check(g.salvage.book(g).near == 1, "second wreck in the same voyage")
	g.act("wreck_start")
	_check(g.modal == "dive" and g.v.ap == 0, "opportunity covers the dive")
	g.act("dive_lamp")
	g.act("dive_back")
	g.act("wreck_start")
	_check(g.modal == "dive" and g.salvage.dive.lit and g.v.ap == 0, "resume with no action points")
	for id in ["dive_back", "back", "retire", "confirm", "home"]:
		g.act(id)
	var state: Dictionary = g.story.salvage
	_check(state.live.is_empty() and state.spent.is_empty(), "end voyage cuts the line")
	_check(state.found == [0] and g.v.coins > 0, "keep relic and silver after losing the ship")
	_launch()
	g.act("back")
	g.act("card0")
	g.act("card3")
	g.act("wreck")
	g.act("wreck_start")
	_check(g.v.ap == 0 and not g.v.cards[2].used and g.modal == "wreck", "zero points block entry")
	_check(
		g.salvage.book(g).found == [0] and g.story.salvage.spent.is_empty(), "no charge on refusal"
	)
	_check(g.save_warning == "", "clean checkpoint on the next voyage")


func _run() -> void:
	await _open()
	_boundaries()
	await _practice()
	if not failures:
		_ship()
		_launch()
	if not failures:
		await _descent()
	if not failures:
		await _my_mark()
	if not failures:
		_second_wreck()
	g.queue_free()
	await process_frame
	if FileAccess.file_exists(path):
		_check(
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK,
			"remove test save"
		)
	print("Salvage: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
