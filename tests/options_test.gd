extends SceneTree
## Use only a private settings file. No voyage or real preferences are created.
const Options = preload("res://game/options.gd")
const Sound = preload("res://game/sound.gd")
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var name := "user://settings-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var directory := ProjectSettings.globalize_path(name)
	if DirAccess.make_dir_absolute(directory) != OK:
		push_error("Could not isolate the test config")
		quit(1)
		return
	var path := directory.path_join("options.cfg")
	var initial_fps := Engine.max_fps
	var initial_mode := root.mode
	_storage(path)
	await _audio(path)
	await _display(path)
	if DisplayServer.get_name() != "headless":
		root.mode = initial_mode
		Engine.max_fps = initial_fps
	_check(DirAccess.remove_absolute(path) == OK, "remove private preferences")
	_check(DirAccess.remove_absolute(directory) == OK, "no temporary files left behind")
	print("options: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)


func _storage(path: String) -> void:
	var options := Options.new(path)
	var factory := options.defaults()
	_check(factory.size() == 8 and options.values == factory, "fresh controls")
	options.load_file(false, true)
	_check(options.values.muted and options.values.soft_light, "inherit old save switches")
	_check(not FileAccess.file_exists(path), "loading never creates a config")
	_check(not factory.muted and not factory.soft_light, "reset is an independent dictionary")
	options.values = {
		"volume": 31,
		"ambience": 68,
		"muted": false,
		"soft_light": false,
		"fullscreen": true,
		"fps": 120,
		"fast": true,
		"invert_zoom": true,
	}
	var copy := Options.new(path)
	for fps in [30, 60, 120, 0]:
		options.values.fps = fps
		_check(options.save_file(), "save preferences at %d fps" % fps)
		copy.load_file(false, true)
		_check(options.values == copy.values, "round trip takes precedence over old save")
	var previous := FileAccess.get_sha256(path)
	_check(DirAccess.make_dir_absolute(path + ".new") == OK, "simulate unavailable staging path")
	copy.values = copy.defaults()
	_check(not copy.save_file(), "signal a failed save")
	_check(FileAccess.get_sha256(path) == previous, "preserve last complete settings")
	DirAccess.remove_absolute(path + ".new")
	var config := ConfigFile.new()
	for key in ["muted", "soft_light", "fast", "fullscreen"]:
		config.set_value(Options.SECTION, key, "false")
	config.set_value(Options.SECTION, "volume", 800)
	config.set_value(Options.SECTION, "ambience", -5)
	config.set_value(Options.SECTION, "fps", 15)
	config.set_value(Options.SECTION, "unrelated", true)
	_check(config.save(path) == OK, "write a partial configuration")
	copy.load_file(false, true)
	_check(copy.values.volume == 100 and copy.values.ambience == 0, "bound levels")
	_check(copy.values.fps == factory.fps, "ignore an unknown frame rate")
	_check(copy.values.muted and copy.values.soft_light, "retain legacy defaults on bad input")
	_check(not copy.values.fast and not copy.values.fullscreen, "do not coerce option strings")
	_check(not copy.values.has("unrelated") and not copy.values.invert_zoom, "known controls only")
	var partial := FileAccess.open(path, FileAccess.WRITE)
	partial.store_string("[other]\nvolume=92\n[options]\nambience=51\nsoft_light=\n")
	partial.close()
	copy.load_file(true, true)
	_check(copy.values.volume == 100 and copy.values.ambience == 51, "isolate malformed lines")
	_check(copy.values.soft_light, "inherit a missing switch after interrupted editing")
	copy.values = copy.defaults()
	_check(copy.save_file(), "persist reset")
	copy.load_file(false, true)
	_check(copy.values == factory, "reset overrides legacy preferences")


func _level(index: int) -> float:
	return db_to_linear(AudioServer.get_bus_volume_db(index))


func _audio(path: String) -> void:
	var options := Options.new(path)
	var master := AudioServer.get_bus_volume_db(0)
	options.values.volume = 40
	options.values.ambience = 65
	options.apply()
	var fx := AudioServer.get_bus_index(Sound.EFFECTS)
	var sea := AudioServer.get_bus_index(Sound.AMBIENCE)
	_check(fx > 0 and sea > 0 and fx != sea, "two independent audio buses")
	if fx < 1 or sea < 1:
		return
	var count := AudioServer.bus_count
	_check(is_equal_approx(_level(fx), .4) and is_equal_approx(_level(sea), .65), "menu mix")
	var sound := Sound.new()
	sound.set_enabled(false)
	root.add_child(sound)
	# Exercise the actual PCM routing with Godot's headless Dummy driver.
	if sound._loops.is_empty():
		sound._build_samples()
	var game := {"sound": sound, "desk": {"watch": {"soft": false}}, "audio_on": false}
	options.values.soft_light = true
	options.apply(game)
	_check(game.audio_on and sound._enabled and game.desk.watch.soft, "sync controls to game")
	_check(sound._loops.size() == 3 and sound._cues.has("squall"), "synthesized weather")
	for player in sound._loops:
		_check(player.bus == Sound.AMBIENCE, "ambient loop " + player.name)
	for key in sound._cues:
		var expected := Sound.AMBIENCE if key == "squall" else Sound.EFFECTS
		_check(sound._cues[key].bus == expected, "audio route for " + key)
	sound.set_passage(.85, .6)
	sound.weather(.8, .25, .6, .95, false)
	sound.play("dock")
	await create_timer(.1).timeout
	_check(sound._loops[0].playing and sound._cues.dock.playing, "both channels started")
	_check(
		is_equal_approx(_level(fx), .4) and is_equal_approx(_level(sea), .65), "mix survives storm"
	)
	options.values.volume = 0
	options.apply(game)
	_check(AudioServer.is_bus_mute(fx) and not AudioServer.is_bus_mute(sea), "ambience alone")
	options.values.volume = 88
	options.values.ambience = 0
	options.apply(game)
	_check(not AudioServer.is_bus_mute(fx) and AudioServer.is_bus_mute(sea), "effects alone")
	options.values.muted = true
	options.apply(game)
	_check(not game.audio_on and not sound._enabled, "mute the active game")
	_check(AudioServer.is_bus_mute(fx) and AudioServer.is_bus_mute(sea), "mute both buses")
	_check(not sound._loops[0].playing and not sound._cues.dock.playing, "mute cancels cues")
	options.values.muted = false
	options.apply(game)
	_check(is_equal_approx(_level(fx), .88) and AudioServer.is_bus_mute(sea), "restore mix")
	_check(AudioServer.bus_count == count, "reapplying settings reuses the same buses")
	_check(AudioServer.get_bus_volume_db(0) == master, "preserve master gain")
	await create_timer(.1).timeout
	sound.set_enabled(false)
	sound.queue_free()
	# The audio thread releases the last PCM playbacks after its next mix.
	await create_timer(.12).timeout
	options.values = options.defaults()
	options.apply()


func _display(path: String) -> void:
	var options := Options.new(path)
	var before := Engine.max_fps
	options.values.fps = 30
	options.values.fullscreen = true
	options.apply()
	await process_frame
	if DisplayServer.get_name() == "headless":
		_check(Engine.max_fps == before, "skip display settings without a screen")
		return
	_check(Engine.max_fps == 30 and root.mode == Window.MODE_FULLSCREEN, "enter fullscreen")
	options.values.fps = 0
	options.values.fullscreen = false
	options.apply()
	await process_frame
	_check(Engine.max_fps == 0 and root.mode == Window.MODE_WINDOWED, "restore windowed mode")
