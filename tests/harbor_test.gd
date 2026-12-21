extends SceneTree
## godot --headless --path . --script res://tests/harbor_test.gd
## A private, empty storage root for this process. All actions, including ink
## and two interrupted passages, go through the root viewport.
const Harbor = preload("res://harbor.tscn")
const SIGNATURE := "沈小舟"
const SWITCHES := ["muted", "soft_light", "fast", "invert_zoom"]

var harbor
var folder := ProjectSettings.globalize_path(
	"user://harbor-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
)
var checks := 0
var failures := 0
var first := {}
var second := {}
var defaults := {}


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error("Harbor: " + label)
		failures += 1


func _settle(expected: String) -> void:
	# The command may replace a table next frame. Wait for its own hit regions,
	# never indefinitely for an animation or timer that paused with the game.
	for frame in 12:
		await process_frame
		if frame >= 2 and harbor.screen == expected:
			if expected == "play" and is_instance_valid(harbor.game):
				return
			if expected != "play" and not harbor.face.hits.is_empty():
				return
	_check(false, "expected %s, got %s" % [expected, harbor.screen])


func _start() -> void:
	if is_instance_valid(harbor):
		harbor.queue_free()
		await process_frame
	harbor = Harbor.instantiate()
	harbor.storage_root = folder
	root.add_child(harbor)
	await _settle("title")
	_check(harbor.game == null, "title does not run a table")


