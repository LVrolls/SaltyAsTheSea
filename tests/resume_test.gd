extends SceneTree
## Reload a previously settled action into a fresh table. All files belong
## to this test. Returning to a bookmark must never advance either RNG.
const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
const CanalFixture = preload("res://tests/canal_fixture.gd")

var path := "user://resume-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
var g
var checks := 0
var failures := 0


class CountingSave:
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


func _open() -> void:
	g = Table.instantiate()
	g.save = CountingSave.new(path)
	root.add_child(g)
	g.set_process(false)
	await process_frame
	_check(g.save_warning == "" and not g._protect_save, "valid checkpoint")
	_check(g.save.writes == 0, "opening a saved game cannot rotate a backup")


func _reload(bookmark := PackedByteArray()) -> void:
	_check(g.save_warning == "" and FileAccess.file_exists(path), "action saved")
	g.queue_free()
	await process_frame
	if not bookmark.is_empty():
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(bookmark)
		file.close()
	var before := FileAccess.get_sha256(path)
	await _open()
	_check(before == FileAccess.get_sha256(path), "opening leaves the file intact")


func _models() -> Dictionary:
	return (
		{
			"voyage": Save._capture(g.v, Save.VOYAGE),
			"nav": Save._capture(g.nav, Save.NAV),
			"chart": Save._capture(g.chart, Save.CHART),
			"story": g.story.pack(),
		}
		. duplicate(true)
	)


func _inland() -> void:
	g.act("river")
	g.act("agree")
	_check(g.story.briefed and g.chart.zoomed, "lesson opens the detail view")
	g.act("estuary")
	await _reload()
	_check(g.story.briefed and not g.chart.zoomed, "full chart remains open during lesson")
	g.act("estuary")
	await _reload()
	_check(g.story.briefed and g.chart.zoomed, "lesson inset remains open")


func _canal() -> void:
	# Jump to the end of the lessons. Neither beginning the same trip nor
	# returning during its first animation should reroll the market.
	g.story.river = 3
	g.story.briefed = false
	g.chart.marker = g.Chart.RIVER[3]
	g._checkpoint()
	var bookmark := FileAccess.get_file_as_bytes(path)
	g.act("river")
	g.act("agree")
	var market_seed: int = g.story.canal.seed
	await _reload(bookmark)
	g.act("river")
	g.act("agree")
	_check(g.story.canal.seed == market_seed, "same market seed at the first landing")
	_check(g.river_run.page == "landing", "begin at the local wharf")
	g.act("bill0")
	g.act("goto1")
	g.act("sail")
	var paid: Dictionary = g.story.canal.duplicate(true)
	_check(g.river_run.flying and paid.step == 1 and paid.cargo["盐"] == 2, "freight loaded")
	await _reload()
	_check(g.modal == "canal" and not g.river_run.flying, "arrive directly on reload")
	_check(g.story.canal == paid and g.river_run.stop.index == 1, "single receipt and landing")
	CanalFixture.finish(g)
	_check(g.story.ship == 1 and not g.story.inland(), "earned the ship")


func _views() -> void:
	# The estuary inset is independent of the continuous map's zoom level.
	g.act("atlas")
	g.act("estuary")
	_check(g.chart.zoomed, "estuary selected")
	await _reload()
	_check(g.chart.zoomed and not g.chart.official, "estuary inset restored")
	# Licensing itself is covered by chapter_test. Exercise both switch states.
	g.story.licensed = true
	g.act("atlas")
	g.act("official")
	await _reload()
	_check(g.chart.official and not g.chart.zoomed, "retain official edition")
	g.act("atlas")
	g.act("official")
	g.chart.focus_on(Vector2(1.25, -0.5), 1.6)
	g.act("crew1")
	g.act("sponsor")
	g._on_paper(g.chart.pixel(Vector2(2.5, 0)))
	await _reload()
	_check(not g.chart.official and g.story.licensed, "retain handwritten edition")
	_check(g.chart.view_center == Vector2(1.25, -0.5) and g.chart.magnification == 1.6, "view")
	_check(g.crew == 1 and g.sponsor and g.chart.route == [Vector2(2.5, 0)], "port orders")


func _sea() -> void:
	var bookmark := FileAccess.get_file_as_bytes(path)
	g.act("begin")
	var first := _models()
	await _reload(bookmark)
	g.act("begin")
	_check(g.v.phase == "sailing" and g.v.build_id == 1 and g.v.sponsored, "same crew")
	_check(g.nav._rng.seed == first.nav.seed, "no new weather seed on replaying departure")
	_check(_models() == first, "same launch, cards and random streams")
	g.act("card2")
	g.act("step")
	_check(g.travelling and g.story.pending, "settled before animation finishes")
	var arrival := _models()
	await _reload()
	_check(_models() == arrival, "restore real vessel, observations, paper, hand and story")
	_check(g.story.pending and g.tool == 7 and not g.travelling, "still awaiting a manual fix")
	_check(is_same(g.chart.route, g.nav.route), "shared sailing course")
	g.act("card0")
	g._on_paper(g.chart.pixel(Vector2(2.5, 0)))
	g._on_paper(g.chart.pixel(Vector2(5, 0)))
	_check(g.can_sail() and not g.story.pending, "plot another leg after the fix")
	bookmark = FileAccess.get_file_as_bytes(path)
	g.act("step")
	var second := _models()
	await _reload(bookmark)
	_check(g.can_sail() and g.chart.marker == Vector2(2.5, 0), "resume planned leg")
	g.act("step")
	_check(g.v.turn == 3 and _models() == second, "same encounter, damage, draw and drift")


func _run() -> void:
	await _open()
	await _inland()
	await _canal()
	await _views()
	await _sea()
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("resume: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
