extends SceneTree
## End-to-end interaction test. The viewport receives real mouse events in
## project coordinates. A fresh temporary slot keeps player progress separate.
const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
const Navigation = preload("res://game/navigation.gd")
var game
var errors := 0
var path := "user://table-test-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]


func _initialize() -> void:
	call_deferred("_flow")


func _check(condition: bool, text: String) -> void:
	if not condition:
		errors += 1
		push_error(text)


func _open() -> void:
	game = Table.instantiate()
	game.save = Save.new(path)
	root.add_child(game)
	await _redraw()
	_check(
		(
			root.get_camera_3d() == game.desk.camera
			and game.desk.camera.projection == Camera3D.PROJECTION_PERSPECTIVE
		),
		"active camera starts in perspective"
	)
	_check(not game._protect_save and game.save_warning.is_empty(), "profile loaded")


func _reopen() -> void:
	_check(game.save_warning.is_empty(), "save committed before restart")
	game.queue_free()
	await process_frame
	await _open()


func _redraw() -> void:
	await process_frame
	await process_frame


func _settle(focused: bool) -> void:
	# Input must have switched views. Finish only the camera tween so the next
	# ray cast uses the exact destination projection even on slow test hosts.
	_check(game.desk.focused == focused, "camera switches to requested view")
	game.desk.set_focus(focused, false)
	await _redraw()


func _pointer(at: Vector2, down: bool, shift := false) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = at
	ev.shift_pressed = shift
	root.push_input(ev, true)


func _click(at: Vector2, shift := false) -> void:
	_pointer(at, true, shift)
	_pointer(at, false, shift)
	await process_frame
	await process_frame


func _choose(id: String) -> void:
	if not game.hud.hits.has(id):
		_check(false, "Missing action " + id)
		return
	var center: Vector2 = game.hud.hits[id].get_center()
	_check(game.hud.hit(center) == id, "hit test for " + id)
	await _click(center)


func _click_paper(local: Vector2, shift := false) -> void:
	var screen: Vector2 = game.desk.screen_for(local)
	_check(game.on_sheet(screen) and game.hud.hit(screen) == "", "paper click clear of HUD")
	await _click(screen, shift)


func _drag_paper(start: Vector2, end: Vector2) -> void:
	_pointer(game.desk.screen_for(start), true)
	for i in range(1, 12):
		var ev := InputEventMouseMotion.new()
		ev.position = game.desk.screen_for(start.lerp(end, i / 11.))
		root.push_input(ev, true)
	_pointer(game.desk.screen_for(end), false)
	await process_frame
	await process_frame


