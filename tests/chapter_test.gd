extends SceneTree
## Exercise chapter decisions through the actual table actions, across chart
## seams and a cold restart. No writing positions or progress flags.
const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
const Atlas = preload("res://game/atlas.gd")
var path := "user://chapters-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
var g
var failures := 0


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


func _paper(p: Vector2) -> void:
	var page := Atlas.page(p)
	if g.chart.page != page:
		g.act("atlas")
		g.act("page%d" % ((page.y + 1) * 3 + page.x + 1))
	g._on_paper(g.chart.pixel(p))


func _launch(crew: int, p: Vector2) -> void:
	g.act("crew%d" % crew)
	_paper(p)
	g.act("begin")
	g.nav._rng.seed = g.v.runs
	g.v._rng.seed = g.v.runs
	for card in ["card4", "card1", "card2"]:
		g.act(card)
	_passage(p)


func _leg(p: Vector2, card: String = "card0") -> void:
	g.act(card)
	_paper(p)
	_passage(p)


func _passage(p: Vector2) -> void:
	var start: Vector2 = g.chart.marker
	g.act("step")
	_check(g.travelling, "no passage started")
	g.act("skip")
	if g.modal == "crossing":
		g.act("back")
	_check(g.chart.marker == start and g.story.pending, "no automatic fix at sea")
	_check(g.chart.last_target.is_equal_approx(p), "cross-sheet target")
	_paper(p)
	_check(not g.story.pending and g.chart.marker.is_equal_approx(p), "manual placement")
	_check(g.save_warning == "", "passage saved")


func _run() -> void:
	await _load_game()
	for i in 3:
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
	_launch(1, Vector2(2.5, 0))
	_leg(Vector2(5, 0))
	_leg(Vector2(6, 0), "card3")
	_leg(Vector2(8.5, 0))
	g.act("dock")
	g.act("home")
	_check(g.v.coins == 4 and g.story.landfall and not g.story.can_claim(), "cargo seal earned")
	g.act("people")
	g.act("npc2")
	g.act("agree")
	_check(g.story.ship == 2 and g.v.coins == 0 and g.chart.range_limit == 3.25, "shipyard payment")
	_launch(0, Vector2(1.5, 2.5))
	_leg(Vector2(0, 5))
	g.act("dock")
	_check(g.story.can_claim(), "chapter prerequisites")
	g.act("people")
	g.act("npc3")
	g.act("agree")
	_check(g.modal == "chapter" and g.story.licensed and g.chart.official, "chart awarded")
	g.act("back")
	g.act("home")
	g.queue_free()
	await process_frame
	await _load_game()
	_check(
		g.story.licensed and g.v.large_hull and g.chart.strokes.size() == 2,
		"chapter and ink persist"
	)
	g.act("atlas")
	g.act("official")
	_check(
		g.chart.official and g.chart.strokes.size() == 2, "official chart overlays captain's ink"
	)
	g.act("atlas")
	g.act("official")
	_launch(0, Vector2(2.5, 1.5))
	_leg(Vector2(5, 3))
	_leg(Vector2(7.5, 5))
	g.act("dock")
	_check(g.story.final_delivery and g.modal == "charter", "delivery receipt")
	_check(g.save_warning == "", "last save")
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("chapters: %d failures" % failures)
	quit(1 if failures else 0)
