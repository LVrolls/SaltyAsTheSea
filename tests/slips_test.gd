extends SceneTree
## godot --headless --path . --script res://tests/slips_test.gd

const Voyage := preload("res://game/voyage.gd")
const Save := preload("res://game/save.gd")
const Navigation := preload("res://game/navigation.gd")
const Chart := preload("res://game/chart.gd")
const PORT := {"type": "port", "name": "灯塔港"}

var count := 0
var failures := 0


func _initialize() -> void:
	_discard()
	_roll()
	_checkpoint()
	print("Slips: %d checks, %d failed" % [count, failures])
	quit(1 if failures else 0)


func _check(value: bool, label: String) -> void:
	count += 1
	if not value:
		failures += 1
		push_error(label)


func _discard() -> void:
	var v := Voyage.new()
	v.begin()
	v.draw_clue = "白帆港出发"
	_check(not v.advance(PORT) and v.slips.is_empty(), "blocked move keeps opportunity")
	_check(v.play(0) and v.play(1) and not v.play(2), "too few points")
	_check(not v.advance({"type": "start"}) and v.slips.is_empty(), "invalid move leaves hand")
	_check(v.advance(PORT), "replace untouched opportunity")
	var first := {
		"turn": 1,
		"key": "flotsam",
		"event": "start",
		"played": false,
		"detail": "",
		"clue": "白帆港出发"
	}
	_check(v.slips == [first] and v.draw_clue.is_empty(), "keep only the old lookout")
	v.draw_clue = "东缓流 · 已抵灯塔港，可以卸货。"
	var current := v.draw_clue
	_check(v.play(2) and not v.play(2), "play repair once")
	var result := v.note
	_check(result.contains("船体完好"), "actual capped effect")
	var second := {
		"turn": 2,
		"key": "patch",
		"event": "port",
		"played": true,
		"detail": result,
		"clue": current
	}
	_check(v.slips == [first, second] and v.discards == ["捞起浮箱", "紧急修补"], "played")
	_check(v.play(0) and v.advance(PORT) and v.slips.size() == 2, "no double discard")
	v.draw_clue = "西缓流"
	_check(v.play(0) and v.advance({"type": "calm"}), "discard second repair")
	_check(v.discards == ["捞起浮箱", "紧急修补", "紧急修补"], "same title twice")
	_check(v.slips[1] == second and v.slips[2].turn == 3, "later notes do not alter history")
	_check(not v.slips[2].played and v.slips[2].clue == "西缓流", "distinct repeat")
	v.draw_clue = "海燕低飞"
	_check(v.advance(PORT, true) and v.slips[3].event == "calm", "continuous sailing")
	v.draw_clue = "已抵灯塔港"
	_check(v.dock() and v.draw_clue.is_empty() and v.slips.is_empty(), "unload clears pile")
	_check(v.home() and v.begin() and v.slips.is_empty(), "no carry-over")
	v.draw_clue = "白帆港出发"
	v.play(2)
	v.advance(PORT)
	v.draw_clue = "已抵灯塔港"
	v.retire()
	_check(v.discards.is_empty() and v.slips.is_empty() and v.draw_clue.is_empty(), "loss")


func _roll() -> void:
	for seed_value in 64:
		var v := Voyage.new()
		v._rng.seed = seed_value
		v.begin()
		v.play(0)
		v.advance({"type": "pirate"})
		if v.cards[2].key != "fight":
			continue
		var rng := RandomNumberGenerator.new()
		rng.state = v._rng.state
		var roll := rng.randi_range(1, 100)
		var rate: int = v.cards[2].rate
		_check(v.play(2) and v._rng.state == rng.state, "exactly one roll")
		_check(v.last_success == (roll <= rate), "same odds")
		if not v.last_success:
			_check(v.slips[1].played and v.slips[1].detail == v.note, "failed play recorded")
			_check(v.note.contains("失败") and v.note.contains("船体 -1"), "actual damage")
			return
	_check(false, "exercise a failed opportunity roll")


func _store(path: String, data: Dictionary) -> void:
	var payload := var_to_bytes(data)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_32(Save.MAGIC)
	file.store_32(Save.VERSION)
	file.store_buffer(Save._digest(payload))
	file.store_buffer(payload)
	file.close()


func _checkpoint() -> void:
	var path := ProjectSettings.globalize_path(
		"user://slips-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	var save := Save.new(path)
	var v := Voyage.new()
	var n := Navigation.new()
	var c := Chart.new()
	var prefs := {"crew": 0}
	v.begin()
	v.draw_clue = "出发"
	v.play(2)
	v.advance(PORT)
	v.draw_clue = "到港"
	v.play(0)
	v.advance({"type": "fish"})
	v.draw_clue = "碎珊瑚泛粉光"
	n.hint = "different observation"
	_check(save.write(v, n, c, prefs), "save both kinds of discard and next lookout")
	var live := Voyage.new()
	_check(save.read(live, n, c) == prefs and live.slips == v.slips, "reload in order")
	_check(live.draw_clue == v.draw_clue and live._rng.state == v._rng.state, "pending draw")
	_check(live.play(2) and live.slips.back().clue == v.draw_clue, "resume pending draw")
	var saved := Save._read_checked(path, Save.VERSION)
	var before := live.slips.duplicate(true)
	for invalid in [
		{"turn": 2},
		{"turn": 1.0},
		{"key": "survey"},
		{"event": "calm"},
		{"event": "missing"},
		{"played": false},
		{"played": 1},
		{"detail": ""},
		{"detail": 1},
		{"clue": Vector2.ZERO},
		{"pos": Vector2.ZERO}
	]:
		var bad := saved.duplicate(true)
		bad.voyage.slips[0].merge(invalid, true)
		_store(path, bad)
		_check(save.read(live, n, c).has("error") and live.slips == before, "invalid slip")
	for invalid in [
		{"slips": []},
		{"slips": [{}, 1]},
		{"slips": [saved.voyage.slips[0], {}]},
		{"draw_clue": false},
		{"discards": ["抛网捕鱼", "紧急修补"]}
	]:
		var bad := saved.duplicate(true)
		bad.voyage.merge(invalid, true)
		_store(path, bad)
		_check(save.read(live, n, c).has("error") and live.slips == before, "invalid pile")
	saved.voyage.erase("slips")
	saved.voyage.erase("draw_clue")
	_store(path, saved)
	_check(save.read(live, n, c) == prefs and live.discards == v.discards, "title-only save")
	_check(live.slips == [{}, {}] and live.draw_clue.is_empty(), "do not reconstruct history")
	_check(live.play(2) and live.slips[2].clue.is_empty(), "old hand had no clue")
	_check(save.write(live, n, c, prefs), "save old and new entries together")
	_check(save.read(v, n, c) == prefs and v.slips == live.slips, "mixed history round trip")
	_check(v.advance(PORT) and v.slips.size() == 3, "restored play stays discarded")
	v.slips[2].turn = 1
	_check(not save.write(v, n, c, prefs), "invalid turn blocks writes")
	_check(save.read(v, n, c) == prefs and v.slips == live.slips, "preserve good checkpoint")
	DirAccess.remove_absolute(path)
	c.free()
