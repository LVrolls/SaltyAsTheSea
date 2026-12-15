extends SceneTree

const Nav := preload("res://game/navigation.gd")
const Atlas := preload("res://game/atlas.gd")
const Story := preload("res://game/story.gd")
var _failures := 0


func _initialize() -> void:
	_atlas()
	_all_ports()
	_pilot_lanes()
	_trade_lane()
	_river_passage()
	_boundaries()
	_vistas()
	_legs()
	_measurements()
	_hex_crossings()
	print("navigation: %d failures" % _failures)
	quit(1 if _failures else 0)


func _check(result: bool, label: String) -> void:
	if not result:
		push_error(label)
		_failures += 1


func _atlas() -> void:
	_check(Atlas.SIZE == Vector2(60, 32) and Atlas.EXTENT == Vector2(90, 48), "chart scale")
	var printed := {}
	var names := {}
	for y in range(-1, 2):
		for x in range(-1, 2):
			var id := Vector2i(x, y)
			_check(Atlas.page(Atlas.center(id)) == id, "sheet center round-trip")
			names[Atlas.title(id)] = true
			var count := absi(x) + absi(y)
			_check(Atlas.danger(id) == [0.0, 1.0, 1.5][count], "chart danger")
			var sites := Atlas.public_sites(id)
			_check(sites.size() >= 9, "each sheet contains sailing references")
			var has_port := false
			for site in sites:
				_check(Atlas.page(site.at) == id, "printed on the correct sheet")
				printed[site.name] = true
				has_port = has_port or site.type == "port"
			_check(has_port, "each page has a port")
	_check(names.size() == 9, "nine distinct chart titles")
	for place in ["白帆港", "灯塔港", "拾贝滩", "沉钟礁", "琥珀岛", "鲸骨岬", "红树湾"]:
		_check(printed.has(place) and Atlas.page(Atlas.site(place).at) == Vector2i.ZERO, place)
	var all := {}
	for site in Atlas.sites():
		_check(Atlas.inside(site.at) and not all.has(site.name), "valid unique landmark")
		_check(Atlas.site(site.name) == site, "landmark lookup " + site.name)
		all[site.name] = true
	_check(all.has("漏沙礁") and not printed.has("漏沙礁"), "hidden reefs omitted from maps")
	_check(Atlas.page(Atlas.SIZE * 0.5) == Vector2i.ONE, "shared edge goes southeast")
	_check(Atlas.page(-Atlas.SIZE * 0.5) == Vector2i.ZERO, "western and northern edges included")
	_check(
		Atlas.inside(Atlas.EXTENT) and not Atlas.inside(Atlas.EXTENT + Vector2.RIGHT), "sea limits"
	)
	_check(not Atlas.inside(Vector2(NAN, 0)), "reject invalid point")
	var inner := Nav._region(Vector2i.ZERO)
	var outer := Nav._region(Nav._hex_at(Vector2(51, 9)))
	var corner := Nav._region(Nav._hex_at(Vector2(51, 31)))
	_check(inner.beast < outer.beast and outer.beast < corner.beast, "risk grows farther out")
	_check(inner.flow.length() < outer.flow.length(), "stronger currents beyond the central page")


func _all_ports() -> void:
	var nav := Nav.new()
	var count := 0
	for site in Atlas.sites():
		if site.type != "port":
			continue
		nav.begin([], 4551)
		if site.at == Vector2.ZERO:
			nav.route.append(Vector2.RIGHT * 1.25)
			nav.step()
		_sail_to(nav, site)
		count += 1
	print("navigation: %d ports tested from home" % count)


