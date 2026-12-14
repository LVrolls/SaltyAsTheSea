extends RefCounted
## One chart unit is the distance between adjacent hex centers. North is -Y.
## The chart consumes dead reckoning and sightings, never the physical positions.

const _H := 0.866025403784  # sqrt(3) / 2, separation of horizontal rows
const _AXES := [Vector2.RIGHT, Vector2(0.5, _H), Vector2(-0.5, _H)]
const _DOCK_RADIUS := 0.72
const _SIGHT_RADIUS := Vector2(1.22, 0).x  # Match Vector2 precision at the visibility limit.
const _LAND := [
	{"name": "白帆港", "at": Vector2.ZERO, "type": "port"},
	{"name": "灯塔港", "at": Vector2(6, 0), "type": "port"},
	{"name": "拾贝滩", "at": Vector2(3, 0), "type": "fish"},
	{"name": "沉钟礁", "at": Vector2(-2, -2 * _H), "type": "ruin"},
	{"name": "琥珀岛", "at": Vector2(1.5, 3 * _H), "type": "ruin"},
	{"name": "鲸骨岬", "at": Vector2(4.5, -3 * _H), "type": "beast"},
	{"name": "红树湾", "at": Vector2(8, 2 * _H), "type": "fish"},
]
const _PRIORITY := ["calm", "fish", "ruin", "pirate", "beast", "storm"]

var estimated := Vector2.ZERO
var route: Array[Vector2] = []
var distance := 0.0
var course := 0.0
var legs: Array[Dictionary] = []
var port := ""
var weather_clear := true
var sightings: Array[Dictionary] = []
var hint := ""

var _position := Vector2.ZERO
var _cell := Vector2i.ZERO
var _departed := false
var _seen: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func begin(points: Array[Vector2], seed_value: int) -> void:
	route = points.duplicate()
	estimated = Vector2.ZERO
	_skip_reached()
	distance = 0.0
	course = 0.0
	legs = []
	port = ""
	weather_clear = true
	sightings.clear()
	hint = "白帆港出发，横流会让实船偏离船标。"
	_position = Vector2.ZERO
	_cell = Vector2i.ZERO
	_departed = false
	_seen.clear()
	_rng.seed = seed_value


## Only the nearest coast in visual range is visible from the deck. A positive
## bearing means starboard in the chart's east-right, south-down coordinates.
func vista() -> Dictionary:
	var site_name := ""
	var nearest := _SIGHT_RADIUS
	var bearing := 0.0
	for site in _LAND:
		var relative: Vector2 = site.at - _position
		var separation := relative.length()
		if separation > nearest:
			continue
		nearest = separation
		site_name = site.name
		bearing = clampf(Vector2.from_angle(course).cross(relative.normalized()), -1.0, 1.0)
	return {"site": site_name, "proximity": 1.0 - nearest / _SIGHT_RADIUS, "bearing": bearing}


func sea_area() -> String:
	if _cell.y < -1:
		return "北部海域"
	if _cell.y > 1:
		return "南部海域"
	return "远海"


func _skip_reached() -> void:
	while not route.is_empty() and estimated.distance_to(route[0]) <= 0.00001:
		route.pop_front()


func step(stop_at_waypoint := false) -> Dictionary:
	# Hold this turn's set and drift while following as many short legs as fit.
	legs = []
	_skip_reached()
	var flow: Vector2 = _region(_cell).flow
	var remaining := 1.0
	var event := {"type": "calm", "name": ""}
	while remaining > 0.00001 and not route.is_empty():
		var leg := route[0] - estimated
		var travel := minf(leg.length(), remaining)
		var offset := leg.limit_length(remaining)
		var displacement := offset + flow * travel
		course = displacement.angle()
		_cross(displacement, event)
		var reached := leg.length() <= remaining + 0.00001
		if reached:
			estimated = route.pop_front()
			_skip_reached()
		else:
			estimated += offset
		remaining -= travel
		distance += travel
		legs.append({"distance": distance, "estimated": estimated, "course": course, "vista": vista()})
		if _position.length() > _DOCK_RADIUS:
			_departed = true
		if reached and stop_at_waypoint:
			break

	if remaining == 1.0:
		return event
	port = _at_port() if _departed else ""
	_lookout()
	for sight in sightings:
		if _seen.has(sight.name):
			continue
		_seen[sight.name] = true
		if not sight.port:
			event.name = sight.name
			if event.type == "calm":
				event.type = sight.type
	if port != "":
		event = {"type": "port", "name": port}
	weather_clear = event.type != "storm"
	if port != "":
		hint = "引水船正在靠近，可在%s卸货。" % port
	elif not sightings.is_empty():
		hint = "目击%s，已按推算方位记下。" % sightings[0].name
	else:
		var direction: String = ["东", "东南", "南", "西南", "西", "西北", "北", "东北"][roundi(
			flow.angle() / (PI / 4)
		)]
		var force := "缓流" if flow.length() < 0.14 else "急流"
		hint = "水流向%s · %s · %s" % [direction, force, "天晴可观测" if weather_clear else "云层遮星"]
	return event


