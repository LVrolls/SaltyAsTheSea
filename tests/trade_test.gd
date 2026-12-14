extends SceneTree
## godot --headless --path . --script res://tests/trade_test.gd
const Voyage = preload("res://game/voyage.gd")
const Save = preload("res://game/save.gd")
const Navigation = preload("res://game/navigation.gd")
const Chart = preload("res://game/chart.gd")

var count := 0
var failures := 0


func _initialize() -> void:
	_trade()
	_full_hold()
	_guard()
	_discards()
	_checkpoint()
	print("trade: %d checks, %d failed" % [count, failures])
	quit(1 if failures else 0)


func _check(value: bool, label: String) -> void:
	count += 1
	if not value:
		failures += 1
		push_error(label)


func _trade() -> void:
	var v := Voyage.new()
	_check(not v.exchange(0) and not v.use_store(0), "no trading before departure")
	v.begin()
	for i in [-1, 3]:
		_check(not v.exchange(i) and not v.use_store(i), "unknown store")
	for i in 3:
		_check(not v.can_use_store(i) and v.can_exchange(i), "available on first hand")
		_check(v.exchange(i) and not v.exchange(i), "one copy per trip")
	_check(v.stores == [1, 1, 1] and v.reserved() == 6 and v.free_slots() == 2, "slot costs")
	_check(not v.use_store(0) and not v.use_store(1), "no waste at full health")
	_check(v.ap == 2 and not v.can_move(), "trading does not play a card")
	_check(v.play(4) and v.play(1) and v.play(2), "gain three cargo with only two free slots")
	_check(v.loot == 2 and v.free_slots() == 0 and v.reserved() == 6, "protect supplies")
	v.advance({"type": "beast"})
	_check(v.hull == v.max_hull - 2 and v.food == v.max_food - 1, "held guard is not equipped")
	_check(v.use_store(0) and v.food == v.max_food and v.free_slots() == 1, "ration capped")
	_check(v.use_store(1) and v.hull == v.max_hull and v.free_slots() == 3, "repair twice")
	_check(v.use_store(2) and v.guard and v.reserved() == 0, "equip guard")
	_check(v.ap == 2 and v.stores == [2, 2, 2], "cost no action points")
	for i in 3:
		_check(not v.exchange(i) and not v.use_store(i), "spent supply unavailable")
	v.play(0)
	v.advance({"type": "port"})
	_check(v.dock() and v.last_gain == 2 and v.coins == 2, "settle cargo only")
	_check(v.discards.is_empty() and not v.guard and v.stores == [0, 0, 0], "clear on docking")
	v.home()
	v.begin()
	_check(v.exchange(1) and v.exchange(2) and v.use_store(2), "new voyage restocks")
	v.play(2)
	v.retire()
	_check(v.discards.is_empty() and not v.guard and v.stores == [0, 0, 0], "clear on loss")


func _full_hold() -> void:
	var v := Voyage.new()
	v.begin()
	v.exchange(0)
	v.exchange(1)
	v.play(4)
	v.play(1)
	v.play(2)
	_check(v.free_slots() == 2 and not v.exchange(2), "three slots unavailable")
	v.advance({"type": "calm"})
	v.play(0)
	v.advance({"type": "storm"})
	_check(v.use_store(0) and v.food == v.max_food, "restore two rations")
	_check(v.exchange(2) and v.free_slots() == 0, "reuse released space")
	_check(v.use_store(1) and v.hull == v.max_hull, "repair capped at one")
	v.improve_hull()
	_check(v.free_slots() == 6 and v.reserved() == 3, "ship upgrade preserves stores")


func _guard() -> void:
	for encounter in ["storm", "pirate", "beast"]:
		var v := Voyage.new()
		v.begin()
		v.exchange(2)
		v.use_store(2)
		v.play(0)
		v.advance({"type": "calm"})
		_check(v.guard, "calm sea keeps protection")
		v.play(0)
		v.advance({"type": encounter})
		_check(not v.guard and v.hull == v.max_hull, "stop " + encounter)
		_check(v.note.contains("护舷索") and v.event_text.contains("护舷索"), "report protection")
		v.play(0)
		v.advance({"type": "beast"})
		_check(v.hull == v.max_hull - 2, "protect only one event")
	var failed := false
	for seed_value in 32:
		var v := Voyage.new()
		v._rng.seed = seed_value
		v.begin(2)
		v.exchange(2)
		v.use_store(2)
		v.play(1)
		if not v.last_success:
			failed = true
			_check(v.guard and v.hull == v.max_hull - 1, "guard only covers event damage")
			break
	_check(failed, "exercise failed crew action")


func _discards() -> void:
	var v := Voyage.new()
	v.begin()
	_check(v.discards.is_empty(), "empty initial pile")
	var expected: Array[String] = [v.cards[2].title]
	v.play(2)
	_check(v.discards == expected and not v.play(2), "used card goes straight to discard")
	v.advance({"type": "calm"})
	_check(v.discards == expected, "do not discard a used card twice")
	for i in 4:
		expected.append(v.cards[2].title)
		v.play(0)
		_check(v.discards.size() == expected.size() - 1, "no discard for crew skill")
		v.advance({"type": "port"})
		_check(v.discards == expected, "unused opportunities including repeated titles")


func _store(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	var payload := var_to_bytes(data)
	f.store_32(Save.MAGIC)
	f.store_32(Save.VERSION)
	f.store_buffer(Save._digest(payload))
	f.store_buffer(payload)
	f.close()


func _checkpoint() -> void:
	var path := ProjectSettings.globalize_path(
		"user://trade-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	var save := Save.new(path)
	var v := Voyage.new()
	var nav := Navigation.new()
	var chart := Chart.new()
	var prefs := {"soft_light": true}
	chart.pins.append({"kind": 3, "pos": Vector2.ZERO})
	v.begin()
	v.exchange(0)
	v.exchange(2)
	v.use_store(2)
	v.play(2)
	_check(save.write(v, nav, chart, prefs), "save active guard, ration and discard")
	var restored := Voyage.new()
	_check(save.read(restored, nav, chart) == prefs, "read trade checkpoint")
	_check(restored.guard and restored.stores == [1, 0, 2], "held and equipped")
	_check(restored.discards == v.discards and restored.reserved() == 1, "hold and pile")
	restored.advance({"type": "beast"})
	_check(restored.hull == v.hull and restored.discards.size() == 1, "resume without duplicate")
	var data := Save._read_checked(path, Save.VERSION)
	for invalid in [
		{"stores": [1, 1]},
		{"stores": [0, true, 2]},
		{"stores": [0, 0, 3]},
		{"stores": [1, 0, 1]},
		{"guard": 1},
		{"loot": v.capacity},
		{"discards": ["测绘"]},
		{"discards": ["捞起浮箱", "捞起浮箱"]},
	]:
		var corrupt := data.duplicate(true)
		corrupt.voyage.merge(invalid, true)
		_store(path, corrupt)
		_check(save.read(restored, nav, chart).has("error") and not restored.guard, "invalid data")
	for field in ["stores", "guard", "discards"]:
		data.voyage.erase(field)
	_store(path, data)
	_check(save.read(restored, nav, chart) == prefs, "v0.4.0 import")
	_check(restored.stores == [0, 0, 0] and not restored.guard, "old inventory defaults")
	_check(restored.discards.is_empty() and restored.cards == v.cards, "keep old hand")
	_check(restored.exchange(2) and save.write(restored, nav, chart, prefs), "save migrated run")
	DirAccess.remove_absolute(path)
	chart.free()
