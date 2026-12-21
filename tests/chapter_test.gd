extends SceneTree
## Exercise chapter decisions through the actual table actions, across chart
## seams and a cold restart. No writing positions or progress flags.
const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
const Atlas = preload("res://game/atlas.gd")
const Courses = preload("res://tests/story_test.gd")
var path := "user://chapters-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
var g
var failures := 0
var crossings := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, line: String) -> void:
	if not ok:
		failures += 1
		push_error(line)


func _load_game() -> void:
	g = Table.instantiate()
	g.save = Save.new(path)
	root.add_child(g)
	await process_frame
	await process_frame


func _restart() -> void:
	g.queue_free()
	await process_frame
	await _load_game()


func _paper(p: Vector2) -> void:
	# The movable chart can straddle two sheets. Centre on the captain's
	# estimate when necessary, never on the hidden navigation position.
	if not g.story.inland() and not g.chart.contains(p):
		g.act("find")
	_check(g.chart.contains(p), "planned point is visible " + str(p))
	g._on_paper(g.chart.pixel(p))


func _launch(crew: int, p: Vector2) -> void:
	g.act("crew%d" % crew)
	g.act("find")
	_paper(p)
	g.act("begin")
	g.nav._rng.seed = g.v.runs
	g.v._rng.seed = g.v.runs
	for card in ["card4", "card1", "card2"]:
		g.act(card)
	_passage(p)


func _voyage(crew: int, course: Array, harbours: Array) -> void:
	_launch(crew, course[0])
	for i in range(1, course.size()):
		if failures:
			return
		if crew == 1 and i == 2:
			_check(not g.v.can_play(0), "merchant survey cooldown")
			g.act("card3")
		else:
			g.act("card0" if g.v.can_play(0) else "card1")
		_paper(course[i])
		_passage(course[i])
	_check(g.story.supplied == harbours, "resupply at %s" % [harbours])
	_check(g.nav.port == harbours[-1] and g.v.food == g.v.max_food, "reach stocked final port")


func _passage(p: Vector2) -> void:
	var start: Vector2 = g.chart.marker
	g.act("step")
	_check(g.travelling, "no passage started")
	g.act("skip")
	if g.modal == "crossing":
		crossings += 1
		g.act("back")
	_check(g.chart.marker == start and g.story.pending, "no automatic fix at sea")
	_check(g.chart.last_target.is_equal_approx(p), "cross-sheet target")
	_paper(p)
	_check(not g.story.pending and g.chart.marker.is_equal_approx(p), "manual placement")
	_check(g.chart.page == Atlas.page(p), "view follows manual placement across seam")
	_check(g.save_warning == "", "passage saved")


func _run() -> void:
	await _load_game()
	for i in 3:
		if i == 0:
			g.act("river")
			g.act("agree")
		if i == 1:
			_paper(g.Chart.RIVER[1])
			g.chart.draft.append(g.chart.pixel(g.Chart.RIVER[2]))
			g._finish_stroke()
		else:
			if i == 2:
				_paper(Vector2(-.75, .4))
				g.chart.draft.append(g.chart.pixel(Vector2(-.62, .49)))
				g._finish_stroke()
			_paper(g.Chart.RIVER[i + 1])
		g.act("river")
		g.act("skip")
	g.act("river")
	g.act("agree")
	preload("res://tests/canal_fixture.gd").finish(g)
	_check(g.story.canal.paid and g.story.ship == 1 and g.v.coins == 0, "earn the brig")
	g.act("tool2")
	_paper(Vector2(1, 2))
	g.chart.draft.append(g.chart.pixel(Vector2(1, 2.1)))
	g._finish_stroke()
	g.act("tool0")
	g.act("atlas")
	g.act("estuary")
	_check(
		(
			g.chart.zoomed
			and g.chart.page == Vector2i.ZERO
			and g.chart.strokes.size() == 2
			and g.chart.marker == Vector2.ZERO
		),
		"same paper, closer scale"
	)
	var mark: Vector2 = g.chart.strokes[0][0]
	_check(g.chart.point(g.chart.pixel(mark)).is_equal_approx(mark), "zoomed round trip")
	g.act("estuary")
	_check(
		(
			not g.chart.zoomed
			and g.chart.strokes.size() == 2
			and g.desk.boat.visible
			and g.chart.point(g.chart.pixel(mark)).is_equal_approx(mark)
		),
		"ink stays in world space"
	)
	_voyage(1, Courses.EAST, ["灯塔港", "长桥港", "晨潮港"])
	var cargo: int = g.v.loot
	_check(crossings == 1 and not g.story.landfall, "arrival announces the crossing, not a receipt")
	await _restart()
	_check(
		g.v.phase == "sailing" and g.v.loot == cargo and g.nav.port == "晨潮港",
		"cold restart alongside the first foreign wharf"
	)
	_check(
		g.chart.page == Vector2i.RIGHT and g.chart.marker.is_equal_approx(Courses.EAST[-1]),
		"restore the captain's estimate across the seam"
	)
	_check(
		g.story.supplied == ["灯塔港", "长桥港", "晨潮港"] and g.modal == "",
		"keep resupply receipts without repeating the first crossing"
	)
	g.act("dock")
	g.act("home")
	_check(
		g.v.coins == cargo and cargo >= 4 and g.story.landfall and not g.story.can_claim(),
		"cargo seal earned"
	)
	g.act("people")
	g.act("npc2")
	g.act("agree")
	_check(
		g.story.ship == 2 and g.v.coins == cargo - 4 and g.chart.range_limit == 3.25,
		"shipyard payment"
	)
	_voyage(0, Courses.SOUTH, ["榕荫港", "椰林港"])
	g.act("dock")
	_check(g.story.can_claim(), "chapter prerequisites")
	g.act("people")
	g.act("npc3")
	g.act("agree")
	_check(g.modal == "chapter" and g.story.licensed and g.chart.official, "chart awarded")
	g.act("back")
	g.act("home")
	var samples: Array = g.story.samples.duplicate()
	await _restart()
	_check(
		g.story.licensed and g.v.large_hull and g.chart.strokes.size() == 2,
		"chapter and ink persist"
	)
	_check(g.story.samples == samples and g.story.canal.paid, "surveys and ship deed persist")
	g.act("atlas")
	g.act("official")
	_check(
		g.chart.official and g.chart.strokes.size() == 2, "official chart overlays captain's ink"
	)
	g.act("atlas")
	g.act("official")
	_voyage(0, Courses.SOUTHEAST, ["咸鸭港", "黑石港"])
	_check(
		not g.story.final_delivery and g.nav.region_id() == Vector2i.ONE,
		"arrival alone is not delivery"
	)
	g.act("dock")
	_check(g.story.final_delivery and g.modal == "charter", "delivery receipt")
	_check(crossings == 1 and g.story.oceans.size() == 3, "only the first crossing is announced")
	_check(g.save_warning == "", "last save")
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("chapters: %d failures" % failures)
	quit(1 if failures else 0)