func _sail_to(nav: Nav, site: Dictionary) -> void:
	# Only the test pilot knows the true position. Correct the paper marker
	# before every leg without moving the ship or overriding the current.
	var limit := 2 * ceili(nav._position.distance_to(site.at) / 2.5) + 2
	for turn in limit:
		var origin := nav._position
		nav.estimated = origin
		nav.route.append(origin.move_toward(site.at, 2.5))
		var event := nav.step()
		_check(nav.estimated == origin and nav.route.is_empty(), "no automatic marker correction")
		_check(Atlas.inside(nav._position), "on chart en route to " + site.name)
		if nav.port == site.name:
			_check(event.type == "port" and event.name == site.name, "dock at " + site.name)
			_check(nav.region_id() == Atlas.page(site.at), "correct port sheet " + site.name)
			_check(nav.vista().site == site.name, "visible port " + site.name)
			_check(nav.survey(true).contains(site.name), "coastal fix at " + site.name)
			return
		if nav._position.distance_to(site.at) >= origin.distance_to(site.at):
			break
	_check(false, "unreachable port " + site.name)


func _pilot_lanes() -> void:
	# The first harbour on each outer sheet should be reachable by dead
	# reckoning alone. Use only the plotted leg to advance the marker here.
	var nav := Nav.new()
	for name in ["灰鸦港", "北星港", "镜灯港", "赤帆港", "晨潮港", "珊瑚港", "椰林港", "黑石港"]:
		var target: Vector2 = Atlas.site(name).at
		nav.begin([], 4551)
		for turn in ceili(target.length() / 2.5):
			nav.route.append(nav.estimated.move_toward(target, 2.5))
			nav.step()
			if nav.legs.is_empty():
				break
			nav.estimated = nav.legs[-1].estimated
		_check(nav.port == name, "pilotage lane to " + name)


func _trade_lane() -> void:
	var nav := Nav.new()
	var plan: Array[Vector2] = [Vector2(2.5, 0)]
	for seed_value in range(40):
		nav.begin(plan, seed_value)
		_check(nav.port.is_empty() and nav.sightings.is_empty(), "no docking at departure")
		_check(nav.distance == 0.0 and nav.estimated == Vector2.ZERO, "navigation reset")
		var event := nav.step()
		_check(nav.estimated == Vector2.ZERO and nav.route.is_empty(), "marker stays in hand")
		_check(event.name == "拾贝滩" and nav.port == "", "first landfall")
		for sight in nav.sightings:
			_check(sight.size() == 4 and sight.clue.contains(sight.name), "clue and identity only")
			_check(not sight.has("pos") and not sight.has("at"), "no position in sightings")
		nav.estimated = Vector2(2.5, 0)
		nav.route.append(Vector2(5, 0))
		nav.step()
		_check(nav.hint.length() <= 32 and nav.hint.contains("灯塔港"), "lighthouse sighted")
		nav.estimated = Vector2(5, 0)
		nav.route.append(Vector2(6, 0))
		_check(nav.step().type == "port" and nav.port == "灯塔港", "safe trade lane")
		_check(nav.distance == 6.0 and nav.estimated == Vector2(5, 0), "manual marker at arrival")
	_check(plan.size() == 1, "the original plan was not consumed")
	nav.begin([], 321)
	nav.estimated = Vector2(5, 0)
	nav.route.append(Vector2(6, 0))
	nav.step()
	_check(nav.port == "" and nav.vista().site == "白帆港", "paper position cannot teleport ship")
	nav.route.append(Vector2(4, 0))
	_check(nav.step().type == "port" and nav.port == "白帆港", "actual vessel returns home")


