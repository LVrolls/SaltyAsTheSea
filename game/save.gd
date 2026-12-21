extends RefCounted
## One local, versioned checkpoint. Only data fields are serialized. Never load
## script objects, resources or user-supplied property names from disk.

const Story = preload("res://game/story.gd")
const Atlas = preload("res://game/atlas.gd")
const PATH := "user://captain04.save"
const VERSION := 2
const MAGIC := 0x53414c54
const HEADER := 40  # Magic, version and SHA-256
const MAX_BYTES := 32 * 1024 * 1024
const VOYAGE := [
	"phase",
	"large_hull",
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
	"event_key",
	"event_title",
	"event_text",
	"note",
	"cards",
	"stores",
	"guard",
	"discards",
	"slips",
	"draw_clue",
	"_journal_turn",
	"_at_port"
]
const NAV := [
	"estimated",
	"route",
	"course",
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
const CHART := [
	"page", "marker", "last_target", "pins", "strokes", "marks", "landmarks", "route", "wake"
]

var _path: String
var _legacy_path := ""


func _init(path: String = PATH) -> void:
	_path = ProjectSettings.globalize_path(path).simplify_path()
	# Isolated profiles may have their own old save. A custom test filename in
	# the player's data directory must never pick up the player's original.
	var directory := _path.get_base_dir()
	var home := ProjectSettings.globalize_path(PATH).simplify_path().get_base_dir()
	if path == PATH or directory.nocasecmp_to(home) != 0:
		_legacy_path = directory.path_join("captain.save")


static func snapshot(voyage, nav, chart, preferences: Dictionary) -> Dictionary:
	var data := {
		"voyage": _capture(voyage, VOYAGE),
		"nav": _capture(nav, NAV),
		"chart": _capture(chart, CHART),
		"preferences": preferences,
	}
	# The navigator owns the shared course while at sea.
	if voyage.phase == "sailing":
		data.chart.route = data.nav.route
	return data if _valid(data, voyage, nav, chart) else {}


func write(voyage, nav, chart, preferences: Dictionary) -> bool:
	return store_snapshot(snapshot(voyage, nav, chart, preferences))


func store_snapshot(data: Dictionary) -> bool:
	if data.is_empty():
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


static func _read_checked(path: String, version: int) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": "无法打开本地存档。"}
	var size := file.get_length() - HEADER
	if size <= 0 or size > MAX_BYTES or file.get_32() != MAGIC:
		return {"error": "存档格式错误。"}
	if file.get_32() != version:
		return {"error": "存档版本不兼容。"}
	var expected := file.get_buffer(32)
	var payload := file.get_buffer(size)
	file.close()
	if payload.size() != size or _digest(payload) != expected:
		return {"error": "存档不完整或已损坏。"}
	# bytes_to_var never instantiates objects. Validate the entire checkpoint
	# before touching any of the live models, even if just one mark is malformed.
	var data = bytes_to_var(payload)
	if not data is Dictionary or data.is_empty() or data.has("error"):
		return {"error": "存档数据无效。"}
	return data


## Menu previews and reads must apply the same migrations and validations.
static func validated(path: String, voyage, nav, chart) -> Dictionary:
	var data := _read_checked(path, VERSION)
	if data.is_empty() or data.has("error"):
		return data
	# v0.4.0 used the same envelope but kept no stores or discard history.
	if data.get("voyage") is Dictionary:
		var v: Dictionary = data.voyage
		if not v.has("discards") and not v.has("stores") and not v.has("guard"):
			v.slips = []
		v.merge({"stores": [0, 0, 0], "guard": false, "discards": [], "draw_clue": ""})
		# Later saves kept titles alone. No current observation can recover
		# the source or outcome of an earlier card, even with the same title.
		if not v.has("slips") and v.discards is Array:
			v.slips = []
			for _title in v.discards:
				v.slips.append({})
	if not _valid(data, voyage, nav, chart):
		return {"error": "存档数据无效。"}
	return data


func read(voyage, nav, chart) -> Dictionary:
	var data := validated(_path, voyage, nav, chart)
	if data.is_empty() or data.has("error"):
		return data
	# A prior in-flight checkpoint may have shared the route. Let the next
	# checkpoint restore two independent plans before deciding what to share.
	if is_same(chart.route, nav.route):
		chart.route = chart.route.duplicate()
	_restore(data.voyage, voyage, VOYAGE)
	_restore(data.nav, nav, NAV)
	nav.legs.clear()
	_restore(data.chart, chart, CHART)
	if voyage.phase == "sailing":
		chart.route = nav.route
	return data.preferences


func import_legacy(voyage, chart) -> bool:
	var data := _read_checked(_legacy_path, 1)
	if not data.get("voyage") is Dictionary or not data.get("chart") is Dictionary:
		return false
	var old: Dictionary = data.chart
	if not old.get("strokes") is Array or not old.get("marks") is Array:
		return false
	var strokes: Array[PackedVector2Array] = []
	for line in old.strokes:
		if not _valid_line(line):
			return false
		# Only the old ink used pixels. Preserve lines across sheet boundaries;
		# clipping belongs to the chart renderer, not the importer.
		var miles := PackedVector2Array()
		for pixel in line:
			miles.append((pixel - Vector2(336, 306)) / 60.0)
		strokes.append(miles)
	var marks: Array[Dictionary] = []
	for mark in old.marks:
		if not _valid_mark(mark):
			return false
		marks.append({"name": mark.name, "pos": mark.pos})
	# Validate the complete hand-drawn chart before changing even one counter.
	var career := {}
	for key in ["coins", "level", "runs"]:
		if not data.voyage.get(key) is int:
			return false
		career[key] = data.voyage[key]
	if not voyage.restore(career):
		return false
	chart.strokes.append_array(strokes)
	chart.marks.append_array(marks)
	return true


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
	if not _shape(v, voyage, VOYAGE) or not _shape(n, nav, NAV) or not _shape(c, chart, CHART):
		return false
	if not voyage.EVENTS.has(v.event_key) or not is_finite(n.course):
		return false
	if not _valid_voyage(v, voyage) or not _valid_chart(n, c):
		return false
	var p: Dictionary = data.preferences
	var story = p.get("story", {})
	if not story is Dictionary or (not story.is_empty() and not Story.valid(story)):
		return false
	if p.has("view_center") or p.has("zoom"):
		if not _point(p.get("view_center")) or not Atlas.inside(p.view_center):
			return false
		if not p.get("zoom") is float or p.zoom < chart.MIN_ZOOM or p.zoom > chart.MAX_ZOOM:
			return false
	var crew = p.get("crew", 0)
	return (
		not p.has("error")
		and crew is int
		and crew >= 0
		and crew < voyage.CREWS.size()
		and p.get("sound", true) is bool
		and p.get("soft_light", false) is bool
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
		or v.stores.size() != 3
		or v.discards.size() > v.turn
		or v.slips.size() != v.discards.size()
		or v.draw_clue.length() > 128
	):
		return false
	var occupied: int = v.loot
	for i in v.stores.size():
		var status = v.stores[i]
		if not status is int or status < 0 or status > 2:
			return false
		if status == 1:
			occupied += i + 1
	if occupied > v.capacity or (v.guard and v.stores[2] != 2):
		return false
	if v.phase != "sailing":
		return (
			v.cards.is_empty()
			and v.ap == 0
			and v.loot == 0
			and v.stores == [0, 0, 0]
			and v.discards.is_empty()
			and v.draw_clue.is_empty()
		)
	if v.turn == 0 or v.hull == 0 or (v.food == 0 and not v._at_port) or v.cards.size() != 5:
		return false
	var keys := ["survey", voyage.CREWS[v.build_id].skill, "", "supply", "journal"]
	for i in v.cards.size():
		var card = v.cards[i]
		if (
			not card is Dictionary
			or not card.get("key") is String
			or card.key not in voyage.DEFINITIONS
		):
			return false
		if (
			(i != 2 and card.key != keys[i])
			or card.get("kind") != ["基础", "基础", "机缘", "港口", "永久"][i]
		):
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
	if v.cards[2].key not in voyage.EVENTS[v.event_key][3]:
		return false
	# Legacy saves may be missing old draws. Every known discard must still
	# come from an opportunity pool and cannot outnumber the resolved hands.
	if not v.cards[2].used and v.discards.size() == v.turn:
		return false
	if v.cards[2].used and not v.discards.is_empty() and v.discards.back() != v.cards[2].title:
		return false
	var titles := {}
	for event in voyage.EVENTS.values():
		for key in event[3]:
			titles[voyage.DEFINITIONS[key][0]] = true
	for title in v.discards:
		if not title is String or not titles.has(title):
			return false
	return _valid_slips(v, voyage)


static func _valid_slips(v: Dictionary, voyage) -> bool:
	# A legacy run may lack its first few draws. Once recording starts,
	# every completed hand contributes one opportunity, including repeats.
	var last: int = v.turn if v.cards[2].used else v.turn - 1
	var known := false
	for i in v.slips.size():
		var slip = v.slips[i]
		if not slip is Dictionary:
			return false
		if slip.is_empty():
			if known:
				return false
			continue
		known = true
		if (
			slip.size() != 6
			or not slip.get("turn") is int
			or slip.turn != last - v.slips.size() + i + 1
			or not slip.get("event") is String
			or not voyage.EVENTS.has(slip.event)
			or (slip.turn == 1) != (slip.event == "start")
			or not slip.get("key") is String
			or slip.key not in voyage.EVENTS[slip.event][3]
			or voyage.DEFINITIONS[slip.key][0] != v.discards[i]
			or not slip.get("played") is bool
			or not slip.get("detail") is String
			or slip.detail.length() > 128
			or slip.played == slip.detail.is_empty()
			or not slip.get("clue") is String
			or slip.clue.length() > 128
		):
			return false
		if slip.played and not slip.detail.begins_with(v.discards[i]):
			return false
		if slip.turn == v.turn and (not slip.played or slip.event != v.event_key):
			return false
	return true


static func _point(value) -> bool:
	return value is Vector2 and value.is_finite() and value.length_squared() < 100000000


static func _valid_line(line) -> bool:
	if not line is PackedVector2Array or line.size() < 2:
		return false
	for point in line:
		if not _point(point):
			return false
	return true


static func _valid_mark(mark) -> bool:
	return (
		mark is Dictionary
		and mark.get("name") is String
		and _point(mark.get("pos"))
		and (not mark.has("cut") or preload("res://game/seal_art.gd").fits(mark))
	)


static func _valid_chart(n: Dictionary, c: Dictionary) -> bool:
	if not is_finite(n.distance) or n.distance < 0:
		return false
	if not Atlas.inside(n.estimated) or not Atlas.inside(n._position):
		return false
	if absi(c.page.x) > 1 or absi(c.page.y) > 1 or not Atlas.inside(c.marker):
		return false
	if c.last_target != Vector2.INF and not Atlas.inside(c.last_target):
		return false
	for pin in c.pins:
		if not pin is Dictionary or not pin.get("kind") is int or pin.kind not in [0, 1, 2, 3]:
			return false
		if not pin.get("pos") is Vector2 or not Atlas.inside(pin.pos):
			return false
	for points in [c.route, n.route, c.wake]:
		for point in points:
			if not _point(point):
				return false
	for line in c.strokes:
		if not _valid_line(line):
			return false
	for key in c.landmarks:
		if not key is String or not _point(c.landmarks[key]):
			return false
	for key in n._seen:
		if not key is String or not n._seen[key] is bool:
			return false
	for mark in c.marks:
		if not _valid_mark(mark):
			return false
	for sight in n.sightings:
		if not sight is Dictionary or sight.size() != 4:
			return false
		if not sight.get("name") is String or not sight.get("clue") is String:
			return false
		if not sight.get("port") is bool or not sight.get("type") is String:
			return false
	return true


static func _plain(value, depth := 0) -> bool:
	# An open consignment can contain a manifest inside the current reach.
	if depth > 12:
		return false
	if value is Dictionary:
		for key in value:
			# Dot-assignment (e.g. prefs.story = ...) creates StringName keys.
			if (
				typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME]
				or not _plain(value[key], depth + 1)
			):
				return false
	elif value is Array:
		for item in value:
			if not _plain(item, depth + 1):
				return false
	elif value is float:
		return is_finite(value)
	elif value is Vector2:
		return value.is_finite()
	elif value is PackedVector2Array:
		return _valid_line(value)
	else:
		return value is String or value is bool or value is int
	return true
