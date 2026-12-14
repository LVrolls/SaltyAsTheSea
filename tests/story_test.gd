extends SceneTree
## End-to-end chapter rules, with no UI, synthetic sightings or position fixes.
## Every target is a paper coordinate chosen by the player. Positive Y is south.

const Story = preload("res://game/story.gd")
const Voyage = preload("res://game/voyage.gd")
const Navigation = preload("res://game/navigation.gd")

var story := Story.new()
var voyage := Voyage.new()
var nav := Navigation.new()
var checks := 0
var failures := 0
var run_seed := 0


func _initialize() -> void:
	# Use the same choices across different weather rolls and opportunity hands.
	for i in range(32):
		run_seed = 3 * i
		_campaign()
		if failures:
			break
	print("story: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("seed %d, voyage %d: %s" % [run_seed, voyage.runs, label])


func _launch(crew: int, first_target: Vector2) -> void:
	_check(voyage.begin(crew), "leave home")
	nav.begin([first_target], run_seed + voyage.runs)
	# Journal guarantees a successful crew action. Also recover the starting cargo.
	_check(voyage.play(4) and voyage.play(1) and voyage.play(2), "load cargo from cards")
	_check(voyage.loot >= 3, "cargo on board")
	_sail(first_target)


func _sail(target: Vector2) -> void:
	var start := nav.estimated
	var limit := 3.25 if story.ship == 2 else 2.5
	_check(not story.pending and start.distance_to(target) <= limit, "within ship range")
	_check(voyage.can_move(), "spent action points before setting sail")
	if nav.route.is_empty():
		nav.route.append(target)
	var encounter := nav.step()
	_check(voyage.advance(encounter) and voyage.phase == "sailing", "resolve real encounter")
	story.reach(nav.region_id())
	if story.first_crossing:
		story.first_crossing = false  # Close the first crossing notice.
	story.pending = true
	_check(nav.estimated == start and nav.route.is_empty(), "boat waits for player placement")
	_check(not nav.legs.is_empty() and nav.legs[-1].estimated.is_equal_approx(target), "reach plan")
	# Put the piece at the target, without consulting the hidden ship position.
	nav.estimated = target
	story.pending = false


func _survey(expected := "") -> void:
	_check(voyage.cards[0].key == "survey" and voyage.play(0), "play available survey card")
	story.sight = nav.survey(voyage.build_id == 0)
	var added := story.record_survey(nav.sightings)
	story.note(story.sight)
	if expected != "":
		_check(nav.sightings.any(func(s): return s.name == expected), "see " + expected)
		_check(added.contains(expected) and story.samples.has(expected), "collect " + expected)


func _unload(harbour: String) -> void:
	_check(nav.port == harbour, "can dock at " + harbour)
	var cargo := voyage.loot
	_check(cargo >= 2 and voyage.dock() and voyage.last_gain == cargo, "bank actual cargo")
	_check(not story.unload(nav.region_id(), voyage.last_gain).is_empty(), "outer harbour receipt")
	_check(voyage.home(), "return to port")


func _campaign() -> void:
	story = Story.new()
	voyage = Voyage.new()
	voyage._rng.seed = run_seed
	# The table owns the tutorial and licence buttons. Mirror their gated transitions.
	for lesson in range(4):
		_check(story.inland() and story.conversation(0, voyage).size() == 3, "river lesson")
		story.briefed = true
		story.river += 1
	story.ship = 1
	_check(not story.can_claim() and not story.shipyard(voyage), "progress gates at launch")

	# Sail east. A merchant needs the port supply card between the two surveys.
	_launch(1, Vector2(2.5, 0))
	_check(story.samples.is_empty(), "sighting alone does not award a sample")
	_survey("拾贝滩")
	_sail(Vector2(5, 0))
	_check(not voyage.can_play(0) and voyage.play(3), "survey cooldown and replenishment")
	_sail(Vector2(6, 0))
	_survey("灯塔港")
	_sail(Vector2(8.5, 0))
	story.unload(nav.region_id(), 0)
	_check(not story.landfall, "the seal requires unloading")
	_unload("晨潮港")
	_check(story.oceans.size() == 1 and story.landfall and not story.can_claim(), "first seal")
	_check(voyage.coins == 4 and story.shipyard(voyage), "pay four earned coins")
	_check(story.ship == 2 and voyage.large_hull and voyage.coins == 0, "new hull persists")
	_check(not story.shipyard(voyage), "only buy ship once")

	# The larger ship now allows legs longer than 2.5 miles.
	_launch(0, Vector2(1.5, 2.5))
	_check(voyage.max_hull == 8 and voyage.max_food == 12, "large ship's next launch")
	_survey("琥珀岛")
	_check(story.samples.size() == 3 and not story.can_claim(), "still need a second sea")
	_sail(Vector2(0, 5))
	_unload("椰林港")
	_check(story.oceans.size() == 2 and story.can_claim(), "first chapter requirements")
	if story.can_claim() and story.conversation(3, voyage)[2] == "领取正本":
		story.licensed = true
	_check(story.licensed and not story.can_claim() and not story.final_delivery, "licensed once")
	var saved := story.pack().duplicate(true)
	story = Story.new()
	story.restore(saved)
	_check(story.licensed and story.samples.size() == 3 and story.ship == 2, "chapter restored")

	# Aim a little west of the corner port to allow for the eastward current.
	_launch(0, Vector2(2.5, 1.5))
	_survey()
	_sail(Vector2(5, 3))
	_survey()
	_sail(Vector2(7.5, 5))
	_check(not story.final_delivery, "arrival alone does not deliver")
	_unload("黑石港")
	_check(story.final_delivery and voyage.runs == 3, "complete the charter in three voyages")
	_check(Story.valid(story.pack()), "completed story can be saved")
