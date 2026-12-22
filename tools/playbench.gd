extends SceneTree
## Run e.g. godot --quiet --fixed-fps 5 --resolution 1280x800 --windowed
## --script tools/playbench.gd -- --start hand --out /tmp/run --delay 0 key:E
## Arguments after Godot's "--" use PNG pixels. The initial shot is 000.png.
## --start village|hand|practice|yard --out /tmp/run [--shots 0,1,3] [--delay 450]
## click:100,200 hover:200,300 drag:100,200,300,400 key:Escape wait:500
## down:x,y hover:x,y up:x,y allow intermediate drag shots. Prefix mouse
## actions with "r" for the right button. Wait and delay values are in ms.
## Each run uses a fresh save. Replay with more actions to continue a run.
## For one continuous session use --live --start village|canal|helm --out NEW_DIR.
## After 000.jpg, submit 001.in and wait for 001.jpg. See docs/盲玩工具.md.

const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
const VIEW := Vector2(1600, 1000)

var slot := "user://bench-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
var live := false
var start := "village"
var output := "/tmp/playbench"
var delay := 450
var shots := PackedStringArray()
var actions := PackedStringArray()
var pointer := Vector2.ZERO
var buttons := 0


func _initialize() -> void:
	call_deferred("_run")


func _arguments() -> bool:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var arg := args[i]
		i += 1
		if arg == "--live":
			live = true
			continue
		if not arg.begins_with("--"):
			if arg.count(":") != 1:
				return false
			actions.append(arg)
			continue
		if i == args.size():
			return false
		var value := args[i]
		i += 1
		match arg:
			"--start":
				start = value
			"--out":
				output = value
			"--shots":
				shots = value.split(",")
			"--delay":
				if not value.is_valid_int() or value.to_int() < 0:
					return false
				delay = value.to_int()
			_:
				return false
	if live:
		return (
			start in ["village", "canal", "helm"]
			and output.is_absolute_path()
			and args.has("--out")
			and actions.is_empty()
			and not args.has("--shots")
			and not args.has("--delay")
		)
	for j in shots.size():
		var n := shots[j]
		if not n.is_valid_int() or n.to_int() < 0 or n.to_int() > actions.size():
			return false
		shots[j] = str(n.to_int())
	return start in ["village", "hand", "practice", "yard"] and not output.is_empty()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("A graphical display is required to capture frames.")
		quit(2)
		return
	if not _arguments():
		printerr(
			(
				"Usage: --start village|hand|practice|yard --out DIR [--shots 0,2] [--delay MS] ACTION ...\n"
				+ "   or: --live --start village|canal|helm --out NEW_ABSOLUTE_DIR"
			)
		)
		quit(2)
		return
	var log_file: FileAccess
	if live:
		# Claim this directory exclusively. Old input files must never drive a new game.
		if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_absolute(output) != OK:
			printerr("Live mode needs a new directory under an existing parent: ", output)
			quit(2)
			return
	else:
		if DirAccess.make_dir_recursive_absolute(output) == OK:
			log_file = FileAccess.open(output.path_join("steps.txt"), FileAccess.WRITE)
		if not log_file:
			printerr("Cannot write output directory.")
			quit(2)
			return
	var game := Table.instantiate()
	game.save = Save.new(slot)
	seed(7184 if live else 12345)
	game.v._rng.seed = 7187 if live else 12345
	if start == "canal":
		game.story.river = 3
	if start in ["hand", "yard", "helm"]:
		# Set up a captain at the port with an eastbound route before _ready.
		game.story.river = 4
		game.story.briefed = true
		game.story.ship = 1
		game.chart.route.append(Vector2(2.5, 0))
		if start == "yard":
			game.v.coins = 5
	root.add_child(game)
	await process_frame
	await RenderingServer.frame_post_draw
	var ok: bool = root.get_camera_3d() != null and not game.hud.hits.is_empty()
	if ok and start == "canal":
		_key(KEY_SPACE)
		_key(KEY_SPACE)
		ok = game.modal == "canal"
	elif ok and start in ["hand", "helm"]:
		_key(KEY_SPACE)
		ok = game.v.phase == "sailing" and game.v.turn == 1
		if start == "helm":
			game.nav._rng.seed = 1
			game.v._rng.seed = 1
	elif ok and start == "yard":
		_key(KEY_E)
		ok = game.modal == "ship"
	elif ok and start == "practice":
		if game.hud.hits.has("practice"):
			_move(game.hud.hits["practice"].get_center())
			_button(MOUSE_BUTTON_LEFT, true)
			_button(MOUSE_BUTTON_LEFT, false)
		ok = game.modal == "exchange" and game.exchange.practice
	if not ok:
		printerr("Cannot open the requested starting scene.")
	elif live:
		ok = await _play_live()
	else:
		ok = await _replay(log_file)
	if log_file:
		log_file.close()
	game.queue_free()
	await process_frame
	var save_path := ProjectSettings.globalize_path(slot)
	for path in [save_path, save_path + ".new"]:
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
			printerr("Cannot remove temporary save: ", path)
			ok = false
	quit(0 if ok else 1)