func _tool(id: String, focused: bool) -> void:
	# The seated panorama does not show the full set of chart tools.
	if focused:
		await _choose(id)
	else:
		game.act(id)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _mouse(button: MouseButton, pressed: bool, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = at
	root.push_input(event, true)


func _check_cabin() -> void:
	var center := Vector2(800, 500)
	var start: Transform3D = game.desk.camera.global_transform
	_mouse(MOUSE_BUTTON_RIGHT, true, center)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(-110, -45)
	motion.position = center + motion.relative
	root.push_input(motion, true)
	await process_frame
	await process_frame
	_check(game.desk.inspecting and game.hud.hits.is_empty(), "looking hides the controls")
	_check(game.desk.camera.global_transform != start, "drag turns the camera")
	_mouse(MOUSE_BUTTON_RIGHT, false, motion.position)
	await create_timer(.5).timeout
	_check(game.desk.camera.global_transform.is_equal_approx(start), "release returns to seat")
	_key(KEY_H)
	await process_frame
	await process_frame
	_check(game.hidden_ui and game.hud.hits.is_empty(), "hide controls in cabin")
	_key(KEY_H)
	await process_frame
	await process_frame
	_check(not game.hidden_ui and game.hud.hits.has("view"), "restore controls in cabin")
	await _click(Vector2(152, 151))
	_check(not game.desk._materials.lit, "click extinguishes the lantern")
	await _click(Vector2(152, 151))
	_check(game.desk._materials.lit, "click relights the lantern")
	await _click(Vector2(1426, 182))
	_check(game.modal == "help", "book opens manual")
	_key(KEY_ESCAPE)
	await _click(Vector2(86, 476))
	_check(game.desk.focused and game.tool == 0, "compass selects waypoint planning")
	_key(KEY_TAB)
	_check(not game.desk.focused, "Tab changes view")
	game.desk.set_focus(false, false)
	await _click(Vector2(1511, 429))
	_check(game.desk.focused and game.tool == 2, "inkwell selects ink")
	_mouse(MOUSE_BUTTON_WHEEL_DOWN, true, center)
	_check(game.desk.focused and is_equal_approx(game.chart.magnification, .8), "wheel zooms out")
	_mouse(MOUSE_BUTTON_WHEEL_UP, true, center)
	_check(game.desk.focused and is_equal_approx(game.chart.magnification, 1.), "wheel zooms in")
	_key(KEY_ESCAPE)
	game.desk.set_focus(false, false)
	await process_frame
	await process_frame


func _check_view(focused: bool) -> void:
	var view := "focused" if focused else "seated"
	for local: Vector2 in [Vector2(120, 110), Vector2(548, 302), Vector2(965, 495)]:
		var screen: Vector2 = game.desk.screen_for(local)
		var reverse: Vector2 = game.desk.paper_at(screen)
		_check(reverse.distance_to(local) < 0.5, "%s projection round trip at %s" % [view, local])

	var waypoint := Vector2(1.5, -1.5)
	await _tool("tool0", focused)
	await _click_paper(game.chart.pixel(waypoint))
	_check(
		game.chart.route.size() == 1 and game.chart.route[0].distance_to(waypoint) < 0.001,
		view + " waypoint under pointer"
	)
	await _tool("tool4", focused)
	_check(game.chart.route.is_empty(), view + " undo waypoint")

	var start := Vector2(474, 211)
	var end := Vector2(623, 194)
	await _tool("tool2", focused)
	await _drag_paper(start, end)
	_check(game.chart.strokes.size() == 2, view + " ink saved")
	if game.chart.strokes.size() == 2:
		var stroke: PackedVector2Array = game.chart.strokes[-1]
		_check(
			(
				stroke.size() >= 2
				and game.chart.pixel(stroke[0]).distance_to(start) < 0.5
				and game.chart.pixel(stroke[-1]).distance_to(end) < 0.5
			),
			view + " ink endpoints under pointer"
		)


func _lessons() -> void:
	_check(
		(
			not game.chart.zoomed
			and game.chart.page == Vector2i.ZERO
			and game.story.inland()
			and game.story.ship == 0
		),
		"new profile starts on river"
	)
	for i in 3:
		var here: Vector2 = game.Chart.RIVER[i]
		var goal: Vector2 = game.Chart.RIVER[i + 1]
		_check(game.chart.tutorial == i and game.chart.marker == here, "river station %d" % i)
		if i > 0:
			_check(
				game.story.briefed and game.chart.zoomed and game.desk.focused and game.tool == i,
				"arrival readies the next tool without a separate briefing"
			)
		await _choose("river" if i == 0 else "talk")
		_check(game.modal == "talk" and game.speaker == 0, "fisherman's lesson")
		if i == 0:
			await _choose("ask")
			_check(game.alternate and not game.story.briefed, "optional question keeps lesson open")
			await _choose("ask")
		await _choose("agree")
		await _settle(true)
		_check(
			game.chart.zoomed and game.story.briefed and game.tool == i,
			"lesson selects tool %d" % i
		)
		match i:
			0:
				await _click_paper(game.chart.pixel(here))
				_check(game.chart.route.is_empty(), "wrong station does not advance lesson")
				await _click_paper(game.chart.pixel(goal))
			1:
				await _drag_paper(game.chart.pixel(goal), game.chart.pixel(here))
				_check(game.chart.route.is_empty(), "upstream stroke rejected")
				await _drag_paper(game.chart.pixel(here), game.chart.pixel(goal))
			2:
				await _drag_paper(Vector2(686, 368), Vector2(719, 352))
				_check(game.chart.strokes.size() == 1 and game.tool == 0, "mark the shoal")
				await _click_paper(game.chart.pixel(goal))
		_check(game.chart.route == [goal], "river target selected")
		await _choose("river")
		_check(game.travelling and game.hud.hits.has("skip"), "river passage starts")
		await _choose("skip")
		_check(not game.travelling and game.chart.marker == goal, "river passage ends")
	_check(game.story.river == 3 and game.story.inland(), "arrive before taking the new ship")
	await _choose("river")
	_check(game.speaker == 1 and game.modal == "talk", "navigator offers the inland contract")
	await _choose("agree")
	preload("res://tests/canal_fixture.gd").finish(game)
	await _settle(false)
	_check(
		not game.story.inland() and game.story.ship == 1 and game.chart.tutorial < 0,
		"ocean chapter"
	)
	_check(
		(
			game.chart.marker == Vector2.ZERO
			and not game.chart.zoomed
			and game.chart.strokes.size() == 1
			and game.chart.pixel(game.chart.strokes[0][0]).distance_to(Vector2(503, 332.75)) < .25
		),
		"river drawing remains on the first sheet"
	)


func _carry(start: Vector2, end: Vector2, abort: bool = false) -> void:
	_pointer(start, true)
	var move := InputEventMouseMotion.new()
	move.position = end
	move.relative = end - start
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move, true)
	if abort:
		_key(KEY_ESCAPE)
	_pointer(end, false)
	await _redraw()


