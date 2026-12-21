extends SceneTree
## Check the real input paths and encounter resolution with an isolated captain.
const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
const Nav = preload("res://game/navigation.gd")
const GOAL := Vector2(2.5, 0.)
var path := "user://watch-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
var g
var errors := 0
var count := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	count += 1
	if not ok:
		errors += 1
		push_error(description)


func _load() -> void:
	g = Table.instantiate()
	g.save = Save.new(path)
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await process_frame


func _paper_in_view() -> void:
	var paper := Rect2(0, 0, 1600, 900)
	for point in [Vector2(98, 65), Vector2(998, 65), Vector2(98, 545), Vector2(998, 545)]:
		_check(paper.has_point(g.desk.screen_for(point)), "visible corner %s" % point)


func _try_preview() -> void:
	g.act("help")
	await process_frame
	await process_frame
	_check(
		g.hud.hits.has("preview") and g.hud.hits.has("soft_light"), "effects available in manual"
	)
	var prior := FileAccess.get_sha256(path)
	var start_hour: float = g.desk.watch.hour
	var focus: bool = g.desk.focused
	g.act("preview")
	g._preview_tick(3.)
	_paper_in_view()
	g._preview_tick(2.65)
	_check(g.desk.watch.night > .99 and g.desk.watch.shadow == 0., "after dusk, before strike")
	g._preview_tick(1.06)
	_check(g.previewing and g.desk.watch.shadow > .96 and g._thunder, "preview casts a shadow")
	_check((g.desk.watch.flash == 0.) == g.desk.watch.soft, "preview respects reduced flash")
	g.act("card1")
	g.act("step")
	g.act("skip")
	_check(not g.previewing and not g.travelling and g.desk.focused == focus, "preview exit")
	_check(
		g.desk.watch.hour == start_hour and g.desk.watch.shadow == 0. and g.desk.watch.flash == 0.,
		"light restored"
	)
	_check(FileAccess.get_sha256(path) == prior, "preview does not write to checkpoint")


func _run() -> void:
	await _load()
	_paper_in_view()
	_check(g.desk.village.visible and g.desk.harbor.visible, "home miniatures")
	await _try_preview()
	g.act("river")
	g.act("agree")
	_check(not g.desk.village.visible and not g.desk.harbor.visible, "inset is clear")
	g.story.river = 3
	g.act("river")
	g.act("agree")
	preload("res://tests/canal_fixture.gd").finish(g)
	g.desk.set_focus(false, false)
	_check(g.desk.watch.label() == "08:00", "first watch")
	g.chart.focus_on(Vector2(-60, -32))
	g._refresh(false)
	_check(not g.desk.village.visible and not g.desk.harbor.visible, "empty outer seas")
	g.act("find")
	g.act("tool11")
	g._on_paper(g.chart.pixel(Vector2(-3, 1)))
	g.act("tool0")
	g._on_paper(g.chart.pixel(GOAL))
	g.act("begin")
	g.desk.set_focus(false, false)
	var nav := Nav.new()
	var found := false
	for roll in range(1, 1000):
		nav.begin([GOAL], roll)
		if nav.step().type == "beast":
			g.nav._rng.seed = roll
			found = true
			break
	_check(found, "encounter reachable by a real route")
	g.act("card2")
	g.act("step")
	_check(g.travelling and g.v.event_key == "beast", "the game resolves a monster")
	if g.travelling:
		g._tick(g._duration * .62)
	_check(
		g.desk.watch.flash > .9 and g.desk.watch.shadow > .9 and g._thunder, "actual sea encounter"
	)
	_check(
		g.chart.marker == Vector2.ZERO and g.chart.passage == [GOAL],
		"only the planned line on the paper"
	)
	_paper_in_view()
	g.act("skip")
	_check(
		(
			g.desk.watch.shadow == 0.
			and g.desk.watch.label() == "12:00"
			and g.chart.passage.is_empty()
		),
		"skip clears lighting and line"
	)
	_check(
		g.chart.marker == Vector2.ZERO and g.story.pending and g.chart.last_target == GOAL,
		"placement remains manual"
	)
	g.act("help")
	g.act("soft_light")
	g.act("back")
	g.act("view")
	g.desk.set_focus(true, false)
	await _try_preview()
	_check(g.v.turn == 2 and g.story.pending, "no progression on preview")
	g.queue_free()
	await process_frame
	await _load()
	_check(
		g.desk.watch.soft and g.desk.watch.hour == 12. and not g._thunder,
		"reload keeps option and time, no replay"
	)
	_check(
		g.chart.pins.size() == 1 and g.chart.pins[0].kind == 3, "the kraken piece survives reload"
	)
	for leg in 2:
		g._on_paper(g.chart.pixel(GOAL + Vector2(0, leg * 1.1)))
		g._on_paper(g.chart.pixel(GOAL + Vector2(0, (leg + 1) * 1.1)))
		g.act("card0")
		g.act("cruise")
		_check(g.cruising, "fast watch")
		if g.travelling:
			g._tick(g._duration * .62)
		_check(
			g.desk.watch.flash == 0. and g.desk.watch.shadow == 0.,
			"no creature effect on other turns"
		)
		g.act("skip")
	_check(
		g.desk.watch.label() == "20:00" and g.desk.watch.night > .99,
		"night falls with sailing turns"
	)
	g.queue_free()
	await process_frame
	await _load()
	_check(g.desk.watch.label() == "20:00" and g.desk.watch.night > .99, "reopen at night")
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("watch: %d checks, %d failures" % [count, errors])
	quit(1 if errors else 0)
