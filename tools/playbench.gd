extends SceneTree
## Run e.g. godot --quiet --fixed-fps 5 --resolution 1280x800 --windowed
## --script tools/playbench.gd -- --start hand --out /tmp/run --delay 0 key:E
## Arguments after Godot's "--" use PNG pixels. The initial shot is 000.png.
## --start village|hand|practice|yard --out /tmp/run [--shots 0,1,3] [--delay 450]
## click:100,200 hover:200,300 drag:100,200,300,400 key:Escape wait:500
## down:x,y hover:x,y up:x,y allow intermediate drag shots. Prefix mouse
## actions with "r" for the right button. Wait and delay values are in ms.
## Each run uses a fresh save. Replay with more actions to continue a run.
## Use a separate output folder per run. Only steps.txt and PNGs are for review.

const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
const VIEW := Vector2(1600, 1000)

var slot := "user://bench-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
var start := "village"
var output := "/tmp/playbench"
var delay := 450
var shots := PackedStringArray()
var actions := PackedStringArray()
var pointer := Vector2.ZERO
var buttons := 0
var log_file: FileAccess


func _initialize() -> void:
	call_deferred("_run")


func _arguments() -> bool:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var arg := args[i]
		i += 1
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
	for j in shots.size():
		var n := shots[j]
		if not n.is_valid_int() or n.to_int() < 0 or n.to_int() > actions.size():
			return false
		shots[j] = str(n.to_int())
	return start in ["village", "hand", "practice", "yard"] and not output.is_empty()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("A graphical display is required to capture PNGs.")
		quit(2)
		return
	if not _arguments():
		printerr(
			"Usage: --start village|hand|practice|yard --out DIR [--shots 0,2] [--delay MS] ACTION ..."
		)
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(output) == OK:
		log_file = FileAccess.open(output.path_join("steps.txt"), FileAccess.WRITE)
	if not log_file:
		printerr("Cannot write output directory.")
		quit(2)
		return
	var game := Table.instantiate()
	game.save = Save.new(slot)
	seed(12345)
	game.v._rng.seed = 12345
	if start in ["hand", "yard"]:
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
	if ok and start == "hand":
		_key(KEY_SPACE)
		ok = game.v.phase == "sailing" and game.v.turn == 1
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
	for i in range(actions.size() + 1):
		if not ok:
			break
		var label := start
		var ms := delay
		if i > 0:
			var action := actions[i - 1]
			label = action.get_slice(":", 0)
			if not _input_action(label, action.get_slice(":", 1)):
				printerr("Invalid input at step %d." % i)
				ok = false
				break
			if label == "wait":
				ms = action.get_slice(":", 1).to_int()
		await process_frame
		if ms > 0:
			await create_timer(ms / 1000.0).timeout
		await RenderingServer.frame_post_draw
		var line := "%03d  %s" % [i, label]
		if shots.is_empty() or str(i) in shots:
			var file := "%03d.png" % i
			var frame := root.get_texture().get_image()
			if frame == null or frame.save_png(output.path_join(file)) != OK:
				printerr("Cannot capture step %d." % i)
				ok = false
				break
			line += "  " + file
		log_file.store_line(line)
		log_file.flush()
		print(line)
	log_file.close()
	game.queue_free()
	await process_frame
	if FileAccess.file_exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	quit(0 if ok else 1)


func _input_action(kind: String, value: String) -> bool:
	if kind == "wait":
		return value.is_valid_int() and value.to_int() >= 0
	if kind == "text":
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
		_key(code)
		return true
	return _mouse_action(kind, value)


func _mouse_action(kind: String, value: String) -> bool:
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
	# With canvas_items, the texture reports the logical size. The PNG and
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