func _piece_box() -> void:
	var box: Vector2 = game.hud.hits["tool11"].get_center()
	var at: Vector2 = game.desk.screen_for(Vector2(792, 401))
	var old_route: Array = game.chart.route.duplicate()
	var old_pos: Vector2 = game.chart.marker
	var before := FileAccess.get_sha256(path)
	_pointer(box, true)
	var move := InputEventMouseMotion.new()
	move.position = at
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move, true)
	_check(game.desk._guide.visible and game.chart.pins.is_empty(), "uncommitted landing guide")
	var guide: Vector3 = game.desk._guide.position
	var expected: Vector3 = game.desk._on_table(game.desk.paper_at(at))
	guide.y = expected.y
	_check(guide.distance_to(expected) < .5, "landing ring under pointer")
	_key(KEY_ESCAPE)
	_pointer(at, false)
	await _redraw()
	_check(
		not game.desk._guide.visible and game.desk._held == -1, "no phantom token after cancelling"
	)
	await _carry(box, at, true)
	await _carry(box, Vector2(81, 58))
	_check(
		game.chart.pins.is_empty() and FileAccess.get_sha256(path) == before,
		"miss and Escape return the token without saving"
	)
	await _carry(box, at)
	_check(
		game.chart.pins.size() == 1 and game.chart.pins[0].kind == 3,
		"drag a monster straight from the case"
	)
	_check(
		game.chart.pixel(game.chart.pins[0].pos).distance_to(Vector2(792, 401)) < .5,
		"landing agrees with preview"
	)
	await _carry(at, box)
	_check(game.chart.pins.is_empty(), "return to box")
	game.act("tool4")
	_check(game.chart.pins.size() == 1, "undo return to box")
	game.act("tool4")
	_check(game.chart.pins.is_empty(), "undo pickup")
	await _click(box)
	await _click(at)
	_check(game.chart.pins.size() == 1 and game.tool == 0, "seated click places once")
	game.act("tool4")
	_check(
		game.chart.route == old_route and game.chart.marker == old_pos,
		"rack never moves the pawn or changes route"
	)
	await _redraw()


func _annotations() -> void:
	await _choose("tool6")
	await _click_paper(Vector2(472, 212))
	_check(game.chart.strokes.size() == 1, "erase ink")
	await _choose("tool4")
	_check(game.chart.strokes.size() == 2, "undo eraser")
	await _choose("tool3")
	var label := Vector2(592, 178)
	await _click_paper(label)
	_check(game.modal == "mark" and game.hud.focus_text.visible, "name entry appears")
	game.hud.focus_text.text = "蓝湾"
	await _choose("mark_ok")
	_check(
		(
			game.chart.marks.size() == 1
			and game.chart.marks[0].name == "蓝湾"
			and game.chart.pixel(game.chart.marks[0].pos).distance_to(label) < .5
		),
		"name a point under pointer"
	)
	await _choose("tool6")
	await _click_paper(label)
	_check(game.chart.marks.is_empty(), "erase a name")
	await _choose("tool4")
	var origin := Vector2(312, 273)
	for i in 3:
		await _choose("tool%d" % (i + 8))
		await _click_paper(origin + Vector2(0, 55 * i))
		_check(
			game.chart.pins.size() == i + 1 and game.chart.pins[-1].kind == i,
			"place counter %d" % i
		)
	await _choose("tool11")
	await _click_paper(Vector2(740, 422))
	_check(
		game.chart.pins.size() == 4 and game.chart.pins[-1].kind == 3, "place a sea monster by hand"
	)
	await _choose("tool4")
	var dest := Vector2(390, 240)
	await _drag_paper(origin, dest)
	_check(
		(
			game.chart.pins.size() == 3
			and game.chart.pixel(game.chart.pins[0].pos).distance_to(dest) < .5
		),
		"drag counter"
	)
	await _choose("tool4")
	_check(
		(
			game.chart.pins.size() == 3
			and game.chart.pixel(game.chart.pins[0].pos).distance_to(origin) < .5
		),
		"undo counter drag"
	)
	await _choose("tool6")
	await _click_paper(origin)
	_check(game.chart.pins.size() == 2 and game.chart.pins[0].kind == 1, "pick counter up")
	await _choose("tool4")
	_check(
		game.chart.pins.size() == 3 and game.chart.pins[0].kind == 0, "restore picked-up counter"
	)


