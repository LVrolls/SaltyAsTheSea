extends SceneTree
## A continuous, unskipped voyage and the view presets used for the window.
const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
var errors := 0


func _initialize() -> void:
	call_deferred("_flow")


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		errors += 1


func _flow() -> void:
	var path := "user://windows-test-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	var g = Table.instantiate()
	g.save = Save.new(path)
	root.add_child(g)
	await process_frame
	var sky = g.desk.scenery
	var eye: Transform3D = g.desk.camera.global_transform
	_check(sky.islands.whiteport.visible, "departure harbour in the gallery")
	_check(not sky.islands.lighthouse.visible, "do not reveal distant harbour")
	var known: Dictionary = {}
	for site in ["白帆港", "灯塔港", "拾贝滩", "沉钟礁", "琥珀岛", "鲸骨岬", "红树湾"]:
		var sample: Dictionary = {"site": site, "proximity": .5, "bearing": .2}
		var scene: Dictionary = sky.profile(sample, "远海", "calm")
		_check(not known.has(scene.kind) and sky.islands.has(scene.kind), site + " has a distinct model")
		known[scene.kind] = true
		for key in ["storm", "pirate", "fish", "ruin", "beast"]:
			var changed: Dictionary = sky.profile(sample, "远海", key)
			sky.blend(scene, changed, 1., .5, 0., 0.)
			_check(sky.islands[scene.kind].visible, site + " remains during " + key)
			_check(
				sky.rain.visible and sky.storm == 1. if key == "storm" else sky._effect == key,
				site + " encounter " + key
			)
	var open: Dictionary = {"site": "", "proximity": 0., "bearing": 0.}
	var north: Dictionary = sky.profile(open, "北部海域", "calm")
	var south: Dictionary = sky.profile(open, "南部海域", "calm")
	_check(north.water != south.water and north.kind.is_empty(), "cold and warm open sea")
	sky.blend(north, south, .45, 1.2, .42, .85)
	for node in sky.islands.values():
		_check(not node.visible, "open water stays empty")
	g._resting_view()
	g.act("light")
	g.act("begin")
	g.nav._rng.seed = 12
	g.act("card2")
	g.act("cruise")
	_check(g.travelling, "began voyage")
	var distance := 0.
	var highest := 0.
	var moves := 0
	for i in 180:
		if not g.travelling:
			break
		g._tick(.05)
		_check(g.travel_miles >= distance - .0001, "forward movement")
		distance = g.travel_miles
		highest = maxf(highest, g.desk.camera.position.y)
		if g.travel_progress > .1 and g.travel_progress < .9:
			moves += 1
	_check(
		not g.travelling and g.hand.visible and moves >= 20 and highest > 610.,
		"window approaches and returns"
	)
	_check(g.desk.camera.global_transform.is_equal_approx(eye), "restore camera pose")
	_check(
		g.nav.distance == 2. and sky.islands.shell.visible and not sky.islands.whiteport.visible,
		"arrive at beach"
	)
	_check(g.v.turn == 3 and g.v.food == 8, "continuous voyage toll")
	g.act("card2")
	g.act("step")
	g.act("skip")
	_check(sky.rain.visible and sky.storm == 1., "storm follows dice")
	var restored = Table.instantiate()
	restored.save = Save.new(path)
	g.queue_free()
	await process_frame
	root.add_child(restored)
	await process_frame
	_check(
		restored.desk.scenery.storm == 1. and restored.desk.scenery.islands.shell.visible,
		"restore weather and coastline"
	)
	restored.act("retire")
	restored.act("confirm")
	restored.act("home")
	_check(
		restored.desk.scenery.storm == 0. and restored.desk.scenery.islands.whiteport.visible,
		"reset return view"
	)
	var custom = restored.desk.scenery
	custom._overrides({"特例": {"白帆港": {"port": {"海水": "#345678", "点景": "fish", "风雨": 2.0}}}})
	var configured: Dictionary = custom.profile(restored.nav.vista(), "远海", "port")
	_check(
		configured.water == Color("345678") and configured.effect == "fish" and configured.storm == 1.,
		"region and event override"
	)
	restored.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("scenery: %d failures" % errors)
	quit(1 if errors else 0)
