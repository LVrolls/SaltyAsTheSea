extends SceneTree
## End-to-end chapter rules, with no UI, synthetic sightings or position fixes.
## Every target is a paper coordinate chosen by the player. Positive Y is south.

const Story = preload("res://game/story.gd")
const Voyage = preload("res://game/voyage.gd")
const Navigation = preload("res://game/navigation.gd")
const Canal = preload("res://game/canal.gd")

# Paper courses shared with chapter_test, which submits each target by
# clicking on the table. Each route starts at 白帆港 and crosses a seam.
const EAST := [
	Vector2(2.5, 0),
	Vector2(5, 0),
	Vector2(6, 0),
	Vector2(8.4, 0),
	Vector2(10.8, 0),
	Vector2(13.2, 0),
	Vector2(15.6, 0),
	Vector2(18, 0),
	Vector2(20.25, 0),
	Vector2(22.5, 0),
	Vector2(24.75, 0),
	Vector2(27, 0),
	Vector2(29, 0),
	Vector2(31, 0),
]
const SOUTH := [
	Vector2(1.5, 2.5),
	Vector2(0, 5),
	Vector2(0, 7.5),
	Vector2(-.5, 10),
	Vector2(0, 13),
	Vector2(0, 15),
	Vector2(0, 17),
]
const SOUTHEAST := [
	Vector2(2.5, 1.5),
	Vector2(5, 3),
	Vector2(7.6, 4.4),
	Vector2(10.2, 5.8),
	Vector2(12.8, 7.2),
	Vector2(15.4, 8.6),
	Vector2(18, 10),
	Vector2(20.6, 11.4),
	Vector2(23.2, 12.8),
	Vector2(25.8, 14.2),
	Vector2(28.4, 15.6),
	Vector2(31, 17),
]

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
	story.supplied.clear()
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
	var hull := voyage.hull
	var stocked := story.restock(nav.port, voyage)
	if nav.port != "":
		_check(stocked and voyage.food == voyage.max_food, "fresh supplies at " + nav.port)
		_check(voyage.hull == mini(hull + 1, voyage.max_hull), "limited port repairs")
		_check(not story.restock(nav.port, voyage), "one resupply per harbour per voyage")
	else:
		_check(not stocked, "no supplies in open water")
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


func _continue(course: Array, start: int) -> void:
	for i in range(start, course.size()):
		if failures:
			return
		if voyage.can_play(0):
			_survey()
		else:
			_check(voyage.play(1), "crew works while the survey card cools down")
		_sail(course[i])


func _unload(harbour: String) -> void:
	_check(nav.port == harbour, "can dock at " + harbour)
	var cargo := voyage.loot
	_check(cargo >= 2 and voyage.dock() and voyage.last_gain == cargo, "bank actual cargo")
	_check(not story.unload(nav.region_id(), voyage.last_gain).is_empty(), "outer harbour receipt")
	_check(voyage.home(), "return to port")


func _inland() -> void:
	for _lesson in 3:
		_check(story.inland() and story.conversation(0, voyage).size() == 3, "river lesson")
		story.briefed = true
		story.river += 1
	_check(story.conversation(1, voyage)[2] == "接第一单" and story.ship == 0, "skiff at the lock")
	var canal := Canal.new()
	story.trading = true
	story.canal = Canal.fresh(run_seed)
	for _visit in Canal.LEGS + Canal.WORK.size() + 1:
		if canal.done(story.canal):
			break
		var options: Array = canal.current(story.canal).choices
		var pick := options.find_custom(func(option): return option.available)
		_check(not canal.choose(story.canal, pick).is_empty(), "earn the brig on the canal")
	_check(canal.done(story.canal) and story.inland(), "ship paid before the handover")
	story.trading = false
	story.river += 1
	story.ship = 1
	voyage.coins += canal.bonus(story.canal)
	_check(voyage.coins == 0, "no surplus from unassisted passage")


func _campaign() -> void:
	story = Story.new()
	voyage = Voyage.new()
	voyage._rng.seed = run_seed
	_inland()
	_check(not story.can_claim() and not story.shipyard(voyage), "progress gates at launch")

	# A merchant needs the port supply card between the two early surveys.
	_launch(1, EAST[0])
	_check(story.samples.is_empty(), "sighting alone does not award a sample")
	_survey("拾贝滩")
	_sail(EAST[1])
	_check(not voyage.can_play(0) and voyage.play(3), "survey cooldown and replenishment")
	_sail(EAST[2])
	_survey("灯塔港")
	_sail(EAST[3])
	_continue(EAST, 4)
	if failures:
		return
	_check(story.supplied == ["灯塔港", "长桥港", "晨潮港"], "merchant supply chain")
	_check(nav.region_id() == Vector2i.RIGHT and nav.distance >= 31., "cross eastern boundary")
	story.unload(nav.region_id(), 0)
	_check(not story.landfall, "the seal requires unloading")
	var cargo := voyage.loot
	_unload("晨潮港")
	_check(story.oceans.size() == 1 and story.landfall and not story.can_claim(), "first seal")
	_check(voyage.coins == cargo and cargo >= 4 and story.shipyard(voyage), "pay four earned coins")
	_check(story.ship == 2 and voyage.large_hull and voyage.coins == cargo - 4, "new hull persists")
	_check(not story.shipyard(voyage), "only buy ship once")

	# The larger ship allows legs longer than 2.5 miles.
	_launch(0, SOUTH[0])
	_check(voyage.max_hull == 8 and voyage.max_food == 12, "large ship's next launch")
	_survey("琥珀岛")
	_check(story.samples.size() >= 3 and not story.can_claim(), "still need a second sea")
	_sail(SOUTH[1])
	_continue(SOUTH, 2)
	if failures:
		return
	_check(story.supplied == ["榕荫港", "椰林港"], "new voyage replenishes in new ports")
	_check(nav.region_id() == Vector2i.DOWN, "cross southern boundary")
	_unload("椰林港")
	_check(story.oceans.size() == 2 and story.can_claim(), "first chapter requirements")
	if story.can_claim() and story.conversation(3, voyage)[2] == "领取正本":
		story.licensed = true
	_check(story.licensed and not story.can_claim() and not story.final_delivery, "licensed once")
	var saved := story.pack().duplicate(true)
	story = Story.new()
	story.restore(saved)
	_check(
		story.licensed and story.samples == saved.samples and story.ship == 2, "chapter restored"
	)
	_check(story.canal.paid and story.supplied == saved.supplied, "receipts restored")

	_launch(0, SOUTHEAST[0])
	_continue(SOUTHEAST, 1)
	if failures:
		return
	_check(story.supplied == ["咸鸭港", "黑石港"], "corner supply chain")
	_check(
		nav.region_id() == Vector2i.ONE and not story.final_delivery,
		"arrival alone does not deliver"
	)
	_unload("黑石港")
	_check(story.final_delivery and voyage.runs == 3, "complete the charter in three voyages")
	_check(Story.valid(story.pack()), "completed story can be saved")