func _atlas() -> void:
	await _choose("scroll4")
	_check(
		game.modal == "atlas" and not game.hud.hits.has("official"), "unlicensed chart collection"
	)
	for i in 9:
		_check(not game.hud.hits.has("page%d" % i), "no numbered page selector")
	game.act("page5")
	_check(game.modal == "atlas" and game.chart.page == Vector2i.ZERO, "no legacy page jump")
	await _click(game.manuscript.sheet_rect(4).get_center())
	game.chart.pan_by(Vector2(-900, 0))
	game._refresh(false)
	_check(not game.chart.known(game.chart.page), "the open water is still rough paper")
	await _settle(true)
	_check(
		game.chart.page == Vector2i.RIGHT and not game.desk.boat.visible,
		"east sheet hides home marker"
	)
	_check(game.chart.point(game.Chart.ORIGIN) == Vector2(60, 0), "chart center in global miles")
	await _choose("tool9")
	await _click_paper(game.Chart.ORIGIN)
	_check(
		game.chart.pins.size() == 4 and game.chart.pins[-1].pos.distance_to(Vector2(60, 0)) < .01,
		"pin on other sheet"
	)
	await _choose("tool6")
	await _click_paper(Vector2(312, 273))
	_check(game.chart.pins.size() == 4, "eraser cannot remove another sheet's pin")
	await _choose("find")
	await _settle(true)
	_check(game.chart.page == Vector2i.ZERO and game.desk.boat.visible, "return to ship")
	_key(KEY_M)
	await _redraw()
	_check(game.modal == "atlas", "keyboard unrolls the captain's paper")
	_key(KEY_ESCAPE)
	await _redraw()
	_check(game.chart.page == Vector2i.ZERO and game.modal == "", "return to original bearing")
	await _choose("scroll4")
	await _click(game.manuscript.sheet_rect(4).get_center())
	await _settle(true)
	await _choose("find")
	_key(KEY_J)
	await _redraw()
	_check(game.modal == "journal", "keyboard opens log")
	_key(KEY_ESCAPE)
	await _redraw()


func _launch() -> void:
	await _choose("crew1")
	await _choose("sponsor")
	_check(game.bonus() == 0, "contract requires an easterly course")
	await _choose("tool1")
	await _drag_paper(game.Chart.ORIGIN, game.chart.pixel(Vector2(6, 0)))
	_check(
		(
			game.chart.route.size() > 2
			and absf(game.remaining() - 2.5) < .001
			and game.chart.route[-1].distance_to(Vector2(2.5, 0)) < .001
		),
		"freehand course clipped to the ship's sailing range"
	)
	await _choose("tool5")
	_check(
		game.chart.route.is_empty() and game.chart.strokes.size() == 2, "clear only planned course"
	)
	await _choose("tool4")
	_check(
		absf(game.remaining() - 2.5) < .001 and game.bonus() == 2,
		"restore easterly freehand course"
	)
	await _choose("begin")
	await _settle(false)
	_check(
		game.v.food == 10 and game.v.build_id == 1 and game.v.cards.size() == 5,
		"crew and sponsor applied"
	)
	_check(game.hand.visible and game.hand.cards.size() == 5, "launch shows the 3D hand")
	_check(not game.hud.hits.has("step"), "must play a card first")
	game.hud.point(game.hand.card_rect(1).get_center())
	await create_timer(.32).timeout
	_check(game.hud.hit(Vector2(644, 760)) == "card1", "raised card stays clickable")
	game.hud.clear_hover()
	# Guarantee one profitable catch for the later upgrade without granting
	# currency directly or depending on a particular random seed.
	var probe := Navigation.new()
	for candidate in 128:
		probe.begin(game.nav.route, candidate)
		if probe.step().type == "fish":
			game.nav._rng.seed = candidate
			break
	game.v._rng.seed = 132
	await _choose("card4")
	await _choose("card1")
	_check(game.v.loot == 3 and game.v.ap == 1, "journal and trade")
	_key(KEY_3)
	await _redraw()
	_check(game.v.ap == 0 and game.v.loot == 4, "play opportunity with keyboard")


