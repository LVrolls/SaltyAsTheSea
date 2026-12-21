extends RefCounted
## A wreck can be saved as (seed, profile, actions). Roll each room before
## choosing, so lighting the lamp never rerolls a cost or a later room.
const MAX_AIR := 12
const MAX_DEPTH := 7
const SILVER := 5
const MAX_LOOT := 4
const PROFILES := ["水静，轻货省气", "货箱更重更值钱", "偶数层急流，多金", "舱窗模糊，耗气难测", "轻货藏珠，更重", "深层多金，耗气多"]
const CABINS := {
	"light": ["伙房", "餐厅", "水手舱", "吊床间", "帆具间", "医务舱"],
	"chest": ["货舱", "银库", "军械舱", "酒窖", "压舱室", "暗仓"],
	"seal": ["领航室", "报房", "账房", "信件舱", "海图室", "舵机舱"],
	"relic": ["船长室"]
}
const CLUES := {
	"light": ["碗底泛银", "小鱼衔珠", "铜扣滚动", "锡杯浮沉"],
	"chest": ["箱缝透金", "木盖松动", "银锭散落", "暗锁生锈"],
	"seal": ["封蜡未化", "信上有印", "印泥鲜红", "红蜡一角"],
	"relic": ["双印吻合"]
}

var actions: Array[String] = []
var cards: Array[Dictionary] = []
var profile := 0
var profile_hint := ""
var oxygen := MAX_AIR
var tools := 1
var lit := false
var depth := 0
var weight := 0
var haul := 0
var loot := 0
var posted := false
var marks := 0
var relic := false
var relic_name := "信物"
var done := true
var lost := false
var log := ""
var _rng := RandomNumberGenerator.new()
var _costs: Array[int] = []
var _gap := 0
var _opened := false


func start(seed_value: int, wreck_profile: int) -> void:
	profile = clampi(wreck_profile, 0, PROFILES.size() - 1)
	profile_hint = PROFILES[profile]
	_rng.seed = seed_value
	actions.clear()
	oxygen = MAX_AIR
	tools = 1
	depth = 0
	weight = 0
	haul = 0
	loot = 0
	posted = false
	marks = 0
	relic = false
	done = false
	lost = false
	_opened = false
	_gap = _rng.randi_range(1, 2)
	log = "凑齐两枚封印，船长室只开一次。"
	_deal()


## Only this deal offers the choice. Taking any cabin leaves the letters behind.
func offer() -> int:
	if done or marks != 2 or loot >= MAX_LOOT:
		return 0
	for c in cards:
		if c.relic:
			return 1
	return 0


func can_act(id: String) -> bool:
	if done:
		return false
	match id:
		"0", "1", "2":
			return cards[int(id)].risk < 2
		"surface":
			return true
		"tool":
			return tools > 0 and oxygen < MAX_AIR and _can_reach(mini(MAX_AIR, oxygen + 3))
		"lamp":
			return tools > 0 and _can_reach(oxygen)
	return false


func _can_reach(air: int) -> bool:
	for c in cards:
		if c.low <= air:
			return true
	return false


func act(id: String) -> bool:
	if not can_act(id):
		return false
	actions.append(id)
	match id:
		"surface":
			var reward := offer()
			posted = reward > 0
			loot += reward
			_surface()
			if posted:
				log = "上浮带回 %d 宝，交信另得 1 银。" % haul
		"tool":
			tools -= 1
			var gain := mini(3, MAX_AIR - oxygen)
			oxygen += gain
			log = "摇动气泵，补了 %d 格气。" % gain
			_warn()
		"lamp":
			tools -= 1
			lit = true
			for i in cards.size():
				cards[i].low = _costs[i]
				cards[i].high = _costs[i]
				cards[i].value += 2
			log = "照清三舱，这一层多捞 2 宝。"
			_warn()
		_:
			_enter(int(id))
	return true