func survey(advanced: bool) -> String:
	# Stars give latitude; only nearby land supplies a longitude reference.
	var shore := not sightings.is_empty() or port != ""
	if not weather_clear and not shore:
		return "云层遮星，附近无陆标，无法校正。"
	var precision := 0.125 if advanced else 0.25
	if shore:
		estimated.x = snappedf(_position.x, precision)
	if weather_clear:
		estimated.y = snappedf(_position.y, precision)
	_skip_reached()
	_lookout()
	var axes := "经纬度" if weather_clear and shore else ("经度" if shore else "纬度")
	return "已校正%s，船标将驶向原定航点。" % axes


func _at_port() -> String:
	for site in _LAND:
		if site.type == "port" and _position.distance_to(site.at) <= _DOCK_RADIUS:
			return site.name
	return ""


func _lookout() -> void:
	sightings.clear()
	for site in _LAND:
		if site.at == Vector2.ZERO and distance <= _SIGHT_RADIUS:
			continue
		var relative: Vector2 = site.at - _position
		if relative.length() <= _SIGHT_RADIUS:
			(
				sightings
				. append(
					{
						"name": site.name,
						"pos": estimated + relative.snapped(Vector2(0.1, 0.1)),
						"port": site.type == "port",
						"type": site.type,
					}
				)
			)


# In axial coordinates (q, r) the center is (q + r/2, r * sqrt(3)/2).
# Repair the largest rounding error in cube coordinates so q + r + s = 0.
static func _hex_at(p: Vector2) -> Vector2i:
	var r := p.y / _H
	var q := p.x - r * 0.5
	var s := -q - r
	var qi := roundi(q)
	var ri := roundi(r)
	var si := roundi(s)
	var ds := absf(s - si)
	if absf(q - qi) > maxf(absf(r - ri), ds):
		qi = -ri - si
	elif absf(r - ri) > ds:
		ri = -qi - si
	return Vector2i(qi, ri)


func _cross(delta: Vector2, event: Dictionary) -> void:
	# Every side lies on a half-unit line normal to one of these three axes.
	# Sample the intervals between those lines, including brief corner crossings.
	var cuts: Array[float] = [0.0, 1.0]
	for axis: Vector2 in _AXES:
		var a := 2.0 * _position.dot(axis)
		var b := 2.0 * (_position + delta).dot(axis)
		for k in range(floori(minf(a, b)) + 1, ceili(maxf(a, b))):
			cuts.append((k - a) / (b - a))
	cuts.sort()
	for i in range(1, cuts.size()):
		if cuts[i] - cuts[i - 1] < 0.000001:
			continue
		var cell := _hex_at(_position + delta * (cuts[i] + cuts[i - 1]) * 0.5)
		if cell != _cell:
			_cell = cell
			# Only the most consequential encounter is dealt for this card turn.
			var rolled := _roll(_region(cell))
			if _PRIORITY.find(rolled) > _PRIORITY.find(event.type):
				event.type = rolled
	_position += delta


# Geography is persistent across voyages; only the encounter rolls vary.
static func _region(cell: Vector2i) -> Dictionary:
	var geography := RandomNumberGenerator.new()
	geography.seed = hash("sea/%d/%d" % [cell.x, cell.y])
	var lane := cell.y in [0, 1] and cell.x >= -1 and cell.x <= 6
	var flow := Vector2(-0.015, geography.randf_range(0.07, 0.105))
	if not lane:
		var angle := geography.randf_range(-0.65, 0.65) + (PI if cell.y < 0 else 0.0)
		flow = Vector2.from_angle(angle) * geography.randf_range(0.19, 0.32)
	return {
		"flow": flow,
		"storm": geography.randf_range(0.03, 0.09 if lane else 0.27),
		"pirate": geography.randf_range(0.05, 0.13 if lane else 0.24),
		"beast": 0.02 if lane else 0.12,
	}


func _roll(region: Dictionary) -> String:
	var chance := _rng.randf()
	for kind in ["storm", "pirate", "beast"]:
		chance -= region[kind]
		if chance < 0.0:
			return kind
	if chance < 0.14:
		return "fish"
	if chance < 0.23:
		return "ruin"
	return "calm"
