extends SceneTree
## godot --headless --path . --script res://tests/captains_test.gd
## All current, damaged, archived and legacy files stay in a private test folder.
const Captains = preload("res://game/captains.gd")
const Save = preload("res://game/save.gd")
const Voyage = preload("res://game/voyage.gd")
const Navigation = preload("res://game/navigation.gd")
const Chart = preload("res://game/chart.gd")
const Story = preload("res://game/story.gd")
var checks := 0
var failures := 0
var directory := ProjectSettings.globalize_path(
	"user://profiles-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
)
var book := Captains.new(directory)
var v := Voyage.new()
var nav := Navigation.new()
var chart := Chart.new()
var story := Story.new()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label + " " + book.error)


func _initialize() -> void:
	if DirAccess.make_dir_absolute(directory) != OK:
		quit(1)
		return
	_slots()
	_manual()
	_damage()
	_retirement()
	_interrupted_move()
	chart.free()
	for name in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(name))
	_check(DirAccess.remove_absolute(directory) == OK, "no abandoned archive folders")
	print("captains: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _prefs() -> Dictionary:
	return {"story": story.pack(), "crew": 1, "sound": false, "soft_light": true}


func _store(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _slots() -> void:
	_check(book.latest() == -1, "empty directory")
	_check(not book.create(0, "  ") and not book.create(1, "fake\nname"), "invalid names")
	_check(book.slot(-1) == null and book.slot(3) == null, "only three slots")
	_check(not book.record(0) and not book.restore(1, "manual"), "nothing to recover")
	var legacy_path := directory.path_join("captain.save")
	var legacy := {
		"voyage": {"coins": 7, "runs": 3, "level": 1}, "chart": {"strokes": [], "marks": []}
	}
	var payload := var_to_bytes(legacy)
	var envelope := PackedByteArray()
	envelope.resize(8)
	envelope.encode_u32(0, Save.MAGIC)
	envelope.encode_u32(4, 1)
	envelope.append_array(Save._digest(payload))
	envelope.append_array(payload)
	_store(legacy_path, envelope)
	var old := Voyage.new()
	_check(book.slot(0).import_legacy(old, chart) and old.coins == 7, "original captain only")
	_check(
		not book.slot(1).import_legacy(v, chart) and not book.slot(2).import_legacy(v, chart),
		"independent fresh slots"
	)
	var original := directory.path_join("captain04.save")
	_check(Save.new(original).write(v, nav, chart, _prefs()), "previous version checkpoint")
	_check(book.slot(0)._path == original and book.latest() == 0, "use original autosave in place")
	_check(
		book.info(0).status == "ok" and not book.create(0, "overwrite"),
		"cannot replace active captain"
	)
	for i in [1, 2]:
		var title := ["", "燕子", "阿澜"][i] as String
		_check(book.create(i, " " + title + " "), "reserve named career")
		_check(not book.create(i, "second"), "cannot reserve twice")
		_check(book.slot(i).write(v, nav, chart, _prefs()), "write new checkpoint")
		var item := book.info(i)
		_check(item.title == title and item.time > 0 and item.ship == "芦叶舟", "persistent title")
		_check(
			not item.sound and item.soft_light and item.stage.contains("芦灯"),
			"preferences and stage"
		)
		_check(book.info(i, "backup").status == "empty", "first write has no backup")
	_check(Captains.new(directory).latest() == 2, "continue newest")
	_check(
		book.touch(0) and book.touch(1) and Captains.new(directory).latest() == 1,
		"same-second visits"
	)
	var filename: String = book.slot(2)._path
	var old_state := Save.validated(filename, v, nav, chart)
	old_state.recorded_at = 1672545600
	_check(Save.new(filename).store_snapshot(old_state), "fixed checkpoint time")
	_check(book.slot(2).write(v, nav, chart, _prefs()), "repeat an identical checkpoint later")
	_check(book.info(2).time == old_state.recorded_at, "no time change for repeated action")
	story.river = 3
	story.trading = true
	story.canal = Story.Canal.fresh(9)
	var canal := Story.Canal.new()
	for i in 16:
		var options: Array = canal.current(story.canal).choices
		canal.choose(story.canal, options.find_custom(func(c): return c.available))
	chart.strokes.append(PackedVector2Array([Vector2.ZERO, Vector2.ONE]))
	_check(book.slot(2).write(v, nav, chart, _prefs()), "canal progress")
	_check(
		book.info(2).stage == "运河 · 第 17 站" and book.info(2).marks == 1, "describe canal and ink"
	)
	_check(book.info(2, "backup").time == old_state.recorded_at, "backup keeps checkpoint date")
	_check(book.info(2).detail.contains("%d 文" % story.canal.coins), "known trade balance")
	_check(book.info(1).marks == 0 and book.info(2, "backup").marks == 0, "separate ink")
	story = Story.new()
	story.river = 4
	story.ship = 1


func _manual() -> void:
	var save := book.slot(1)
	var other := Captains.new(directory).slot(1)
	nav.begin([Vector2(2.5, 0)], 17)
	_check(v.begin(1) and save.write(v, nav, chart, _prefs()), "launch")
	_check(not other.write(v, nav, chart, _prefs()), "stale window cannot replace a newer save")
	var bad := _prefs()
	bad.story.pending = true
	_check(not save.write(v, nav, chart, bad), "pending placement cannot retain a course")
	bad = _prefs()
	bad.crew = 0
	_check(not save.write(v, nav, chart, bad), "crew must match deployed hand")
	_check(book.record(1), "manual save")
	var copy := book.info(1, "manual")
	_check(copy.stage == "海上 · 第 1 回合" and not copy.has("position"), "no actual location")
	_check(v.play(0) and v.advance(nav.step()), "sail one turn")
	story.pending = true
	_check(save.write(v, nav, chart, _prefs()) and book.info(1).pending, "await placement")
	v.retire()
	story.pending = false
	_check(save.write(v, nav, chart, _prefs()), "write a loss")
	_check(save.write(v, nav, chart, _prefs()), "no-op saves preserve recovery point")
	var reopened := Captains.new(directory)
	var fresh := Voyage.new()
	var page := Chart.new()
	var prefs := reopened.slot(reopened.latest()).read(fresh, Navigation.new(), page)
	_check(fresh.phase == "lost" and prefs == _prefs(), "continue never undoes a loss")
	_check(
		book.info(1, "backup").pending and book.info(1, "manual") == copy, "independent bookmarks"
	)
	_check(book.restore(1, "backup") and book.info(1).pending, "explicit previous-save recovery")
	_check(book.info(1, "backup").stage.contains("失利"), "previous loss still available")
	_check(not save.write(v, nav, chart, _prefs()), "stale table cannot overwrite restored game")
	_check(book.restore(1, "manual") and book.info(1).stage == copy.stage, "manual recovery")
	_check(book.info(1, "backup").pending, "backup now holds previous auto")
	page.free()
	v.home()
	nav.begin([], 0)


func _damage() -> void:
	var save := book.slot(1)
	var path: String = save._path
	var good := FileAccess.get_file_as_bytes(path)
	var torn := good.slice(0, 13)
	_store(path, torn)
	_check(book.info(1).status == "bad" and book.info(1).title == "燕子", "detect damaged auto")
	_check(
		save.read(v, nav, chart).has("error") and not book.create(1, "new"), "protect damaged save"
	)
	_check(not save.write(v, nav, chart, _prefs()) and not book.record(1), "no silent replacement")
	_check(FileAccess.get_file_as_bytes(path) == torn, "bad bytes remain intact")
	_check(
		book.restore(1, "manual") and FileAccess.get_file_as_bytes(path) == good,
		"recover intact copy"
	)
	var held := false
	for file in DirAccess.get_files_at(directory):
		if file.begins_with(path.get_file() + ".damaged-"):
			held = FileAccess.get_file_as_bytes(directory.path_join(file)) == torn
	_check(held, "keep exact damaged original")
	var invalid := _prefs()
	invalid.story.ship = 2
	_check(not book.slot(1).write(v, nav, chart, invalid), "reject conflicting hull and story")
	_check(DirAccess.make_dir_absolute(path + ".new") == OK, "block staging path")
	_check(not book.slot(1).write(v, nav, chart, _prefs()), "failed write reported")
	_check(FileAccess.get_file_as_bytes(path) == good, "failed write leaves checkpoint")
	DirAccess.remove_absolute(path + ".new")
	_store(path + ".manual", torn)
	_check(
		not book.restore(1, "manual") and book.info(1).status == "ok",
		"never restore corrupt source"
	)
	_check(not book.restore(1, "auto") and not book.restore(1, "../"), "only known sources")
	DirAccess.remove_absolute(path)
	_check(book.info(1).status == "bad" and not book.create(1, "wipe"), "orphan saves occupy slot")
	_check(book.restore(1, "backup"), "recover missing autosave")


func _retirement() -> void:
	var prior := book.info(0)
	_check(book.retire(0) and book.info(0).status == "empty", "free a slot")
	_check(not book.slot(0).import_legacy(v, chart), "retired original cannot leak to new captain")
	_check(book.retired(0) == prior.title and book.create(0, "后来的船长"), "archived original")
	_check(
		book.slot(0).write(v, nav, chart, _prefs()) and not book.undo_retire(0),
		"never overwrite a new captain"
	)
	_check(book.retire(0) and book.retired(0) == "后来的船长", "archive stack")
	_check(book.undo_retire(0) and book.info(0).title == "后来的船长", "restore latest to empty slot")
	_check(book.retired(0) == prior.title, "earlier archive retained")
	# Move the newer test autosave aside to recover and verify the original.
	var later := book.slot(0)._path
	DirAccess.rename_absolute(later, directory.path_join("later.save"))
	_check(book.undo_retire(0) and book.info(0) == prior, "restore original exactly")
	_check(
		book.slot(0).import_legacy(v, chart) and v.coins == 7, "original legacy import preserved"
	)
	_check(not book.undo_retire(0) and book.retired(0) == "", "no archive remaining")
	_check(book.retire(1) and book.undo_retire(1), "archive damaged and valid files together")
	_check(book.info(1, "manual").status == "bad" and book.info(1).pending, "all copies restored")


func _interrupted_move() -> void:
	var auto := book.slot(2)._path
	var pending := book._transit(2)
	var before := book.info(2)
	var backup := book.info(2, "backup")
	_check(DirAccess.make_dir_absolute(pending) == OK, "start a transfer")
	_check(
		DirAccess.rename_absolute(auto, pending.path_join(auto.get_file())) == OK,
		"interrupt retirement between files"
	)
	book = Captains.new(directory)
	_check(book.info(2) == before and book.info(2, "backup") == backup, "recover partial transfer")
	_check(book.retire(2), "retire after recovery")
	_check(DirAccess.rename_absolute(book._archive(2), pending) == OK, "interrupt archive return")
	book = Captains.new(directory)
	_check(book.info(2) == before and book.info(2, "backup") == backup, "complete archive return")
