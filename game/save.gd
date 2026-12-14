extends RefCounted
## One local, versioned checkpoint. Only data fields are serialized. Never load
## script objects, resources or user-supplied property names from disk.

const PATH := "user://captain.save"
const VERSION := 1
const MAGIC := 0x53414c54
const HEADER := 40  # Magic, version and SHA-256
const MAX_BYTES := 32 * 1024 * 1024
const VOYAGE := [
	"phase",
	"turn",
	"hull",
	"max_hull",
	"food",
	"max_food",
	"capacity",
	"oars",
	"loot",
	"coins",
	"level",
	"ap",
	"runs",
	"last_gain",
	"last_success",
	"build_id",
	"sponsored",
	"location",
	"event_title",
	"event_text",
	"note",
	"cards",
	"_journal_turn",
	"_at_port"
]
const NAV := [
	"estimated",
	"route",
	"distance",
	"port",
	"weather_clear",
	"sightings",
	"hint",
	"_position",
	"_cell",
	"_departed",
	"_seen"
]
const CHART := ["strokes", "marks", "landmarks", "route", "wake"]

var _path: String


func _init(path: String = PATH) -> void:
	_path = ProjectSettings.globalize_path(path)


func write(voyage, nav, chart, preferences: Dictionary) -> bool:
	var data := {
		"voyage": _capture(voyage, VOYAGE),
		"nav": _capture(nav, NAV),
		"chart": _capture(chart, CHART),
		"preferences": preferences,
	}
	# An in-flight route has already been consumed in part by the navigator.
	if voyage.phase == "sailing":
		data.chart.route = data.nav.route
	data.nav.course = nav.course
	data.voyage.event_key = voyage.event_key
	if not _valid(data, voyage, nav, chart):
		return false
	var payload := var_to_bytes(data)
	if payload.is_empty() or payload.size() > MAX_BYTES:
		return false
	var temp := _path + ".new"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_32(MAGIC)
	file.store_32(VERSION)
	file.store_buffer(_digest(payload))
	file.store_buffer(payload)
	file.flush()
	var ok := file.get_error() == OK and file.get_length() == payload.size() + HEADER
	file.close()
	# Same-directory rename keeps the working save intact during an interrupted write.
	if ok and DirAccess.rename_absolute(temp, _path) == OK:
		return true
	DirAccess.remove_absolute(temp)
	return false


func read(voyage, nav, chart) -> Dictionary:
	if not FileAccess.file_exists(_path):
		return {}
	var file := FileAccess.open(_path, FileAccess.READ)
	if file == null:
		return {"error": "无法打开本地存档。"}
	var size := file.get_length() - HEADER
	if size <= 0 or size > MAX_BYTES or file.get_32() != MAGIC:
		return {"error": "存档格式错误。"}
	if file.get_32() != VERSION:
		return {"error": "存档版本不兼容。"}
	var expected := file.get_buffer(32)
	var payload := file.get_buffer(size)
	file.close()
	if payload.size() != size or _digest(payload) != expected:
		return {"error": "存档不完整或已损坏。"}
	# bytes_to_var never instantiates objects. Validate the entire checkpoint
	# before touching any of the live models, even if just one mark is malformed.
	var data = bytes_to_var(payload)
	if not data is Dictionary or not _valid(data, voyage, nav, chart):
		return {"error": "存档数据无效。"}
	_restore(data.voyage, voyage, VOYAGE)
	# Older builds stored only the localized event title.
	voyage.event_key = data.voyage.get("event_key", "port" if voyage.phase == "port" else "calm")
	if not data.voyage.has("event_key"):
		for key in voyage.EVENTS:
			if voyage.EVENTS[key][0] == voyage.event_title:
				voyage.event_key = key
	_restore(data.nav, nav, NAV)
	nav.course = data.nav.get("course", 0.0)
	nav.legs.clear()
	_restore(data.chart, chart, CHART)
	if voyage.phase == "sailing":
		chart.route.assign(nav.route)
	return data.preferences


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish()


static func _capture(model, fields: Array) -> Dictionary:
	var result := {}
	for field in fields:
		result[field] = model.get(field)
	if fields != CHART:
		result.seed = model._rng.seed
		result.state = model._rng.state
	return result


static func _restore(data: Dictionary, model, fields: Array) -> void:
	for field in fields:
		if data[field] is Array:
			# assign() retains the model's typed array even after binary decoding.
			model.get(field).assign(data[field])
		else:
			model.set(field, data[field])
	if fields != CHART:
		model._rng.seed = data.seed
		model._rng.state = data.state


