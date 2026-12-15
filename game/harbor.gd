extends Node
## The chart table owns one living voyage. The library never borrows its
## objects to read a save, and never constructs a table just to show the title.
const Table = preload("res://table.tscn")
const Captains = preload("res://game/captains.gd")
const Options = preload("res://game/options.gd")
const Face = preload("res://ui/frontispiece.gd")
const Sound = preload("res://game/sound.gd")
const SOURCES := ["auto", "manual", "backup"]
const NAMES := ["自动存档", "手动书签", "上次备份"]
var storage_root := "user://"
var library
var options
var face
var game
var screen := ""
var active := -1
var selected := 0
var latest := -1
var slots: Array[Dictionary] = []
var versions: Array[Dictionary] = []
var retired: Array[String] = []
var draft := {}
var prompt := {}
var note := ""
var _sound := Sound.new()
var _return_to := ""
var _drag := ""
var _stopping := false


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(storage_root))
	library = Captains.new(storage_root)
	options = Options.new(storage_root.path_join("options.cfg"))
	_index()
	var old: Dictionary = slots[maxi(0, latest)]
	options.load_file(old.sound, old.soft_light)
	_fit_window()
	options.apply()
	_sound.set_enabled(not options.values.muted)
	add_child(_sound)
	var layer := CanvasLayer.new()
	layer.layer = 80
	add_child(layer)
	face = Face.new()
	face.host = self
	layer.add_child(face)
	_show("title")


func _fit_window() -> void:
	if DisplayServer.get_name() == "headless" or get_window().mode != Window.MODE_WINDOWED:
		return
	var rect := DisplayServer.screen_get_usable_rect()
	var fit := minf((rect.size.x - 48.) / 1280., (rect.size.y - 64.) / 800.)
	if fit >= .45 and fit < 1.:
		get_window().size = Vector2i(Vector2(1280, 800) * fit)
		get_window().position = rect.get_center() - get_window().size / 2


func _index() -> void:
	slots.clear()
	retired.clear()
	for i in 3:
		slots.append(library.info(i))
		retired.append(library.retired(i))
	latest = library.latest()


func _volume() -> void:
	versions.clear()
	for key in SOURCES:
		versions.append(library.info(selected, key))


func _show(id: String, message := "") -> void:
	screen = id
	note = message
	_drag = ""
	if id in ["title", "pause", "library"]:
		_index()
	if id == "volume":
		_volume()
	if id == "settings":
		draft = options.values.duplicate()
	face.visible = id != "play"
	face.changed()
	if id == "create":
		face.entry.text = "船长 %d" % (selected + 1)
		face.entry.select_all()
		face.entry.grab_focus()


func _report(text: String) -> void:
	note = text
	face.queue_redraw()


func _sync() -> void:
	var value: Dictionary = options.values
	value.muted = not game.audio_on
	value.soft_light = game.desk.watch.soft
	if DisplayServer.get_name() != "headless":
		value.fullscreen = (
			get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
		)
	options.apply(game)
	if not options.save_file():
		game.message = "设置未能保存，仅本次生效。"


func _apply() -> void:
	options.apply(game)
	if game != null:
		game.fast_passages = options.values.fast
		game.invert_zoom = options.values.invert_zoom
		game.hud.queue_redraw()
	var in_menu: bool = game == null or game.process_mode == Node.PROCESS_MODE_DISABLED
	_sound.set_enabled(in_menu and not options.values.muted)


func _play(cue: String) -> void:
	_sound.play(cue)


func _pause() -> void:
	if screen != "play" or not game.can_pause():
		return
	game.process_mode = Node.PROCESS_MODE_DISABLED
	_sound.set_enabled(not options.values.muted)
	selected = active
	_show("pause", game.save_warning)
	_play("draw")


func _resume() -> void:
	_sound.set_enabled(false)
	_show("play")
	game.process_mode = Node.PROCESS_MODE_INHERIT
	game.hud.clear_hover()
	game._refresh(false)


func _saved() -> bool:
	# All settled actions are checkpointed. Reopening a menu must not
	# advance the backup, in particular just after restoring a bookmark.
	if game == null or game.save_warning.is_empty():
		return true
	game._checkpoint()
	if game.save_warning != "":
		_report("存档失败。请检查磁盘空间，再试一次。")
		return false
	return true


