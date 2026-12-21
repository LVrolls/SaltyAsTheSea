extends SceneTree
## Arrival, paper ownership and stitching are separate, persistent milestones.
const Story = preload("res://game/story.gd")
const Pilot = preload("res://game/pilotage.gd")
const Folio = preload("res://game/folio.gd")
const Chart = preload("res://game/chart.gd")
const Save = preload("res://game/save.gd")
const Voyage = preload("res://game/voyage.gd")
const Navigation = preload("res://game/navigation.gd")
const Table = preload("res://table.tscn")
var checks := 0
var failures := 0
var path := "user://pilotage-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
var g


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, line: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(line)


func _run() -> void:
	_letters()
	_landings()
	_invalid()
	_legacy()
	await _voyage()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("pilotage: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _book() -> Story:
	var s := Story.new()
	s.ship = 1
	s.river = 4
	return s


func _letters() -> void:
	var s := _book()
	_check(s.rolls == [4] and s.bound == [4] and not s.has_letters(), "home only")
	_check(not s.reach(Vector2i.ZERO) and not s.reach(Vector2i(2, -1)), "no alias")
	_check(not s.stitch(4) and not s.stitch(9), "no duplicate or unknown sheet")
	s.licensed = true
	s.final_delivery = true
	for id in [0, 8, 2, 6, 5, 3, 1, 7]:
		var region := Folio.sheet(id)
		_check(not Pilot.trade(s, id) and not s.soundings(region), "no advance claims")
		_check(not Pilot.light(s, id, Pilot.route(id)[0]), "cannot bank unvisited signal")
		_check(s.reach(region) and not s.reach(region), "single letter")
		_check(id in s.oceans and id not in s.rolls and s.has_letters(), "visit alone")
		_check(not s.stitch(id), "no unearned sheet")
		var marks := Pilot.route(id)
		_check(marks.size() == 3 and marks[0] != marks[2], "distinct lights")
		for i in 3:
			_check(not Pilot.trade(s, id), "incomplete proof")
			_check(not Pilot.light(s, id, (marks[i] + 1) % 8), "miss")
			_check(Pilot.step(s, id) == i and Pilot.light(s, id, marks[i]), "retry")
			var other := Story.new()
			other.restore(bytes_to_var(var_to_bytes(s.pack())))
			_check(other.pack() == s.pack(), "lamp retained")
			s = other
		_check(id not in s.rolls and Pilot.trade(s, id), "manual exchange")
		_check(not Pilot.trade(s, id) and not Pilot.light(s, id, marks[0]), "no duplicates")
		_check(id not in s.bound and id in s.rolls, "loose scroll")
		_check(s.stitch(id) and not s.stitch(id), "sew once, including diagonals")
		_check(Story.valid(s.pack()) and not s.has_letters(), "letter filed")
	_check(not Pilot.adjacent(8, [0, 1, 2]), "distant paper does not touch")
	_check(s.bound == s.rolls and s.licensed and s.final_delivery, "independent licence")


func _landings() -> void:
	var s := _book()
	var v := Voyage.new()
	v.begin()
	s.reach(Vector2i.UP)
	s.reach(Vector2i.DOWN)
	_check(s.soundings(Vector2i.UP) and not s.soundings(Vector2i.UP), "file once")
	_check(not s.soundings(Vector2i(3, -2)), "no alias report")
	_check(not Story.Archipelago.choose("椰林港", 0, s.islands, v).is_empty(), "actual landing")
	_check(not Pilot.trade(s, 1) and not Pilot.trade(s, 7), "reports cannot mix seas")
	_check(s.soundings(Vector2i.DOWN) and 7 not in s.rolls, "two proofs alone")
	v.retire()
	_check(Pilot.trade(s, 7) and Pilot.step(s, 7) == 0, "loss keeps testimony")
	_check(Story.valid(s.pack()) and not s.licensed, "valid loose sheet, no licence")
	var fake: Dictionary = s.pack().duplicate(true)
	fake.islands.clear()
	_check(not Story.valid(fake), "no unverified shore claim")


func _invalid() -> void:
	var s := _book()
	s.reach(Vector2i.UP)
	for change in [
		{"oceans": [1, 1]},
		{"oceans": [4]},
		{"oceans": [true]},
		{"rolls": []},
		{"rolls": [4, 1]},
		{"bound": [4, 1]},
		{"bound": []},
		{"rolls": [1, 4], "lights": {"1": 3}},
		{"bound": [4, 4]},
		{"rolls": [4, 1, 1], "lights": {"1": 3}},
		{"reports": [7]},
		{"reports": [1, 1]},
		{"lights": {"1": 4}},
		{"lights": {"01": 1}},
		{"lights": {"9": 1}},
		{"lights": {1: 1}},
		{"lights": {"1": true}},
		{"lights": {"7": 2}},
		{"lights": []},
		{"lights": {"1": 0}},
		{"reports": [1.]},
		{"bound": "4"}
	]:
		var bad := s.pack().duplicate(true)
		bad.merge(change, true)
		_check(not Story.valid(bad), "reject %s" % [change])
	var partial := s.pack()
	partial.erase("lights")
	_check(not Story.valid(partial), "partial new record")
	var before := s.pack().duplicate(true)
	s.restore(partial)
	_check(before == s.pack(), "reject before touching live state")


func _legacy() -> void:
	var s := _book()
	s.reach(Vector2i.DOWN)
	var old := s.pack()
	for field in ["lights", "rolls", "bound", "reports"]:
		old.erase(field)
	var snapshot := old.duplicate(true)
	var chart := Chart.new()
	chart.strokes.append(PackedVector2Array([Vector2(0, 15), Vector2(0, 19)]))
	chart.marks.append({"name": "红鱼", "pos": Vector2(1, 17)})
	chart.pins.append({"kind": 1, "pos": Vector2(1, 18)})
	var save := Save.new(path)
	_check(save.write(Voyage.new(), Navigation.new(), chart, {"story": old}), "legacy format")
	var copy := Chart.new()
	var prefs := save.read(Voyage.new(), Navigation.new(), copy)
	var book := Story.new()
	book.restore(prefs.story)
	_check(old == snapshot and prefs.story == old, "read without mutating old schema")
	_check(
		copy.marks == chart.marks and copy.strokes == chart.strokes and copy.pins == chart.pins,
		"legacy paper retained even outside owned area"
	)
	_check(
		book.has_letters() and book.rolls == [4] and book.bound == [4], "old visit offers work only"
	)
	for bearing in Pilot.route(7):
		Pilot.light(book, 7, bearing)
	_check(Pilot.trade(book, 7) and book.stitch(7), "no repeat visit needed")
	_check(
		save.write(Voyage.new(), Navigation.new(), copy, {"story": book.pack()}), "save upgraded"
	)
	chart.free()
	copy.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _load() -> void:
	g = Table.instantiate()
	g.save = Save.new(path)
	root.add_child(g)
	await process_frame
	await process_frame


func _mouse(at: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.pressed = pressed
	g._input(e)


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	g._input(e)


func _interrupted_drag(center: Vector2, bearing: int) -> void:
	var target := center + Vector2.from_angle(bearing * PI / 4.) * 258.
	var origin: float = g.pilotage._needle
	for lost_focus in [true, false]:
		_mouse(center, true)
		var motion := InputEventMouseMotion.new()
		motion.position = target
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		g._input(motion)
		_check(g.pilotage._dragging and g.pilotage._pointing == bearing, "needle follows drag")
		if lost_focus:
			g.pilotage.cancel_drag(g)
		else:
			motion.button_mask = 0
			g._input(motion)
		_check(
			(
				not g.pilotage._dragging
				and g.pilotage._pointing == -1
				and is_equal_approx(g.pilotage._needle, origin)
			),
			"cancel restores needle"
		)
		_mouse(target, false)
		_key(KEY_ENTER)
		_check(Pilot.step(g.story, 7) == 0, "late release or Enter cannot light a lamp")


func _voyage() -> void:
	# An isolated brig sails a straight course, without setting a position or
	# visit flag. The captain can work the dial even before replacing the pawn.
	var c := Chart.new()
	var save := Save.new(path)
	_check(save.write(Voyage.new(), Navigation.new(), c, {"story": _book().pack()}), "ready")
	c.free()
	await _load()
	g.act("pilotage")
	_check(g.modal == "", "no letter before a passage")
	g.act("crew0")
	g.chart.route.assign([Vector2(0, 2.5)])
	g.act("begin")
	g.nav._rng.seed = 2
	g.v._rng.seed = 2
	for i in 7:
		g.act("card0")
		if i > 0:
			g.nav.route.assign([Vector2(0, minf(17., (i + 1) * 2.5))])
		g.act("step")
		g.act("pilotage")
		_check(g.travelling and g.modal == "", "closed during a crossing")
		g.act("skip")
		if i < 6:
			g._move_piece(g.chart.last_target)
			_check(not g.story.has_letters(), "still in home waters")
	_check(g.modal == "crossing" and g.story.oceans == [7] and g.story.rolls == [4], "real arrival")
	_key(KEY_I)
	_check(g.modal == "pilotage" and g.pilotage.selected == 7, "accept while crossing")
	var before: Vector2 = g.chart.marker
	var turns: int = g.v.turn
	var ap: int = g.v.ap
	var center: Vector2 = g.pilotage.HUB
	var route := Pilot.route(7)
	_interrupted_drag(center, route[0])
	_mouse(center, true)
	_mouse(center + Vector2.from_angle(route[0] * PI / 4.) * 258., false)
	g.act("letter_trade")
	_check(Pilot.step(g.story, 7) == 1 and g.story.rolls == [4], "drag lamp without trade")
	_check(
		g.story.pending and g.chart.marker == before and g.v.turn == turns and g.v.ap == ap,
		"no fix or consumption"
	)
	_key(KEY_ESCAPE)
	g.act("retire")
	g.act("confirm")
	_key(KEY_I)
	_check(g.v.phase == "lost" and g.modal == "pilotage", "open after loss")
	_key(KEY_LEFT)
	_key(KEY_ENTER)
	_check(Pilot.step(g.story, 7) == 2, "keyboard light")
	_key(KEY_ESCAPE)
	g.act("home")
	g.queue_free()
	await process_frame
	await _load()
	_key(KEY_I)
	_check(g.v.phase == "port" and Pilot.step(g.story, 7) == 2, "port after restart")
	_mouse(center + Vector2.from_angle(route[2] * PI / 4.) * 257., true)
	_check(g.story.rolls == [4] and Pilot.step(g.story, 7) == 3, "last click no auto-trade")
	g.act("letter_trade")
	_check(
		g.story.rolls == [4, 7] and g.story.bound == [4] and g.save_warning.is_empty(),
		"only roll delivered"
	)
	g.act("letter_sew")
	_check(g.modal == "atlas" and g.story.bound == [4], "handoff without stitching")
	g.queue_free()
	await process_frame
