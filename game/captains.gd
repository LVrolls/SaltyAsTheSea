extends RefCounted
## Three careers. An ordinary load always reads the current autosave. Only
## an explicit restore can roll back a loss or replace a damaged checkpoint.
const Save = preload("res://game/save.gd")
const Story = preload("res://game/story.gd")
const Voyage = preload("res://game/voyage.gd")
const Navigation = preload("res://game/navigation.gd")
const Chart = preload("res://game/chart.gd")
const FILES := ["captain04.save", "captain2.save", "captain3.save"]
const SOURCES := ["auto", "manual", "backup"]
const TITLE_LIMIT := 24


class Career:
	extends Save
	var book
	var number: int
	var epoch: int
	var signature: String

	func _init(owner, i: int) -> void:
		super(owner._path(i))
		book = owner
		number = i
		_sync()
		_legacy_path = book._root.path_join("captain.save") if i == 0 else ""

	func _signature() -> String:
		return FileAccess.get_sha256(_path) if FileAccess.file_exists(_path) else ""

	func _sync() -> void:
		epoch = book._epochs[number]
		signature = _signature()

	func read(voyage, nav, chart) -> Dictionary:
		if book.info(number).status == "bad":
			return {"error": "自动存档损坏或缺失，请从存档册恢复。"}
		var prefs := super.read(voyage, nav, chart)
		if not prefs.has("error"):
			_sync()
		prefs.erase("captain_name")
		return prefs

	func write(voyage, nav, chart, preferences: Dictionary) -> bool:
		if epoch != book._epochs[number] or signature != _signature():
			return book._fail("存档已切换，请重新读取。")
		if not book._checkpoint(number, voyage, nav, chart, preferences):
			return false
		_sync()
		return true


var error := ""
var _root: String
var _names := {}
var _epochs := [0, 0, 0]
var _voyage := Voyage.new()
var _nav := Navigation.new()


func _init(root_dir := "user://") -> void:
	_root = ProjectSettings.globalize_path(root_dir).simplify_path()
	# On either side of an interrupted archive rename, uncommitted files
	# belong in the active slot. Never replace a conflicting file.
	for i in FILES.size():
		var transit := _transit(i)
		if DirAccess.dir_exists_absolute(transit):
			if _files(transit, i).is_empty() or _move(i, transit, _root):
				DirAccess.remove_absolute(transit)


func _transit(i: int) -> String:
	return _root.path_join("captain-%d.transfer" % i)


func _fail(message: String) -> bool:
	error = message
	return false


func _valid_slot(i: int) -> bool:
	return i >= 0 and i < FILES.size()


func _path(i: int, source := "auto") -> String:
	return _root.path_join(FILES[i]) + ("" if source == "auto" else "." + source)


func slot(i: int) -> Save:
	if not _valid_slot(i):
		_fail("没有这个存档位。")
		return null
	return Career.new(self, i)


func _title(i: int) -> String:
	return _names.get(i, "船长 %d" % (i + 1))


func _valid_title(value) -> bool:
	if not value is String or value.is_empty() or value.length() > TITLE_LIMIT:
		return false
	for c in value:
		if c.unicode_at(0) < 32:
			return false
	return value == value.strip_edges()


func _data(path: String) -> Dictionary:
	var chart := Chart.new()
	var data := Save.validated(path, _voyage, _nav, chart)
	chart.free()
	if not data.has("preferences"):
		return {}
	var prefs: Dictionary = data.preferences
	var story: Dictionary = prefs.get("story", {})
	var v: Dictionary = data.voyage
	if prefs.has("captain_name") and not _valid_title(prefs.captain_name):
		return {}
	if (
		not story.is_empty()
		and (
			(story.ship == 2) != v.large_hull
			or (story.pending and v.phase != "sailing")
			or (story.river < 4 and v.phase != "port")
		)
	):
		return {}
	if (
		v.phase == "sailing"
		and (
			story.is_empty()
			or data.nav.route != data.chart.route
			or prefs.get("crew", v.build_id) != v.build_id
			or (story.pending and not data.nav.route.is_empty())
			or v._at_port != (data.nav.port != "")
		)
	):
		return {}
	return data