func _first_segment() -> void:
	var target: Vector2 = game.chart.route[-1]
	var before: Vector2 = game.chart.marker
	var food: int = game.v.food
	await _choose("step")
	_check(
		game.travelling and not game.cruising and not game.hand.visible, "normal speed, hand hidden"
	)
	_check(game.hud.hits.keys() == ["skip"], "travel hides other controls")
	var progress: float = game.travel_progress
	_key(KEY_3)
	game.act("card2")
	game.act("step")
	await _click(Vector2(800, 520))
	_check(game.travel_progress > progress and game.travel_progress < 1.0, "camera advances")
	_check(
		game.v.ap == 2 and not game.v.cards[2].used and game.chart.route.is_empty(),
		"input blocked during travel"
	)
	_check(
		game.v.turn == 2 and game.v.food == food - 1 and absf(game.nav.distance - 2.5) < .001,
		"one turn for the whole line"
	)
	# Inspect the actual on-disk checkpoint while the camera is still moving.
	var recorded := Navigation.new()
	var voyage = game.Voyage.new()
	var sheet = game.Chart.new()
	var prefs: Dictionary = game.save.read(voyage, recorded, sheet)
	_check(
		(
			not prefs.has("error")
			and prefs.story.pending
			and sheet.last_target == target
			and sheet.marker == before
			and voyage.turn == 2
			and voyage.food == food - 1
			and is_equal_approx(recorded.distance, game.nav.distance)
		),
		"movement committed before animation ends"
	)
	sheet.free()
	_key(KEY_SPACE)
	_key(KEY_SPACE)
	await _redraw()
	_check(
		not game.travelling and game.v.turn == 2 and game.hand.visible,
		"skip restores hand without extra turn"
	)
	_check(
		game.story.pending and game.chart.last_target == target and game.chart.marker == before,
		"red cross is the plan, not a moved piece"
	)
	await _choose("card0")
	_check(
		(
			game.v.ap == 1
			and game.story.sight != ""
			and game.story.pending
			and game.chart.marker == before
		),
		"survey does not move piece"
	)
	var sight: String = game.story.sight
	var course: float = game.nav.course
	await _reopen()
	_check(
		game.v.turn == 2 and game.v.loot == 4 and game.v.ap == 1 and game.story.sight == sight,
		"mid-turn cards and sight restored"
	)
	_check(
		(
			game.story.pending
			and game.tool == 7
			and game.chart.marker == before
			and game.chart.last_target == target
		),
		"pending placement restored"
	)
	_check(
		is_equal_approx(game.nav.course, course) and not game.can_sail(),
		"restored course cannot sail without placement"
	)
	await _choose("view")
	await _settle(true)
	_check(
		not game.hud.hits.has("tool0") and not game.hud.hits.has("step"),
		"cannot draw next course before placement"
	)
	game.chart.focus_on(Vector2(60, 32), game.Chart.MIN_ZOOM)
	game._refresh(false)
	await _settle(true)
	await _click_paper(game.Chart.ORIGIN)
	_check(
		(
			game.chart.marker.distance_to(Vector2(60, 32)) < .01
			and game.story.oceans.is_empty()
			and game.nav.region_id() == Vector2i.ZERO
		),
		"moving a counter onto a distant chart cannot earn an ocean visit"
	)
	await _choose("tool4")
	await _choose("find")
	await _settle(true)
	var guess := Vector2(2.25, .3)
	await _click_paper(game.chart.pixel(guess))
	_check(
		(
			not game.story.pending
			and game.chart.marker.distance_to(guess) < .01
			and game.chart.last_target == target
		),
		"manual fix independent of red cross"
	)
	await _choose("tool4")
	_check(
		game.story.pending and game.chart.marker == before and game.tool == 7,
		"undo fix restores required placement"
	)
	await _click_paper(game.chart.pixel(guess))
	await _drag_paper(game.chart.pixel(guess), game.chart.pixel(target))
	_check(
		game.chart.marker.distance_to(target) < .01 and game.chart.route.is_empty(),
		"move ship counter by dragging"
	)
	await _click_paper(game.chart.pixel(Vector2(5, 0)))
	_check(
		game.can_sail() and absf(game.remaining() - 2.5) < .01, "next course from manual position"
	)


