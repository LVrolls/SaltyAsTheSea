extends "res://tests/hand_test.gd"
## Real keyboard and pointer input, including the labels printed by the live HUD.
## godot --headless --path . --script res://tests/sea_flow_test.gd


class DeckHud:
	extends "res://ui/hud.gd"
	var printed := {}

	func _table() -> void:
		printed.clear()
		super._table()

	func _type(
		x: float,
		y: float,
		t: String,
		sz: int,
		c: Color = WHITE,
		width: float = 360,
		align: int = 0,
		bold := false
	) -> void:
		printed[t] = y
		super._type(x, y, t, sz, c, width, align, bold)

	func shows(s: String) -> bool:
		for label: String in printed:
			if label.contains(s):
				return true
		return false


func _at(east: float) -> Vector2:
	return g.desk.screen_for(g.chart.pixel(Vector2(east, 0)))


func _click(pos: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_press(pos, true, button)
	_press(pos, false, button)


func _button(id: String) -> void:
	_check(g.hud.hits.has(id), "visible " + id)
	if g.hud.hits.has(id):
		var point: Vector2 = g.hud.hits[id].get_center()
		_check(g.hud.hit(point) == id, "unobstructed " + id)
		_click(point)


func _undo() -> void:
	_click(Vector2(800, 500), MOUSE_BUTTON_RIGHT)


func _drag(from_east: float, to_east: float) -> void:
	var end := _at(to_east)
	_press(_at(from_east), true)
	_move(end)
	_press(end, false)


func _finish_leg() -> void:
	_check(g.travelling, "leg started")
	_key(KEY_SPACE)
	await _redraw()
	_check(not g.travelling and g.story.pending, "skip ends only the current animation")


func _first_chart() -> void:
	var course: Array = g.chart.route.duplicate()
	var start: Vector2 = g.chart.marker
	_click(_at(2))
	await _redraw()
	_check(
		(
			g.hud.shows("向东 2.0 海里")
			and is_equal_approx(g.remaining(), 2.)
			and g.chart.marker == start
			and g.v.ap == 2
			and g.nav.distance == 0.
		),
		"click the paper to revise the plan without moving or spending"
	)
	_undo()
	_key(KEY_R)
	g.desk.set_focus(true, false)
	await _redraw()
	_check(
		g.hud.shows("红圈是本段目标") and not g.hud.shows("红叉"),
		"no previous target on the first ruler page"
	)
	_drag(0, 2.5)
	await _redraw()
	_button("rule_ink")
	await _redraw()
	_check(
		(
			g.hud.shows("青线已落墨")
			and g.hud.shows("原航线保留")
			and g.chart.strokes.size() == 1
			and g.chart.route == course
			and g.nav.route == course
		),
		"drawing over a planned leg keeps ink and course separate"
	)
	_button("rule_undo")
	_key(KEY_ESCAPE)
	g.desk.set_focus(false, false)
	await _redraw()
	_check(g.chart.strokes.is_empty() and g.chart.route == course, "undo just the ruler stroke")


func _launch(reverse: bool) -> void:
	g = Table.instantiate()
	g.hud.free()
	g.hud = DeckHud.new()
	g.save = Save.new(slot)
	g.story.river = 4
	g.story.briefed = true
	g.story.ship = 1
	if reverse:
		g.chart.route.append(Vector2(2.5, 0))
	root.add_child(g)
	await _redraw()
	if not reverse:
		_check(
			g.hud.shows("点虚线圈内选目标") and g.hud.shows("灯塔港") and not g.hud.hits.has("begin"),
			"an unplanned first departure explains how to set a target"
		)
		_button("npc1")
		await _redraw()
		_check(g.modal == "talk" and g.hud.shows("拾贝滩"), "first pilot explains the near coast")
		_button("agree")
		await _redraw()
		_click(_at(2.5))
		await _redraw()
	_check(
		g.hud.shows("首段向东") and g.hud.shows("点圈内改线") and g.hud.hits.has("begin"),
		"pre-drawn and new courses have the same editable plan"
	)
	_key(KEY_SPACE)
	g.nav._rng.seed = 1
	g.v._rng.seed = 1
	await _redraw()
	_check(g.v.turn == 1 and g.hand.visible, "first hand")
	_check(
		(
			g.hud.shows("本段目标")
			and g.hud.shows("点圈内改线")
			and g.hud.shows("可按 3 捞起浮箱")
			and g.hud.shows("花行动点出牌后，空格航行")
			and not g.hud.shows("航后摆船")
		),
		"opening key, optional card and sailing control are distinct"
	)
	if reverse:
		await _first_chart()
	var before := _snapshot()
	_button("helm_help")
	_check(_snapshot() == before and not g.blocked_hint.is_empty(), "wheel explains a blocked move")
	_key(KEY_F)
	_key(KEY_SPACE)
	await _redraw()
	_check(
		_snapshot() == before and g.blocked_hint.contains("捞起浮箱") and g.hud.shows(g.blocked_hint),
		"starter requires a paid card"
	)
	_key(KEY_4)
	await _redraw()
	_check(_snapshot() == before and g.hud.shows("补给已满"), "explain blocked card without spending")
	# Seed 1 fails the scout roll. The same two messages must survive either order.
	_key(KEY_2 if reverse else KEY_1)
	await _redraw()
	_check(
		g.v.ap == 1 and g.can_sail() and g.hud.shows("不耗行动点") and not g.hud.shows("可按 3"),
		"a different paid card is enough, even with an action left"
	)
	_key(KEY_1 if reverse else KEY_2)
	await _redraw()
	var labels: Dictionary = g.hud.printed
	var sight: String = g.story.sight
	var result: String = g.action_result
	_check(result.contains("侦查失败") and not sight.is_empty(), "scout failure and survey retained")
	var rows := []
	for line in [sight.get_slice(" · ", 0), sight.get_slice(" · ", 1), result]:
		_check(labels.has(line) and labels[line] not in rows, "separate printed line for " + line)
		rows.append(labels.get(line))
	_check(
		g.can_sail() and g.hud.hits.has("step") and g.v.ap == 0, "sailing costs no action points"
	)
	_check(g.hud.shows("向东航行"), "confirm direction from the drawn course before sailing")
	_key(KEY_SPACE)
	await _finish_leg()
	_check(g.action_result == "" and g.story.sight == "", "new hand clears old observations")


func _recover_target() -> void:
	for i in 5:
		_key(KEY_EQUAL)
	await _redraw()
	var target: Vector2 = g.chart.last_target
	_check(
		not g.chart.contains(target) and g.hud.shows("按空格找回上段目标"),
		"an off-page cross gets a recovery prompt"
	)
	var before := _snapshot()
	_key(KEY_SPACE)
	await _redraw()
	_check(
		g.chart.contains(target) and g.story.pending and not g.travelling and _snapshot() == before,
		"recover the captain's target without moving or spending"
	)
	for i in 5:
		_key(KEY_MINUS)
	_key(KEY_HOME)
	_key(KEY_TAB)
	await _redraw()


func _gestures() -> void:
	_check(
		(
			g.hud.shows("上段目标")
			and g.hud.shows("看水流和岸影")
			and g.hud.shows("点估计船位")
			and not g.hud.shows("点圈内改线")
		),
		"after sailing the key describes a previous target and a manual fix"
	)
	await _recover_target()
	_key(KEY_R)
	await _redraw()
	_check(g.hud.shows("红叉是上次的目标"), "the ruler now has a real previous target")
	_key(KEY_ESCAPE)
	g.desk.set_focus(false, false)
	await _redraw()
	var before := _snapshot()
	var start := _at(2.5)
	var end := _at(5)
	for mode in ["escape", "right", "outside", "focus", "window", "cancelled"]:
		_press(start, true)
		_move(end)
		if mode == "escape":
			await _redraw()
		_key(KEY_SPACE)
		_key(KEY_1)
		_check(g.chart.fix_to.is_finite() and _snapshot() == before, "preview is uncommitted")
		match mode:
			"escape":
				_key(KEY_ESCAPE)
			"right":
				_click(end, MOUSE_BUTTON_RIGHT)
			"outside":
				_press(g.hud.hits.decks.get_center(), false)
			"focus":
				g.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			"window":
				g.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			"cancelled":
				var event := InputEventMouseButton.new()
				event.position = end
				event.button_index = MOUSE_BUTTON_LEFT
				event.canceled = true
				root.push_input(event, true)
		_press(end, false)
		_check(
			(
				g.story.pending
				and _snapshot() == before
				and g._drag == -1
				and not g.chart.fix_to.is_finite()
			),
			"cancel fix via " + mode
		)
	_click(start)
	await _redraw()
	_check(
		(
			not g.story.pending
			and g.chart.marker.distance_to(Vector2(2.5, 0)) < .01
			and g.chart.route.is_empty()
			and g.hud.shows("以船棋为起点")
			and not g.hud.shows("上段目标")
		),
		"single click only places ship"
	)
	_undo()
	_check(g.story.pending and g.chart.marker == Vector2.ZERO, "undo placement")
	_press(start, true)
	_move(start + Vector2(3, 2))
	_press(start + Vector2(3, 2), false)
	_check(
		g.chart.marker.distance_to(Vector2(2.5, 0)) < .01 and g.chart.route.is_empty(),
		"small pointer drift still counts as a click"
	)
	_undo()
	_drag(0, 2.5)
	_check(
		(
			not g.story.pending
			and g.chart.marker.distance_to(Vector2(2.5, 0)) < .01
			and g.chart.route.is_empty()
		),
		"dragging the actual ship still moves only the ship"
	)
	_undo()
	_press(start, true)
	_move(_at(6))
	await _redraw()
	_check(g.hud.shows("超出航程") and g.story.pending, "preview warns about range before release")
	_press(_at(6), false)
	_check(
		g._clipped and absf(g.remaining() - g.chart.range_limit) < .001, "long drag capped at reach"
	)
	_undo()
	_check(
		(
			g.story.pending
			and g.chart.marker == Vector2.ZERO
			and g.chart.route.is_empty()
			and g.nav.estimated == Vector2.ZERO
		),
		"one undo removes both placement and course"
	)


func _second_leg() -> void:
	_drag(2.5, 5)
	_check(
		(
			not g.story.pending
			and g.chart.route.size() == 1
			and g.chart.route[0].distance_to(Vector2(5, 0)) < .01
			and g.chart.marker.distance_to(Vector2(2.5, 0)) < .01
		),
		"drag sets both endpoints"
	)
	_check(not g.can_coast() and g.v.event_key == "ruin", "no passing a special encounter")
	_key(KEY_F)
	_check(not g.travelling and g.v.ap == 2, "F cannot skip ruins")
	_key(KEY_1)
	_key(KEY_F)
	_check(g.cruising, "F accelerates a paid passage even on a special encounter")
	await _finish_leg()
	_check(g.v.event_key == "calm" and not g.can_coast(), "even calm needs a new estimate")


func _coast(use_key: bool) -> void:
	_drag(5, 6)
	await _redraw()
	_check(g.can_coast() and not g.can_sail() and g.hud.hits.has("coast"), "explicit calm choice")
	var before := _snapshot()
	_key(KEY_SPACE)
	await _redraw()
	_check(
		(
			not g.travelling
			and _snapshot() == before
			and g.blocked_hint.contains("F")
			and g.hud.shows(g.blocked_hint)
		),
		"Space never discards the calm hand"
	)
	var count: int = g.v.slips.size()
	var food: int = g.v.food
	if use_key:
		_key(KEY_F)
	else:
		_button("coast")
	_check(g.travelling and g.cruising, "explicit fast sailing")
	await _finish_leg()
	_check(
		(
			g.v.slips.size() == count + 1
			and not g.v.slips.back().played
			and g.v.slips.back().event == "calm"
		),
		"one unplayed receipt"
	)
	_check(
		(
			g.nav.port == "灯塔港"
			and g.v.food == g.v.max_food
			and food < g.v.food
			and g.hud.shows("补给已满")
		),
		"arrival reports first resupply"
	)
	_check(
		(
			g.hud.hits.has("dock")
			and not g.can_coast()
			and g.sail_hint().contains("摆船")
			and g.hud.shows(g.sail_hint())
		),
		"unload or place at port"
	)
	if use_key:
		_button("helm_help")
		_check(
			g.story.pending and not g.travelling and g.v.phase == "sailing",
			"continuation help never unloads"
		)
		_click(_at(6))
		await _redraw()
		_check(
			g.sail_hint().contains("目标") and g.hud.shows(g.sail_hint()),
			"continuation needs a target"
		)
		_click(_at(8))
		await _redraw()
		_check(
			g.sail_hint().contains("出牌") and g.hud.shows(g.sail_hint()),
			"continuation needs a paid card"
		)
		_key(KEY_1)
		await _redraw()
		_check(
			g.hud.hits.has("step") and g.hud.hits.has("dock") and g.hud.shows("继续航行"),
			"both options ready"
		)
	_button("dock")
	_check(g.v.phase == "banked", "immediate and prepared unloading both work")


func _limits() -> void:
	_drag(5, 4)
	_check(g.can_coast() and g.v.can_play(4), "fresh calm hand with a free journal")
	_key(KEY_5)
	await _redraw()
	_check(
		g.v.cards[4].used and g.v.ap == 2 and not g.can_coast() and not g.hud.hits.has("coast"),
		"zero-cost journal still commits this hand"
	)
	_key(KEY_F)
	_check(not g.travelling, "cannot skip after activating the journal")
	if g.travelling:
		return
	# Stay offshore and use up provisions without changing the captain's state by hand.
	for leg in 6:
		_key(KEY_1)
		_key(KEY_SPACE)
		await _finish_leg()
		if leg % 2 == 0:
			_drag(4, 5)
		else:
			_drag(5, 4)
	await _redraw()
	_check(g.can_coast() and g.v.food == 2, "can pass with two rations")
	_check(not g.hud.shows("本段目标"), "the first chart key retires after the opening turns")
	_key(KEY_F)
	await _finish_leg()
	_drag(4, 5)
	await _redraw()
	_check(
		g.v.event_key == "calm" and g.v.food == 1 and g.v.ap == 2 and not g.chart.route.is_empty(),
		"pass spent one ration and reached another calm hand"
	)
	var before := _snapshot()
	_key(KEY_F)
	_check(
		(
			not g.can_coast()
			and not g.hud.hits.has("coast")
			and not g.travelling
			and _snapshot() == before
		),
		"no quick pass on the last ration"
	)


func _finish() -> void:
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))


func _flow() -> void:
	for scenario in ["key", "button", "limits"]:
		await _launch(scenario == "key")
		if scenario == "key":
			await _gestures()
		await _second_leg()
		if scenario == "limits":
			await _limits()
		else:
			await _coast(scenario == "key")
		await _finish()
	print("sea flow: %d failures" % failures)
	quit(1 if failures else 0)
