extends SceneTree
## Run with godot --headless --path . --script res://tests/voyage_test.gd

const Voyage := preload("res://game/voyage.gd")
const SEA := {"type": "calm", "name": ""}
const PORT := {"type": "port", "name": "灯塔港"}

var count := 0
var failures := 0


func _init() -> void:
	_test_crews()
	_test_exchange()
	_test_loss()
	_test_career()
	_test_encounters()
	print("Voyage: %d checks, %d failed" % [count, failures])
	quit(1 if failures else 0)


func check(valid: bool, context: String) -> void:
	count += 1
	if not valid:
		failures += 1
		push_error(context)


func _test_crews() -> void:
	for crew in 3:
		var v := Voyage.new()
		check(not v.begin(3) and not v.begin(-1), "unknown crew")
		check(v.begin(crew, true) and not v.begin(), "cannot launch twice")
		check(v.food == [12, 10, 10][crew] and v.hull == [6, 6, 8][crew], "sponsor, hull")
		check(v.capacity == [8, 14, 10][crew] and v.oars == [2, 1, 3][crew], "loadout")
		check(v.cards.size() == 5 and v.cards[1].key == ["scout", "trade", "board"][crew], "skills")
		check(not v.play(-1) and not v.play(5) and not v.play(3), "invalid card or full supplies")
		check(not v.advance(SEA) and not v.dock(), "cannot skip the first turn or flee")
		var passive: int = v.cards[1].rate
		check(v.play(4) and v.cards[1].rate == 100 and not v.can_move(), "journal activation")
		check(v.play(1) and v.last_success and not v.play(1), "guaranteed roll")
		check(v.loot == crew + 2 and v.ap == 1, "crew effect")
		check(v.play(0) and not v.play(2) and v.can_move(), "AP limit")
		check(not v.advance({"type": "bad"}) and v.turn == 1, "invalid event")
		check(v.advance(SEA) and v.turn == 2, "one step")
		check(v.cards[1].rate == passive - 10, "journal consumed")
		check(not v.can_play(1) and v.can_play(0) == (crew == 0), "crew cooldown")
		check(v.play(3) and v.food == v.max_food, "supply capped")
		check(
			v.advance(PORT) and v.can_play(1) and not v.can_play(3),
			"skill returned, port card exhausted"
		)
		check(v.dock() and v.home() and v.begin(crew), "relaunch")
		check(
			v.food == [10, 8, 8][crew] and v.cards[1].rate == passive, "sponsor expires, passive reset"
		)


func _test_exchange() -> void:
	var v := Voyage.new()
	v.begin(1)
	v.play(4)
	v.play(1)
	v.play(2)
	v.advance({"type": "fish", "name": "拾贝滩"})
	check(v.location == "拾贝滩" and v.play(2), "draw from fishing pool")
	var cargo := v.loot
	check(cargo >= 5 and v.advance(PORT) and v.dock(), "first extraction")
	check(v.coins == cargo and v.last_gain == cargo and v.loot == 0, "conversion")
	check(v.cards.is_empty() and not v.dock() and not v.upgrade(), "settle once")
	check(v.home() and v.upgrade() and v.level == 1 and v.coins == cargo - 5, "first refit")
	check(not v.upgrade() and v.upgrade_cost() == 8, "insufficient funds")
	v.begin(1)
	check(v.capacity == 16 and v.oars == 2 and v.cards[3].text.contains("+3"), "permanent refit")
	for i in 8:
		check(v.play(2), "regular action at sea")
		check(v.advance(PORT), "can go past a port")
	check(v.food == 0 and not v.can_move() and v.dock(), "last ration safe at port")


func _test_loss() -> void:
	var v := Voyage.new()
	v.restore({"coins": 7, "level": 1, "runs": 2})
	v.begin(0)
	for i in 3:
		check(v.play(2) if i == 0 else v.play(0), "sail into danger")
		check(v.advance({"type": "beast"}), "monster event")
	check(v.phase == "lost" and v.loot == 0 and v.coins == 7 and not v.dock(), "shipwreck")
	v.home()
	v.begin(0)
	for i in 10:
		v.play(0)
		v.advance(SEA)
	check(v.phase == "lost" and v.food == 0 and v.hull > 0, "starvation")
	check(v.cards.is_empty() and v.level == 1 and v.runs == 4, "career survives loss")


func _test_career() -> void:
	var v := Voyage.new()
	var valid := {"coins": 25, "level": 0, "runs": 3}
	check(v.restore(JSON.parse_string(JSON.stringify(valid))), "JSON restore")
	check(v.upgrade() and v.upgrade() and v.upgrade() and not v.upgrade(), "level cap")
	var saved := v.snapshot()
	check(saved == {"coins": 1, "level": 3, "runs": 3}, "career fields")
	for bad in [
		{},
		{"runs": 0, "coins": 0, "level": 4},
		{"runs": 0.1, "coins": 0, "level": 0},
		{"runs": -1, "coins": 0, "level": 0},
		{"runs": [], "coins": "12", "level": "0"}
	]:
		check(not v.restore(bad) and v.snapshot() == saved, "reject bad save atomically")
	v.begin()
	check(not v.restore(valid) and v.snapshot().runs == 4, "do not load into a voyage")


func _test_encounters() -> void:
	# Every draw must leave a legal move, including with skills on cooldown.
	var drawn := {}
	for seed_value in range(32):
		var v := Voyage.new()
		v._rng.seed = seed_value
		v.begin(seed_value % 3, true)
		for key in ["calm", "fish", "storm", "ruin", "pirate", "beast", "port"]:
			drawn[v.cards[2].key] = true
			check(v.can_play(2) and v.play(2) and not v.play(2), "one chance card per turn")
			check(
				v.loot <= v.capacity and v.hull <= v.max_hull and v.food <= v.max_food, "resource bounds"
			)
			if v.phase == "lost":
				break
			check(v.advance({"type": key}), "advance to " + key)
			if v.phase == "lost":
				break
		if v.phase == "sailing":
			check(v.dock(), "can end every route")
	for event in Voyage.EVENTS.values():
		for key in event[3]:
			check(drawn.has(key), "exercise draw " + key)