func _surface() -> void:
	done = true
	log = "收绳上浮，带回 %d 宝%s。" % [haul, "和" + relic_name if relic else ""]
	cards.clear()
	_costs.clear()


func _enter(slot: int) -> void:
	var c := cards[slot]
	var cost := _costs[slot]
	depth += 1
	oxygen -= cost
	if oxygen < 0:
		oxygen = 0
		relic = false
		haul = 0
		loot = 0
		weight = 0
		marks = 0
		lost = true
		_surface()
		log = "%s耗气 %d，割绳脱险，打捞物尽失。" % [c.title, cost]
		return
	weight += c.weight
	haul += c.value
	loot = mini(MAX_LOOT, floori(float(haul) / SILVER))
	marks += int(c.mark)
	relic = relic or c.relic
	var extra := "和" + relic_name if c.relic else ("和一枚封印" if c.mark else "")
	log = "%s耗气 %d，捞起 %d 宝%s。" % [c.title, cost, c.value, extra]
	if oxygen == 0 or depth == MAX_DEPTH:
		_surface()
		var cause := "余气归零" if oxygen == 0 else "探完七层"
		log = "%s耗气 %d。%s，收绳上浮。" % [c.title, cost, cause]
	else:
		_deal()


func _deal() -> void:
	cards.clear()
	_costs.clear()
	lit = false
	# Keep a light route and a valuable, cumbersome alternative every turn.
	var third := "cargo" if _rng.randi_range(0, 1) == 0 else "vault"
	if marks == 2 and not _opened:
		third = "relic"
		_opened = true
	# Only show a seal if there is time for every missing seal and the relic.
	elif marks < 2 and depth != _gap and depth + (2 - marks) < MAX_DEPTH:
		third = "seal"
	var kinds := ["light", "chest", third]
	for i in range(2, 0, -1):
		var j := _rng.randi_range(0, i)
		var temp: String = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = temp
	for kind in kinds:
		_offer(kind)
	_warn()


func _offer(room: String) -> void:
	var kind: String = {"cargo": "light", "vault": "chest"}.get(room, room)
	var names: Array = CABINS[kind].duplicate()
	var clues: Array = CLUES[kind].duplicate()
	for c in cards:
		names.erase(c.title)
		clues.erase(c.hint)
	var title: String = names[_rng.randi_range(0, names.size() - 1)]
	var hint: String = clues[_rng.randi_range(0, clues.size() - 1)]
	var low := 1
	var high := 2
	var mass := 0
	var value := _rng.randi_range(1, 2)
	match room:
		"light":
			if profile != 0 and depth > 0:
				high += 1
			if profile == 4:
				value += 1
				mass = 1
		"cargo":
			value = 3
			mass = 2
			high = 3
		"chest", "vault":
			low = _rng.randi_range(1, 2)
			high = _rng.randi_range(4, 5)
			mass = _rng.randi_range(2, 3)
			value += 2
			if room == "vault":
				low = 3
				high = 7
				mass = 3
				value += 2
			if profile == 1:
				mass += 1
				value += 1
		"seal":
			mass = _rng.randi_range(0, 2)
			low = 3 - mass
			high = 6 - mass
		"relic":
			low = 2
			high = 6
			mass = 2
			value += 2
	if profile == 2 and depth % 2 == 1:
		low += 1
		high += 1
		value += 1
	if profile == 3:
		low = maxi(1, low - 1)
		high += 1
	if depth >= 4:
		value += 1
		if profile == 5:
			value += 1
			low += 1
			high += 1
	var drag := floori(float(weight) / 3)
	low += drag
	high += drag
	_costs.append(_rng.randi_range(low, high))
	cards.append(
		{
			"kind": kind,
			"title": title,
			"hint": hint,
			"low": low,
			"high": high,
			"value": value,
			"weight": mass,
			"mark": kind == "seal",
			"relic": kind == "relic"
		}
	)


func _warn() -> void:
	for c in cards:
		c.risk = 2 if c.low > oxygen else (1 if c.high > oxygen else 0)
