extends SceneTree
## godot --headless --path . --script res://tests/dive_test.gd
const Dive = preload("res://game/dive.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	_equipment()
	_pressure()
	_captain()
	_letters()
	_replay()
	print("dive: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 10:
			push_error(label)


func _state(d: Dive) -> Array:
	return [
		d.profile,
		d.profile_hint,
		d.depth,
		d.oxygen,
		d.tools,
		d.lit,
		d.weight,
		d.haul,
		d.loot,
		d.offer(),
		d.posted,
		d.marks,
		d.relic,
		d.lost,
		d.done,
		d.log,
		d.cards.duplicate(true),
		d.actions.duplicate()
	]


func _play(n: int, line := "", profile := 0) -> Dive:
	var d := Dive.new()
	d.start(n, profile)
	for id in line.split(" ", false):
		_check(d.act(id), "seed %d: %s in %s" % [n, id, line])
	return d


func _reject(d: Dive, ids: Array) -> void:
	var before := _state(d)
	for id in ids:
		_check(not d.can_act(id) and not d.act(id) and _state(d) == before, "reject " + id)


func _equipment() -> void:
	_reject(Dive.new(), ["0", "lamp", "tool", "surface"])
	var d := _play(0)
	_reject(d, ["", "tool", "-1", "3", "00", "0.0", "1 ", "dive_1", "surface "])
	_check(d.act("surface") and d.done and not d.lost and d.loot == 0, "empty ascent")
	_reject(d, ["surface", "0", "lamp", "tool"])
	d.start(0, 0)
	_check(_state(d) == _state(_play(0)), "same instance starts fresh")
	var original := d.cards.duplicate(true)
	_check(d.act("lamp") and d.lit and d.tools == 0 and d.depth == 0, "light three cabins")
	_reject(d, ["lamp", "tool"])
	for i in 3:
		var c := d.cards[i]
		var blind := _play(0, str(i))
		_check(c.low == c.high and c.low == 12 - blind.oxygen, "lamp never rerolls")
		_check(c.value == original[i].value + 2, "bonus on every available choice")
	_check(d.act("1") and not d.lit and d.haul == 3, "bonus paid once")
	_check(d.cards == _play(0, "1").cards, "lamp leaves next room intact")
	var pump := _play(0, "1 tool")
	_check(pump.oxygen == 12 and pump.tools == 0 and pump.depth == 1, "pump capped")
	_reject(pump, ["lamp", "tool"])


func _pressure() -> void:
	var heavy := _play(0, "0")
	var light := _play(0, "1")
	_check(heavy.weight == 3 and light.weight == 0, "same wreck with different loads")
	for i in 3:
		var a := heavy.cards[i]
		var b := light.cards[i]
		_check(a.title == b.title and a.low == b.low + 1 and a.high == b.high + 1, "drag")
	var d := _play(0, "0 0 0")
	_reject(d, ["0", "1", "2", "lamp"])
	_check(d.can_act("surface") and d.loot == 2, "bank when all choices are blocked")
	_check(d.act("tool") and d.oxygen == 4, "reserve of three")
	for i in 3:
		_check(d.cards[i].risk == [0, 2, 1][i], "pump updates risk")
	_reject(d, ["1"])
	_check(d.can_act("0") and d.can_act("2"), "safe and uncertain choices enabled")
	var floor_run := _play(0, "1 2 2 tool 0 0 1 0")
	_check(floor_run.done and floor_run.oxygen > 0 and floor_run.depth == 7, "bottom")
	var windfall := _play(5, "1 2 2 1 lamp 0 1 1")
	_check(windfall.done and windfall.haul == 22 and windfall.loot == 4, "silver cap")


func _captain() -> void:
	var skip := _play(5, "2 1 tool")
	_check(skip.marks == 2 and skip.cards[1].relic, "both seals open captain's cabin")
	_check(skip.act("2") and not skip.relic and not skip.done, "leave the relic behind")
	for c in skip.cards:
		_check(not c.mark and not c.relic, "only one opportunity")
	_check(skip.offer() == 0 and skip.act("surface") and not skip.posted, "offer expired")
	var exact := _play(0, "2 tool 1 1")
	_check(exact.done and exact.oxygen == 0 and exact.relic and exact.loot == 1, "last breath")
	_reject(exact, ["surface", "1", "lamp", "tool"])
	var bank := _play(3, "0 tool 0 2 0")
	_check(not bank.done and bank.relic and bank.loot > 0, "relic still at stake")
	bank.relic_name = "旧铜钟"
	_check(bank.act("surface") and bank.done and bank.relic and bank.loot > 0, "bank relic")
	_check(bank.log.contains("旧铜钟"), "name the recovered item")
	var bust := _play(3, "0 tool 0 2 0 2")
	_check(bust.done and bust.lost and not bust.relic and bust.loot == 0 and bust.haul == 0, "bust")
	_reject(bust, ["surface", "0", "tool", "lamp"])


func _letters() -> void:
	# This v0.12.0 save has one breath left. Both ordinary cabins bust,
	# while opening the captain's cabin spends exactly the remaining air.
	var d := _play(11, "1 tool 2", 3)
	_check(d.oxygen == 1 and d.haul == 3 and d.marks == 2, "resume old seal choice")
	_check(d.offer() == 1 and d.loot == 0 and not d.posted, "preview only")
	_check(d.act("surface") and d.done and d.posted and not d.relic, "post letters")
	_check(d.loot == 1 and d.haul == 3 and d.offer() == 0 and d.log.contains("交信"), "receipt")
	_reject(d, ["surface"])
	d.start(11, 3)
	_check(not d.posted and d.offer() == 0 and d.loot == 0, "reset receipt")
	for id in ["0", "1", "2"]:
		var alternative := _play(11, "1 tool 2 " + id, 3)
		_check(alternative.done and not alternative.posted, "no automatic bounty")
		if id == "2":
			_check(alternative.relic and alternative.loot == 1, "original last-breath reward")
		else:
			_check(alternative.lost and alternative.loot == 0, "original bust")
	for id in ["lamp", "tool"]:
		var prepared := _play(5, "2 1")
		_check(prepared.act(id) and prepared.offer() == 1, "tools preserve the offer")
	var bonus := _play(18, "1 2 tool 2 0 2 0")
	_check(bonus.loot == 3 and bonus.act("surface") and bonus.loot == 4, "fourth silver")
	var capped := _play(5, "2 1")
	capped.haul = 20
	capped.loot = 4
	_check(capped.offer() == 0 and capped.act("surface"), "cap hides the offer")
	_check(not capped.posted and capped.loot == 4, "no double credit")


func _replay() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1934
	for p in 6:
		for n in 48:
			var d := Dive.new()
			d.start(n, p)
			var steps := []
			while not d.done and d.actions.size() < 8:
				_check(d.cards.size() == 3 and d.can_act("surface"), "live board")
				var options := []
				for i in 3:
					var c := d.cards[i]
					_check(c.low > 0 and c.high >= c.low and c.value > 0, "valid range")
					_check(not c.mark or d.depth + (2 - d.marks) < 7, "time for captain")
					if d.can_act(str(i)):
						options.append(str(i))
				for id in ["tool", "lamp"]:
					if d.can_act(id):
						options.append(id)
				var pick: String = (
					"surface"
					if options.is_empty()
					else options[rng.randi_range(0, options.size() - 1)]
				)
				_check(d.act(pick), "advertised action")
				steps.append(_state(d))
			_check(d.done and d.actions.size() <= 8 and d.cards.is_empty(), "bounded run")
			var replay := Dive.new()
			replay.start(n, p)
			for step in d.actions.size():
				_check(replay.act(d.actions[step]), "replay a saved input")
				_check(_state(replay) == steps[step], "seed %d, profile %d, step %d" % [n, p, step])
