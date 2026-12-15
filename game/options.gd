extends RefCounted
## Global preferences are independent of the captain's voyage and save slot.
const Sound = preload("res://game/sound.gd")
const PATH := "user://options.cfg"
const FRAME_RATES := [30, 60, 120, 0]
const SECTION := "options"

var values: Dictionary = defaults()
var _path: String


func _init(path := PATH) -> void:
	_path = ProjectSettings.globalize_path(path).simplify_path()


func defaults() -> Dictionary:
	return {
		"volume": 100,
		"ambience": 100,
		"muted": false,
		"soft_light": false,
		"fullscreen": false,
		"fps": 0,
		"fast": false,
		"invert_zoom": false,
	}


func load_file(default_sound := true, default_soft := false) -> void:
	# Older checkpoints only know the sound switch and reduced lighting.
	# A missing preference inherits those choices without rewriting the save.
	values = defaults()
	values.muted = not default_sound
	values.soft_light = default_soft
	var file := FileAccess.open(_path, FileAccess.READ)
	if file == null:
		return
	# ConfigFile writes one bool or integer per line. Read just these scalar
	# values so a broken entry cannot invalidate the rest or load a resource.
	var active := false
	while not file.eof_reached():
		var line := file.get_line().get_slice(";", 0).strip_edges()
		if line.begins_with("["):
			active = line == "[%s]" % SECTION
			continue
		if not active:
			continue
		var pair := line.split("=", true, 1)
		var key := pair[0].strip_edges()
		if pair.size() != 2 or not values.has(key):
			continue
		var token := pair[1].strip_edges()
		if values[key] is bool and token in ["true", "false"]:
			values[key] = token == "true"
		elif values[key] is int and token.is_valid_int():
			values[key] = token.to_int()
	_validate()


func _validate() -> void:
	var base := defaults()
	for key in base:
		if typeof(values.get(key)) != typeof(base[key]):
			values[key] = base[key]
	values.volume = clampi(values.volume, 0, 100)
	values.ambience = clampi(values.ambience, 0, 100)
	if values.fps not in FRAME_RATES:
		values.fps = base.fps


func save_file() -> bool:
	_validate()
	var config := ConfigFile.new()
	for key in defaults():
		config.set_value(SECTION, key, values[key])
	# Leave the prior settings in place if the write cannot complete.
	var temp := _path + ".new"
	if config.save(temp) != OK:
		return false
	if DirAccess.rename_absolute(temp, _path) == OK:
		return true
	DirAccess.remove_absolute(temp)
	return false


func apply(g = null) -> void:
	_validate()
	Sound.set_levels(values.volume, values.ambience, values.muted)
	if g != null:
		g.audio_on = not values.muted
		g.sound.set_enabled(g.audio_on)
		g.desk.watch.soft = values.soft_light
	if DisplayServer.get_name() == "headless":
		return
	Engine.max_fps = values.fps
	var window := (Engine.get_main_loop() as SceneTree).root
	var full := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if full != values.fullscreen:
		window.mode = Window.MODE_FULLSCREEN if values.fullscreen else Window.MODE_WINDOWED