func _river_passage() -> void:
	var nav := Nav.new()
	var stops := {
		"旧水闸": Vector2(-0.95, 0.425),
		"柳堤": Vector2(-1.875, -0.125),
		"芦灯渔村": Vector2(-2.725, 0.6),
	}
	for seed_value in 32:
		var story := Story.new()
		nav.begin([], seed_value)
		for name in stops:
			nav.route.append(stops[name])
			var event := nav.step()
			_check(event.name == name and event.type == "calm", "safe river stop at " + name)
			_check(nav.port == "" and nav.vista().site == "白帆港", "familiar coastline, no new port")
			_check(nav.hint.contains("引水员") and nav.hint.contains(name), "pilot names nearest stop")
			_check(nav.survey(true).contains(name), "survey names the local landmark")
			_check(nav.sightings[0].name == name and nav.sightings[0].size() == 4, "local report")
			_check(story.record_survey(nav.sightings) == "", "home stops earn no survey samples")
			nav.estimated = stops[name]
		_check(nav._position.distance_to(nav.estimated) > 0.05, "pilot preserves drift")

	nav.route.append(Vector2(-5.125, 0.6))
	nav.step()
	_check(nav.hint.contains("旧河道") and nav.hint.length() <= 32, "westbound pilot handoff")
	nav.estimated = nav.legs[-1].estimated
	nav.route.append(Vector2(-7.5, 0.6))
	nav.step()
	_check(not nav.hint.contains("引水员"), "open water beyond village")
	_sail_to(nav, Atlas.site("赤帆港"))


func _boundaries() -> void:
	var nav := Nav.new()
	nav.begin([Vector2(6, 0), Vector2(6, 1)], 65)
	nav.step()
	_check(nav.distance == 3.25 and nav.route.is_empty(), "hard travel cap")
	_check(nav.legs[-1].estimated == Vector2(3.25, 0), "clip without jumping to target")
	for y in range(-1, 2):
		for x in range(-1, 2):
			var id := Vector2i(x, y)
			for side in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var normal := Vector2(side)
				var edge := Atlas.center(id) + normal * Atlas.SIZE * 0.5
				if Atlas.inside(edge + normal):
					_cross_sheet(nav, id, side, edge)
				else:
					_world_edge(nav, edge, normal)


func _cross_sheet(nav: Nav, id: Vector2i, side: Vector2i, edge: Vector2) -> void:
	var normal := Vector2(side)
	nav.begin([normal * 1.25], 105)
	nav._position = edge - normal * 0.5
	nav._cell = Nav._hex_at(nav._position)
	_check(nav.region_id() == id, "before sheet edge " + str(edge))
	nav.step()
	_check(nav.region_id() == id + side, "cross sheet edge " + str(edge))
	_check(nav.estimated == Vector2.ZERO and nav.distance == 1.25, "no clipping between sheets")
	_check(not nav.hint.contains("海界"), "no false sea boundary")


func _world_edge(nav: Nav, edge: Vector2, normal: Vector2) -> void:
	nav.begin([normal * 2.0], 105)
	nav._position = edge - normal * 0.05
	nav._cell = Nav._hex_at(nav._position)
	nav.step()
	_check(Atlas.inside(nav._position) and nav.hint.contains("海界"), "stop at physical boundary")
	_check(nav.distance > 0 and nav.distance < 0.1, "no charge beyond the edge")
	var charged := nav.distance
	nav.route.append(normal)
	nav.step()
	_check(nav.distance == charged and nav.legs.is_empty(), "cannot sail through outer wall")
	nav.route.append(-normal)
	nav.step()
	_check((nav._position - edge).dot(normal) < -0.5, "can sail back from outer wall")
	nav.begin([], 106)
	nav.estimated = edge - normal
	nav.route.append(edge + normal * 2.0)
	nav.step()
	_check(nav.legs[-1].estimated == edge and nav.distance == 1.0, "stop at paper boundary")
	_check(nav.region_id() == Vector2i.ZERO, "paper boundary cannot move ship to outer sheet")