func _mouse(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.pressed = down
	root.push_input(event, true)


func _click(id: String, after := "") -> void:
	if failures:
		return
	var source: String = harbor.screen
	var hits: Dictionary = harbor.game.hud.hits if source == "play" else harbor.face.hits
	if not hits.has(id):
		_check(false, "%s missing %s in %s" % [source, id, hits.keys()])
		return
	var area: Rect2 = hits[id]
	_check(
		area.has_area() and root.get_visible_rect().has_point(area.get_center()), "visible " + id
	)
	_mouse(area.get_center(), true)
	_mouse(area.get_center(), false)
	await _settle(after if after else source)


func _press(code: Key) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = down
		root.push_input(key, true)


func _key(code: Key, after := "play") -> void:
	if failures:
		return
	_press(code)
	await _settle(after)


func _expect_buttons(ids: Array) -> void:
	for id in ids:
		_check(harbor.face.hits.has(id), "%s offers %s" % [harbor.screen, id])


func _snapshot() -> Dictionary:
	if not is_instance_valid(harbor.game):
		return {}
	var g = harbor.game
	# Freeze nested receipts, handwritten strokes and the ledger independently.
	return (
		{
			"chapter": g.story.pack(),
			"marks": g.chart.marks,
			"ink": g.chart.strokes,
			"pins": g.chart.pins,
			"route": g.chart.route,
			"page": g.chart.page,
			"wake": g.chart.wake,
			"landmarks": g.chart.landmarks,
			"ship": g.chart.marker,
			"crew": g.crew,
			"sponsor": g.sponsor,
			"zoom": g.chart.magnification,
			"center": g.chart.view_center,
			"inset": g.chart.zoomed,
			"career": g.v.snapshot(),
			"modal": g.modal,
		}
		. duplicate(true)
	)


func _expect_run(expected: Dictionary, label: String) -> void:
	if failures:
		return
	_check(_snapshot() == expected, label)
	var g = harbor.game
	_check(g.save_warning == "", "healthy profile after " + label)
	if expected.modal == "canal":
		var run = g.river_run
		_check(run.stop.index == expected.chapter.canal.step, "correct canal berth after " + label)
		_check(not run.flying and run.page == "landing", "no half-finished passage after " + label)


func _settings() -> void:
	_expect_buttons(["new", "library", "settings", "quit"])
	_check(not harbor.face.hits.has("continue"), "empty directory has no active Continue")
	defaults = harbor.options.values.duplicate()
	await _click("quit", "confirm")
	await _click("no", "title")
	await _click("settings", "settings")
	_expect_buttons(SWITCHES + ["apply", "cancel", "reset"])
	await _click("muted")
	await _click("fullscreen")
	await _click("fps")
	_check(harbor.draft.fps == 30 and harbor.draft.fullscreen, "pending display settings")
	var left: Vector2 = harbor.face.hits.fps.end - Vector2(156, 40)
	_mouse(left, true)
	_mouse(left, false)
	_check(harbor.draft.fps == 0, "left arrow selects previous cap")
	await _click("cancel", "title")
	_check(harbor.options.values == defaults, "Cancel discards a pending change")
	await _click("settings", "settings")
	var modified := defaults.duplicate()
	for channel in ["volume", "ambience"]:
		await _click(channel)
		modified[channel] = 50
	for id in SWITCHES:
		await _click(id)
		modified[id] = not defaults[id]
	await _click("apply", "title")
	_check(harbor.options.values == modified, "Apply commits all four switches")
	if failures:
		return
	await _start()
	_check(harbor.options.values == modified, "settings survive a cold start")
	_check(not harbor.face.hits.has("continue"), "changing settings does not create a career")
	await _click("new", "create")
	await _key(KEY_ESCAPE, "title")
	_check(not harbor.face.hits.has("continue"), "abandoning the name form reserves no slot")


func _sign(entry: LineEdit) -> void:
	_check(entry.has_focus(), "name field owns typing on entry")
	# Clear the selected default, verify the empty signature cannot start a voyage,
	# then send committed characters through the same path as keyboard input.
	for _letter in entry.text.length():
		_press(KEY_BACKSPACE)
	_check(entry.text == "", "default name can be cleared")
	await _click("start", "create")
	_check(harbor.game == null, "empty signature did not create a captain")
	for letter in SIGNATURE:
		for down in [true, false]:
			var event := InputEventKey.new()
			event.unicode = letter.unicode_at(0)
			event.pressed = down
			root.push_input(event, true)
	await _settle("create")
	_check(entry.text == SIGNATURE, "accepted a new Chinese signature")


func _new_captain() -> void:
	await _click("new", "create")
	if failures:
		return
	var entry: LineEdit = harbor.face.entry
	_check(
		entry.is_visible_in_tree() and not entry.text.strip_edges().is_empty(),
		"default captain name"
	)
	if first.is_empty():
		await _sign(entry)
	await _click("start", "play")
	if failures:
		return
	var g = harbor.game
	_check(
		g.story.river == 0 and not g.story.briefed and g.story.canal.is_empty(), "starts at village"
	)
	_check(g.chart.strokes.is_empty() and g.chart.route.is_empty(), "fresh chart")
	var prefs: Dictionary = harbor.options.values
	_check(
		g.audio_on != prefs.muted and g.desk.watch.soft == prefs.soft_light,
		"audio and light applied"
	)
	_check(
		g.fast_passages == prefs.fast and g.invert_zoom == prefs.invert_zoom,
		"sailing options applied"
	)


func _pause_menu() -> void:
	var original: Dictionary = harbor.options.values.duplicate()
	var old := _snapshot()
	await _key(KEY_F10, "pause")
	_expect_buttons(["resume", "bookmark", "library", "settings", "title", "quit"])
	await _click("settings", "settings")
	await _click("reset")
	await _key(KEY_ESCAPE, "pause")
	_check(harbor.options.values == original, "Escape cancels a pending reset")
	await _click("resume", "play")
	_expect_run(old, "resume preserves the village")
	await _click("menu", "pause")
	await _click("settings", "settings")
	await _click("reset")
	await _click("apply", "pause")
	_check(harbor.options.values == defaults, "reset restores factory settings")
	await _key(KEY_F10)
	if failures:
		return
	var g = harbor.game
	_check(g.audio_on and not g.desk.watch.soft, "sound and light restored on the live table")
	_check(not g.fast_passages and not g.invert_zoom, "sailing switches reset on the live table")
	_expect_run(old, "applying settings does not advance the village")


func _drag(a: Vector2, b: Vector2) -> void:
	_mouse(a, true)
	# The table owns the pencil until release. Stay within one frame so the
	# camera projection cannot move the end of the stroke between events.
	_press(KEY_F10)
	_check(harbor.screen == "play", "pause cannot steal a live drawing gesture")
	for i in range(1, 9):
		var motion := InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		motion.position = a.lerp(b, i / 8.0)
		motion.relative = (b - a) / 8.0
		root.push_input(motion, true)
	_mouse(b, false)
	await _settle("play")


func _lessons() -> void:
	var g = harbor.game
	for lesson in 3:
		if lesson == 0:
			await _click("river")
			_check(g.modal == "talk", "conversation at the village")
			await _key(KEY_SPACE)
		else:
			_check(
				g.story.briefed and g.desk.focused and g.tool == lesson,
				"next lesson ready on arrival"
			)
		g.desk.set_focus(true, false)
		if failures:
			return
		var goal: Vector2 = g.Chart.RIVER[lesson + 1]
		var dest: Vector2 = g.desk.screen_for(g.chart.pixel(goal))
		if lesson == 1:
			await _drag(g.desk.screen_for(g.chart.pixel(g.Chart.RIVER[1])), dest)
		else:
			if lesson == 2:
				await _drag(
					g.desk.screen_for(Vector2(686, 368)), g.desk.screen_for(Vector2(719, 352))
				)
				_check(g.chart.strokes.size() == 1, "shoal marked with real ink")
				dest = g.desk.screen_for(g.chart.pixel(goal))
			_mouse(dest, true)
			_mouse(dest, false)
			await _settle("play")
		_check(g.chart.route == [goal], "paper target at lesson %d" % lesson)
		if lesson == 2 and not failures:
			# Leave after marking the shoal and setting a course, before casting off.
			var plotted := _snapshot()
			await _start()
			await _click("continue", "play")
			_expect_run(plotted, "handwritten ink and pending course survive interruption")
			if failures:
				return
			g = harbor.game
		await _click("river")
		if g.travelling:
			await _key(KEY_SPACE)
		_check(g.story.river == lesson + 1 and not g.travelling, "complete lesson %d" % lesson)
		if failures:
			return
	await _click("river")
	await _click("agree")
	_check(g.modal == "canal" and g.story.trading, "pilot opens the trading voyage")
	_check(
		g.river_run.page == "landing" and g.hud.hits.has("bill0"),
		"first voyage opens on the local order"
	)


func _pick_quay(i: int) -> void:
	var g = harbor.game
	var at: Vector2 = g.desk.screen_for(g.river_run.sheet.nodes[i])
	_mouse(at, true)
	_mouse(at, false)
	await _settle("play")
	_check(g.river_run.dest == i, "map selected destination " + str(i))
	await _click("sail")


func _bookmarks() -> void:
	var g = harbor.game
	await _click("patron")
	_check(g.river_run.page == "patron" and not g.hud.hits.has("charter"), "no unearned fare")
	await _key(KEY_B)
	await _click("bill0")
	var turn: Dictionary = g.river_run.detour()
	_check(
		g.river_run.express == 0 and turn.quay == 1 and turn.extra == 0 and not turn.late,
		"stop on the way"
	)
	await _click("detour")
	_check(
		g.river_run.dest == 1 and g.river_run.express == -1, "preview the detour without committing"
	)
	await _click("sail")
	if g.river_run.flying:
		await _key(KEY_SPACE)
	first = _snapshot()
	_check(first.chapter.canal.cargo["盐"] == 2 and first.chapter.canal.step == 1, "two salt bags")
	# Pause while the market is open. An underlying game shortcut must not
	# leave the market or trigger a transaction while the menu owns input.
	await _key(KEY_E)
	_check(g.river_run.page == "market", "market opened")
	await _click("menu", "pause")
	await _key(KEY_E, "pause")
	_check(g.river_run.page == "market" and _snapshot() == first, "no key bleed through pause")
	await _click("bookmark")
	await _click("resume", "play")
	_check(g.river_run.page == "market", "resume returns to open market")
	await _key(KEY_E)
	await _click("deals")
	await _click("pick1")
	await _pick_quay(2)
	second = _snapshot()
	_check(
		second.chapter.canal.cargo["盐"] == 1 and second.chapter.canal.step == 2, "one salt bag sold"
	)
	_check(second.chapter.canal.flags.has("upper_fish"), "the fish seller owes a favour")
	if failures:
		return
	# Simulate losing the window after a committed trade, without taking
	# the convenient Save and return to title path.
	await _start()
	await _click("continue", "play")
	_expect_run(second, "automatic checkpoint survives interruption")
	await _key(KEY_F10, "pause")
	await _click("bookmark", "confirm")
	_expect_buttons(["yes", "no"])
	await _click("no", "pause")
	await _click("library", "library")
	await _click("slot0", "volume")
	_expect_buttons(["auto", "manual", "backup"])
	_check(not harbor.face.hits.has("retire"), "active captain cannot be retired")
	await _click("auto", "confirm")
	await _click("no", "volume")
	await _click("manual", "confirm")
	_check(
		harbor.face.focused == "no" and harbor.prompt.before.detail != harbor.prompt.target.detail,
		"compare trade details, default to cancel"
	)
	await _key(KEY_ESCAPE, "volume")
	await _key(KEY_ESCAPE, "library")
	await _key(KEY_ESCAPE, "pause")
	await _click("resume", "play")
	_expect_run(second, "cancelled restores preserve the live run")


func _restore() -> void:
	await _key(KEY_F10, "pause")
	await _click("library", "library")
	await _click("slot0", "volume")
	await _click("manual", "confirm")
	await _click("yes", "play")
	_expect_run(first, "cancelled overwrite kept the original bookmark")
	await _key(KEY_F10, "pause")
	await _click("title", "title")
	_check(harbor.game == null, "saved and closed the active table")
	await _click("library", "library")
	await _click("slot0", "volume")
	await _click("backup", "confirm")
	await _click("no", "volume")
	await _click("backup", "confirm")
	await _click("yes", "play")
	_expect_run(second, "backup restores the displaced autosave")
	await _key(KEY_F10, "pause")
	await _click("bookmark", "confirm")
	await _click("yes", "pause")
	await _click("title", "title")
	await _click("library", "library")
	await _click("slot0", "volume")
	await _click("manual", "confirm")
	await _click("yes", "play")
	_expect_run(second, "confirmed overwrite saved the later manifest")


func _archive() -> void:
	# This is still our disposable profile. Retire the signed book, then
	# recover all three versions after a cold start, before creating slot two.
	await _key(KEY_F10, "pause")
	await _click("title", "title")
	await _click("library", "library")
	_check(harbor.slots[0].title == SIGNATURE, "signature survived every restore")
	await _click("slot0", "volume")
	await _click("retire", "confirm")
	await _click("no", "volume")
	_expect_buttons(["auto", "manual", "backup"])
	await _click("retire", "confirm")
	await _click("yes", "library")
	if failures:
		return
	await _start()
	_check(not harbor.face.hits.has("continue"), "archived records do not appear as live careers")
	await _click("library", "library")
	await _click("slot0", "create")
	await _click("undo_retire", "confirm")
	await _click("no", "create")
	await _click("undo_retire", "confirm")
	await _click("yes", "library")
	_check(harbor.slots[0].title == SIGNATURE, "restored signature")
	await _click("slot0", "volume")
	_expect_buttons(["auto", "manual", "backup"])
	await _click("auto", "play")
	_expect_run(second, "archive round trip")


func _isolation() -> void:
	await _key(KEY_F10, "pause")
	await _click("title", "title")
	await _new_captain()
	if failures:
		return
	var other := _snapshot()
	await _key(KEY_F10, "pause")
	await _click("library", "library")
	await _click("slot0", "volume")
	await _click("auto", "confirm")
	await _click("yes", "play")
	_expect_run(second, "second captain did not overwrite first")
	await _key(KEY_F10, "pause")
	await _click("title", "title")
	await _click("library", "library")
	await _click("slot1", "volume")
	_check(not harbor.face.hits.has("manual"), "no inherited bookmark")
	await _click("auto", "play")
	_expect_run(other, "new captain remains at the village")
	if failures:
		return
	await _start()
	await _click("continue", "play")
	_expect_run(other, "Continue follows the most recently selected captain")


func _run() -> void:
	# Make exactly one new directory. Do not reuse or clear an existing path.
	if DirAccess.make_dir_absolute(folder) != OK:
		push_error("Could not create isolated harbor test directory")
		quit(1)
		return
	await _start()
	for stage in [
		_settings, _new_captain, _pause_menu, _lessons, _bookmarks, _restore, _archive, _isolation
	]:
		if failures:
			break
		await stage.call()
	harbor.queue_free()
	await process_frame
	for filename in DirAccess.get_files_at(folder):
		_check(DirAccess.remove_absolute(folder.path_join(filename)) == OK, "remove test file")
	_check(DirAccess.remove_absolute(folder) == OK, "remove isolated directory")
	print("Harbor: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