static func _shape(data: Dictionary, model, fields: Array) -> bool:
	for field in fields:
		if typeof(data.get(field)) != typeof(model.get(field)):
			return false
	return fields == CHART or (data.get("seed") is int and data.get("state") is int)


static func _valid(data: Dictionary, voyage, nav, chart) -> bool:
	for section in ["voyage", "nav", "chart", "preferences"]:
		if not data.get(section) is Dictionary:
			return false
	var v: Dictionary = data.voyage
	var n: Dictionary = data.nav
	var c: Dictionary = data.chart
	if v.has("event_key") and (not v.event_key is String or not voyage.EVENTS.has(v.event_key)):
		return false
	if n.has("course") and (not n.course is float or not is_finite(n.course)):
		return false
	if not _shape(v, voyage, VOYAGE) or not _shape(n, nav, NAV) or not _shape(c, chart, CHART):
		return false
	if not _valid_voyage(v, voyage) or not _valid_chart(n, c):
		return false
	var p: Dictionary = data.preferences
	var crew = p.get("crew", 0)
	return (
		not p.has("error")
		and crew is int
		and crew >= 0
		and crew < voyage.CREWS.size()
		and p.get("sound", true) is bool
		and p.get("sponsor", false) is bool
		and _plain(p)
	)


static func _valid_voyage(v: Dictionary, voyage) -> bool:
	if (
		v.phase not in ["port", "sailing", "lost", "banked"]
		or v.build_id < 0
		or v.build_id >= voyage.CREWS.size()
	):
		return false
	for key in [
		"turn",
		"food",
		"hull",
		"coins",
		"level",
		"runs",
		"last_gain",
		"loot",
		"ap",
		"_journal_turn",
		"oars",
		"capacity"
	]:
		if v[key] < 0 or v[key] > 100000000:
			return false
	if (
		v.level > voyage.MAX_LEVEL
		or v.food > v.max_food
		or v.hull > v.max_hull
		or v.loot > v.capacity
		or v.ap > 2
	):
		return false
	if v.phase != "sailing":
		return v.cards.is_empty() and v.ap == 0 and v.loot == 0
	if v.turn == 0 or v.hull == 0 or (v.food == 0 and not v._at_port) or v.cards.size() != 5:
		return false
	var keys := ["survey", voyage.CREWS[v.build_id].skill, "", "supply", "journal"]
	for i in v.cards.size():
		var card = v.cards[i]
		if not card is Dictionary or not card.get("key") is String or card.key not in voyage.DEFINITIONS:
			return false
		if (i != 2 and card.key != keys[i]) or card.get("kind") != ["基础", "基础", "机缘", "港口", "永久"][i]:
			return false
		var def: Array = voyage.DEFINITIONS[card.key]
		if card.get("title") != def[0] or card.get("icon") != def[1] or card.get("cost") != def[2]:
			return false
		if not card.get("text") is String or not card.get("used") is bool:
			return false
		if not card.get("rate") is int or card.rate < 0 or card.rate > 100:
			return false
		if not card.get("cooldown") is int or card.cooldown < 0 or card.cooldown > 2:
			return false
	return true


static func _point(value) -> bool:
	return value is Vector2 and value.is_finite() and value.length_squared() < 100000000


static func _valid_chart(n: Dictionary, c: Dictionary) -> bool:
	if not is_finite(n.distance) or n.distance < 0 or not _point(n.estimated) or not _point(n._position):
		return false
	for points in [c.route, n.route, c.wake]:
		for point in points:
			if not _point(point):
				return false
	for line in c.strokes:
		if not line is PackedVector2Array or line.size() < 2:
			return false
		for point in line:
			if not _point(point):
				return false
	for key in c.landmarks:
		if not key is String or not _point(c.landmarks[key]):
			return false
	for key in n._seen:
		if not key is String or not n._seen[key] is bool:
			return false
	for entries in [n.sightings, c.marks]:
		for mark in entries:
			if not mark is Dictionary or not mark.get("name") is String or not _point(mark.get("pos")):
				return false
	for sight in n.sightings:
		if not sight.get("port") is bool or not sight.get("type") is String:
			return false
	return true


static func _plain(value, depth := 0) -> bool:
	if depth > 8:
		return false
	if value is Dictionary:
		for key in value:
			if not key is String or not _plain(value[key], depth + 1):
				return false
	elif value is Array:
		for item in value:
			if not _plain(item, depth + 1):
				return false
	elif value is float:
		return is_finite(value)
	elif value is Vector2:
		return value.is_finite()
	else:
		return value is String or value is bool or value is int
	return true
