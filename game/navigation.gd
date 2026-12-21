extends RefCounted
## One chart unit is the distance between adjacent hex centers. North is -Y.
## A paper marker is the captain's guess. Movement and observation never edit it.
const Atlas := preload("res://game/atlas.gd")

const _H := 0.866025403784  # sqrt(3) / 2, separation of horizontal rows
const _AXES := [Vector2.RIGHT, Vector2(0.5, _H), Vector2(-0.5, _H)]
const _DOCK_RADIUS := 0.72
const _SIGHT_RADIUS := Vector2(1.22, 0).x  # Match Vector2 precision at the visibility limit.
const MAX_TRAVEL := 3.25
const _SAMPLE := 0.375
const _COMPASS := ["东", "东南", "南", "西南", "西", "西北", "北", "东北"]
const _PRIORITY := ["calm", "fish", "ruin", "pirate", "beast", "storm"]
# These pilot marks belong to the familiar river, not the survey catalogue.
const _RIVER_MARKS: Array[Dictionary] = [
	{"name": "芦灯渔村", "at": Vector2(-2.725, 0.6), "type": "calm"},
	{"name": "柳堤", "at": Vector2(-1.875, -0.125), "type": "calm"},
	{"name": "旧水闸", "at": Vector2(-0.95, 0.425), "type": "calm"},
]

var estimated := Vector2.ZERO
var route: Array[Vector2] = []
var distance := 0.0
var course := 0.0
var legs: Array[Dictionary] = []
var port := ""
var weather_clear := true
var sightings: Array[Dictionary] = []
var hint := ""

# Reproducible flotsam and bird life are useful even when no encounter fired.
# The observations can be matched against the pilot's field notes, never a coordinate.
const SIGNS := [
	"乌鸦落在碎冰上",
	"浮冰夹着雪白羽毛",
	"薄雾中有铜铃声",
	"水面浮着赭色树皮",
	"海燕低飞",
	"蓝色帆布漂过船舷",
	"碎珊瑚泛粉光",
	"水下游过金色小鱼",
	"浪里有细黑浮石"
]

var _land := Atlas.sites() + _RIVER_MARKS
var _position := Vector2.ZERO
var _cell := Vector2i.ZERO
var _departed := false
var _seen: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func begin(points: Array[Vector2], seed_value: int) -> void:
	route = points.duplicate()
	estimated = Vector2.ZERO
	distance = 0.0
	course = 0.0
	legs = []
	port = ""
	weather_clear = true
	sightings.clear()
	hint = "白帆港出发 · 水流会推船，棋子由你移动。"
	_position = Vector2.ZERO
	_cell = Vector2i.ZERO
	_departed = false
	_seen.clear()
	_rng.seed = seed_value


static func _river(p: Vector2) -> bool:
	return p.x >= -3.55 and p.x < 0.0 and p.y >= -0.91 and p.y <= 1.34


func _landmark() -> Dictionary:
	var piloted := _river(_position)
	var nearest := INF if piloted else _SIGHT_RADIUS
	var landmark := {}
	for site in _land:
		if piloted and site.type != "calm" and site.at != Vector2.ZERO:
			continue
		var separation := _position.distance_to(site.at)
		if separation > nearest:
			continue
		nearest = separation
		landmark = site
	return landmark


## The coastal skyline represents the whole home island. The pilot can name
## a stop along the river without changing the ship or spawning a new port.
func vista() -> Dictionary:
	var site := _landmark()
	if site.is_empty():
		return {"site": "", "proximity": 0.0, "bearing": 0.0}
	var relative: Vector2 = site.at - _position
	return {
		"site": "白帆港" if site.type == "calm" else site.name,
		"proximity": maxf(0.0, 1.0 - relative.length() / _SIGHT_RADIUS),
		"bearing": clampf(Vector2.from_angle(course).cross(relative.normalized()), -1.0, 1.0),
	}


func sea_area() -> String:
	if _cell.y < -1:
		return "北部海域"
	if _cell.y > 1:
		return "南部海域"
	return "远海"


## For awarding a landfall on another sheet, not for tracking the marker.
func region_id() -> Vector2i:
	return Atlas.page(_position)


# Distance to the first boundary in the given direction. Clip a leg without
# dragging the ship sideways along the edge or allowing an off-chart warp.
static func _room(point: Vector2, velocity: Vector2, travel: float) -> float:
	for axis in 2:
		if absf(velocity[axis]) > 0.000001:
			var wall := signf(velocity[axis]) * Atlas.EXTENT[axis]
			travel = minf(travel, (wall - point[axis]) / velocity[axis])
	return maxf(0.0, travel)


