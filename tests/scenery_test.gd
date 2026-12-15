extends SceneTree
## Follow all three river lessons and a stormy landfall with the real camera.
## This test owns a fresh checkpoint and never uses the player's save.
const Table = preload("res://table.tscn")
const Save = preload("res://game/save.gd")
const Chart = preload("res://game/chart.gd")
const Atlas = preload("res://game/atlas.gd")
const FarShore = preload("res://game/far_shores.gd")
const CanalFixture = preload("res://tests/canal_fixture.gd")
var errors := 0


func _initialize() -> void:
	call_deferred("_flow")


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		errors += 1


func _profiles(sky) -> void:
	var known := {}
	var observed := {}
	var water := {}
	var limited := FarShore.REGIONS.size() * 2 + 9 * FarShore.FEATURES.size()
	var lazy := 0
	for model in sky.islands.values():
		if model is FarShore:
			lazy += 1
			_check(model.get_child_count() == 0, model.name + " waits for first sight")
	_check(lazy > 0 and lazy <= limited, "coast cache bounded by regions and roles")
	for site in Atlas.sites():
		var sample := {"site": site.name, "proximity": .5, "bearing": .2}
		var scene: Dictionary = sky.profile(sample, "远海", "calm")
		_check(sky.islands.has(scene.kind), site.name + " model")
		if not sky.islands.has(scene.kind):
			continue
		var signature := [scene.kind, scene.water, scene.day, scene.sun]
		_check(not observed.has(signature), site.name + " distinct shore profile")
		observed[signature] = true
		var role: String = scene.kind.get_slice("_", 1)
		if role in FarShore.FEATURES:
			var region := FarShore.WATERS.find(Atlas.title(Atlas.page(site.at)))
			var coast: String = FarShore.REGIONS[region][0] if region >= 0 else "strand"
			_check(scene.kind == coast + "_" + site.type, site.name + " local coastline")
		for key in ["storm", "pirate", "fish", "ruin", "beast"]:
			var changed: Dictionary = sky.profile(sample, "远海", key)
			sky.blend(scene, changed, 1., .5, 0., 0.)
			var island: Node3D = sky.islands[scene.kind]
			_check(island.visible and island.get_child_count() > 0, site.name + " at " + key)
			if island is FarShore:
				_check(island.get_child_count() == 1, site.name + " reuses its first mesh")
			_check(
				sky.rain.visible and sky.storm == 1. if key == "storm" else sky._effect == key,
				site.name + " encounter " + key
			)
	var open := {"site": "", "proximity": 0., "bearing": 0.}
	for i in range(-1, 2):
		for j in range(-1, 2):
			var page := Vector2i(i, j)
			for site in Atlas.public_sites(page):
				var sample := {"site": site.name, "proximity": .7, "bearing": 0.}
				var preset: Dictionary = sky.profile(sample, "", "calm")
				if preset.kind.get_slice("_", 1) in FarShore.FEATURES:
					continue
				_check(not known.has(preset.kind), site.name + " distinct printed landmark")
				known[preset.kind] = true
			if page == Vector2i.ZERO:
				continue
			var area := Atlas.title(page)
			var offshore: Dictionary = sky.profile(open, area, "calm")
			_check(not water.has(offshore.water), area + " distinct water")
			water[offshore.water] = true
			_check(offshore.kind == "", area + " no land without a sighting")
	var north: Dictionary = sky.profile(open, "北部海域", "calm")
	var south: Dictionary = sky.profile(open, "南部海域", "calm")
	_check(north.water != south.water and north.kind.is_empty(), "cold and warm open sea")
	sky.blend(north, south, .45, 1.2, .42, .85)
	for node in sky.islands.values():
		_check(not node.visible, "open water stays empty")
	_check(
		not sky.river.visible and is_equal_approx(sky.sea.scale.y, 1.), "full sea swells restored"
	)


func _travel(g, inland: bool) -> void:
	_check(g.travelling, "set sail")
	var distance: float = g.travel_miles
	var high := 0.
	var moves := 0
	var gallery = g.desk.scenery
	var bank: float = gallery.river.position.z
	var ship: Vector2 = g.chart.marker
	for i in 180:
		if not g.travelling:
			break
		g._tick(.05)
		_check(g.travel_miles >= distance - .0001, "forward movement")
		distance = g.travel_miles
		high = maxf(high, g.desk.camera.position.y)
		if g.travel_progress > .1 and g.travel_progress < .9:
			moves += 1
			if inland:
				_check(gallery.river.visible and gallery.river.position.z > bank, "moving banks")
				bank = gallery.river.position.z
			else:
				_check(g.chart.marker == ship, "sailing never repositions the chart token")
	_check(not g.travelling and moves >= 15 and high > 610., "lift camera and complete passage")


