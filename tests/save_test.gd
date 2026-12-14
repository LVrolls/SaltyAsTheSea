extends SceneTree
## Import assets first. Then run godot --headless --path . --script res://tests/save_test.gd

const Save := preload("res://game/save.gd")
const Voyage := preload("res://game/voyage.gd")
const Navigation := preload("res://game/navigation.gd")
const Chart := preload("res://game/chart.gd")
const Story := preload("res://game/story.gd")

var count := 0
var failures := 0


func check(valid: bool, label: String) -> void:
	count += 1
	if not valid:
		failures += 1
		push_error(label)


func _init() -> void:
	# All files, including the legacy save, stay in this disposable directory.
	var directory := ProjectSettings.globalize_path(
		"user://test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	if DirAccess.make_dir_absolute(directory) != OK:
		push_error("Cannot create isolated save folder")
		quit(1)
		return
	_round_trip(directory.path_join("captain04.save"))
	_legacy(directory)
	check(DirAccess.remove_absolute(directory) == OK, "no unexpected save files")
	print("Checkpoint: %d checks, %d failed" % [count, failures])
	quit(1 if failures else 0)


func _round_trip(path: String) -> void:
	var save := Save.new(path)
	var v := Voyage.new()
	var n := Navigation.new()
	var c := Chart.new()
	var story := Story.new()
	var prefs := {"crew": 1, "sound": false, "sponsor": true, "book": {"tabs": [1, 3]}}
	check(save.read(v, n, c).is_empty(), "missing checkpoint")
	check(save.write(v, n, c, prefs), "preferences without story")
	prefs.story = story.pack()
	check(save.write(v, n, c, prefs), "first lesson")
	v.restore({"coins": 8, "level": 1, "runs": 3})
	story.river = 4
	story.ship = 1
	story.reach(Vector2i.UP)
	c.strokes.append(PackedVector2Array([Vector2(-1, 1), Vector2(4, 2)]))
	story.note("故乡的岸线已绘入白帆海")
	check(story.shipyard(v), "upgrade before departure")
	prefs.story = story.pack()
	c.page = Vector2i(1, -1)
	c.strokes.append(PackedVector2Array([Vector2(6, -3), Vector2(10, -6)]))
	c.marks.append({"name": "穿浪处", "pos": Vector2(-1.25, 2.5)})
	c.landmarks["拾贝滩"] = Vector2(3, 0.25)
	for kind in 3:
		c.pins.append({"pos": Vector2(13 + kind, -7.25), "kind": kind})
	c.route.assign([Vector2(1.5, 0), Vector2(3, 0)])
	check(save.write(v, n, c, prefs), "port plan")
	var copy := Voyage.new()
	var nav := Navigation.new()
	var chart := Chart.new()
	var restored := save.read(copy, nav, chart)
	check(restored == prefs, "preferences")
	var book := Story.new()
	book.restore(restored.get("story", {}))
	check(book.pack() == story.pack() and chart.strokes[0] == c.strokes[0], "story and estuary ink")
	check(chart.route == c.route and chart.strokes == c.strokes, "chart plan and ink")
	check(chart.page == c.page and chart.pins == c.pins, "other sheet and physical pins")
	check(chart.last_target == Vector2.INF, "no target sentinel")
	check(chart.landmarks == c.landmarks and chart.marks == c.marks, "landmarks and names")
	check(copy.snapshot() == v.snapshot() and copy.phase == "port", "career")
	check(copy.large_hull and copy.max_hull == v.max_hull, "new hull")
	c.page = Vector2i.ZERO
	n.begin(c.route, 1698818996191)
	v.begin(1, true)
	v.play(0)
	v.play(2)
	check(v.advance(n.step()) and n.route.is_empty(), "one course per turn")
	check(not n.sightings.is_empty() and not n.sightings[0].has("pos"), "clues without positions")
	c.last_target = c.route.back()
	c.wake.append(c.last_target)
	c.marker = Vector2(3.0, 0.25)
	n.route.assign([Vector2(6, 0)])
	v.play(3)
	v.play(4)
	v.play(1)
	check(save.write(v, n, c, prefs), "replace old checkpoint")
	check(save.read(copy, nav, chart) == prefs, "resume at sea")
	check(copy.cards == v.cards and copy.ap == v.ap and copy.turn == v.turn, "restore hand and AP")
	check(
		chart.route == n.route and is_same(chart.route, nav.route) and chart.wake == c.wake,
		"shared route"
	)
	check(chart.marker == c.marker and chart.last_target == c.last_target, "paper guess and target")
	check(
		nav._position == n._position and nav._cell == n._cell and nav._seen == n._seen,
		"hidden state"
	)
	check(nav.sightings == n.sightings and nav.hint == n.hint, "sightings")
	check(copy._rng.state == v._rng.state and nav._rng.state == n._rng.state, "64-bit RNGs")
	n.estimated = c.marker
	nav.estimated = chart.marker
	var event := n.step()
	check(event == nav.step(), "reproduce next encounter")
	check(v.advance(event) and copy.advance(event), "advance after reload")
	check(v.cards == copy.cards and v.loot == copy.loot, "same draws, same rewards")
	check(v.dock() and save.write(v, n, c, prefs), "save settlement")
	check(save.read(copy, nav, chart) == prefs and copy.phase == "banked", "reload settlement")
	check(not copy.dock() and copy.coins == v.coins, "no double pay")
	check(chart.route == c.route and nav.route.is_empty(), "detach routes after settlement")
	v.home()
	check(not save.write(v, n, c, {"crew": -1}), "reject invalid preference")
	check(not save.write(v, n, c, {"story": {"river": 14}}), "reject invalid chapter")
	c.pins[0].kind = 3
	check(not save.write(v, n, c, prefs), "reject unknown pin")
	c.pins[0].kind = 0
	c.page = Vector2i(-2, 0)
	check(not save.write(v, n, c, prefs), "reject missing sheet")
	c.page = Vector2i.ZERO
	c.last_target = Vector2(INF, 2)
	check(not save.write(v, n, c, prefs), "reject partial infinity")
	c.last_target = Vector2.INF
	n.sightings.append(
		{"name": "港", "type": "port", "port": true, "clue": "东", "pos": Vector2.ZERO}
	)
	check(not save.write(v, n, c, prefs), "reject precise sight coordinates")
	n.sightings.pop_back()
	check(DirAccess.make_dir_absolute(path + ".new") == OK, "simulate unwritable temporary file")
	check(not save.write(v, n, c, prefs), "write failure")
	DirAccess.remove_absolute(path + ".new")
	check(
		save.read(copy, nav, chart) == prefs and copy.phase == "banked", "old checkpoint survives"
	)
	var good := FileAccess.get_file_as_bytes(path)
	var wrong_version := good.duplicate()
	wrong_version.encode_u32(4, Save.VERSION + 1)
	var damaged := good.duplicate()
	damaged[-1] ^= 1
	var invalid: Dictionary = bytes_to_var(good.slice(Save.HEADER))
	invalid.chart.pins[1].pos = Vector2(NAN, 0)
	var malformed := _envelope(invalid, Save.VERSION)
	for bytes in [wrong_version, damaged, malformed, good.slice(0, 13)]:
		_store(path, bytes)
		check(
			save.read(v, n, c).has("error") and v.phase == "port", "bad data leaves live run intact"
		)
	DirAccess.remove_absolute(path)
	c.free()
	chart.free()


func _store(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _envelope(data: Dictionary, version: int) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(8)
	bytes.encode_u32(0, Save.MAGIC)
	bytes.encode_u32(4, version)
	var payload := var_to_bytes(data)
	bytes.append_array(Save._digest(payload))
	bytes.append_array(payload)
	return bytes


func _legacy(directory: String) -> void:
	var old := directory.path_join("captain.save")
	var save := Save.new(directory.path_join("captain04.save"))
	var v := Voyage.new()
	var c := Chart.new()
	check(Save.new("user://test.save")._legacy_path.is_empty(), "no access to player's legacy file")
	check(not save.import_legacy(v, c), "missing original")
	var data := {
		"voyage": {"coins": 12, "level": 2, "runs": 7, "phase": "sailing", "loot": 8},
		"chart":
		{
			"strokes": [PackedVector2Array([Vector2(336, 306), Vector2(876, 6), Vector2(936, 6)])],
			"marks": [{"name": "礁石", "pos": Vector2(1.25, -3.5)}],
			"landmarks": {"旧港": Vector2(1, 1)},
			"route": [Vector2(1, 1)],
			"wake": [Vector2(2, 2)]
		}
	}
	var good := _envelope(data, 1)
	_store(old, _envelope(data, Save.VERSION))
	check(not save.import_legacy(v, c), "legacy version gate")
	var damaged := good.duplicate()
	damaged[-1] ^= 1
	_store(old, damaged)
	check(not save.import_legacy(v, c), "legacy checksum")
	data.chart.marks[0].pos = Vector2.INF
	_store(old, _envelope(data, 1))
	check(not save.import_legacy(v, c) and v.coins == 0 and c.strokes.is_empty(), "atomic import")
	data.chart.marks[0].pos = Vector2(1.25, -3.5)
	data.voyage.level = Voyage.MAX_LEVEL + 1
	_store(old, _envelope(data, 1))
	check(not save.import_legacy(v, c) and v.coins == 0 and c.strokes.is_empty(), "bad career")
	_store(old, good)
	check(save.import_legacy(v, c), "import verified original")
	check(
		v.coins == 12 and v.level == 2 and v.runs == 7 and v.phase == "port" and v.loot == 0,
		"career only"
	)
	check(c.landmarks.is_empty() and c.route.is_empty() and c.wake.is_empty(), "ignore auto chart")
	check(
		c.strokes == [PackedVector2Array([Vector2.ZERO, Vector2(9, -5), Vector2(10, -5)])],
		"ink crosses pages"
	)
	check(c.marks == [{"name": "礁石", "pos": Vector2(1.25, -3.5)}], "marks already use miles")
	check(FileAccess.get_file_as_bytes(old) == good, "original untouched")
	DirAccess.remove_absolute(old)
	c.free()