func _return_to_port() -> void:
	await _choose("card2")
	_check(game.v.loot >= 5, "fishing supplies the remaining upgrade cost")
	_key(KEY_F)
	await _redraw()
	_check(game.travelling and game.cruising and game.hud.hits.has("stop"), "accelerated sailing")
	_key(KEY_ESCAPE)
	await _redraw()
	_check(game.travelling and not game.cruising, "Escape resumes normal speed")
	await _choose("skip")
	_check(
		game.v.turn == 3 and game.story.pending and absf(game.nav.distance - 5.0) < .01,
		"fast passage consumes one leg"
	)
	await _choose("view")
	await _settle(true)
	await _click_paper(game.chart.pixel(Vector2(5, 0)))
	await _click_paper(game.chart.pixel(game.Chart.LIGHT))
	await _choose("card2")
	await _choose("step")
	await _choose("skip")
	_check(
		game.nav.port == "灯塔港" and game.chart.landmarks.is_empty(),
		"dock reached with no automatic map drawings"
	)
	var earned: int = game.v.loot
	await _choose("dock")
	_check(game.v.phase == "banked" and game.v.coins == earned and earned >= 5, "bank cargo")
	await _choose("home")
	_check(
		game.v.phase == "port" and not game.story.pending and game.chart.last_target == Vector2.INF,
		"home clears transient navigation state"
	)


func _retire_and_restart() -> void:
	await _choose("view")
	await _settle(true)
	var coins: int = game.v.coins
	await _choose("upgrade")
	_check(game.v.level == 1 and game.v.coins == coins - 5, "spend banked cargo on upgrades")
	await _choose("tool0")
	await _click_paper(game.chart.pixel(Vector2(1.5, 0)))
	await _choose("begin")
	await _settle(false)
	await _choose("card2")
	await _choose("cruise")
	await _choose("stop")
	_check(game.travelling and not game.cruising, "click to resume normal speed")
	await _choose("skip")
	await _choose("retire")
	await _choose("confirm")
	_check(game.v.phase == "lost" and game.v.loot == 0, "abandoned cargo")
	await _choose("home")
	await _reopen()
	_check(
		game.v.phase == "port" and game.v.runs == 2 and game.story.ship == 1 and game.v.level == 1,
		"restart after retired voyage"
	)
	_check(
		(
			game.chart.marks.size() == 1
			and game.chart.strokes.size() == 2
			and game.chart.pins.size() == 4
			and game.chart.strokes[0][0].x < 0
		),
		"hand-drawn knowledge survives voyages and restart"
	)
	_check(
		(
			game.chart.route.is_empty()
			and game.chart.marker == Vector2.ZERO
			and game.chart.last_target == Vector2.INF
		),
		"new voyage has no stale course"
	)


func _flow() -> void:
	await _open()
	await _lessons()
	await _piece_box()
	await _check_cabin()
	await _check_view(false)
	_mouse(MOUSE_BUTTON_RIGHT, true, Vector2(800, 500))
	_mouse(MOUSE_BUTTON_RIGHT, false, Vector2(800, 500))
	await _redraw()
	_check(game.chart.strokes.size() == 1, "undo seated ink")
	await _choose("view")
	await _settle(true)
	await _choose("help")
	_check(game.modal == "help", "help modal")
	await _choose("back")
	await _check_view(true)
	await _annotations()
	await _atlas()
	await _launch()
	await _first_segment()
	await _return_to_port()
	await _retire_and_restart()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("table: %d failures" % errors)
	quit(1 if errors else 0)