func _close_table() -> void:
	if game != null:
		remove_child(game)
		game.queue_free()
		game = null
		active = -1


func _load(i: int, creating := false) -> void:
	if not creating and library.info(i).status != "ok":
		_show("library", "这份进度无法打开，请检查书签或备份。")
		return
	var table = Table.instantiate()
	table.save = library.slot(i)
	table.has_menu = true
	table.menu_requested.connect(_pause)
	table.preferences_changed.connect(_sync)
	add_child(table)
	if creating:
		options.apply(table)
		table._checkpoint()
	if table.save_warning != "":
		remove_child(table)
		table.queue_free()
		library = Captains.new(storage_root)
		_show("library", "打开失败，原有进度已保留。")
		return
	_close_table()
	game = table
	active = i
	selected = i
	library.touch(i)
	_apply()
	_show("play")
	game.sound.play("dock" if creating else "draw")


func _title() -> void:
	if not _saved():
		return
	_close_table()
	_apply()
	_show("title")


func _confirm(key: String, heading: String, body: String, verb: String) -> void:
	prompt = {"key": key, "heading": heading, "body": body, "verb": verb, "origin": screen}
	_show("confirm")


func _bookmark() -> void:
	if _saved() and library.record(active):
		_show("pause", "书签已放好。下次可从这里接着玩。")
		_play("press")
	else:
		_show("pause", "书签未写入。" + library.error)


func _accept() -> void:
	var key: String = prompt.key
	if key == "quit":
		if _saved():
			_stopping = true
			get_tree().quit()
		return
	if key == "bookmark":
		_bookmark()
		return
	if key == "retire":
		if active != selected and library.retire(selected):
			_show("library", "旧册已封存。点空位可以取回。")
		else:
			_show("volume", library.error)
		return
	if key == "undo_retire":
		if library.undo_retire(selected):
			_show("library", "旧册已取回。")
		else:
			_show("library", library.error)
		return
	if key in SOURCES and _saved():
		if key != "auto" and not library.restore(selected, key):
			_show("volume", library.error)
			return
		_load(selected)


func _select_source(key: String) -> void:
	var item: Dictionary = versions[SOURCES.find(key)]
	if item.status != "ok":
		return
	if key == "auto" and game == null:
		_load(selected)
		return
	var title: String = item.title
	if key == "auto":
		_confirm(key, "读取自动存档？", "「%s」  ·  %s\n当前船长的进度会保留。" % [title, item.stage], "读取进度")
		return
	var msg := "进度和手稿一起回退。原进度只保留到下次自动存档。"
	if versions[0].status != "ok":
		msg = "恢复自动存档。若有损坏的原件，会单独留存。"
	_confirm(key, "%s · 读取%s？" % [title, NAMES[SOURCES.find(key)]], msg, "读取进度")
	prompt.before = versions[0]
	prompt.target = item


func _back() -> void:
	match screen:
		"title":
			act("quit")
		"pause":
			_resume()
		"confirm":
			_show(prompt.origin)
		"create":
			_show(_return_to)
		"volume":
			_show("library")
		"settings":
			_apply()
			_show("pause" if game != null else "title")
		"library":
			_show("pause" if game != null else "title")


func _new(i: int) -> void:
	_return_to = screen
	selected = i
	_show("create")