func _stage(story: Dictionary, voyage: Dictionary) -> String:
	var canal: Dictionary = story.get("canal", {})
	if not canal.is_empty() and (story.get("trading", false) or story.river == 3):
		return _berth(canal)
	if story.get("river", 4) < 4:
		return "河口 · " + Story.STOPS[story.river]
	match voyage.phase:
		"sailing":
			return "海上 · 第 %d 回合" % voyage.turn
		"lost":
			return "失利 · 第 %d 航次" % voyage.runs
		"banked":
			return "靠港 · 已卸货"
	return "白帆港 · 待发"


func _berth(canal: Dictionary) -> String:
	var net: Dictionary = canal.get("river", {}).get("net", {})
	if net:
		return "第 %d 趟 · %s" % [net.lap + 1, "回村" if net.reverse else "去港"]
	if canal.step == Story.Canal.LEGS:
		return "白帆港 · 付船款"
	if canal.has("river"):
		return ("回运" if canal.river.extra else "运河") + " · 第 %d 折" % (canal.river.leaf + 1)
	return "运河 · 第 %d 站" % (canal.step + 1)


func _detail(data: Dictionary, story: Dictionary) -> String:
	var canal: Dictionary = story.get("canal", {})
	if not canal.is_empty() and (story.get("trading", false) or story.river == 3):
		var quay: String = (
			Story.Canal.DOCK if canal.step == Story.Canal.LEGS else Story.Canal.STOPS[canal.step][1]
		)
		if (
			canal.step == Story.Canal.LEGS
			and canal.get("river", {}).get("net", {}).get("reverse", false)
		):
			quay = "芦灯村船埠"
		return "%s · %d 文" % [quay, canal.coins]
	if story.get("river", 4) < 4:
		if not data.chart.route.is_empty():
			return "已定航线"
		return "已接委托" if story.briefed else "尚未接单"
	var v: Dictionary = data.voyage
	if v.phase == "sailing":
		return "船体 %d · 口粮 %d" % [v.hull, v.food]
	return "%d 银币" % v.coins


func _summary(i: int, path: String) -> Dictionary:
	var item := {
		"status": "empty",
		"title": _title(i),
		"time": 0,
		"stage": "",
		"detail": "",
		"ship": "",
		"marks": 0,
		"runs": 0,
		"pending": false,
		"sound": true,
		"soft_light": false,
	}
	if not FileAccess.file_exists(path):
		if DirAccess.dir_exists_absolute(path):
			item.status = "bad"
		return item
	item.time = FileAccess.get_modified_time(path)
	var data := _data(path)
	if data.is_empty():
		item.status = "bad"
		return item
	var p: Dictionary = data.preferences
	var story: Dictionary = p.get("story", {})
	item.status = "ok"
	item.title = p.get("captain_name", _title(i))
	item.stage = _stage(story, data.voyage)
	item.detail = _detail(data, story)
	# Backups retain the original checkpoint time when copied or restored.
	var stamp = data.get("recorded_at", 0)
	if stamp is int and stamp > 0 and stamp < 253402300800:
		item.time = stamp
	item.ship = Story.HULLS[story.get("ship", 2 if data.voyage.large_hull else 1)]
	item.marks = data.chart.marks.size() + data.chart.strokes.size() + data.chart.pins.size()
	item.runs = data.voyage.runs
	item.pending = story.get("pending", false)
	item.sound = p.get("sound", true)
	item.soft_light = p.get("soft_light", false)
	return item


func info(i: int, source := "auto") -> Dictionary:
	if not _valid_slot(i) or source not in SOURCES or DirAccess.dir_exists_absolute(_transit(i)):
		var invalid := _summary(i, "")
		invalid.status = "bad"
		return invalid
	var item := _summary(i, _path(i, source))
	if source == "auto" and item.status != "ok":
		# A missing autosave next to a bookmark must never look like a free slot.
		for other in ["manual", "backup"]:
			var copy := _summary(i, _path(i, other))
			if copy.status != "empty":
				item.status = "bad"
			if copy.status == "ok":
				item.title = copy.title
				break
	return item


func create(i: int, title: String) -> bool:
	error = ""
	title = title.strip_edges()
	if not _valid_slot(i) or _names.has(i) or info(i).status != "empty":
		return _fail("这个存档位已经有人使用。")
	if not _valid_title(title):
		return _fail("请填写 1 到 %d 个字的船长名。" % TITLE_LIMIT)
	if DirAccess.make_dir_recursive_absolute(_root) != OK:
		return _fail("无法创建存档目录。")
	_names[i] = title
	return true


