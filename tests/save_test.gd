extends SceneTree
## Import assets first. Then run godot --headless --path . --script res://tests/save_test.gd

const Save := preload("res://game/save.gd")
const Voyage := preload("res://game/voyage.gd")
const Navigation := preload("res://game/navigation.gd")
const Chart := preload("res://game/chart.gd")

var count := 0
var failures := 0


func check(valid: bool, label: String) -> void:
	count += 1
	if not valid:
		failures += 1
		push_error(label)


func _init() -> void:
	# Never read, modify or remove the player's save.
	var path := ProjectSettings.globalize_path(
		"user://test-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	var save := Save.new(path)
	var v := Voyage.new()
	var n := Navigation.new()
	var c := Chart.new()
	var prefs := {"crew": 1, "sound": false, "sponsor": true, "book": {"tabs": [1, 3]}}
	check(save.read(v, n, c).is_empty(), "missing checkpoint")
	v.restore({"coins": 8, "level": 1, "runs": 3})
	c.strokes.append(PackedVector2Array([Vector2(30, 100), Vector2(84, 200)]))
	c.marks.append({"name": "穿浪处", "pos": Vector2(-1.25, 2.5)})
	c.landmarks["拾贝滩"] = Vector2(3, 0.25)
	c.route.assign([Vector2(1.5, 0), Vector2(6, 0)])
	check(save.write(v, n, c, prefs), "port plan")
	var copy := Voyage.new()
	var nav := Navigation.new()
	var chart := Chart.new()
	check(save.read(copy, nav, chart) == prefs, "preferences")
	check(chart.route == c.route and chart.strokes == c.strokes, "chart plan and ink")
	check(chart.landmarks == c.landmarks and chart.marks == c.marks, "landmarks and names")
	check(copy.snapshot() == v.snapshot() and copy.phase == "port", "career")
	n.begin(c.route, 1698818996191)
	v.begin(1, true)
	v.play(0)
	v.play(2)
	v.advance(n.step())
	c.wake.append(n.estimated)
	v.play(3)
	v.advance(n.step())
	c.wake.append(n.estimated)
	v.play(4)
	v.play(1)
	check(save.write(v, n, c, prefs), "replace old checkpoint")
	check(save.read(copy, nav, chart) == prefs, "resume at sea")
	check(copy.cards == v.cards and copy.ap == v.ap and copy.turn == v.turn, "restore hand and AP")
	check(chart.route == n.route and chart.wake == c.wake, "navigator route and wake")
	check(nav._position == n._position and nav._cell == n._cell and nav._seen == n._seen, "hidden state")
	check(nav.sightings == n.sightings and nav.hint == n.hint, "sightings")
	check(copy._rng.state == v._rng.state and nav._rng.state == n._rng.state, "64-bit RNGs")
	while not n.route.is_empty() and v.phase == "sailing":
		if not v.can_move():
			check(v.play(2) and copy.play(2), "both hands playable")
		var event := n.step()
		check(event == nav.step(), "reproduce next encounter")
		check(v.advance(event) and copy.advance(event), "advance after reload")
		check(v.cards == copy.cards and v.loot == copy.loot, "same draws, same rewards")
	check(v.dock() and save.write(v, n, c, prefs), "save settlement")
	check(save.read(copy, nav, chart) == prefs and copy.phase == "banked", "reload settlement")
	check(not copy.dock() and copy.coins == v.coins, "no double pay")
	v.home()
	check(not save.write(v, n, c, {"crew": -1}), "reject invalid preference")
	check(DirAccess.make_dir_absolute(path + ".new") == OK, "simulate unwritable temporary file")
	check(not save.write(v, n, c, prefs), "write failure")
	DirAccess.remove_absolute(path + ".new")
	check(save.read(copy, nav, chart) == prefs and copy.phase == "banked", "old checkpoint survives")
	var good := FileAccess.get_file_as_bytes(path)
	var wrong_version := good.duplicate()
	wrong_version.encode_u32(4, Save.VERSION + 1)
	var damaged := good.duplicate()
	damaged[-1] ^= 1
	for bytes in [wrong_version, damaged, good.slice(0, 13)]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(bytes)
		f.close()
		check(save.read(v, n, c).has("error") and v.phase == "port", "bad data leaves live run intact")
	DirAccess.remove_absolute(path)
	c.free()
	chart.free()
	print("Checkpoint: %d checks, %d failed" % [count, failures])
	quit(1 if failures else 0)