func act(id: String) -> void:
	if _stopping or screen == "play" or id == "":
		return
	note = ""
	_play("click")
	match id:
		"continue":
			if latest >= 0:
				_load(latest)
		"new":
			for i in 3:
				if slots[i].status == "empty":
					_new(i)
					return
			_show("library", "三本都已使用。可先封存一本，再开始新游戏。")
		"start":
			if not _saved():
				return
			if library.create(selected, face.entry.text):
				_load(selected, true)
			else:
				_report(library.error)
		"resume":
			_resume()
		"bookmark":
			if library.info(active, "manual").status == "empty":
				_bookmark()
			else:
				_confirm("bookmark", "替换手动书签？", "每本航海册有一枚书签。旧书签将被当前进度替换。", "替换书签")
		"slot0", "slot1", "slot2":
			selected = int(id[-1])
			if slots[selected].status == "empty":
				_new(selected)
			else:
				_show("volume")
		"retire":
			_confirm(
				id, "移入归档？", "「%s」的自动存档、书签和备份会一起收起。\n点空位可取回最近封存的一本。" % slots[selected].title, "移入归档"
			)
		"undo_retire":
			_confirm(id, "取回旧册？", "将「%s」放回这个空位。" % retired[selected], "取回")
		"auto", "manual", "backup":
			_select_source(id)
		"library", "settings":
			_show(id)
		"title":
			_title()
		"yes":
			_accept()
		"no", "back", "cancel":
			_back()
		"quit":
			_confirm("quit", "退出游戏？", "下次可从自动存档继续。" if game != null else "要离开航海桌吗？", "退出游戏")
		"apply":
			var prior: Dictionary = options.values
			options.values = draft.duplicate()
			if not options.save_file():
				options.values = prior
				_apply()
				_report("无法保存设置，请检查本地目录。")
				return
			_apply()
			_show("pause" if game != null else "title", "设置已保存。")
		"reset":
			draft = options.defaults()
			_preview()
		"muted", "fullscreen", "fast", "soft_light", "invert_zoom":
			draft[id] = not draft[id]
			_preview()
		"fps", "fps_prev":
			var rates: Array = Options.FRAME_RATES
			draft.fps = rates[posmod(
				rates.find(draft.fps) + (1 if id == "fps" else -1), rates.size()
			)]
			face.queue_redraw()


func _preview() -> void:
	Sound.set_levels(draft.volume, draft.ambience, draft.muted)
	_sound.set_enabled(not draft.muted)
	face.queue_redraw()


func _slider(x: float) -> void:
	var r: Rect2 = face.hits[_drag]
	draft[_drag] = clampi(roundi((x - r.position.x) * 100. / r.size.x), 0, 100)
	_preview()


func _step(id: String, amount: int) -> void:
	if id in ["volume", "ambience"]:
		draft[id] = clampi(draft[id] + amount * 5, 0, 100)
		_preview()
		_play("click")
	elif id == "fps" and amount < 0:
		act("fps_prev")
	else:
		act(id)


func _handle_key(e: InputEventKey) -> bool:
	if e.keycode == KEY_ESCAPE:
		_drag = ""
		_back()
	elif e.keycode == KEY_F10 and screen == "pause":
		_resume()
	elif screen == "create" and face.entry.has_focus():
		if e.keycode != KEY_TAB:
			return false
		face.entry.release_focus()
		face.focused = face.hits.keys()[-1] if e.shift_pressed else "start"
		face.queue_redraw()
	elif e.keycode in [KEY_DOWN, KEY_UP, KEY_TAB]:
		var backwards := e.keycode == KEY_UP or (e.keycode == KEY_TAB and e.shift_pressed)
		if screen == "create" and face.focused == face.hits.keys()[0 if backwards else -1]:
			face.entry.grab_focus()
		else:
			face.cycle(-1 if backwards else 1)
	elif e.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		if face.focused in face.hits:
			_step(face.focused, 1)
	elif screen == "settings" and e.keycode in [KEY_LEFT, KEY_RIGHT] and face.focused in face.hits:
		_step(face.focused, 1 if e.keycode == KEY_RIGHT else -1)
	else:
		return false
	return true


func _input(e: InputEvent) -> void:
	if screen == "play" or _stopping:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if face.hits.is_empty() or not _handle_key(e):
			return
	elif e is InputEventMouseMotion:
		if _drag != "":
			_slider(e.position.x)
		else:
			face.point(e.position)
	elif e is InputEventMouseButton:
		if not _handle_mouse(e):
			return
	else:
		return
	get_viewport().set_input_as_handled()


func _handle_mouse(e: InputEventMouseButton) -> bool:
	if e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		if _drag != "":
			_play("click")
		_drag = ""
		return false
	if not e.pressed or e.double_click:
		return false
	if e.button_index == MOUSE_BUTTON_RIGHT:
		_back()
	elif e.button_index == MOUSE_BUTTON_LEFT:
		var id: String = face.hit(e.position)
		if id == "":
			return false
		if id in ["volume", "ambience"]:
			_drag = id
			_slider(e.position.x)
		elif (
			id == "fps"
			and face.hits.fps.end.x - e.position.x > 99.
			and face.hits.fps.end.x - e.position.x < 189.
		):
			act("fps_prev")
		else:
			act(id)
	else:
		return false
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_drag = ""