# Stage a checked byte-for-byte copy in the target directory, then rename
# atomically. The source and current destination both survive a short write.
func _copy(src: String, dest: String) -> bool:
	var temp := dest + ".copy"
	if DirAccess.copy_absolute(src, temp) != OK:
		return false
	var digest := FileAccess.get_sha256(src)
	if not digest.is_empty() and FileAccess.get_sha256(temp) == digest:
		if DirAccess.rename_absolute(temp, dest) == OK:
			return true
	DirAccess.remove_absolute(temp)
	return false


func _quarantine(path: String) -> bool:
	var unique := path + ".damaged-%d" % Time.get_ticks_usec()
	while FileAccess.file_exists(unique):
		unique += "-"
	return _copy(path, unique)


func _commit(i: int, staged: String, status: String) -> bool:
	var auto := _path(i)
	var backup := _path(i, "backup")
	if status == "ok" and FileAccess.get_sha256(auto) == FileAccess.get_sha256(staged):
		DirAccess.remove_absolute(staged)
		return true
	if status == "bad" and FileAccess.file_exists(auto) and not _quarantine(auto):
		return _fail("无法另存损坏的原件，已停止恢复。")
	# Keep the old backup until the final rename succeeds. In particular,
	# restoring from backup must swap it with the current autosave.
	var previous := backup + ".previous"
	var rotated := status == "ok"
	var old := rotated and FileAccess.file_exists(backup)
	if old:
		if (_data(backup).is_empty() and not _quarantine(backup)) or not _copy(backup, previous):
			return _fail("无法保留原备份。")
	if rotated and not _copy(auto, backup):
		return _fail("无法备份上一次进度。")
	if DirAccess.rename_absolute(staged, auto) != OK:
		if old:
			DirAccess.rename_absolute(previous, backup)
		return _fail("无法写入自动存档，原存档已保留。")
	if old:
		DirAccess.remove_absolute(previous)
	return true


func _checkpoint(i: int, voyage, nav, chart, prefs: Dictionary) -> bool:
	error = ""
	var path := _path(i)
	var prior := _data(path)
	var fresh := prior.is_empty()
	if (
		(fresh and info(i).status != "empty")
		or (not fresh and _names.has(i))
		or DirAccess.dir_exists_absolute(_transit(i))
	):
		return _fail("存档已损坏或已被占用，无法覆盖。")
	var staged := path + ".new"
	var named := prefs.duplicate()
	named.captain_name = prior.get("preferences", {}).get("captain_name", _title(i))
	var state := Save.snapshot(voyage, nav, chart, named)
	if state.is_empty():
		return _fail("进度数据不完整。")
	prior.erase("recorded_at")
	if state == prior:
		touch(i)
		return true
	state.recorded_at = int(Time.get_unix_time_from_system())
	if not Save.new(staged).store_snapshot(state):
		return _fail("当前进度未能写入。")
	if _data(staged).is_empty() or not _commit(i, staged, "empty" if fresh else "ok"):
		DirAccess.remove_absolute(staged)
		return _fail(error if error != "" else "存档校验失败。")
	_names.erase(i)
	touch(i)
	return true


func record(i: int) -> bool:
	error = ""
	if info(i).status != "ok":
		return _fail("没有可用的自动存档。")
	var dest := _path(i, "manual")
	if info(i, "manual").status == "bad" and not _quarantine(dest):
		return _fail("无法保留损坏的手动存档。")
	if not _copy(_path(i), dest):
		return _fail("手动存档写入失败。")
	return true


func restore(i: int, source: String) -> bool:
	error = ""
	if source not in ["manual", "backup"] or info(i, source).status != "ok":
		return _fail("这份存档不能恢复。")
	var stage := _path(i) + ".new"
	if not _copy(_path(i, source), stage):
		return _fail("无法复制恢复文件。")
	if not _commit(i, stage, info(i).status):
		DirAccess.remove_absolute(stage)
		return false
	_names.erase(i)
	_epochs[i] += 1
	touch(i)
	return true


# A tiny MRU list gives a strict, durable order even on filesystems with
# one-second timestamps. Touching a career never changes its saved game.
func _recent() -> PackedByteArray:
	var file := FileAccess.open(_root.path_join("captains.order"), FileAccess.READ)
	if file == null or file.get_length() > FILES.size():
		return PackedByteArray()
	return file.get_buffer(file.get_length())