func _perform(action: String, delay_ms := 0) -> bool:
	var kind := action.get_slice(":", 0)
	var value := action.get_slice(":", 1)
	if not _input_action(kind, value):
		return false
	await process_frame
	var ms := value.to_int() if kind == "wait" else delay_ms
	if ms > 0:
		await create_timer(ms / 1000.0).timeout
	return true


func _replay(log_file: FileAccess) -> bool:
	for i in range(actions.size() + 1):
		var action := "wait:%d" % delay if i == 0 else actions[i - 1]
		var label := start if i == 0 else action.get_slice(":", 0)
		if not await _perform(action, delay):
			printerr("Invalid input at step %d." % i)
			return false
		await RenderingServer.frame_post_draw
		var line := "%03d  %s" % [i, label]
		if shots.is_empty() or str(i) in shots:
			var file := "%03d.png" % i
			var frame := root.get_texture().get_image()
			if frame == null or frame.save_png(output.path_join(file)) != OK:
				printerr("Cannot capture step %d." % i)
				return false
			line += "  " + file
		log_file.store_line(line)
		log_file.flush()
		print(line)
	return true


func _play_live() -> bool:
	for i in 120:
		var base := output.path_join("%03d" % i)
		var line := "wait:0"
		if i > 0:
			# Freeze game time and avoid rendering while the player studies the image.
			var deadline := Time.get_ticks_msec() + 720000
			while not FileAccess.file_exists(base + ".in"):
				if Time.get_ticks_msec() >= deadline:
					printerr("Timed out waiting for ", base, ".in")
					return false
				OS.delay_msec(85)
			var file := FileAccess.open(base + ".in", FileAccess.READ)
			if not file or file.get_length() > 4096:
				printerr("Unreadable or oversized input: ", base, ".in")
				return false
			line = file.get_as_text().strip_edges()
			file.close()
			if line == "quit":
				return true
		var batch := line.split(" ", false)
		if _valid_batch(batch):
			for action in batch:
				await _perform(action)
			await process_frame
			await RenderingServer.frame_post_draw
		else:
			printerr("Invalid input, skipped entire step: ", base, ".in")
		var target := base + ".jpg"
		var temp := target + ".part"
		var frame := root.get_texture().get_image()
		if (
			frame == null
			or FileAccess.file_exists(temp)
			or frame.save_jpg(temp, 0.95) != OK
			or FileAccess.file_exists(target)
			or DirAccess.rename_absolute(temp, target) != OK
		):
			printerr("Cannot publish ", target)
			return false
		print("%03d.jpg" % i)
	return true


func _valid_batch(batch: PackedStringArray) -> bool:
	if batch.is_empty() or batch.size() > 32:
		return false
	var remaining := 10000
	for action in batch:
		var kind := action.get_slice(":", 0)
		var value := action.get_slice(":", 1)
		if action.count(":") != 1 or not _input_action(kind, value, true):
			return false
		if kind == "wait":
			remaining -= value.to_int()
			if remaining < 0:
				return false
	return true


func _input_action(kind: String, value: String, check_only := false) -> bool:
	if kind == "wait":
		return value.is_valid_int() and value.to_int() >= 0
	if kind == "text":
		if check_only:
			return true
		for ch in value:
			var press := InputEventKey.new()
			press.unicode = ch.unicode_at(0)
			press.pressed = true
			root.push_input(press, true)
			press.pressed = false
			root.push_input(press, true)
		return true
	if kind == "key":
		var code := OS.find_keycode_from_string(value)
		if code in [KEY_NONE, KEY_UNKNOWN]:
			return false
		if not check_only:
			_key(code)
		return true
	return _mouse_action(kind, value, check_only)


func _mouse_action(kind: String, value: String, check_only: bool) -> bool:
	var button := MOUSE_BUTTON_LEFT
	if kind.begins_with("r"):
		kind = kind.substr(1)
		button = MOUSE_BUTTON_RIGHT
	if kind not in ["click", "drag", "hover", "down", "up"]:
		return false
	var coords := value.split(",")
	if coords.size() != (4 if kind == "drag" else 2):
		return false
	for item in coords:
		if not item.is_valid_float() or not is_finite(item.to_float()):
			return false
	if check_only:
		return true
	# With canvas_items, the texture reports the logical size. The image and
	# window share physical pixels, including any letterboxing.
	var size := Vector2(root.size)
	var scale_factor := minf(size.x / VIEW.x, size.y / VIEW.y)
	var offset := (size - VIEW * scale_factor) * 0.5
	var begin := (Vector2(float(coords[0]), float(coords[1])) - offset) / scale_factor
	_move(begin)
	if kind in ["click", "down", "drag"]:
		_button(button, true)
	if kind == "drag":
		var end := (Vector2(float(coords[2]), float(coords[3])) - offset) / scale_factor
		for j in range(1, 13):
			_move(begin.lerp(end, j / 12.0))
	if kind in ["click", "up", "drag"]:
		_button(button, false)
	return true


func _move(to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = to - pointer
	event.position = to
	event.global_position = to
	event.button_mask = buttons
	pointer = to
	root.push_input(event, true)


func _button(button: MouseButton, down: bool) -> void:
	var mask := 1 << (button - 1)
	buttons = (buttons | mask) if down else (buttons & ~mask)
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.button_mask = buttons
	event.position = pointer
	event.global_position = pointer
	event.pressed = down
	root.push_input(event, true)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)