## One submitted line is one turn. Both click and pen routes follow every bend.
## The optional flag remains for callers that previously chose a travel mode.
func step(_stop_at_waypoint := false) -> Dictionary:
	legs = []
	var planned := estimated
	var remaining := MAX_TRAVEL
	var event := {"type": "calm", "name": ""}
	var observed := {}
	var drift := Vector2.ZERO
	var edge := false
	var pilot := _river(_position) and _position.x < -0.1
	for target in route:
		if not target.is_finite() or not Atlas.inside(planned):
			edge = true
			break
		var heading := planned.direction_to(target)
		while remaining > 0.00001 and planned.distance_to(target) > 0.00001:
			# Re-sample current during long straight legs, including new regions.
			var flow: Vector2 = _region(_cell).flow
			var velocity := heading + flow
			var gap := planned.distance_to(target)
			var length := minf(gap, minf(_SAMPLE, remaining))
			var travel := _room(_position, velocity, _room(planned, heading, length))
			edge = travel < length - 0.000001
			if travel <= 0.000001:
				edge = true
				break
			course = velocity.angle()
			_cross(velocity * travel, event)
			_position = _position.clamp(-Atlas.EXTENT, Atlas.EXTENT)
			pilot = pilot or (_river(_position) and _position.x < -0.1)
			planned = target if travel >= gap else planned + heading * travel
			planned = planned.clamp(-Atlas.EXTENT, Atlas.EXTENT)
			remaining -= travel
			distance += travel
			drift += flow * travel
			legs.append(
				{"distance": distance, "estimated": planned, "course": course, "vista": vista()}
			)
			if _position.length() > _DOCK_RADIUS:
				_departed = true
			_record_visible(observed)
			if edge:
				break
		if edge or remaining <= 0.00001:
			break
	route.clear()
	if legs.is_empty():
		if edge:
			hint = "已抵外海界，改向内海再出发。"
		return event
	port = _at_port() if _departed else ""
	_lookout(observed)
	for sight in sightings:
		if _seen.has(sight.name):
			continue
		_seen[sight.name] = true
		if not sight.port and sight.type != "calm" and event.name == "":
			event.name = sight.name
			if event.type == "calm":
				event.type = sight.type
	if port != "":
		event = {"type": "port", "name": port}
	elif _river(_position):
		event = {"type": "calm", "name": sightings[0].name}
	weather_clear = event.type != "storm"
	var mean_flow := drift.length() / (MAX_TRAVEL - remaining)
	var current := _direction(drift) + ("缓流" if mean_flow < 0.14 else "急流")
	if edge:
		hint = "%s · 海界挡住去路，请掉头。" % current
	elif pilot and port == "白帆港":
		hint = "%s · 引水员领回白帆港，可以卸货。" % current
	elif port != "":
		hint = "%s · 已抵%s，可以卸货。" % [current, port]
	elif pilot:
		var clue: String = sightings[0].clue if not sightings.is_empty() else "已过故乡西岸"
		hint = "%s · 引水员领过旧河道，%s" % [current, clue]
	elif not sightings.is_empty():
		hint = "%s · %s" % [current, sightings[0].clue]
	else:
		var region := region_id()
		var sign_text: String = SIGNS[(region.y + 1) * 3 + region.x + 1]
		if region == Vector2i.ZERO:
			if _cell.y < -1:
				sign_text = "冷水泛起青色泡沫"
			elif _cell.y > 1:
				sign_text = "暖流里漂着海草"
		hint = "%s · 未见陆地，%s。" % [current, sign_text]
	return event


static func _direction(delta: Vector2) -> String:
	return _COMPASS[posmod(roundi(delta.angle() / (PI / 4)), 8)]


static func _range_hint(delta: Vector2, advanced: bool) -> String:
	var miles := delta.length()
	if miles < 0.2:
		return "近在船边"
	var unit := 0.5 if advanced else 1.0
	if miles < unit * 0.75:
		return "在%s不到%s海里" % [_direction(delta), "半" if advanced else "一"]
	var rounded := snappedf(miles, unit)
	return "在%s约%s海里" % [_direction(delta), "半" if rounded == 0.5 else str(roundi(rounded))]


func _shore_clue(site: Dictionary, advanced: bool) -> String:
	var delta: Vector2 = site.at - _position
	if site.type == "calm" and delta.length() > 0.03 and delta.length() < 0.2:
		return "%s就在船的%s面" % [site.name, _direction(delta)]
	return site.name + _range_hint(delta, advanced)