func _vistas() -> void:
	var nav := Nav.new()
	nav.begin([Vector2(1, 0)], 21)
	_check(
		nav.vista() == {"site": "白帆港", "proximity": 1.0, "bearing": 0.0},
		"departure vista without hidden position"
	)
	nav.step()
	_check(nav.vista().site == "白帆港" and nav.port == "", "home still in sight after departure")
	_check(nav.hint.contains("白帆港"), "lookout agrees with the visible harbour")
	nav.route.append(Vector2(1, 0))
	nav.step()
	_check(nav.vista().site == "拾贝滩", "nearby beach comes into view")
	for i in range(2):
		nav.route.append(Vector2(2, 0))
		nav.step()
	_check(nav.vista().site == "灯塔港", "arrival vista")

	# Move only the actual vessel; the estimate is still at the lighthouse.
	nav._position = Vector2(0, -0.61)
	nav.course = 0.0
	_check(
		(
			nav.vista().site == "白帆港"
			and is_equal_approx(nav.vista().proximity, 0.5)
			and is_equal_approx(nav.vista().bearing, 1.0)
		),
		"coast to starboard at half sight range"
	)
	nav.course = PI
	_check(is_equal_approx(nav.vista().bearing, -1.0), "reverse direction puts coast to port")
	nav._position = Vector2(0, -1.22)
	_check(nav.vista().site == "白帆港" and nav.vista().proximity == 0.0, "sight boundary")
	nav._position = Vector2(0, -1.23)
	_check(nav.vista() == {"site": "", "proximity": 0.0, "bearing": 0.0}, "open water")


func _legs() -> void:
	var nav := Nav.new()
	var a := Vector2(0.25, 0)
	var b := Vector2(0.25, 0.25)
	var c := Vector2(1.5, 0.25)
	var plan: Array[Vector2] = [Vector2.ZERO, a, a, b, c, c]
	nav.begin(plan, 77)
	nav.step(true)
	var trace := nav.legs
	_check(trace.size() >= 3, "animation samples include both turns")
	_check(trace[0].estimated == a and trace[0].distance == 0.25, "first waypoint")
	_check(trace[1].estimated == b and trace[1].distance == 0.5, "second waypoint")
	_check(trace[0].course != trace[1].course, "heading follows the bend")
	_check(trace[-1].estimated == c and trace[-1].vista == nav.vista(), "last sample")
	_check(trace[-1].distance == 1.75 and nav.estimated == Vector2.ZERO, "full polyline")
	for i in range(1, trace.size()):
		_check(trace[i].distance > trace[i - 1].distance, "sample distance increases")
	nav.step()
	_check(nav.distance == 1.75 and nav.legs.is_empty(), "empty route is a no-op")
	_check(not trace.is_empty(), "old animation remains usable")
	nav.begin(plan, 77)
	nav.step(false)
	_check(nav.legs == trace, "same movement for click and freehand route")


func _measurements() -> void:
	var nav := Nav.new()
	nav.begin([Vector2(0, -3)], 15)
	nav.step()
	nav.estimated = Vector2(-2, 3)
	nav.route.append(Vector2(-2, 1))
	var original := nav._position
	nav.weather_clear = false
	_check(nav.survey(true).contains("遮星"), "overcast observation")
	nav.weather_clear = true
	for advanced in [false, true]:
		var clue := nav.survey(advanced)
		_check(clue.contains("偏北") and not clue.contains("白帆港"), "offshore latitude only")
		_check(
			nav.estimated == Vector2(-2, 3) and nav._position == original, "observer never moves"
		)
		_check(nav.route == [Vector2(-2, 1)], "observation never changes course")
	nav.begin([Vector2(2.5, 0)], 33)
	nav.step()
	nav.weather_clear = false
	_check(nav.survey(true).contains("拾贝滩"), "coastal bearing despite clouds")
	_check(nav.estimated == Vector2.ZERO, "no automatic coastal correction")


func _hex_crossings() -> void:
	_check(Nav._hex_at(Vector2(0.5, 0.866)) == Vector2i(0, 1), "positive odd row")
	_check(Nav._hex_at(Vector2(0.5, -0.866)) == Vector2i(1, -1), "negative odd row")
	var nav := Nav.new()
	nav.begin([], 106)
	nav._position = Vector2(0.41, 0.29)
	var expected := RandomNumberGenerator.new()
	expected.seed = 106
	expected.randf()
	expected.randf()
	# The segment clips a very narrow wedge of (0,1) before entering (1,0).
	nav._cross(Vector2(0.19, 0), {"type": "calm"})
	_check(
		nav._cell == Vector2i(1, 0) and nav._rng.state == expected.state,
		"one roll per entered cell"
	)