func _flow() -> void:
	var path := "user://windows-test-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	var g = Table.instantiate()
	g.save = Save.new(path)
	root.add_child(g)
	await process_frame
	var sky = g.desk.scenery
	var eye: Transform3D = g.desk.camera.global_transform
	_check(sky.river.visible and g.location_label() == "芦灯渔村", "start on the river")
	_check(
		not sky.islands.whiteport.visible and not sky.islands.lighthouse.visible,
		"ports hidden inland"
	)
	_check(sky.river.get_child_count() >= 5, "river, mill wheel and moored boats")
	for stage in 3:
		g.act("talk")
		g.act("agree")
		var start: Vector2 = g.chart.pixel(Chart.RIVER[stage])
		var finish: Vector2 = g.chart.pixel(Chart.RIVER[stage + 1])
		if stage != 0:
			g._on_paper(start)
			g.chart.draft.append(finish if stage == 1 else start + Vector2(24., 17.))
			g._finish_stroke()
		if stage != 1:
			g._on_paper(finish)
		g.act("river")
		_travel(g, true)
		_check(g.location_label() == ["柳堤", "旧水闸", "白帆港"][stage], "arrive at river station")
		_check(sky.river.visible == (stage < 2), "river scenery ends at the estuary")
		_check(sky.islands.whiteport.visible == (stage == 2), "harbour appears at river mouth")
	g.act("talk")
	g.act("agree")
	_check(g.modal == "canal" and g.story.ship == 0, "still in the skiff at the freight office")
	CanalFixture.finish(g)
	_check(not g.story.inland() and g.story.ship == 1, "bought coastal vessel")
	# At the sloop's rolled blind (-1193 mm), both a 15 m summit on the
	# nearest shore and its waterline must fit through the centre window.
	g.desk.look(Vector2(0., -390.))
	var origin: Vector3 = g.desk.camera.position
	var pane := inverse_lerp(origin.z, -65900., -1193.)
	_check(lerpf(origin.y, 12150., pane) < 864., "island clears the rolled blind")
	_check(lerpf(origin.y, -2850., pane) > 125., "sea clears the sill")
	g.desk.set_focus(false, false)
	_check(g.desk.camera.global_transform.is_equal_approx(eye), "return from the window")
	_profiles(sky)
	g._resting_view()
	g._on_paper(g.chart.pixel(Vector2(2.5, 0.)))
	g.act("begin")
	g.nav._rng.seed = 23
	g.act("card2")
	g.act("step")
	_travel(g, false)
	_check(g.desk.camera.global_transform.is_equal_approx(eye), "restore camera pose")
	_check(sky.islands.shell.visible and not sky.islands.whiteport.visible, "arrive at beach")
	_check(g.v.turn == 2 and g.v.food == 9, "one passage toll")
	_check(g.story.pending and g.chart.marker == Vector2.ZERO, "waiting for manual estimate")
	_check(sky.rain.visible and sky.storm == 1., "storm follows dice")
	g.queue_free()
	await process_frame
	var restored = Table.instantiate()
	restored.save = Save.new(path)
	root.add_child(restored)
	await process_frame
	var custom = restored.desk.scenery
	_check(custom.storm == 1. and custom.islands.shell.visible, "restore weather and coastline")
	restored.act("retire")
	restored.act("confirm")
	restored.act("home")
	_check(
		custom.storm == 0. and custom.islands.whiteport.visible and not custom.river.visible,
		"return view"
	)
	custom._overrides({"特例": {"白帆港": {"port": {"海水": "#345678", "点景": "fish", "风雨": 2.0}}}})
	var configured: Dictionary = custom.profile(restored.nav.vista(), "远海", "port")
	_check(
		(
			configured.water == Color("345678")
			and configured.effect == "fish"
			and configured.storm == 1.
		),
		"region and event override"
	)
	custom._overrides({"海域": {"旧水闸": {"海水": "#1C4851", "晴空": .67}}})
	var lock: Dictionary = custom.profile(
		{"site": "旧水闸", "proximity": 1., "bearing": 0.}, "内河", "calm"
	)
	_check(lock.water == Color("1C4851") and lock.day == .67 and lock.river == 2, "inland override")
	restored.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("scenery: %d failures" % errors)
	quit(1 if errors else 0)