func survey(advanced: bool) -> String:
	var site := _landmark()
	var coast := ""
	if not site.is_empty():
		coast = _shore_clue(site, advanced)
	if not weather_clear:
		return "云层遮星 · " + (coast if coast != "" else "无陆标，暂时无法辨位。")
	var unit := 1.0 if advanced else 2.0
	var band := snappedf(absf(_position.y), unit)
	var latitude := "与母港大致同纬"
	if band > 0:
		latitude = "较母港偏%s约%d海里" % ["北" if _position.y < 0 else "南", roundi(band)]
	if coast == "":
		coast = "未见陆标，仅能粗测纬度"
	return "%s · %s" % [latitude, coast]


func _at_port() -> String:
	for site in _land:
		if site.type == "port" and _position.distance_to(site.at) <= _DOCK_RADIUS:
			return site.name
	return ""


func _record_visible(observed: Dictionary) -> void:
	if _river(_position):
		var stop := _landmark()
		if stop.type == "calm":
			observed[stop.name] = _shore_clue(stop, false)
		return
	for site in _land:
		if site.type == "calm" and _position.x >= 0:
			continue
		if site.at == Vector2.ZERO and distance <= _SIGHT_RADIUS:
			continue
		var relative: Vector2 = site.at - _position
		if relative.length() <= _SIGHT_RADIUS:
			observed[site.name] = site.name + _range_hint(relative, false)


func _lookout(observed: Dictionary) -> void:
	sightings.clear()
	var nearest: String = _landmark().get("name", "")
	# On short departures the harbour may still be in view. A longer outward
	# leg should not report the point of departure as a new discovery.
	if nearest == "白帆港":
		observed[nearest] = nearest + _range_hint(-_position, false)
	for site in _land:
		if not observed.has(site.name):
			continue
		var passed: bool = site.name != nearest and _position.distance_to(site.at) > _SIGHT_RADIUS
		var report := {
			"name": site.name,
			"type": site.type,
			"port": site.type == "port",
			"clue": ("途中见" if passed else "") + observed[site.name],
		}
		if site.name == nearest:
			sightings.push_front(report)
		else:
			sightings.append(report)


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
		var sample := _position + delta * (cuts[i] + cuts[i - 1]) * 0.5
		var cell := _hex_at(sample)
		if cell != _cell:
			_cell = cell
			# Only the most consequential encounter is dealt for this card turn.
			var rolled := _roll(_region(cell))
			# Keep the same roll sequence beyond the island. The pilot protects
			# crossings inside the old channel from open-water encounters.
			if not _river(sample) and _PRIORITY.find(rolled) > _PRIORITY.find(event.type):
				event.type = rolled
	_position += delta


# Geography is persistent across voyages; only the encounter rolls vary.
static func _region(cell: Vector2i) -> Dictionary:
	var geography := RandomNumberGenerator.new()
	geography.seed = hash("sea/%d/%d" % [cell.x, cell.y])
	var cell_center := Vector2(cell.x + cell.y * 0.5, cell.y * _H)
	var danger := Atlas.danger(Atlas.page(cell_center))
	# Pilotage lanes link the home ports to the first foreign harbours.
	# A residual cross-current remains. Outside the lanes local eddies dominate.
	var x := absf(cell_center.x)
	var y := absf(cell_center.y)
	if (
		(x <= 32. and y <= 18.)
		and (
			(x >= 6. and y <= 1.6)
			or (y >= 2.5 and x <= 1.6)
			or (x >= 3.5 and absf(y - x * 17. / 31.) <= 1.6)
		)
	):
		return {
			"flow": Vector2.from_angle(geography.randf_range(0., TAU)) * .024,
			"storm": .011 + .012 * danger,
			"pirate": .013 + .012 * danger,
			"beast": .005 + .01 * danger,
		}
	var lane := cell.y in [0, 1] and absi(cell.x) <= 7
	var flow := Vector2(-0.015, geography.randf_range(0.045, 0.075))
	if not lane:
		var angle := geography.randf_range(-0.65, 0.65) + (PI if cell.y < 0 else 0.0)
		var current := geography.randf_range(0.08, 0.13) + 0.09 * danger
		flow = Vector2.from_angle(angle) * current
	return {
		"flow": flow,
		"storm": geography.randf_range(0.025, 0.065) + 0.06 * danger,
		"pirate": geography.randf_range(0.03, 0.075) + 0.045 * danger,
		"beast": 0.015 + 0.05 * danger,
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


## A snag in the lead line may give away a wreck, never the navigator's fix.
func wreck_here() -> int:
	const Sites = preload("res://game/wrecks.gd").SITES
	for i in Sites.size():
		if _position.distance_to(Sites[i]) <= .87:
			return i
	return -1


func wreck_hint(i: int) -> String:
	var delta: Vector2 = preload("res://game/wrecks.gd").SITES[i] - _position
	return "断桅" + _range_hint(delta, false) + "。" if delta.length() <= 1.65 else ""