func touch(i: int) -> bool:
	error = ""
	if not _valid_slot(i) or not (FileAccess.file_exists(_path(i)) or _names.has(i)):
		return _fail("没有这位船长。")
	var recent := _recent()
	if not recent.is_empty() and recent[0] == i:
		return true
	var order := PackedByteArray([i])
	for other in recent:
		if _valid_slot(other) and not order.has(other):
			order.append(other)
	var path := _root.path_join("captains.order")
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null or not file.store_buffer(order):
		return _fail("无法记录最近使用的船长。")
	file.flush()
	file.close()
	if DirAccess.rename_absolute(path + ".new", path) != OK:
		return _fail("无法记录最近使用的船长。")
	return true


func latest() -> int:
	for i in _recent():
		if _valid_slot(i) and info(i).status == "ok":
			return i
	var best := -1
	var stamp := -1
	for i in FILES.size():
		var item := info(i)
		if item.status == "ok" and item.time > stamp:
			best = i
			stamp = item.time
	return best


# Only the fixed career filenames are ever moved. The player's chosen
# display name cannot select a path. Retirement never replaces an archive.
func _files(directory: String, i: int) -> PackedStringArray:
	var found := PackedStringArray()
	var folder := DirAccess.open(directory)
	if folder:
		for name in folder.get_files():
			if name == FILES[i] or name.begins_with(FILES[i] + "."):
				found.append(name)
			elif i == 0 and name == "captain.save":
				found.append(name)
	return found


func _archive(i: int) -> String:
	var folder := DirAccess.open(_root)
	var latest_name := ""
	if folder and _valid_slot(i):
		for name in folder.get_directories():
			if name.begins_with("retired-%d-" % i) and name > latest_name:
				if not _files(_root.path_join(name), i).is_empty():
					latest_name = name
	return _root.path_join(latest_name) if latest_name != "" else ""


func retired(i: int) -> String:
	var directory := _archive(i)
	if directory == "":
		return ""
	for key in SOURCES:
		var item := _summary(i, directory.path_join(_path(i, key).get_file()))
		if item.status == "ok":
			return item.title
	return "船长 %d" % (i + 1)


func _move(i: int, src: String, dest: String) -> bool:
	var files := _files(src, i)
	if files.is_empty():
		return _fail("没有找到可迁移的存档。")
	for name in files:
		var target := dest.path_join(name)
		if FileAccess.file_exists(target) or DirAccess.dir_exists_absolute(target):
			return _fail("存档位已有同名文件。")
	var moved := PackedStringArray()
	for name in files:
		if DirAccess.rename_absolute(src.path_join(name), dest.path_join(name)) != OK:
			for done in moved:
				DirAccess.rename_absolute(dest.path_join(done), src.path_join(done))
			return _fail("未能转移存档，已停止操作。")
		moved.append(name)
	_epochs[i] += 1
	_names.erase(i)
	return true


func retire(i: int) -> bool:
	error = ""
	if not _valid_slot(i) or info(i).status == "empty":
		return _fail("这个存档位是空的。")
	var next := 1
	var last := _archive(i)
	if last != "":
		next = last.get_file().get_slice("-", 2).to_int() + 1
	var directory := _root.path_join("retired-%d-%012d" % [i, next])
	while DirAccess.dir_exists_absolute(directory) or FileAccess.file_exists(directory):
		next += 1
		directory = _root.path_join("retired-%d-%012d" % [i, next])
	var transit := _transit(i)
	if DirAccess.make_dir_absolute(transit) != OK:
		return _fail("无法创建封存目录。")
	if not _move(i, _root, transit):
		DirAccess.remove_absolute(transit)
		return false
	if DirAccess.rename_absolute(transit, directory) != OK:
		if _move(i, transit, _root):
			DirAccess.remove_absolute(transit)
		return _fail("无法封存这本航海册。")
	return true


func undo_retire(i: int) -> bool:
	error = ""
	var last := _archive(i)
	if last == "" or _names.has(i) or not _files(_root, i).is_empty():
		return _fail("请先腾出原存档位。")
	var transit := _transit(i)
	if DirAccess.dir_exists_absolute(transit) or DirAccess.rename_absolute(last, transit) != OK:
		return _fail("无法取出封存的航海册。")
	if not _move(i, transit, _root):
		DirAccess.rename_absolute(transit, last)
		return false
	DirAccess.remove_absolute(transit)
	touch(i)
	return true
